# Configurable FPGA Calculator — Evaluation speaking script

Dulana Pitiwaduge · DE0-Nano · 50 MHz

20-minute evaluation target: allow about 13–15 minutes for pages 1–21, 4–5 minutes for the live demonstration and the remaining time for questions. If time is short, summarize pages 3, 12 and 21; keep the algorithm walkthroughs and live proof. Speak naturally rather than reading every word.

## Page 01 — Configurable FPGA calculator (20 sec)

**Say:** “Good morning. My individual project is a configurable FPGA calculator implemented on the Terasic DE0-Nano, which contains a Cyclone IV E FPGA. It performs integer multiplication, integer division and matrix multiplication. For integer operations, the user can select five widths from 8 to 128 bits while the same programmed hardware continues running at 50 megahertz. I will explain how the hardware works, how I improved its timing and resource usage, and then demonstrate it live.”

**Show:** Point at the five widths. Emphasize one fixed hardware circuit.

## Page 02 — How the laptop and FPGA work together (30 sec)

**Say:** “The Python application runs on my laptop. It takes the input, sends commands through the USB-Blaster JTAG connection and reads back the result. Inside the FPGA, a 64-bit mailbox passes those commands to a controller. The controller stores the operands and starts one of the three hardware engines. The arithmetic itself takes place in these SystemVerilog circuits, and Python independently checks the returned result. There is no soft processor running the arithmetic inside the FPGA.”

**Show:** Trace PC → mailbox → controller → three engines.

## Page 03 — What each hardware and software file does (35 sec)

**Say:** “I separated the design into modules. Board interactive is the physical top level, connecting the clock, reset, LEDs and JTAG interface. DSP command is the controller that receives and decodes commands. The integer multiplier and divider implement their respective algorithms. Matrix multiplier schedules the dot products, and mul tree is its 16-bit multiplication circuit. On the laptop, DSP CLI and the JTAG bridge send commands and verify answers. The SDC file defines the timing constraints, including the 50 megahertz target.”

**Show:** Point to the rows in order. If asked, open files from the paths in the appendix.

## Page 04 — One fixed circuit, five selectable bit widths (35 sec)

**Say:** “The width is selected by writing an eight-bit configuration value into slot eight. Bits zero to two select the integer width, bit three selects signed or unsigned operation, and bits four and five select the matrix dimension. The controller passes the selected width to the arithmetic engines. They keep the lowest N bits, determine the sign from bit N minus one in signed mode, and load the appropriate iteration count. Selecting 8 bits makes an 8-step multiply. Selecting 128 bits makes a 128-step multiply, without reprogramming.”

**Show:** Point first at config bits 2:0, then low-bit mask and sign bit.

## Page 05 — What changes on the fly—and what stays fixed (35 sec)

**Say:** “This is important: the FPGA circuit does not physically change when I select a different bit width. It is synthesized once for the maximum width of 128 bits. The physical registers, adders, wiring and 50 megahertz clock stay the same. What changes is the active data, the sign bit and the number of iterations. The matrix size can also change at runtime, but its elements always use signed 16-bit values. STEPS, LANES and the element width are build-time parameters, so changing those requires rebuilding the design.”

**Show:** Point at colored low bits versus gray upper bits. Later show a single RTL netlist for all widths.

## Page 06 — How the multiplier reuses one 256-bit adder (50 sec)

**Say:** “The integer multiplier uses radix-two shift-and-add multiplication. First, it masks the operands to the selected width and converts signed negative operands to positive magnitudes. The multiplier register, mplier, is 128 bits. The multiplicand register, mcand, is 256 bits because two 128-bit inputs can require a 256-bit product. The accumulator is also 256 bits. On each clock, I check the lowest bit of mplier. If it is one, I add mcand to the accumulator. Then mcand shifts left, mplier shifts right and the counter left decreases. The one-bit neg register stores the XOR of the operand signs so I can restore a negative result at the end.”

**Show:** Point to mcand, mplier, acc, left and neg. Explain 255 × 255 needs 16 bits; the animation showed only low bits.

## Page 07 — Step-by-step example: computing 13 × 5 (40 sec)

**Say:** “Let us multiply thirteen by five in eight-bit mode. Five in binary is 00000101. On the first clock, the rightmost bit is one, so I add thirteen. Then thirteen shifts left to twenty-six and five shifts right to two. On the second clock, the rightmost bit is zero, so I skip the addition. On the third clock, I add fifty-two, giving sixty-five. The remaining five steps add nothing because the multiplier is now zero. After eight iterations the product is sixty-five. If the first operand were minus thirteen, neg would be one and the final result would be minus sixty-five.”

**Show:** Follow clock rows 1, 2, 3, then 4–8. Do not imply that the core stops after step 3.

## Page 08 — Binary long division: compare before subtracting (50 sec)

**Say:** “The divider uses radix-two binary long division, a compare-before-subtract form of restoring division. The q register starts with the positive magnitude of the dividend and gradually becomes the quotient. Den holds the divisor magnitude. Remreg is a 129-bit remainder register because shifting a 128-bit remainder left can need an extra bit. Every cycle I bring in the next active dividend bit, form a trial remainder, compare it with the divisor, and subtract only if it fits. That decision also produces the next quotient bit. Negq stores the XOR of the input signs, while negr stores the dividend sign. One extra clock restores the signs. Divide-by-zero and signed minimum divided by minus one are separately detected.”

**Show:** Trace next bit → trial → compare → final clock. Point to the 129-bit register and two sign flags.

## Page 09 — How width changes signs—and 13 ÷ 3 (40 sec)

**Say:** “Here we can see why the selected width matters. The hexadecimal value FF is minus one when interpreted as signed eight-bit data, because bit seven is one. At signed sixteen bits, the same zero-extended value is positive 255 because bit fifteen is zero. For thirteen divided by three, the first four dividend bits are zero. The next one gives a remainder of one. On clock six the trial becomes three, so I subtract three and insert a one in the quotient. The final two bits leave a remainder of one. Clock nine finalizes the result: quotient four, remainder one. Signed division truncates toward zero.”

**Show:** Point to both interpretations, then row 6. Example: −13 ÷ 3 gives quotient −4 and remainder −1.

## Page 10 — How the pipelined matrix lane works (45 sec)

**Say:** “A matrix output cell is a dot product between a row of A and a column of B. The FPGA stores each input in a 49-slot array with a fixed row stride of seven, allowing up to a seven-by-seven matrix. I use one shared multiplication lane. It loads the 16-bit magnitudes into input registers and saves the sign. Mul tree forms sixteen partial products and combines them using a balanced four-level adder tree. The signed product is stored in the 32-bit product register. A 35-bit accumulator adds up to seven such products safely. The smaller matrices use the same storage and pipeline; only the active row, column and inner-loop limits change.”

**Show:** Point along input storage → input regs → tree → product reg → sum. Storage is registers/logic in the fitted build, not dedicated BRAM.

## Page 11 — Watching one cell compute: [1, −2, 3] · [4, 5, 6] (40 sec)

**Say:** “For this cell we need one times four, minus two times five, and three times six. At clock one I load the first pair. At clock two the first product, four, is ready while the second pair is loaded. At clock three the next product is minus ten, and the sum has accumulated four. At clock four the last product, eighteen, is ready and the running sum becomes minus six. At clock five, minus six plus eighteen is written into output storage as twelve. The accumulator resets for the next cell. The two extra clocks fill and drain the pipeline.”

**Show:** Follow the table left to right. Point to the saved sign, product register, accumulator and result.

## Page 12 — How the three hardware engines compare (30 sec)

**Say:** “The multiplier and divider both process one active operand bit per clock in the deployed build. Multiplication needs N iteration clocks, and ordinary division needs N plus one, because of sign finalization. The matrix engine uses a different strategy: a pipelined 16-bit multiplication and accumulation lane. With one lane, a square matrix of size M takes M squared times M plus two core clocks. The integer product is up to 256 bits, the quotient and remainder are each 128-bit containers, and each matrix result cell is signed 35-bit.”

**Show:** Say N for integer width and M for matrix dimension. Core iteration latency excludes command/load overhead.

## Page 13 — How commands and 128-bit numbers travel over JTAG (40 sec)

**Say:** “The mailbox is a fixed 64-bit interface in both directions. In a command, bit 63 is the new-message toggle. Four opcode bits tell the controller what to do, eight address bits select a slot, and the payload carries 32 bits of data. A 128-bit number is therefore sent as four 32-bit chunks, lowest word first. Command one loads operands and configuration; commands two, three and six start multiplication, division or matrix multiplication. Command seven reads the answer. On the return path there are acknowledgement and status bits, the fixed identification value D5D1, and 35 data bits, enough for one matrix cell.”

**Show:** Trace the two packet rows. A slots 0–3, B slots 4–7, config slot 8. Product reads slots 0–7.

## Page 14 — How the FPGA runs every PC command exactly once (35 sec)

**Say:** “The laptop and FPGA operate at very different speeds. I use a toggle-and-acknowledge handshake so that holding a command on the interface does not make the FPGA execute it repeatedly. The host first holds the payload stable and then flips the toggle bit. The FPGA synchronizes the toggle, waits for the packet to settle, captures it, decodes and executes it, and waits if the calculation is still busy. When the command finishes, the acknowledgement matches the toggle. Only then does the host move to the next command. Reset also synchronizes the starting state to avoid replaying an old command.”

**Show:** Point to the state-machine arrows and alternating 0/1 table. Two synchronizer registers reduce metastability risk; they do not synchronize every payload bit individually.

## Page 15 — What the four board LEDs and reset button do (25 sec)

**Say:** “These LEDs help me demonstrate that the programmed FPGA is running. LED three is the heartbeat, which changes state roughly every 0.67 seconds. LED two is busy during arithmetic, but calculations are usually too short to see its pulse. LED one indicates an error condition such as invalid commands, divide by zero or overflow. LED zero indicates a valid result is available; Python separately confirms whether the arithmetic matches. KEY zero resets the controller and clears the stored state.”

**Show:** Use phone camera briefly now or during page 22. Show heartbeat, result ready and reset when idle.

## Page 16 — How fast each bit width runs at 50 MHz (35 sec)

**Say:** “The board clock is 50 megahertz, so one clock period is twenty nanoseconds. At eight bits, multiplication takes eight iteration clocks, or 160 nanoseconds, and ordinary division takes nine clocks, or 180 nanoseconds. At 128 bits, those times become 2.56 and 2.58 microseconds. Smaller widths finish sooner because they need fewer iterations, not because the FPGA clock changes. The timing constraints tell Quartus to check whether synchronous paths meet the twenty-nanosecond period. Positive setup slack means the reported path meets its setup requirement.”

**Show:** Point at 8-bit and 128-bit rows. These are core calculation times, not terminal wall-clock time.

## Page 17 — Why we process 1 bit per clock instead of 8 (35 sec)

**Say:** “I also evaluated processing two, four or eight bits per clock. For 128-bit multiplication, the theoretical cycle count drops from 128 to 64, 32 or 16. However, each additional step within one clock adds combinational logic and can lengthen the critical path. All four step configurations were functionally tested, but the final integrated design uses STEPS equal to one. It is the simpler timing and area trade-off for this device. The figures in the table are nominal core times at 50 megahertz, not evidence that every variant achieved that clock after fitting.”

**Show:** Point at cycle reduction and then chosen row. Do not claim all variants passed post-fit 50 MHz.

## Page 18 — How adding 1 clock cycle fixed both timing failures (45 sec)

**Say:** “Earlier versions had timing violations. In the divider, the final iteration also performed the sign conversion, so the logic path was too long. I moved sign finalization into a dedicated clock. Setup slack improved from minus 2.409 to plus 6.175 nanoseconds, at the cost of one additional cycle. In the seven-lane matrix version, memory reading and multiplication were originally in the same long path. I inserted input registers before the adder tree. Setup slack improved from minus 2.288 to plus 3.064 nanoseconds, at the cost of one additional clock per row group. Both changes trade a small latency increase for meeting timing.”

**Show:** Point to negative → positive slack in both boxes. Explain that adding pipeline registers is not the same as increasing the board frequency.

## Page 19 — 7 lanes vs. 1 shared lane: cutting logic by 73% (40 sec)

**Say:** “The original parallel matrix design used seven multiplication lanes, allowing several output cells to be processed together. It used 18,508 logic elements, around 83 percent of the whole FPGA, before integrating the other engines. I switched to one shared lane to reuse the arithmetic hardware across cells. Matrix logic fell to 4,998 elements, a 73 percent reduction, and setup slack improved to plus 6.070 nanoseconds. The trade-off is a seven-by-seven calculation takes 441 clocks, or 8.82 microseconds, instead of 63 clocks, or 1.26 microseconds. This is still fast enough for the interactive system.”

**Show:** Show 18,508 → 4,998, then 63 → 441. These are matrix-only comparison builds.

## Page 20 — How much of the FPGA each build uses (40 sec)

**Say:** “The final complete interactive calculator uses 10,485 out of 22,320 logic elements, approximately 47 percent, and 5,943 registers. The design is implemented using logic and registers rather than dedicated DSP multipliers or block RAM. It also requires no PLL. The integrated design has positive setup slack of 0.394 nanoseconds and hold slack of 0.178 nanoseconds in the recorded reports. The tightest reported data path goes from the multiplier counter to a high product bit. This is why the final integrated timing is tighter than the isolated engine builds.”

**Show:** Point at final row, then setup/hold. In Quartus later show Fitter Summary and Timing Analyzer reports.

## Page 21 — Estimated top speeds and verification results (40 sec)

**Say:** “I calculated these estimated frequency limits from the recorded setup slack and the 20-nanosecond constraint. For the integrated build, 20 minus 0.394 is 19.606 nanoseconds, giving approximately 51 megahertz. This is an estimate, not the exact Quartus-reported Fmax. I will show the actual clock-specific Fmax Summary if available. Functionally, the documented regression suite tested 1,490 integer cases across the four step configurations, plus 36 matrix cases. The separate board self-test and a previous live signed multiply also passed. The PC elapsed time includes JTAG transfers and is much longer than the arithmetic core time.”

**Show:** Point at the estimates heading and test box. Never call the 51 MHz estimate measured hardware Fmax.

## Page 22 — Live check on the Terasic DE0-Nano (4–5 min (including demo))

**Say:** “Now I will demonstrate that the calculator is actually running on the FPGA. The board is already programmed with the same bitstream for all five widths. First I will show that Quartus detects the board and show the heartbeat on my phone camera. Then I will multiply thirteen by five at eight bits and again at 128 bits. Both give sixty-five while the selected iteration count changes. Next I will multiply a value greater than 64 bits by three, which demonstrates the wider data path. I will also show a division or matrix calculation if time permits, and the Quartus resource report and RTL hierarchy. Please feel free to give me fresh inputs to run.”

**Show:** Use the live demo checklist at the end. Close with: the same fitted circuit supports selectable precision and three arithmetic engines within the FPGA resource and timing limits.

## Live demo checklist

**Before the meeting:** Prepare the known working .sof, open Quartus and check the board. Program once only after confirming cable and device indices. Avoid editing Signal Tap and recompiling during the meeting.

```bash
cd ~/Documents/DSD/Configurable_FPGA_calculator/DSP_interactive/interactive/quartus
jtagconfig
quartus board_interactive.qpf &
quartus_pgm -m jtag -c 1 -o "p;output_board_interactive/board_interactive.sof@1"
```

**Main demo:** Share the terminal and show the phone camera if possible.

```bash
cd ~/Documents/DSD/Configurable_FPGA_calculator/DSP_interactive
python3 interactive/host/dsp_cli.py mul --width 8 --unsigned 13 5
python3 interactive/host/dsp_cli.py mul --width 128 --unsigned 13 5
python3 interactive/host/dsp_cli.py mul --width 128 --unsigned 18446744073709551617 3
```

Expected: 65, 65, 55340232221128654851; CHECK: MATCH. Width changes without reprogramming.

**Optional tests:**

```bash
python3 interactive/host/dsp_cli.py mul --width 16 -- -13 5
python3 interactive/host/dsp_cli.py div --width 8 -- -13 3
python3 interactive/host/dsp_cli.py div --width 8 13 0
python3 interactive/host/dsp_cli.py div --width 8 -- -128 -1
python3 interactive/host/dsp_cli.py matrix interactive/host/example_matrix.json
```

Expected: −65; quotient −4 remainder −1; divide-by-zero flag; signed overflow flag with wrapped quotient −128; example matrix output and verification. Let the evaluator choose an input within the selected width.

**Quartus:** Tools → Netlist Viewers → RTL Viewer → controller → mul / div / mat → lanes[0].mult. Use Processing → Start → Start Analysis & Elaboration if a netlist is missing (prefer preparing before the meeting). Show Fitter Summary and Resource Utilization by Entity, then TimeQuest / Timing Analyzer setup, hold and Fmax summaries.

**Report check in the Quartus folder:**

```bash
grep -A 15 'Fmax Summary' output_board_interactive/board_interactive.sta.rpt
```

**Phone camera:** Show USB cable and LED3 heartbeat, run a normal result for LED0, optionally division by zero for LED1; LED2 may be too fast to see. Reset with KEY0 only while idle.

## File paths (under DSP_interactive/)

- `interactive/rtl/` — board_interactive.sv / dsp_command.sv
- `rtl/` — int_multiplier.sv / int_divider.sv
- `rtl/` — matrix_multiplier.sv / mul_tree.sv
- `interactive/host/` — dsp_cli.py / jtag_bridge.tcl
- `interactive/quartus/` — board_interactive.qpf / interactive.sdc

## Likely questions

**Does changing width change the circuitry?**

No. The same synthesized 128-bit datapath is reused. Width sets the active mask, sign position and iteration count. STEPS and LANES require recompilation.

**Why is mcand wider than mplier?**

Two N-bit operands can produce a 2N-bit product. Both mcand and acc are 256 bits, allowing left shifts and the full product. The earlier animation displayed only a section of the register.

**What does neg do?**

It stores whether exactly one operand is negative. Arithmetic uses magnitudes; the final product is negated if neg is one. The divider uses negq for quotient and negr for remainder.

**Why does division take one more clock?**

The final sign correction is isolated from the last compare/subtract iteration. This improves the critical path at a cost of 20 ns, for ordinary operations.

**Why does the matrix use a different multiplier?**

The lane multiplies fixed 16-bit magnitudes combinationally with a balanced adder tree, then pipelines product and accumulation. It can accept successive pairs each clock.

**How can I prove the FPGA is doing the work?**

Show jtagconfig, the board heartbeat and valid flag, the detected mailbox, and a new evaluator-selected input with CHECK: MATCH. Show the fitted RTL and utilization. Python verifies the returned value; it does not replace the FPGA arithmetic.

**Why is terminal time longer than core time?**

The core needs only N, N+1 or M²(M+2) clocks. JTAG sends many commands and reads results; host and USB overhead are excluded from the core latency. Measure actual elapsed time separately if requested.

**What is your actual Fmax?**

The 51.00 MHz number is an estimate from recorded slack. Open the fitted TimeQuest Fmax Summary to quote the actual value, clock and operating corner. The board runs at 50 MHz.

**Why select one matrix lane?**

It saves 13,510 logic elements (73% of the matrix-only parallel design) and enables the integrated design to fit. The seven-by-seven latency rises from 1.26 to 8.82 µs.

## Source and qualification

Based on the uploaded 22-page presentation, Configurable FPGA Calculator – Visual Redesign (3).pdf, and the previously prepared evaluation references. Recorded Quartus figures refer to those development builds. The current board, executable, report values and cable index must be verified locally. No live board test was conducted in preparing this script.
