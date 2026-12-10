# Validation record

Date: 21 November 2026.

## Executed successfully

RTL compiled and simulated with Verilator using its timing-enabled SystemVerilog testbench support. The simulator identifies itself as Verilator 5.49 in the saved execution log (installed Python distribution: verilator 5.48.0). See `simulation_log.txt` for the actual run output.

- 1,490 independently generated integer input cases: all five runtime widths, signed and unsigned, boundary cross-products and seeded random operands.
- Each case checked on multiplier and divider STEPS=1,2,4,8; results compared against Python arbitrary-precision integer reference calculations.
- Integer normal-operation latency checked for all variants. Includes zero divisors, minimum signed value divided by −1, zero, one, maximum values, sign boundaries, and random upper bits that should be ignored for narrow modes.
- Invalid width codes, input/configuration capture, a start pulse ignored while busy, and reset aborting an active operation checked.
- 36 matrix cases: 12 per dimension, including identity, zero, all MIN values, mixed extremes and seeded random matrices.
- Every selected output element checked for LANES=1 and LANES=7 with E=16, including exact compute latency, invalid size and ignored writes/starts during busy.
- Board self-test wrapper simulated to successful completion after 867 rising clocks from reset release as counted by the bench.

These are directed/random simulation checks, not an exhaustive formal proof. The reset tests are digital functional tests and do not model analog metastability.

## Not executed / not established

- Quartus Analysis & Synthesis, fitter, TimeQuest, or programming: Quartus and the user's FPGA were not available in this execution environment.
- No post-fit resource, Fmax, timing closure, power or physical-board result is claimed.
- The Tcl/QSF/SDC files are supplied templates, not confirmed Quartus outputs.
- Board pins, oscillator, I/O voltage, reset/LED polarity remain unknown.
- E other than 16 and LANES other than 1 or 7 have not been tested.
- Icarus/Questa commands are provided as workflows but those simulators were not run here.
- A user-operated arbitrary-input UART/SPI frontend is not included; board bring-up uses internal self-test vectors.

## Compiler diagnostics

Simulation was built with nonfatal warnings enabled. Observed warnings concern missing simulation timescales in delay-free RTL and implicit width/boolean conversions in the testbenches/board demonstration. The arithmetic core checks and board demonstration passed. The relevant build logs are included under `docs/compiler_logs/`; generated executables/C++ build files are not distributed.

## Reproduce

Run `bash scripts/run_tests.sh` from the extracted package. It regenerates the vectors from seed 492. The script prefers installed Icarus; otherwise it uses the Verilator executable or Python module. Its GCC precompiled-header make override is included to support the tested Python-distributed Verilator build.
