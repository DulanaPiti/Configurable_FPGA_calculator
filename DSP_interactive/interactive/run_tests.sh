#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p interactive/build
# Generate original vectors if they are not present.
if [ ! -f tb/integer_vectors.txt ]; then python3 scripts/generate_vectors.py; fi
python3 interactive/tb/generate_command_tests.py
iverilog -g2012 -s tb_command -o interactive/build/tb_command \
 interactive/rtl/dsp_command.sv interactive/tb/tb_command.sv \
 rtl/int_multiplier.sv rtl/int_divider.sv rtl/matrix_multiplier.sv rtl/mul_tree.sv \
 2>interactive/build/compile.log
vvp interactive/build/tb_command
