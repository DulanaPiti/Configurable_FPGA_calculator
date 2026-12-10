# Architecture investigation and selection

## What the assignment is asking you to compare

A low cycle count does not automatically mean a short execution time. More combinational work in one clock can increase the clock period. Measure:

- Latency in cycles, from accepted start to completed result.
- Latency in seconds: cycles × actual clock period.
- Initiation interval, i.e. how often new inputs can be accepted.
- Logic elements, registers, memory, hard multipliers and achievable clock rate.

The supplied engines are single-transaction engines, not fully pipelined throughput engines. For normal integer transactions with latency L, the earliest new accepted start is L+1 clocks after the previous start. For the matrix engine it is likewise compute latency+1 with preloaded data, and additional data-loading time may dominate real use.

## Multiplier alternatives

| Structure | Mechanism | Expected trade-off | Included? |
|---|---|---|---|
| Serial shift/add | Consume one multiplier bit and conditionally add each cycle | Low arithmetic replication; N cycles | Yes, STEPS=1 |
| Partially unrolled shift/add | Perform K radix-2 steps per cycle | About ceil(N/K) cycles; longer combinational add chain | Yes, STEPS=2/4/8 |
| Parallel partial-product adder tree | AND partial products then balanced binary addition | Parallel hardware and multiple adder levels; larger area | Yes, `mul_tree`, used for matrix elements |
| Booth recoding | Recode signed multiplier digits into signed multiples | Fewer partial products; recoding/sign-correction complexity | Investigation alternative, not implemented |
| Wallace/Dadda compressor tree | Reduce bit columns with carry-save compressors then final add | High performance with more wiring/control effort | Investigation alternative, not implemented |
| Fully pipelined tree | Add registers between reduction levels | High throughput, extra registers and latency | Investigation alternative, not implemented |

The included tree is a balanced tree of ordinary carry-propagate additions. Do not label it a Wallace tree, Dadda tree, Booth multiplier, or carry-save tree. STEPS=4 is four unrolled radix-2 iterations, not radix-4 Booth.

The integer engine keeps maximum-width hardware for runtime flexibility. Switching it to 8-bit mode reduces work cycles, not the physical register/ad­der count. To study how silicon cost scales with fixed width, create additional compile-time-specialized modules; do not infer area scaling from runtime mode changes.

At each multiplier step, the invariant is that accumulator plus shifted multiplicand times remaining multiplier equals the requested magnitude product. Moving a bit from multiplier into accumulator preserves that invariant. Signed mode first extracts selected-width magnitudes, then negates the full result if exactly one operand was negative. MIN input is correctly handled in unsigned magnitude storage.

## Divider alternatives

| Structure | Mechanism | Expected trade-off | Included? |
|---|---|---|---|
| Restoring radix-2 | Shift remainder in, trial compare/subtract, emit quotient bit | Straightforward area-oriented baseline | Yes, STEPS=1 |
| Partially unrolled restoring | Cascade several restore steps per clock | Fewer clocks; longer compare/subtract chain and more logic | Yes, STEPS=2/4/8 |
| Non-restoring | Alternate add/subtract based on partial remainder sign | Different critical path/control trade-off; final correction | Investigation alternative, not implemented |
| High-radix/SRT | Select larger quotient digits using redundant representation | Fewer iterations but complex digit selection/correction | Investigation alternative, not implemented |
| Fully unrolled/pipelined | Spatially instantiate many quotient stages | High area; pipelining improves throughput | Investigation alternative, not implemented |

The implemented divider brings the next dividend bit into a 129-bit partial remainder, compares with the magnitude divisor, subtracts if possible, and emits a quotient bit. The extra bit avoids losing the trial remainder carry. It shifts within the selected N-bit quotient width. Input masking and final extension make 8-bit signed operations distinct from 128-bit signed operations.

A design with K unrolled steps still shares its stage chain over the entire transaction; it is not a K-way parallel divider handling separate independent divisions. All supplied variants are the restoring algorithm. If the lecturer explicitly requires two distinct division algorithms in working RTL, implement and compare non-restoring as an additional phase; the screenshot requires investigating structures but does not specify this stricter interpretation.

## Integer cycle comparison (normal operations)

| Width | K=1 | K=2 | K=4 | K=8 |
|---|---:|---:|---:|---:|
| 8 | 8 | 4 | 2 | 1 |
| 16 | 16 | 8 | 4 | 2 |
| 32 | 32 | 16 | 8 | 4 |
| 64 | 64 | 32 | 16 | 8 |
| 128 | 128 | 64 | 32 | 16 |

These counts are verified RTL behavior; they are not measured FPGA execution times. For example, at an actually achieved 25 MHz, 128 cycles take 5.12 microseconds. A 32-cycle version would take 1.28 microseconds at the SAME 25 MHz, but only the timing report can establish whether both support that rate.

## Matrix structure

One multiplier lane can form a dot product over N input terms, then move to the next output element. Seven lanes reuse a selected A element and multiply it by a row of B to form all columns of one output row in parallel. Registering each product allows accumulation to overlap the next set of products. One final clock drains the product pipeline.

LANES=1 costs one E×E multiplier tree, one product register and one accumulator, plus the common matrix storage/control. LANES=7 replicates this lane seven times and needs a wider memory read structure. The storage currently has asynchronous reads and is expected to map largely into registers/muxes; do not assume efficient block RAM inference. Review the actual synthesis report.

All 49 storage slots exist in either version. For N=3 or N=5, inactive lanes are gated, but runtime configuration alone does not remove their hardware. The implementation uses 98E input storage bits and 49(2E+3) result storage bits, excluding lane registers/control. For E=16 that is 3283 data-storage bits. Fitted register counts can differ due to optimization/mapping.

A fully parallel 7×7 computation would require up to 343 scalar products and associated reduction hardware. A systolic array is another interesting option for streaming throughput, but data movement, pipeline fill/drain and register cost must be included. The seven-lane design is a practical candidate for this FPGA, not a proven global optimum.

## Recommended experiments

1. Use the same device, tool version, seed and exploratory clock constraint for all runs.
2. Compile integer variants at K=1, 2, 4, 8. Inputs must remain variable; use the virtual-pin core projects, not BIST constants.
3. Record post-fit logic and timing separately. If a version fails to fit, record that result rather than inventing a cost or comparing it as feasible.
4. Simulate all five widths under both signed modes for each variant.
5. Compare matrix LANES=1 and 7 with the same E=16 data width and all three sizes.
6. Convert measured cycles to time at the chosen achieved clock. Include load/read overhead separately.
7. Select area-first and latency-first candidates using your measured table. K=1 is the starting area candidate; K=2/4/8 are performance candidates. LANES=7 is the matrix performance candidate.
8. If the seven-lane version fails timing, reduce frequency first for bring-up, then consider registering the tree levels. Re-derive latency and rerun all tests after pipelining.

## Report discussion prompts

Why is the multiplier output twice the input width? Why does signed MIN need unsigned magnitude storage? Why is the trial remainder 129 bits? Why does the matrix accumulator need guard bits? What happens to physical area when only runtime width changes? How is latency different from throughput? Why do fewer cycles sometimes lose in nanoseconds? Why should BIST not be your area benchmark? Answer these using your own waveforms and reports.
