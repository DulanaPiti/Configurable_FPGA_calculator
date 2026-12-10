# Interactive DSP package

This is a separate copy of your DSP project, with an added `interactive/` folder.
Your original working arithmetic sources and self-test are unchanged.

From this directory:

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

Send the new compilation results for review before programming. The new top-level
accepts arbitrary inputs, so it needs its own timing/resource verification.

After a successful build and timing review, the full programming and interactive
usage instructions are in **interactive/README.md**. Run the menu from this root:

```bash
python3 interactive/host/dsp_cli.py
```

Choose multiplication, division or matrix multiplication and type decimal operands.
The program prints actual FPGA results, independent expected answers and MATCH /
MISMATCH. A 3x3 non-identity matrix example is included.

Tests and remaining limitations are documented in **interactive/VALIDATION.md**.
The original board self-test needs Icarus 12+ in the locally reproduced regression.
