#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 scripts/generate_vectors.py
mkdir -p build
for test in integer matrix board; do
  if command -v iverilog >/dev/null; then
    iverilog -g2012 -s "tb_${test}" -o "build/tb_${test}" rtl/*.sv "tb/tb_${test}.sv"
    vvp "build/tb_${test}"
  else
    if command -v verilator >/dev/null; then vcmd=(verilator); else vcmd=(python3 -m verilator); fi
    "${vcmd[@]}" --binary --timing -MAKEFLAGS "CFG_CXXFLAGS_PCH_I=-include" -Wno-fatal --top-module "tb_${test}" \
      --Mdir "build/${test}" rtl/*.sv "tb/tb_${test}.sv" >"build/${test}_compile.log" 2>&1
    "build/${test}/Vtb_${test}"
  fi
done
