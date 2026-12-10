# DSP individual — Cyclone IV implementation package

Prepared for EP4CE22F17C6N and Quartus Prime on Ubuntu, 21 November 2026.

## Read this first

This package implements all three arithmetic functions in your assignment image. It includes synthesizable SystemVerilog, independent Python reference vectors, self-checking simulation benches, Quartus project-generation scripts, and a board self-test. The physical board pinout and oscillator are NOT identified by the FPGA part number. Complete the pin and clock templates using your exact board manual before programming.

The code has no vendor arithmetic IP, LPM megafunctions, arithmetic libraries, or data-path `*`, `/`, `%` operators. Multiplication uses shifts/additions or explicit partial products; division uses comparison/subtraction/shifts. Compile-time width/index arithmetic is ordinary HDL elaboration. The Python/testbench reference models deliberately use built-in arithmetic: these files are for verification and must NOT be synthesized. The board demo uses the same custom arithmetic cores.

This is a working reference implementation and experiment starting point, not evidence of an optimal architecture or a completed post-fit FPGA implementation. Read `docs/VALIDATION.md` for exactly what was tested. No Quartus fit, hardware measurement, or timing closure is claimed.

## 1. Design decisions and assumptions

| Requirement | Implementation |
|---|---|
| Configurable integer multiplier | Runtime 8/16/32/64/128-bit operands; full 256-bit result port |
| Configurable integer divider | Runtime widths; 128-bit quotient and remainder ports |
| Integer interpretation | Runtime unsigned or signed two's-complement mode |
| Configurable matrix multiplication | Runtime 3×3, 5×5, or 7×7; signed integer elements |
| Matrix element width | Compile-time `E=16` by default; not specified in the screenshot |
| Matrix result width | `2*E+3`, so 35 bits at E=16; sufficient for seven full-width products |
| Configuration meaning | Width/size is selectable without re-synthesis; architecture parameters require re-synthesis |
| Reset | Arithmetic cores: active-high synchronous `rst`; board wrapper: active-low external `reset_n` with synchronized release |
| No libraries | No instantiated vendor IP; standard HDL operators for add/subtract/compare and registers |

Confirm whether your lecturer specifies a matrix element width, signedness, permitted DSP blocks, a target clock, input/output interface, or separate algorithm implementations elsewhere. The screenshot alone does not settle those points. This version deliberately does not use the embedded hardware multipliers.

## 2. Files and what to study

| File | Purpose |
|---|---|
| `rtl/int_multiplier.sv` | Shift/add multiplier; 1, 2, 4, or 8 bit steps per clock |
| `rtl/int_divider.sv` | Restoring divider; 1, 2, 4, or 8 sequential division steps unrolled into each clock |
| `rtl/mul_tree.sv` | Explicit AND partial products with a balanced binary adder tree |
| `rtl/matrix_multiplier.sv` | Stored A/B matrices; configurable number of parallel multiplier lanes |
| `rtl/board_selftest.sv` | Autonomous FPGA demonstration of every integer width and matrix size |
| `tb/tb_integer.sv` | Checks results, status, latency, capture, invalid selections, and reset |
| `tb/tb_matrix.sv` | Checks one-lane/seven-lane engines against Python results |
| `tb/tb_board.sv` | Simulates the board self-test to PASS |
| `scripts/generate_vectors.py` | Reproducible independent golden vectors |
| `scripts/run_tests.sh` | Compiles and runs all testbenches |
| `quartus/create_project.tcl` | Creates board or core-only Quartus projects |
| `quartus/*.example` | Board pin and timing templates; deliberately unassigned |
| `docs/architecture.md` | Architecture comparison and measurement plan |
| `docs/results_template.csv` | Blank measurements worksheet |

Study multiplier first, divider second, then the small combinational multiplier and matrix controller. Finally study the board wrapper. Keep `rtl` and `tb` separate in Quartus.

## 3. Run simulation on Ubuntu

Extract the ZIP into a directory you control, such as `~/fpga/DSP_individual`, then open a terminal there. The archive contains a `DSP_individual/` root folder.

Install a simulator if needed:

```bash
sudo apt update
sudo apt install iverilog
```

Run:

```bash
cd ~/fpga/DSP_individual
bash scripts/run_tests.sh
```

The script generates deterministic test vectors, then runs integer, matrix, and board tests. It prefers Icarus Verilog when available and otherwise uses Verilator. Expected messages start with `PASS integer`, `PASS matrix`, and `PASS board BIST`. A failed check stops the script.

Alternatively, use the ModelSim/Questa installation accompanying your Quartus setup (if installed and licensed as applicable). From the project root:

```tcl
vlib work
vlog -sv rtl/*.sv tb/tb_integer.sv tb/tb_matrix.sv tb/tb_board.sv
vsim -c work.tb_integer -do "run -all; quit -f"
vsim -c work.tb_matrix -do "run -all; quit -f"
vsim -c work.tb_board -do "run -all; quit -f"
```

Generate the vector files with `python3 scripts/generate_vectors.py` before using those commands. Use the GUI waveform viewer for `start`, `busy`, `done`, operands, intermediate accumulator/remainder, and output. The automated tests are plain RTL simulations, not post-fit timing simulations.

## 4. Integer interface and handshake

| `width_sel` | Active operand bits |
|---|---:|
| 0 | 8 |
| 1 | 16 |
| 2 | 32 |
| 3 | 64 |
| 4 | 128 |
| 5–7 | Invalid; `error=1` and immediate `done` |

Set `a`, `b`, `width_sel`, and `signed_mode`, then assert `start` for one clock while `busy=0`. Values are captured at that rising edge. Deassert `start`; wait for a one-cycle `done` pulse. The result remains valid until another operation completes or reset is asserted. Requests during `busy=1` are ignored, not queued. Holding `start` high can start another operation once idle: use a one-cycle pulse.

Only the low N input bits count. Example: signed 8-bit −13 can be sent as `a=128'hF3`; `signed_mode=1` makes bit 7 the sign bit. Upper input bits are ignored. The signed product is sign-extended to 256 bits; unsigned products are zero-extended. A 128×128 multiplication has a full 256-bit mathematical result, not 128 bits.

A simple controller instantiation is:

```systemverilog
int_multiplier #(.STEPS(1)) u_mul (
    .clk(clk), .rst(rst), .start(mul_start),
    .signed_mode(signed_mode), .width_sel(width_sel),
    .a(operand_a), .b(operand_b),
    .busy(mul_busy), .done(mul_done), .error(mul_error),
    .product(product)
);
```

Use internal buses/registers for these wide operands. Do NOT assign each operand bit to a physical switch or FPGA pin. The board self-test supplies them internally; a later UART/SPI/register frontend can drive the same interface.

### Division policies

For normal signed division, truncation is toward zero, and a nonzero remainder has the dividend's sign: `−100 / 7 → quotient −14, remainder −2`. Thus `a = b*q + r` and `abs(r) < abs(b)`.

Division by zero returns all ones in the selected quotient width, the original selected-width dividend as remainder, and `divide_by_zero=1`. Both outputs are extended according to signed mode. It completes on the acceptance edge with no busy interval. The testbench samples this immediate result. Invalid widths have the same immediate completion convention and set `error`; they return zero outputs.

Signed `MIN / −1` cannot fit in an N-bit quotient. It returns wrapped MIN and zero remainder with `overflow=1`. This is a deliberate documented policy. Flags are reset or replaced on a new accepted operation, not cleared merely because `done` goes low.

The normal integer latency is `ceil(N/STEPS)` rising edges AFTER the start-acceptance edge. Result acceptance edge is not counted as a work cycle. The earliest next start acceptance is one edge after completion. STEPS must be one of 1, 2, 4, 8 for the documented/tested configurations.

## 5. Matrix interface and arithmetic

The operation is ordinary matrix multiplication:

`C[i,j] = sum(A[i,k] * B[k,j], k=0..N-1)`.

It is not element-wise multiplication. All elements are signed two's-complement integers; this version does not apply a fixed-point fractional scaling or saturation.

There are three internal 7×7 storage arrays. Addresses use FIXED STRIDE SEVEN at all selected sizes:

| Element | Address |
|---|---:|
| A[0,0] or B[0,0] | 0 |
| A[0,2] or B[0,2] | 2 |
| A[1,0] or B[1,0] | 7 |
| A[2,2] or B[2,2] | 16 |
| A[6,6] or B[6,6] | 48 |

For a 3×3 matrix, valid addresses are 0,1,2,7,8,9,14,15,16 — not 0 through 8 consecutively.

1. While idle, write A: `wr_en=1`, `wr_bank=0`, address and signed E-bit data; one write per rising edge.
2. Write B using `wr_bank=1`.
3. Set `wr_en=0`, select `size_sel` (0=3, 1=5, 2=7), and pulse `start` for one clock.
4. Wait for `done`. No writes or new starts are accepted while busy.
5. Apply each valid output address to `rd_addr`; `rd_data` is an asynchronous read of the stored result.

Use separate write and start cycles. All used A/B elements must be initialized before starting. A/B/C storage is not reset; unused C entries can retain old values. Only the selected N×N C block is valid after done. Address values 49–63 read zero and are ignored for writes. A reset aborts the operation; reload input data before relying on it.

At E=16, each product is 32 bits; the accumulator is 35 bits. In general three guard bits cover seven terms without truncation. `E` must be a positive power of two because the multiplier tree has E leaves. E=16 is the verified configuration; changing it requires re-running width-specific tests and fitting.

`LANES=7` computes seven columns concurrently, processing one matrix row at a time. It registers products and accumulates the previous products, with one drain cycle per group. `LANES=1` is a comparison baseline sharing one multiplier across output elements. Use LANES 1 or 7 for the tested versions; do not set zero.

Compute-only latency is `N * ceil(N/LANES) * (N+1)` cycles after acceptance:

| Matrix | LANES=1 | LANES=7 |
|---|---:|---:|
| 3×3 | 36 | 12 |
| 5×5 | 150 | 30 |
| 7×7 | 392 | 56 |

This excludes loading matrices and reading results. The demo loads both complete 49-entry arrays (98 clocks). Arbitrary input transport is not implemented by the board wrapper; do not report these compute times as PC-to-FPGA end-to-end latency.

## 6. Check Quartus and device support

Run `quartus_sh --version` from a terminal where Quartus is on PATH, or check Help → About in the GUI. Use Quartus Prime Lite or Standard with Cyclone IV device support installed. The official device-support table lists Cyclone IV E under Lite/Standard, not Pro. Ubuntu compatibility depends on your specific Quartus release and Ubuntu version; report both if there is a tool startup problem.

In the device selector, target Cyclone IV E, EP4CE22, F17 package, speed grade 6: the project script uses `EP4CE22F17C6`. The ordering suffix N is not included in that project device string. Verify that this exact device appears in your installed device database.

If the Cyclone IV family is absent, install the Cyclone IV device package matching your Quartus version. Do not substitute a different FPGA merely to get a successful compilation.

## 7. Create core projects for architecture measurements

These projects use virtual pins so the 128/256-bit buses do not exhaust package pins. They are measurement projects, NOT board-programming images.

From the extracted project root:

```bash
cd quartus
quartus_sh -t create_project.tcl int_multiplier
quartus_sh --flow compile int_multiplier
quartus_sh -t create_project.tcl int_divider
quartus_sh --flow compile int_divider
quartus_sh -t create_project.tcl matrix_multiplier
quartus_sh --flow compile matrix_multiplier
```

The generated `.qsf` includes a top-level `STEPS` parameter for integer designs or `LANES`/`E` for matrix designs. Change the parameter in the generated project, save, and compile again for each architecture. For example, change `set_parameter -name STEPS 1` to `set_parameter -name STEPS 4`. Keep copies of each configuration and reports. Rerunning `create_project.tcl` overwrites its same-named generated project and restores default parameters: copy reports before doing that.

The included core SDC requests 50 MHz as an EXPLORATORY target, not as a verified board frequency or achieved Fmax. It excludes virtual external data paths and measures internal register-to-register timing. Its constraints are not appropriate for a real external synchronous bus. Compare all variants with the same device, seed, timing target and settings. Start with STEPS=1 if higher unroll factors miss timing.

Check Compilation Report → Fitter resource usage and Timing Analyzer. Record logic elements, registers, memory bits, embedded multiplier usage, clock slack/Fmax, cycles, and physical latency. The expected number of embedded multiplier blocks is zero; investigate unexpected use. Do not use the constant-input self-test to measure general arithmetic cost because synthesis can optimize its restricted workload.

## 8. Prepare the physical board project

First obtain the exact development-board name/revision, manual/schematic, oscillator frequency and clock pin, reset-button pin/polarity, LED pins/polarity, and I/O bank voltages. A photo of both sides and the seller/manual link can identify the board. Different boards can use the same EP4CE22F17C6N but different wiring.

Copy the templates:

```bash
cd quartus
cp board_pins.qsf.example board_pins.qsf
cp board.sdc.example board.sdc
```

Edit the copies. Replace every placeholder and uncomment the actual assignments. Set the correct I/O standard for EACH port from the schematic, not from a guess. Set the clock period in ns to `1000 / clock_frequency_MHz`. For example 50 MHz means 20 ns, but your board has not been confirmed to use 50 MHz.

The top-level signals are:

| Port | Direction | Board connection |
|---|---|---|
| clk | input | Documented onboard oscillator clock pin |
| reset_n | input | Active-low reset pushbutton (adapt wrapper if active-high) |
| passed | output | Logical high means all self-tests passed |
| failed | output | Logical high means a self-test failed |
| running | output | Logical high while tests are in progress |
| heartbeat | output | Counter bit showing the clock is running |

The wrapper outputs are active-high. If board LEDs illuminate at logic zero, invert the signals in a board-specific wrapper or interpret their polarity correctly; do not claim an LED being physically off means a failure. Four suitable LED outputs are required for the unmodified wrapper. If your board has fewer, adapt only the display wrapper or observe signals on suitable headers with the correct voltage equipment.

Create and compile:

```bash
quartus_sh -t create_project.tcl board_selftest
quartus_sh --flow compile board_selftest
```

GUI equivalent: File → New Project Wizard → project directory `quartus` → top-level `board_selftest` → add the five `rtl/*.sv` files → select EP4CE22F17C6 → finish. Add your completed SDC and verified pin assignments using Assignments → Pin Planner / Settings. Do not add testbench files as synthesis files.

Before programming, inspect the fitter pin report against your schematic, ensure no missing location or I/O-standard assignments, and ensure the actual clock constraint is present and met. Do not accept arbitrary auto-assigned pins. Resolve setup/hold violations; the unconstrained LED outputs/reset are intentionally excluded, but clocked arithmetic paths must be timed. The script warns if board files are missing; that warning does not make a generated image safe to program.

## 9. USB-Blaster and programming on Ubuntu

Connect the board's intended power supply and documented JTAG/USB-Blaster connection. Some boards have separate USB power, UART and JTAG sockets; use the board manual.

Check:

```bash
lsusb
jtagconfig
```

If the cable appears in `lsusb` but Quartus cannot access it, follow Altera's download cable Linux permissions instructions for the actual VID/PID. Typical original USB-Blaster IDs are vendor 09fb and product 6001/6002/6003; USB-Blaster II uses 6010/6810. Clones may differ. Do not install unrelated Windows drivers on Ubuntu. The vendor's official instructions are linked below. After modifying udev rules, reload rules and reconnect the cable; restart the programmer if needed. Do not run the entire Quartus GUI as root as your routine workflow.

In Quartus:

1. Tools → Programmer.
2. Hardware Setup → select the detected USB-Blaster.
3. Select JTAG mode, then Auto Detect. Confirm the FPGA in the chain matches the board.
4. Add `quartus/output_board_selftest/board_selftest.sof` (or use the corresponding file generated by your GUI project).
5. Associate the file with the intended FPGA. Enable Program/Configure and click Start.
6. Once programming succeeds, press and release the reset button. `passed` should assert after the tests finish; `failed` should remain low. The heartbeat keeps toggling.

The self-test checks signed −13×7 and −100/7 at all five integer widths, then A×I=A for matrix sizes 3, 5 and 7. It is a hardware smoke test, not a substitute for the random/boundary simulations. A .sof configures volatile FPGA SRAM; power cycling normally loses it unless the board has another configured boot source. Flash programming is board-specific and is outside this first bring-up.

## 10. What to submit and how to proceed

Keep the source, simulation output, waveforms of representative edge cases, fitter/timing reports for every variant, a measured comparison table, and board demonstration photos/video. Explain the chosen division policies and matrix precision in the report. Calculate latency in time using the achieved clock, not just cycles.

Suggested sequence: simulate all cores → compile each core separately → measure STEPS=1/2/4/8 → measure matrix LANES=1/7 → choose variants based on measured cost/latency → fill verified board constraints → compile board wrapper → program and demonstrate. For a user-driven demo with arbitrary inputs, add a UART/SPI frontend after confirming available board connectors and the required assessment interface. No such external transport is implied by the current self-test wrapper.

## Official references

- Quartus device/edition support: https://www.altera.com/developers/software/device-support
- Cyclone IV handbook: https://cdrdv2-public.intel.com/653974/cyclone4-handbook.pdf
- Cyclone IV E product information: https://www.altera.com/products/fpga/cyclone-iv/e
- SystemVerilog synthesis support: https://resources.altera.com/quartushelp/23.4/hdl/vlog/vlog_list_sys_vlog.htm
- USB programming-cable driver/permission guidance: https://www.altera.com/developers/software/cables-and-adapter-drivers-installation-guide

Architecture descriptions and cycle counts in this package describe the supplied original RTL. They are not vendor benchmark claims.
