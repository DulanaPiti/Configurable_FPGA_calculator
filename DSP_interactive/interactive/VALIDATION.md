# Validation record

Validated locally on 2026-12-10 using Icarus Verilog 12.0, Python 3 and Tcl 8.6.
Quartus and a physical DE0-Nano were not available in this execution environment.

## Passed

- Original integer testbench: 1,490 vectors x 4 architectures, invalid/reset cases.
- Original matrix testbench: 36 cases x 2 architectures, data and exact latency.
- Original board self-test: PASS after 1,435 clocks.
- Interactive mailbox regression: 58,186 transactions, including both integer
  operations for every original vector, all five widths, signed/unsigned,
  divide-by-zero and overflow. Real host Python packet encoding drives the RTL;
  expected values come from the original independent vector generator.
- 12 non-identity matrix cases (four per size), including dense random signed
  operands and 35-bit accumulation near extreme 16-bit operand values.
- Rejected invalid opcodes/registers/addresses, reads before valid results,
  matrix start before full loading, invalid integer widths and invalid matrix size.
- Stable replies with held requests; reset aborts an operation and does not replay
  a stale request toggle. New commands work after reset.
- Six Python host tests: signed/unsigned 128-bit decoding, overflow/divide-by-zero,
  negative 35-bit matrix decoding, range checks and mismatch detection.
- Tcl transport mock: device/instance discovery, binary source/probe encoding,
  payload preparation followed by request toggle. This is a mock, not USB testing.
- Original active source/constraint/script/vector files matched uploaded bytes.

## Simulator compatibility observation

Icarus 11.0 passed the new mailbox test and the original integer/matrix tests, but
its original, unchanged board self-test remained in MWAIT and timed out. Icarus
12.0 passed that same unchanged board test. No changes were made to the working
board_selftest source to work around the older simulator. Prefer Icarus 12+ for
reproducing the complete original regression. The user's prior hardware test of
that self-test also passed.

## Still requires the user's Quartus/board

- Resolve and synthesize Intel's altsource_probe primitive in Quartus 23.1 Lite.
- Fit the integrated arbitrary-input design on EP4CE22F17C6.
- Review all timing corners, clock/CDC constraints and unconstrained paths.
- Exercise source/probe Tcl APIs with the real installed Quartus and USB-Blaster.
- Program the new SOF only after reviewing compilation/timing; run integer and
  non-identity matrix commands and confirm MATCH against independently computed
  Python results.

The previously measured 31% utilization and +1.237ns setup slack belong to the
constant-input board_selftest image, not this new interactive image. No new Fmax,
resource utilization or physical hardware pass is claimed here.
