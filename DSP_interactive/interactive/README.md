# DE0-Nano interactive arithmetic

This adds a separate `board_interactive` project to the supplied, working sources.
The original `rtl/`, `tb/`, `scripts/` and `quartus/` source files are retained.
No USB-to-UART adapter, Nios processor, or Platform Designer system is required.
The Intel `altsource_probe` debug primitive transports commands over USB-Blaster;
your own multiplier/divider/matrix RTL performs every arithmetic operation.

## First build: do this before programming

Unzip this package into a NEW directory, for example
`~/Documents/DSD/DSP_interactive`. Do not overwrite your working project.
The directory containing this README's parent `interactive/` also contains `rtl/`.
Run from that project root:

```bash
bash scripts/run_tests.sh
bash interactive/run_tests.sh
python3 interactive/tb/test_host.py
tclsh interactive/tb/test_bridge.tcl
cd interactive/quartus
quartus_sh -t create_interactive.tcl &&
quartus_sh --flow compile board_interactive > interactive_compile.log 2>&1
cat output_board_interactive/board_interactive.fit.summary
grep -E 'Worst-case.*slack|Warning|Error|Full Compilation' interactive_compile.log
```

Check the complete new build: correct EP4CE22 device, 6 physical I/O pins,
0 virtual pins, nonnegative setup/hold/recovery/removal slack at every corner,
and no unexpected unconstrained paths or ignored SDC filters. The 20 ns clock
constraint is 50 MHz. JTAG debug circuitry adds its own timing paths; inspect
Timing Analyzer clock/unconstrained reports as well as the filtered log.
Do not infer timing closure from the previous self-test project: arbitrary inputs
prevent some constant optimizations that Quartus could apply there.

The built-in primitive is resolved by Quartus. It is intentionally not included
in the portable Icarus command-interface simulation. If your installation fails
to resolve it, provide the exact Quartus error instead of substituting a stub.

## Program, after the new build passes

Close other Programmer/In-System Sources windows that may own the JTAG chain.
With exactly one USB-Blaster attached, from `interactive/quartus`:

```bash
jtagconfig
quartus_pgm -m jtag -c 1 -o "p;output_board_interactive/board_interactive.sof@1"
```

Press and RELEASE KEY0 once. Return to the project root:

```bash
cd ../..
python3 interactive/host/dsp_cli.py
```

Choose `mul`, `div`, or `matrix`; type decimal operands at the prompts. Each
calculation prints the actual FPGA numbers, independent Python expected values,
and MATCH/MISMATCH. Negative signed inputs are accepted directly. Values outside
the selected range are rejected instead of silently truncating.

Direct commands are also available:

```bash
python3 interactive/host/dsp_cli.py mul --width 16 -- -13 7
python3 interactive/host/dsp_cli.py div --width 16 -- -100 7
python3 interactive/host/dsp_cli.py mul --width 8 --unsigned 200 3
python3 interactive/host/dsp_cli.py matrix interactive/host/example_matrix.json
```

The supplied non-identity matrix example should produce:

```
26   20   8
43   46  -3
-16 -70  86
```

`quartus_stp` must be in PATH alongside `quartus_pgm`. Python uses only the standard
library. The JTAG bridge discovers the `DSD1` instance, checks its protocol ID,
and requires exactly one matching device. Each operation opens a session and
closes it on success/error. Startup and matrix transfers may take seconds even
though the FPGA computation takes microseconds.

KEY0 clears operands, validity and matrix-load tracking. It does not program the
FPGA. Do not press it during a host transaction. After interruption or timeout,
press/release KEY0 and run the calculation again. The client intentionally does
not automatically retry a timed-out command.

## LEDs (different from the automatic self-test)

| LED | Interactive meaning |
|---|---|
| LED0 (`passed`) | A numerical result is available; NOT a correctness comparison |
| LED1 (`failed`) | Command/core error, divide by zero, or signed division overflow |
| LED2 (`running`) | A mailbox command is being processed; normally too fast to see |
| LED3 | Heartbeat, toggles about every 0.67 seconds |

Correctness comparison is shown on the laptop. LED0 and LED1 can both light for
a completed division reporting divide-by-zero or overflow. The old port names
are retained so the verified board pin file can be reused. During KEY0 reset,
LED0/1/2 are off in this wrapper. LED0 clears when a new calculation starts.

## Configuration and results

Integer operands use 128-bit storage. Width selector 0/1/2/3/4 selects
8/16/32/64/128 meaningful low bits. Signed mode is selected for each calculation.
Multiply returns 256 bits; divide returns a 128-bit quotient and remainder.
Signed division truncates toward zero and the remainder has the dividend sign.
MIN/-1 returns MIN with overflow; division by zero returns the width-sized all-one
quotient and dividend remainder, extended according to signed mode.

Matrix dimensions are 3,5,7, selected per command. Elements are signed 16-bit,
results are signed 35-bit, and LANES=1. Storage stride is 7 for every dimension.
The client loads all 49 slots of both banks, padding unused rows/columns with zero.
The controller refuses matrix execution before all slots have been loaded since
reset/clear. A result read is allowed only after completion and only for the
matching operation kind. Only valid NxN matrix positions should be read.

E and LANES remain compile-time choices. Changing E requires changes to the
command data widths, host range checks, matrix instantiation and tests; this
package intentionally fixes E=16. STEPS=1 for both integer units.

## Files and command flow

- `rtl/board_interactive.sv`: physical clock/reset/LEDs and Intel JTAG primitive.
- `rtl/dsp_command.sv`: synchronized mailbox, operand registers, dispatch, reads.
- `host/jtag_bridge.tcl`: Quartus source/probe API and request acknowledgement.
- `host/dsp_cli.py`: menus, validation, packet generation, result decoding/checking.
- `quartus/create_interactive.tcl`: separate project, with explicit source list.
- `quartus/interactive.sdc`: 50 MHz constraints and narrow CDC exception.
- `tb/`: command regression and host tests.

The source packet is 64 bits:

| Bits | Field |
|---|---|
| 63 | Request toggle |
| 62:44 | Reserved zero |
| 43:40 | Opcode |
| 39:32 | Address |
| 31:0 | Data |

| Opcode | Meaning |
|---|---|
| 0 | Protocol version query (returns 1) |
| 1 | Write integer registers: A words 0..3, B words 4..7, config at 8 |
| 2 / 3 | Execute integer multiply / divide |
| 4 / 5 | Write matrix A / B slot 0..48 (low 16 data bits) |
| 6 | Execute matrix multiply |
| 7 | Read: product words 0..7; quotient 8..11; remainder 12..15; matrix 32+slot |
| 8 | Clear inputs/config/status/load-valid bits (does not erase matrix RAM) |

Words are least significant first. Config: bits 2:0 width selector, bit3 signed,
bits5:4 matrix size selector 0/1/2 -> 3/5/7. Host serializes all operations.

Probe: bit63 acknowledgement,62 command busy,61 error,60 divide-by-zero,
59 overflow,58 result valid,57 ready,56 zero,55:40 magic D5D1,39:35 zero,
34:0 returned data. Errors clear on each new command; arithmetic flags persist
until the next execution or clear. A command may still fail while an earlier
result remains valid; inspect bit61, not only bit58.

The host writes payload with the old request toggle, waits >=1ms, then changes
only the toggle. It holds the packet until the FPGA acknowledges completion.
Two register stages synchronize the held bus, followed by settle/capture states.
Only one command may be outstanding. Results are held stable until another
command. The host reads again after acknowledgement before consuming a reply.
On hardware reset a boot state absorbs the old toggle without replaying it.
This is a bundled-data protocol, not an unconstrained multi-bit pulse interface.

Only the path INTO `source_meta` is excluded from functional-clock timing.
The path from `source_meta` to `source_sync` remains timed. External button paths
and asynchronous LED observation are also excluded. Do not replace these narrow
exceptions with a blanket false-path over the arithmetic or synchronizer chain.

## Validation and limits

See `VALIDATION.md`. Portable simulations validate the actual host command encoding
against your arithmetic RTL. They do not simulate USB transport, metastability,
or Intel's encrypted debug primitive. Quartus fitting, timing, and real JTAG
operation must still be verified on your laptop/board before claiming hardware
validation of this new image. The original board self-test image has already been
validated separately by you.

The CPU computes expected answers only for comparison. It never supplies those
answers to the FPGA as result data. There is no simulation fallback in the client.

Official API references:
- https://resources.altera.com/quartushelp/23.2/tafs/tafs/tcl_pkg_insystem_source_probe_ver_1.0_cmd_read_probe_data.htm
- https://resources.altera.com/quartushelp/19.4/tafs/tafs/tcl_pkg_insystem_source_probe_ver_1.0_cmd_write_source_data.htm
- https://www.intel.com/programmable/technical-pdfs/683552.pdf (In-System Sources and Probes)
