# FPGA Integer and Matrix Arithmetic — DE0-Nano

Configurable-width integer multiplication and division, and signed matrix multiplication, implemented in SystemVerilog for the **Terasic DE0-Nano, Cyclone IV E EP4CE22F17C6N**.

The repository contains an automatic board self-test project and an interactive project. The interactive application accepts operands on a computer, sends them to the FPGA over JTAG, reads the hardware results, and compares them with independently calculated software references.

## Learn the hardware in Quartus

### Evaluation quick reference and interactive explorer

- [Evaluation speaking script (PDF)](docs/FPGA_Evaluation_Speaking_Script.pdf) — page-by-page narration for the 22-slide presentation, live FPGA demonstration checklist, Quartus navigation and evaluator questions.
- [Evaluation speaking script (Markdown)](docs/FPGA_Evaluation_Speaking_Script.md) — editable speaking notes and commands.
- [Page-by-page presentation explanation (PDF)](docs/explaination.pdf) — 22-page illustrated study guide matching each presentation slide, including register-level examples, performance analysis and live FPGA evaluation.
- [Explanation LaTeX source](docs/explaination.tex) — editable source; compile with `pdflatex explaination.tex`.

- [Six-page evaluation reference (PDF)](docs/FPGA_Evaluation_Reference.pdf) — SystemVerilog file map, architecture, register widths, clock-by-clock integer and matrix examples, terminal demonstrations, and timing/resource checks.
- [LaTeX source](docs/FPGA_Evaluation_Reference.tex) — compile with `pdflatex FPGA_Evaluation_Reference.tex`.
- [Interactive architecture explorer (HTML)](docs/FPGA_Architecture_Explorer.html) — download the raw HTML and open it in a browser. Four interactive views cover system flow, integer multiplication, division, and matrix multiplication with editable inputs and clock-by-clock register values. The explorer is an educational model; actual FPGA execution uses the Python CLI and JTAG.

The [31-page guide](docs/FPGA_Guide.pdf) includes clock-by-clock examples (pp. 4–16), the SystemVerilog hierarchy and a terminal-to-register width change (pp. 17–19), a Quartus desktop walkthrough (pp. 20–25), and a comparison with a systolic array (p. 26). Page 28 explains the five slowest reported multiplier setup paths from the December 26 build. Pages 29–31 trace terminal inputs through the source files, show core register changes and explain shift widths, guard bits and sign extension.

From the repository root, open the interactive project in Quartus Prime Lite 23.1 on Ubuntu.

```bash
cd DSP_interactive/interactive/quartus
quartus board_interactive.qpf
```

Use **Processing → Start → Start Analysis & Elaboration**, then **Tools → Netlist Viewers → RTL Viewer**. Expand `controller` to find `mul`, `div` and `mat`. For post-fit timing, run **Processing → Start Compilation** first, or use the shell below from the same Quartus directory.

```bash
quartus_sh --flow compile board_interactive > build.log 2>&1 &&
quartus_sta board_interactive -c board_interactive > timing.log 2>&1 &&
quartus_sta -t inspect_interactive.tcl
grep -E 'Worst-case.*slack|Critical Warning|Error' timing.log
cat output_board_interactive/board_interactive.fit.summary
```

The [timing script](DSP_interactive/interactive/quartus/inspect_interactive.tcl) writes `interactive_setup.txt` and `interactive_hold.txt` for the slow 1200 mV, 85 °C clock-to-clock paths. Use the full multi-corner report in `output_board_interactive/board_interactive.sta.rpt` for overall timing. The script needs a successful fit.

## Explore the arithmetic offline

Open the [illustrated guide](docs/FPGA_Guide.pdf) alongside the [interactive lab](docs/FPGA_Lab.html). On GitHub, open the HTML file and choose **Download raw file**, then open the saved file in Chrome or Firefox. If you cloned the repository, open `docs/FPGA_Lab.html` directly.

Choose an operation, enter operands and click **Load inputs**. Use **Step** to advance one clock, **Back** to revisit a decision, or **Play** to run automatically. Drag the slider to inspect a particular cycle.

| Guide | Try this | What to watch |
|---|---|---|
| Page 9 · Multiply | Signed 8-bit −13 × 7 | The low bit selects each addition. The sum reaches 91 on clock 3 and the signed result is −91 on clock 8. |
| Page 10 · Divide | Signed 8-bit −123 ÷ 99 | Clock 8 subtracts 99 from 123. Clock 9 applies the signs, giving quotient −1 and remainder −24. |
| Page 11 · Matrix | Load the default 3 × 3 example and click the first cell of C | Follow the highlighted row and column. Products 2, −2 and 12 give a final sum of 12 on clock 5. |

### Read the live datapath

Select a block to pause playback and see its full value and role. **Solid teal arrows** show active transfers. **Dashed arrows** show idle connections. **Amber blocks** show values written on the selected clock edge. A dash inside a block means no valid data is available for that stage.

- **Multiplier** — Follow the low bit of `mplier` to the selector. It chooses either the shifted `mcand` or zero. The adder combines that value with `acc`, and the feedback arrow carries the sum into the next iteration.
- **Divider** — Follow the top active bit of `q` into the trial remainder. The comparison with `den` determines whether to subtract and which bit to append to the quotient. The diagram shows the full shift register and the quotient bits produced so far separately.
- **Matrix multiplier** — Follow reads from `mem_a` and `mem_b` through the operand registers, multiplier, product register (`preg`) and accumulator (`acc`) to `mem_c`. All sizes use address `7 × row + column`, with indices starting at zero.

#### Trace the first matrix result

Choose **Matrix multiplier**, keep the default 3 × 3 inputs and click the top-left cell of C. This jumps to clock 1. Use **Step** to follow the remaining clocks.

| Clock | A and B addresses read | New product in `preg` | What the adder does |
|---|---|---|---|
| 1 | A[0], B[0] | — | Waits for the first product |
| 2 | A[1], B[7] | 1 × 2 = 2 | Waits for the product register |
| 3 | A[2], B[14] | 2 × (−1) = −2 | Adds the previous product, giving 0 + 2 = 2 |
| 4 | — | 3 × 4 = 12 | Adds −2, bringing the sum back to 0 |
| 5 | — | — | Writes 0 + 12 = 12 to `mem_c[0]` and clears `acc` |

**Why does clock 3 show two different products?** The adder reads the old value of `preg` while the multiplier writes the next one. This overlap lets the pipeline accept a new pair of operands each clock until the row and column are exhausted.

The lab runs a JavaScript teaching model in your browser. Its times assume a 50 MHz core clock and exclude host and JTAG overhead. For live FPGA results, follow the Linux or Windows instructions below.

To rebuild the guide, install a LaTeX distribution with TikZ and Latin Modern, then run `pdflatex FPGA_Guide.tex` from `docs/` using the [editable source](docs/FPGA_Guide.tex).

## Project status

- Integer regression: **1,490 cases across four architectures**, plus invalid-configuration, operand-capture and reset checks.
- Matrix regression: **36 cases across two architectures**, including output values and cycle latency.
- Board self-test simulation: **passed after 1,435 clocks** with the compact matrix configuration.
- Physical board self-test: passed in the demonstrated build.
- Interactive hardware: signed multiplication `-13 × 7 = -91` was read back successfully and matched the software reference; other interactive operations were subsequently reported working.
- Complete interactive compilation: **10,485 / 22,320 logic elements (47%)**, with positive reported setup and hold slack at a **50 MHz** clock constraint.

These results describe the tested configurations below, not every possible parameter combination. Simulation passes establish functional behavior for the tested cases; post-fit timing and hardware demonstrations provide separate implementation evidence.

## Repository organization

The two hardware projects share the learning materials in [`docs/`](docs/).

| Path | Purpose |
|---|---|
| [`DSP_individual/`](DSP_individual/) | Earlier standalone-core and automatic board self-test project |
| [`DSP_interactive/`](DSP_interactive/) | Current self-contained project, including arithmetic cores and interactive control |
| [`DSP_interactive/rtl/`](DSP_interactive/rtl/) | Arithmetic cores and retained board self-test |
| [`DSP_interactive/interactive/rtl/`](DSP_interactive/interactive/rtl/) | Interactive board wrapper and command controller |
| [`DSP_interactive/interactive/host/`](DSP_interactive/interactive/host/) | Python CLI and Tcl JTAG bridge |
| [`DSP_interactive/interactive/quartus/`](DSP_interactive/interactive/quartus/) | Interactive project-generation script, timing constraints and generated Quartus project |
| [`DSP_interactive/quartus/`](DSP_interactive/quartus/) | Standalone project setup and shared board pin assignments |
| [`DSP_interactive/tb/`](DSP_interactive/tb/) | Arithmetic and board self-test simulations |
| [`DSP_interactive/scripts/`](DSP_interactive/scripts/) | Original test/vector-generation scripts |
| [`DSP_interactive/interactive/tb/`](DSP_interactive/interactive/tb/) | Interactive controller and host tests |

**The interactive build uses its own cores in `DSP_interactive/rtl`.** Editing a core in `DSP_individual/rtl` does not update the interactive build. Keep each complete directory intact when copying or archiving it.

Generated files such as `.qpf`, `.qsf`, `.sof`, compilation reports and databases may appear only after project generation and compilation.

## Hardware and software

| Item | Configuration used |
|---|---|
| Board | Terasic DE0-Nano |
| FPGA | Cyclone IV E EP4CE22F17C6N; Quartus device selection `EP4CE22F17C6` |
| Arithmetic clock | 50 MHz, 20 ns period |
| FPGA toolchain | Quartus Prime Lite 23.1std.1 |
| Host application | Python 3, standard library only |
| Communication | USB-Blaster / JTAG, Quartus In-System Sources and Probes |
| Simulation | Icarus Verilog and `vvp` |

The terminal must be able to locate `quartus`, `quartus_sh`, `quartus_pgm`, `quartus_stp`, and `jtagconfig`. USB-Blaster access must be configured for the current user.

## Quick start — Linux / Ubuntu

All commands in this section begin at the **repository root**, unless stated otherwise.

### 1. Generate and compile the interactive project

```bash
cd DSP_interactive/interactive/quartus
quartus_sh -t create_interactive.tcl
quartus_sh --flow compile board_interactive > interactive_compile.log 2>&1

cat output_board_interactive/board_interactive.fit.summary
grep -E 'Worst-case.*slack|Critical Warning|Error|Full Compilation' interactive_compile.log
```

`create_interactive.tcl` creates/overwrites project settings. After manually adding debug settings, do not rerun it without preserving those changes.

A successful compilation alone does not establish timing closure: inspect the reported slack and timing warnings as well.

### 2. Program the FPGA

From `DSP_interactive/interactive/quartus`:

```bash
jtagconfig
quartus_pgm -m jtag -c 1 \
  -o "p;output_board_interactive/board_interactive.sof@1"
```

This example assumes the board is device 1 on cable 1. Check `jtagconfig` before using it with multiple cables or devices.

The `.sof` configures FPGA SRAM. Reprogram it after power loss unless a separate nonvolatile configuration workflow has been implemented.

### 3. Enter operands interactively

From the repository root:

```bash
cd DSP_interactive
python3 interactive/host/dsp_cli.py
```

The menu supports `mul`, `div`, `matrix`, and `quit`.

Alternatively, from that same `DSP_interactive` directory:

```bash
python3 interactive/host/dsp_cli.py mul --width 16 -- -13 7
python3 interactive/host/dsp_cli.py div --width 16 -- -100 7
python3 interactive/host/dsp_cli.py mul --width 8 --unsigned 200 3
python3 interactive/host/dsp_cli.py matrix interactive/host/example_matrix.json
```

Expected arithmetic results for these examples include product `-91`, quotient `-14` with remainder `-2`, and unsigned product `600`. The `--` before negative operands ends command-line option parsing.

For matrix input, a JSON file has this form:

```json
{
  "A": [[1, 2, 3], [-4, 5, 6], [7, 8, -9]],
  "B": [[2, -1, 4], [3, 0, 5], [6, 7, -2]]
}
```

Its result is:

```text
26   20    8
43   46   -3
-16 -70   86
```

B need not be an identity matrix. Both matrices must have the same supported square dimension.

## Windows setup and operation

The same SystemVerilog, Python and Tcl sources can be used on Windows; no HDL translation is required. The following commands use **Windows PowerShell**, not Command Prompt or WSL. This Windows workflow has been reviewed against the source but has not been executed on a Windows machine for this project; the measured results above come from the demonstrated Ubuntu builds.

### 1. Install the tools and copy the complete repository

1. Install **Quartus Prime Lite for Windows** with **Cyclone IV device support**. Version **23.1std.1 Build 993** matches the demonstrated Linux toolchain. Use a Windows version supported by your chosen Quartus release. Quartus Pro is not the appropriate edition for this Cyclone IV project.
2. Install **Python 3 for Windows** and enable the installer option to add Python to PATH. No third-party Python packages are needed for the interactive CLI.
3. For optional RTL simulation, install a Windows build of **Icarus Verilog** and add its `bin` directory to PATH. Icarus 12 was used for the validated full regression; check your simulator version if behavior differs.
4. Clone or extract the repository into a short local path, for example `C:\FPGA\DSD`. Keep both `DSP_interactive` and `DSP_individual` under that root. Fully extract ZIP files before opening projects.

Official references:

- [Quartus Prime Lite 23.1.1 for Windows](https://www.altera.com/downloads/fpga-development-tools/quartus-prime-lite-edition-design-software-version-23-1-1-windows)
- [Quartus operating-system support](https://www.altera.com/developers/software/os-support)
- [Python downloads for Windows](https://www.python.org/downloads/windows/)
- [Icarus Verilog documentation and installation guidance](https://steveicarus.github.io/iverilog/)

### 2. Configure a PowerShell session

Replace these two example paths with the actual repository and Quartus installation paths. The Quartus version directory can differ from the example.

```powershell
$RepoRoot = 'C:\FPGA\DSD'
$QuartusRoot = 'C:\intelFPGA_lite\23.1std\quartus'
$env:Path = "$QuartusRoot\bin64;$env:Path"

Set-Location $RepoRoot
Get-Command quartus, quartus_sh, quartus_pgm, quartus_stp, jtagconfig
python --version
```

The PATH change applies only to this PowerShell session. To make it permanent, add the actual Quartus `bin64` directory to your user PATH through **Edit environment variables for your account**, then open a new terminal. Do the same for Python and Icarus if needed.

If `python` opens Microsoft Store or cannot be found, correct the Python installation/PATH or use `py -3` in place of `python` below. The Python process must inherit a PATH containing `quartus_stp.exe`, because the CLI launches that executable itself.

### 3. Install the USB-Blaster driver

Connect the DE0-Nano and open **Device Manager**. If USB-Blaster appears with a missing-driver warning:

1. Right-click the device and select **Update driver**.
2. Select **Browse my computer for drivers**.
3. Browse to the actual Quartus driver directory, typically:

```text
C:\intelFPGA_lite\23.1std\quartus\drivers\usb-blaster
```

4. Include subfolders and complete installation. Administrator permission may be required for driver installation.
5. Reconnect the board if necessary, then run:

```powershell
jtagconfig
```

Expect a USB-Blaster cable and the FPGA JTAG ID `020F30DD`. The device description may list several devices sharing that ID, such as `10CL025(Y|Z)/EP3C25/EP4CE22`; this does not mean a different FPGA has been installed.

Use the official [Windows FPGA Download Cable driver instructions](https://docs.altera.com/r/docs/683076/current/altera-fpga-download-cable-user-guide/installing-the-altera-fpga-download-cable-driver-on-windows). If Windows rejects a driver, check the exact Device Manager error and obtain a compatible vendor driver. Linux `udev`, `sudo` and `pkill` commands do not apply to native Windows.

### 4. Generate and compile the interactive project

In the configured PowerShell session:

```powershell
Set-Location "$RepoRoot\DSP_interactive\interactive\quartus"

quartus_sh -t create_interactive.tcl
if ($LASTEXITCODE -ne 0) { throw 'Quartus project generation failed.' }

quartus_sh --flow compile board_interactive *> interactive_compile.log
if ($LASTEXITCODE -ne 0) {
    Get-Content interactive_compile.log -Tail 80
    throw 'Quartus compilation failed.'
}

Get-Content output_board_interactive\board_interactive.fit.summary
Select-String -Path interactive_compile.log -Pattern 'Worst-case.*slack|Critical Warning|Error|Full Compilation'
```

The project-generation script uses relative source paths, so the same folder structure works on Windows. It overwrites generated project settings: preserve manual pin/debug/settings changes before rerunning it.

For a copied Linux project, back up the working `.sof` and any manual settings before rebuilding. Use a fresh Windows compilation; copied build databases and earlier reports are not evidence of the new build's results. Confirm the generated settings select **EP4CE22F17C6** and that all required source files resolve.

To open the GUI:

```powershell
quartus board_interactive.qpf
```

Alternatively, start Quartus from the Start menu and choose **File → Open Project**, then select `board_interactive.qpf` in this directory. Opening the project does not program the board.

### 5. Program the board

From the same Quartus directory:

```powershell
jtagconfig
quartus_pgm -m jtag -c 1 -o 'p;output_board_interactive/board_interactive.sof@1'
if ($LASTEXITCODE -ne 0) { throw 'FPGA programming failed.' }
```

The quotes around the programming operation are required because a semicolon has special meaning in PowerShell. Check cable/device indices if multiple devices are connected.

The GUI alternative is **Tools → Programmer**: choose USB-Blaster in Hardware Setup, select JTAG mode, add the generated `.sof`, enable **Program/Configure**, and click **Start**.

### 6. Run the interactive interface

```powershell
Set-Location "$RepoRoot\DSP_interactive"
python interactive/host/dsp_cli.py
```

Or run individual examples:

```powershell
python interactive/host/dsp_cli.py mul --width 16 -- -13 7
python interactive/host/dsp_cli.py div --width 16 -- -100 7
python interactive/host/dsp_cli.py mul --width 8 --unsigned 200 3
python interactive/host/dsp_cli.py matrix interactive/host/example_matrix.json
```

The menu, operand ranges, result formatting and LED meanings are the same as on Linux. Keep the board connected and programmed. Avoid running multiple host instances or another active Sources and Probes session against the same mailbox.

### 7. Optional native Windows arithmetic simulation

The existing `scripts/run_tests.sh` is a Bash script. For native PowerShell, run these equivalent Icarus commands instead:

```powershell
Set-Location "$RepoRoot\DSP_interactive"
Get-Command iverilog, vvp

python scripts/generate_vectors.py
if ($LASTEXITCODE -ne 0) { throw 'Test-vector generation failed.' }

New-Item -ItemType Directory -Force build | Out-Null
$RtlFiles = @(Get-ChildItem rtl -Filter '*.sv' | ForEach-Object { $_.FullName })

foreach ($TestName in @('integer', 'matrix', 'board')) {
    $TopName = "tb_$TestName"
    $SimFile = "build/$TopName.vvp"
    iverilog -g2012 -s $TopName -o $SimFile @RtlFiles "tb/$TopName.sv"
    if ($LASTEXITCODE -ne 0) { throw "Compilation failed: $TopName" }
    vvp $SimFile
    if ($LASTEXITCODE -ne 0) { throw "Simulation failed: $TopName" }
}
```

This runs the original integer, matrix and board-self-test regressions. It does not simulate the vendor JTAG primitive or replace physical interactive-interface testing. The Icarus `constant selects in always_*` messages seen during development did not prevent the reported passing runs; check the final PASS/FAIL results rather than suppressing all diagnostics.

For the earlier project, its own regression can be run by changing the working directory to `$RepoRoot\DSP_individual` before executing the equivalent vector-generation and simulation steps. Its latency/results reflect that directory's source version.

### 8. Back up a working Windows programming image

```powershell
Set-Location "$RepoRoot\DSP_interactive\interactive\quartus"
New-Item -ItemType Directory -Force backups | Out-Null
$SourceSof = 'output_board_interactive\board_interactive.sof'
$BackupSof = 'backups\board_interactive_working_' + (Get-Date -Format 'yyyyMMdd_HHmmss') + '.sof'
Copy-Item -LiteralPath $SourceSof -Destination $BackupSof -ErrorAction Stop

if ((Get-FileHash $SourceSof).Hash -ne (Get-FileHash $BackupSof).Hash) {
    throw 'Backup verification failed.'
}
Write-Output "Backup verified: $BackupSof"
```

To reprogram that backup in the same session:

```powershell
quartus_pgm -m jtag -c 1 -o "p;$BackupSof@1"
```

After opening a new terminal, set `$BackupSof` to the saved filename before using this command. Preserve the complete source/settings alongside the `.sof` backup.

### Windows troubleshooting

| Symptom | Check |
|---|---|
| `quartus_stp is not in PATH` | Add the actual Quartus `bin64` directory to the same terminal's PATH |
| FPGA device missing in Quartus | Install matching Cyclone IV device support |
| `jtagconfig` finds no usable cable | USB connection/power and USB-Blaster driver in Device Manager |
| Host reports no `DSD1` mailbox or wrong protocol | Program `board_interactive.sof`, not the self-test image |
| Core files not found | Preserve the entire `DSP_interactive` folder and its relative paths |
| CLI reports reset/not ready | Release KEY0; do not press it during a transaction |
| Timing fails on the Windows rebuild | Review the new timing report and tool/settings differences; earlier Linux slack is not a guarantee |


## System architecture

```mermaid
flowchart TD
    A["Python CLI: operands and reference checks"] <-->|Commands and results| B["Tcl bridge and USB-Blaster"]
    B <-->|JTAG| C["FPGA JTAG mailbox"]
    C <--> D["FPGA command controller"]
    D <--> E["Integer multiplier"]
    D <--> F["Integer divider"]
    D <--> G["Matrix multiplier"]
    G --> H["Partial-product adder tree"]
```

Quartus synthesizes SystemVerilog into registers, adders, comparators, multiplexers and interconnections. There is no processor executing the arithmetic RTL as software. All three arithmetic cores are present in the interactive image, while its controller handles one requested operation at a time.

### Host-to-FPGA transaction

1. Python validates the selected width, signedness, dimensions and operand range.
2. It encodes configuration and operand-write commands.
3. The Tcl bridge discovers the `DSD1` JTAG mailbox and writes commands.
4. The FPGA controller captures a command and pulses the chosen core's `start` signal.
5. The core computes the result and asserts `done`.
6. The controller acknowledges completion and exposes result data for reads.
7. Python reconstructs and displays the hardware result, independently computes a reference, and prints `CHECK: MATCH` or `CHECK: MISMATCH`.

### Communication source references

| File and code location | Responsibility |
|---|---|
| [`dsp_cli.py`](DSP_interactive/interactive/host/dsp_cli.py), `integer_commands()` | Encodes operand words, configuration, execute and read commands |
| Same file, `run()` | Invokes `quartus_stp` and collects FPGA replies |
| Same file, `integer()` / `matrix()` | Decodes actual results and calculates independent references |
| [`jtag_bridge.tcl`](DSP_interactive/interactive/host/jtag_bridge.tcl), `main()` | Discovers hardware, stages requests and polls acknowledgements |
| [`board_interactive.sv`](DSP_interactive/interactive/rtl/board_interactive.sv), `jtag_mailbox` | Instantiates the 64-bit source/probe interface |
| [`dsp_command.sv`](DSP_interactive/interactive/rtl/dsp_command.sv), `EXECUTE` and `WAIT_*` | Loads registers, starts cores and waits for completion |

The controller decodes:

```systemverilog
wire [3:0] opcode = packet[43:40];
wire [7:0] address = packet[39:32];
wire [31:0] data = packet[31:0];
```

Configuration is loaded with:

```systemverilog
width_sel <= data[2:0];
signed_mode <= data[3];
size_sel <= data[5:4];
```

Integer operands are transferred as four 32-bit words each. A 256-bit product is returned as eight words; quotient and remainder use four words each.

The host stages the payload with an unchanged request bit, waits at least 1 ms, then toggles bit 63. It holds the payload until acknowledgement. The controller uses synchronization registers and additional settling/capture states. This is a held-data handshake; two flip-flops alone would not guarantee coherent transfer of an arbitrarily changing multi-bit bus.

The response includes acknowledgement, busy, error, divide-by-zero, overflow, valid and ready flags, a protocol identifier, and up to 35 data bits.

## Runtime configuration versus hardware parameters

The interactive controller instantiates:

```systemverilog
int_multiplier #(.STEPS(1)) mul(...);
int_divider #(.STEPS(1)) div(...);
matrix_multiplier #(.E(16), .LANES(1)) mat(...);
```

These statements are in `DSP_interactive/interactive/rtl/dsp_command.sv`.

| Setting | Choices/current value | Requires recompilation? |
|---|---|---|
| Integer active width | 8, 16, 32, 64, 128 | No |
| Integer interpretation | Signed or unsigned | No |
| Integer `STEPS` | Current 1; tested architectures 1, 2, 4, 8 | Yes |
| Matrix dimension | 3×3, 5×5, 7×7 | No |
| Matrix element width `E` | Current 16-bit signed | Yes; host/controller changes also needed |
| Matrix parallel lanes | Current 1; 7-lane alternative tested | Yes |

### How integer width selection works

Both cores physically accept 128-bit A/B buses. Their `bits_for()` functions map `width_sel` values 0–4 to 8, 16, 32, 64 and 128 bits.

```systemverilog
n = bits_for(width_sel);
mask = {128{1'b1}} >> (128-n);
aa = a & mask;
bb = b & mask;
na = signed_mode && aa[n-1];
nb = signed_mode && bb[n-1];
```

The mask keeps the selected low N bits. Signed mode interprets bit N−1 as the sign bit. Signed range is −2^(N−1) through 2^(N−1)−1; unsigned range is 0 through 2^N−1.

Selecting a smaller width changes operand interpretation and iteration count. It does **not** physically shrink the already compiled datapath or automatically increase the clock frequency.

## Integer multiplier

Source: [`DSP_interactive/rtl/int_multiplier.sv`](DSP_interactive/rtl/int_multiplier.sv).

The core uses iterative binary **shift-and-add multiplication**:

```text
A × B = sum of (A shifted left by i), for each set bit B[i]
```

### Datapath and sequence

| Register | Role |
|---|---|
| `acc` | 256-bit running sum |
| `mcand` | 256-bit shifted multiplicand |
| `mplier` | 128-bit remaining multiplier bits |
| `left` | Bits still to process |
| `neg` | Whether the final product must be negative |

Negative inputs are converted to magnitudes using two's-complement negation. Initialization captures those magnitudes and the result sign:

```systemverilog
acc <= 0;
mcand <= {128'd0,amag};
mplier <= bmag;
left <= n;
neg <= na ^ nb;
```

The combinational loop performs up to `STEPS` dependent bit operations:

```systemverilog
for(j=0;j<STEPS;j=j+1) begin
    if(j<left) begin
        if(mplier_next[0])
            acc_next = acc_next + mcand_next;
        mcand_next = mcand_next << 1;
        mplier_next = mplier_next >> 1;
    end
end
```

For 13 × 7, the set bits of binary 111 select 13, 26 and 52, yielding 91. A signed −13 × 7 operation computes that magnitude and negates the final result:

```systemverilog
product <= neg ? (~acc_next+256'd1) : acc_next;
busy <= 0;
done <= 1;
```

The 256-bit output accommodates a full product of two 128-bit operands. Small-valued operands still consume the selected width's iteration count; there is no early termination for leading zeros.

With `STEPS=1`, hardware is reused across clock cycles. With larger `STEPS`, the synthesis tool expands more dependent arithmetic into each cycle. This reduces cycles but can increase logic use and critical-path delay. Fixed one-bit shifts principally represent wiring between bit positions.

## Integer divider

Source: [`DSP_interactive/rtl/int_divider.sv`](DSP_interactive/rtl/int_divider.sv).

The core performs **restoring binary division** on unsigned magnitudes, then applies signed-result correction.

| Register | Role |
|---|---|
| `den` | Captured divisor magnitude |
| `q` | Initially the dividend; progressively becomes the quotient |
| `remreg` | 129-bit partial remainder |
| `wn`, `mask_saved` | Captured width and mask |
| `negq`, `negr` | Quotient and remainder sign flags |

Each step shifts the partial remainder, brings down the next dividend bit, and shifts the quotient register. A width-dependent `case(wn)` chooses bit 7, 15, 31, 63 or 127 as the next dividend bit.

```systemverilog
trial = rn << 1;
// case(wn) assigns the appropriate qn bit to trial[0]
qn = (qn << 1) & mask_saved;

if(trial >= {1'b0,den}) begin
    rn = trial - {1'b0,den};
    qn[0] = 1'b1;
end else begin
    rn = trial;
end
```

If the divisor fits into the trial remainder, subtraction occurs and the next quotient bit is one. Otherwise the trial remainder is retained and the quotient bit stays zero.

For 13/3, processing the four significant dividend bits 1101 gives quotient bits 0100 and final remainder 1. Supported 8-bit mode also processes the leading-zero bits.

### Finalization and signed behavior

Sign correction uses the registered unsigned results:

```systemverilog
qsign = negq ? (~q + 128'd1) : q;
rsign = negr ? (~remreg[127:0] + 128'd1) : remreg[127:0];
```

A separate finalization cycle writes the outputs:

```systemverilog
if(left == 0) begin
    quotient <= extend_n(qsign,wn,sm);
    remainder <= extend_n(rsign,wn,sm);
    busy <= 0;
    done <= 1;
end
```

`extend_n()` sign-extends signed values or zero-extends unsigned values to 128 bits. Signed division truncates toward zero; the remainder has the dividend's sign. For example:

```text
−100 / 7 → quotient −14, remainder −2
−100 = (−14 × 7) + (−2)
```

Special cases:

- Invalid width sets `error` and completes immediately.
- Division by zero sets `divide_by_zero`, returns an all-ones quotient at the selected width and the dividend as remainder, extended according to mode.
- Signed minimum divided by −1 wraps the quotient to the selected-width signed minimum and sets `overflow`.

Separating sign correction from the last division iteration breaks a long combinational path. The reported standalone setup slack improved from **−2.409 ns** before this change to **+6.175 ns** in the finalized build, at the cost of one additional cycle.

## Matrix multiplier

Sources: [`matrix_multiplier.sv`](DSP_interactive/rtl/matrix_multiplier.sv) and [`mul_tree.sv`](DSP_interactive/rtl/mul_tree.sv).

The engine computes:

```text
C[row,col] = sum(A[row,k] × B[k,col]), k = 0 ... N−1
```

Identity B is not required. The earlier board self-test used identity B because the expected output then equals A.

### Storage and addressing

```systemverilog
localparam integer CW=2*E+3;
logic [E-1:0] mem_a[0:48],mem_b[0:48];
logic signed [CW-1:0] mem_c[0:48],acc[0:LANES-1];
logic signed [2*E-1:0] preg[0:LANES-1];
```

With `E=16`, inputs are signed 16-bit, individual products are signed 32-bit, and accumulated outputs are signed 35-bit. Three extra accumulator bits allow room for summing up to seven products.

Addressing always uses **`row*7 + col`**, including for 3×3 and 5×5 matrices. The host writes all 49 entries of both input banks, padding unused entries with zero. The controller checks that both banks have been loaded before execution.

The reported builds use **zero embedded memory bits**: these arrays were implemented with logic/register resources rather than embedded block RAM.

### Parallel lanes

Each lane selects:

```systemverilog
// Simplified here; the source guards inactive/out-of-range reads.
av = mem_a[row*7+k];
bv[g] = mem_b[k*7+col_base+g];
```

A is shared across lanes; each lane selects a different B column. One lane computes one output dot product at a time. Seven lanes can compute all seven output columns of a row concurrently.

The current interactive controller overrides the matrix module's default and explicitly selects **`E=16, LANES=1`**.

### Partial-product multiplier

The matrix engine does not use the iterative `int_multiplier`. Each lane uses a combinational `mul_tree`:

```systemverilog
assign tree[W+i] = ({{W{1'b0}},(a & {W{b[i]}})}) << i;
assign tree[i] = tree[2*i] + tree[2*i+1];
```

The first expression creates a shifted partial product for each multiplier bit. The second combines partial products using a balanced binary adder tree.

For W=16, sixteen partial products reduce through four tree levels: 16 → 8 → 4 → 2 → 1. Each adder still has propagation delay; four tree levels do not mean four single-gate delays. This module uses no multiplication operator or vendor multiplier IP.

### Pipeline and accumulation

The matrix pipeline separates:

1. Operand selection, magnitude conversion, and input-register capture.
2. Combinational multiplication/sign correction and product-register capture.
3. Accumulation of the previously registered product.

```systemverilog
am_reg <= am;
bm_reg[pipe_lane] <= bm[pipe_lane];
sign_reg[pipe_lane] <= av[E-1] ^ bv[pipe_lane][E-1];
```

```systemverilog
preg[c] <= psigned[c];
if(k>1)
    acc[c] <= acc[c] + {{3{preg[c][2*E-1]}},preg[c]};
```

Nonblocking assignments mean the accumulator sees the old registered `preg` value on that edge, not the newly assigned product. Sign extension preserves a negative 32-bit product when adding it to the 35-bit accumulator.

Two drain cycles allow the final terms to reach the output before starting the next column group. The controller then advances `col_base`, or advances `row` after the last group.

The added input pipeline stage improved the seven-lane build's reported setup slack from **−2.288 ns** to **+3.064 ns**. The group latency increased from N+1 to N+2 cycles, trading one cycle per group for a shorter critical path.

## Latency and performance

### Definitions

- **Clock frequency:** how often registers update; the current target is 50 MHz.
- **Core latency:** time from the edge accepting `start` to the edge asserting `done`.
- **Throughput:** how frequently complete operations can be accepted/completed.
- **Host-visible time:** includes Python/process startup, all JTAG transactions and result reads.

Core latency excludes host transfers and command-controller overhead. The current JTAG protocol includes millisecond-scale waits, so terminal command duration must not be used to measure arithmetic latency.

### Integer latency

For ordinary valid operations:

```text
Multiply cycles = ceil(N / STEPS)
Divide cycles   = ceil(N / STEPS) + 1
```

At STEPS=1 and 50 MHz:

| Active width | Multiply cycles | Multiply time | Divide cycles | Divide time |
|---:|---:|---:|---:|---:|
| 8 | 8 | 160 ns | 9 | 180 ns |
| 16 | 16 | 320 ns | 17 | 340 ns |
| 32 | 32 | 640 ns | 33 | 660 ns |
| 64 | 64 | 1.28 µs | 65 | 1.30 µs |
| 128 | 128 | 2.56 µs | 129 | 2.58 µs |

Invalid configurations and divide-by-zero take separate immediate-response paths.

The integer cores ignore requests while busy. They are not pipelines that accept a new operation every clock. With direct control, the next operation can be accepted on the clock after completion; the current interactive controller adds further overhead.

For 128-bit operations:

| STEPS | Multiply cycles | Divide cycles |
|---:|---:|---:|
| 1 | 128 | 129 |
| 2 | 64 | 65 |
| 4 | 32 | 33 |
| 8 | 16 | 17 |

These are architectural cycle counts, not proof that every variant closes timing at 50 MHz. Larger STEPS requires a separate fit/timing check.

### Matrix latency

```text
Matrix cycles = N × ceil(N / LANES) × (N + 2)
```

This counts rows, column groups per row, and cycles per group. It excludes matrix loading and result readback.

| Matrix size | 1-lane cycles | 1-lane time at 50 MHz | 7-lane cycles | 7-lane time at 50 MHz |
|---|---:|---:|---:|---:|
| 3×3 | 45 | 0.90 µs | 15 | 0.30 µs |
| 5×5 | 175 | 3.50 µs | 35 | 0.70 µs |
| 7×7 | 441 | 8.82 µs | 63 | 1.26 µs |

Each lane processes one element product per clock during the active stream. Pipeline filling/draining and group transitions reduce the average rate across a whole matrix. A new complete matrix is not accepted every clock.

### Reported post-fit results

The following figures come from development compilation reports for the indicated configurations. Standalone and integrated fits are separate measurements and should not be added together as exact predictions.

| Build | Logic elements | Registers | Worst reported setup slack |
|---|---:|---:|---:|
| Standalone integer multiplier | 2,056 (9%) | 932 | Not recorded in the available excerpt |
| Standalone finalized integer divider | 2,646 (12%) | 812 | +6.175 ns |
| Pipelined matrix, 7 lanes | 18,508 (83%) | 3,988 | +3.064 ns |
| Pipelined matrix, 1 lane | 4,998 (22%) | 3,484 | +6.070 ns |
| Automatic board self-test, compact matrix | 7,012 (31%) | 4,156 | +1.237 ns |
| Complete interactive build | 10,485 (47%) | 5,943 | +0.394 ns |

The complete interactive build's worst reported hold slack was **+0.178 ns**. It used zero embedded multiplier elements, embedded memory bits and PLLs.

Positive slack establishes that the reported constrained paths meet the selected requirements. The interactive reports separately listed unconstrained reserved JTAG I/O (`altera_reserved_tdi`, `altera_reserved_tms`, `altera_reserved_tdo`); these results should not be presented as complete external JTAG I/O timing signoff.

No precise Fmax is claimed from these excerpts. Use the corresponding Quartus Fmax report for that metric. Functional simulation at a particular testbench clock does not establish physical operation at that frequency.

### Design tradeoffs

- **Iterative integer cores:** reuse hardware to reduce area; configurable STEPS provides a cycle-count versus critical-path/area tradeoff.
- **Divider finalization:** adds one cycle to separate division logic from sign correction.
- **Matrix input pipelining:** adds one cycle per output group to shorten a previously failing path.
- **One matrix lane in the interactive build:** saves 13,510 logic elements compared with the reported seven-lane standalone fit, while increasing matrix latency.
- **Logic-based arithmetic:** the measured builds do not use embedded multiplier blocks.

The design balances timing closure, resource usage and latency. It is not claimed to be the fastest possible FPGA architecture or a high-throughput host interface.

## Quartus project files

From the repository root:

```bash
cd DSP_interactive/interactive/quartus
quartus board_interactive.qpf
```

This opens the project in the Quartus GUI. It does not automatically compile, program the FPGA or execute a calculation.

| File | Role |
|---|---|
| `board_interactive.qpf` | Project/revision metadata; identifies the `board_interactive` revision |
| `board_interactive.qsf` | Top-level entity, target device, source-file list and assignments |
| `interactive.sdc` | Clock and timing exceptions |
| `.sv` source files | Hardware behavior and structure |
| `output_board_interactive/board_interactive.sof` | Compiled FPGA SRAM configuration |
| `.rpt` and `.summary` files | Synthesis, fitting and timing evidence |

The exact generated QPF metadata depends on the local Quartus run. Inspect it with `cat board_interactive.qpf`; it is not where the arithmetic algorithms are stored.

[`create_interactive.tcl`](DSP_interactive/interactive/quartus/create_interactive.tcl) sets:

```tcl
set_global_assignment -name DEVICE EP4CE22F17C6
set_global_assignment -name TOP_LEVEL_ENTITY board_interactive
```

It adds the four arithmetic sources from `../../rtl`, the two interactive sources from `../rtl`, imports `../../quartus/board_pins.qsf`, and registers `interactive.sdc`.

The clock constraint is:

```tcl
create_clock -name clk -period 20.000 [get_ports {clk}]
```

The SDC also excludes reset/status paths and the asynchronous input to the first command synchronization stage. Later synchronization and arithmetic logic remain timed. Review timing exceptions and unconstrained-path reports along with slack.

## Board controls and LEDs

The same physical LEDs have different meanings in the two top levels.

| Control/output | Interactive `board_interactive` | Automatic `board_selftest` |
|---|---|---|
| KEY0 | Resets controller, operands and result-valid state | Restarts the fixed self-test sequence |
| LED0 | Arithmetic result is valid | Self-test passed |
| LED1 | Command/core error, divide-by-zero or overflow | Self-test failed |
| LED2 | Mailbox/controller busy | Self-test running/not yet passed or failed |
| LED3 | Heartbeat | Heartbeat |

Interactive LED0 does **not** mean the FPGA has compared the result against Python's expected answer. Python performs that comparison and prints `CHECK: MATCH`.

KEY0 is active-low. The board wrapper asserts reset on a press and synchronizes its release. Do not press it during a host transaction. The heartbeat toggles approximately every 0.67 seconds at 50 MHz.

## Verification and demonstration

Run the original regression from the repository root:

```bash
cd DSP_interactive
bash scripts/run_tests.sh
```

The arithmetic testbenches cover multiple architectures and explicitly check cycle latency. The interactive test sources additionally exercise command handling and host behavior.

For a hardware demonstration:

1. Show the exact programmed image and successful programmer output.
2. Enter previously unchosen signed and unsigned operands.
3. Demonstrate division with quotient/remainder and a matrix with nonidentity B.
4. Explain that FPGA results are read through JTAG and references are calculated separately in Python.
5. Show the Quartus hierarchy and post-fit reports.

**RTL Viewer** shows the synthesized structure; **Technology Map Viewer (Post-Fitting)** shows its mapping to device resources. Neither is a live execution trace.

**Signal Tap** can capture operands, start/done pulses and results while the hardware executes. Adding it requires a new compilation and timing check; the current integrated setup margin is only +0.394 ns. A disconnected-board communication failure is useful supporting evidence of hardware dependency, but is not alone proof of the arithmetic implementation.

## Preserve a working image

From the repository root:

```bash
cd DSP_interactive/interactive/quartus
mkdir -p backups
backup="backups/board_interactive_working_$(date +%Y%m%d_%H%M%S).sof"
cp -p output_board_interactive/board_interactive.sof "$backup"
cmp output_board_interactive/board_interactive.sof "$backup" &&
  echo "Backup verified: $backup"
```

A `.sof` backup preserves the working programming image, not the source/settings required to reproduce it. Preserve the entire project, parameter configuration, tool version and reports as well. Record new performance numbers after any architectural or debug change.


---

## How the PC communicates with the FPGA

This guide explains the 64-bit JTAG mailbox used in the configurable FPGA calculator on the Terasic DE0-Nano (Cyclone IV E). It follows the implementation in [`dsp_command.sv`](https://github.com/DulanaPiti/Configurable_FPGA_calculator/blob/main/DSP_interactive/interactive/rtl/dsp_command.sv).

### 1. System overview

The Python application runs on the computer. It collects operands and configuration settings, sends commands through the USB-Blaster and JTAG interface, and displays the returned results. The arithmetic is performed by the hardware circuits inside the FPGA.

```mermaid
flowchart TD
    PC["PC · Python application"]
    JTAG["USB-Blaster · JTAG"]
    MB["64-bit source / probe interface"]
    CTRL["dsp_command.sv"]
    MUL["Integer multiplier"]
    DIV["Integer divider"]
    MAT["Matrix multiplier"]
    PC <-->|Commands and responses| JTAG
    JTAG <-->|Serial transfer| MB
    MB <-->|Source and probe words| CTRL
    CTRL <-->|Operands and result| MUL
    CTRL <-->|Operands and result| DIV
    CTRL <-->|Matrices and result| MAT
```

The mailbox uses the Quartus `altsource_probe` interface. It provides two 64-bit words.

- **Source** — the PC writes a command for the FPGA.
- **Probe** — the FPGA returns its status and data for the PC.

JTAG transfers these words serially. Inside the FPGA, the command controller accesses parallel signals and runs on the board's 50 MHz clock.

### 2. Source packet (PC → FPGA)

Each source packet has 64 bits, numbered from 63 down to 0.

| Field | Bit positions | Width | Purpose |
| --- | --- | ---: | --- |
| Toggle | 63 | 1 | Indicates a new command |
| Reserved | 62:44 | 19 | Unused; host sets these bits to zero |
| Opcode | 43:40 | 4 | Selects the command |
| Address | 39:32 | 8 | Identifies the register, configuration, or matrix location |
| Payload data | 31:0 | 32 | Contains the value being sent |

Think of a command as an instruction to store the number 13 in register A.

- The **opcode** tells the FPGA to load an operand.
- The **address** identifies the destination in register A.
- The **payload** contains the numerical value 13.
- The **toggle** tells the FPGA that a new command is ready.

#### Opcodes

| Opcode | Operation | Description |
| ---: | --- | --- |
| 0 | Read protocol version | Returns version 1 |
| 1 | Load integer operands or configuration | Writes a word of A, a word of B, or configuration settings |
| 2 | Start integer multiplication | Activates the integer multiplier |
| 3 | Start integer division | Activates the integer divider |
| 4 | Load matrix A | Writes one signed 16-bit matrix element |
| 5 | Load matrix B | Writes one signed 16-bit matrix element |
| 6 | Start matrix multiplication | Starts the matrix engine after both banks are fully loaded |
| 7 | Read result | Retrieves a product word, quotient word, remainder word, or matrix result |
| 8 | Clear state | Clears operand registers, configuration, result-valid status, arithmetic error flags, and matrix-load tracking |

An unsupported opcode or invalid address raises a command error.

### 3. Example — calculate 13 × 5

Assume the operand registers have been cleared, the acknowledgement initially equals 0, and the requested mode is 8-bit unsigned.

| Step | Toggle | Opcode | Address | Payload | Effect |
| ---: | ---: | ---: | ---: | ---: | --- |
| 1 | 1 | 1 | 0 | 13 | Store 13 in the low word of A |
| 2 | 0 | 1 | 4 | 5 | Store 5 in the low word of B |
| 3 | 1 | 1 | 8 | 0 | Select 8-bit unsigned operation |
| 4 | 0 | 2 | 0 | 0 | Start integer multiplication |
| 5 | 1 | 7 | 0 | 0 | Read the low word of the product |

The host holds each packet until its acknowledgement arrives before proceeding to the next command.

```mermaid
sequenceDiagram
    participant PC
    participant C as FPGA controller
    participant M as Multiplier
    PC->>C: Load A = 13
    C-->>PC: Ack
    PC->>C: Load B = 5
    C-->>PC: Ack
    PC->>C: Configure 8-bit unsigned
    C-->>PC: Ack
    PC->>C: Start multiply
    C->>M: Start with A, B and width
    M-->>C: Done, product = 65
    C-->>PC: Ack, valid = 1
    PC->>C: Read product word 0
    C-->>PC: Ack, data = 65
```

The multiply command completes after the hardware engine finishes. A separate read command retrieves the numerical product.

In 8-bit mode the multiplier performs eight arithmetic iterations. At 50 MHz this corresponds to 160 ns of core computation, excluding the controller and JTAG communication overhead.

### 4. How can a 32-bit payload carry a 128-bit operand?

Each operand register is 128 bits wide, so the host divides the value into four 32-bit words. The lowest word is transmitted first (least significant word first, or LSW first).

| Word | Operand bits | Address for A | Address for B |
| ---: | --- | ---: | ---: |
| 0 | 31:0 | 0 | 4 |
| 1 | 63:32 | 1 | 5 |
| 2 | 95:64 | 2 | 6 |
| 3 | 127:96 | 3 | 7 |

All four words together form the original value.

For example, 4294967297 is hexadecimal `0x0000000100000001`. To load it into A, write 1 to address 0, 1 to address 1, and 0 to addresses 2 and 3.

The FPGA can also return its full 256-bit integer product as eight 32-bit words.

#### Selecting the calculation width

Opcode 1 with address 8 writes the configuration.

| Payload bits | Setting |
| --- | --- |
| 2:0 | Integer bit-width selection |
| 3 | Signed mode (0 = unsigned, 1 = signed) |
| 5:4 | Matrix size selection |

| Width selector | Active integer width |
| ---: | ---: |
| 0 | 8 bits |
| 1 | 16 bits |
| 2 | 32 bits |
| 3 | 64 bits |
| 4 | 128 bits |

The physical FPGA circuit stays the same. Its width-control logic selects the active low bits of each integer operand and determines how many iterations are performed. In signed mode, bit N−1 is interpreted as the sign bit, where N is the selected width.

**The communication packet size is independent of the arithmetic bit width.** Each mailbox word remains 64 bits even when the calculator is operating on 8-bit or 128-bit values.

#### Matrix operands

Opcodes 4 and 5 write the two matrix banks. Each bank has 49 slots, sufficient for a 7×7 matrix. The payload's lowest 16 bits contain one matrix element. The host loads all 49 slots of each bank, padding unused positions for smaller matrices. Opcode 6 starts the matrix calculation for the configured size (3×3, 5×5 or 7×7).

The matrix engine uses fixed signed 16-bit elements and produces signed 35-bit outputs. Its size setting is separate from the integer-width setting.

### 5. Probe packet (FPGA → PC)

Each probe packet is a 64-bit response containing status flags and returned numerical data.

| Field | Bit positions | Width | Purpose |
| --- | --- | ---: | --- |
| Ack | 63 | 1 | Matches the processed command's toggle |
| Busy | 62 | 1 | Controller is processing a command |
| Err | 61 | 1 | Command or core error |
| Div0 | 60 | 1 | Division by zero occurred |
| Ovf | 59 | 1 | Division overflow occurred |
| Valid | 58 | 1 | A calculation result is available |
| Rdy | 57 | 1 | Controller is initialized |
| Reserved | 56 | 1 | Zero |
| Magic | 55:40 | 16 | Fixed protocol identifier `0xD5D1` |
| Reserved | 39:35 | 5 | Zero |
| Returned data | 34:0 | 35 | Response value or result word |

The magic value lets the host identify the expected mailbox protocol. Ready indicates that initialization is complete.

The returned data field has 35 bits so the matrix engine can return a complete signed output element in one response. Integer results are read in 32-bit sections, zero-extended to 35 bits by the controller.

#### Result addresses (opcode 7)

| Address range | Returned value |
| --- | --- |
| 0–7 | 256-bit integer product, one 32-bit word at a time |
| 8–11 | 128-bit quotient, one 32-bit word at a time |
| 12–15 | 128-bit remainder, one 32-bit word at a time |
| 32–80 | Matrix result entries 0–48, one signed 35-bit value at a time |

The controller checks that a result is valid and that the requested address matches the type of the most recent result.

### 6. Why do we need Toggle and Ack?

JTAG and the board's 50 MHz clock operate independently. The source packet can remain present for many FPGA clock cycles. A handshake ensures the controller recognizes each new command only once during normal operation.

| Situation | PC Toggle | FPGA Ack |
| --- | ---: | ---: |
| Initially idle | 0 | 0 |
| PC submits a new command | 1 | 0 |
| FPGA completes the command | 1 | 1 |
| PC submits the next command | 0 | 1 |
| FPGA completes that command | 0 | 0 |

When the synchronized toggle differs from Ack, the controller detects a new command. On completion, it updates Ack to match the saved toggle.

This is a **stop-and-wait handshake**. There is only one outstanding command at a time.

#### How the controller safely receives a command

The RTL specifies that the host first stages the opcode, address and data with the previous toggle unchanged, waits at least 1 ms, flips the toggle and holds the packet until acknowledgement. This keeps the payload stable while the controller detects and captures it.

Inside the FPGA, two register stages (`source_meta` and `source_sync`) sample the incoming source word. The controller passes through the following states.

```mermaid
flowchart TD
    I["IDLE"]
    T{"Toggle differs from Ack?"}
    S["SETTLE"]
    C["CAPTURE · latch source packet"]
    E["EXECUTE · decode command"]
    W["Wait for core or read result, if required"]
    F["FINISH · update Ack"]
    I --> T
    T -->|No| I
    T -->|Yes| S
    S --> C --> E --> W --> F --> I
```

On reset, the controller absorbs any stale JTAG toggle in its BOOT state so that an old command is not replayed. The host must wait for Ready before submitting commands.

### 7. What to show during the evaluation

- Enter operands and select the bit width in the PC application.
- Run an operation with the FPGA connected through the USB-Blaster.
- Show the result received by the computer.
- Open the Quartus RTL Viewer and expand the command controller to locate the multiplier, divider and matrix engine.
- Point to the operation command and result status signals to explain how the hardware is activated.
- Explain that the 50 MHz board clock controls arithmetic registers, while JTAG handles communication.

A useful demonstration is to run the same operands with different selected widths. The FPGA keeps the same programmed hardware, while the control logic changes the active operand width and arithmetic iteration count.

#### Suggested explanation for the evaluator

> We implemented a bidirectional 64-bit mailbox using the FPGA's JTAG interface. The computer sends operands, configuration settings and operation commands. The command controller decodes these packets and activates the appropriate hardware arithmetic circuit. Once the calculation finishes, the computer retrieves the result through the probe interface. A toggle-and-acknowledgement mechanism ensures that each command is processed once during normal operation. The arithmetic takes place inside the FPGA, while the PC handles input, output and communication.

### Source files

- [board_interactive.sv](https://github.com/DulanaPiti/Configurable_FPGA_calculator/blob/main/DSP_interactive/interactive/rtl/board_interactive.sv) — physical board top level and JTAG interface.
- [dsp_command.sv](https://github.com/DulanaPiti/Configurable_FPGA_calculator/blob/main/DSP_interactive/interactive/rtl/dsp_command.sv) — command decoder, handshake, operand storage, core control and result selection.
- [int_multiplier.sv](https://github.com/DulanaPiti/Configurable_FPGA_calculator/blob/main/DSP_interactive/rtl/int_multiplier.sv) — iterative integer multiplication.
- [int_divider.sv](https://github.com/DulanaPiti/Configurable_FPGA_calculator/blob/main/DSP_interactive/rtl/int_divider.sv) — iterative integer division.
- [matrix_multiplier.sv](https://github.com/DulanaPiti/Configurable_FPGA_calculator/blob/main/DSP_interactive/rtl/matrix_multiplier.sv) — matrix multiplication engine.
