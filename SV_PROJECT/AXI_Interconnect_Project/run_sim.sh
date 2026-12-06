#!/usr/bin/env bash
# Compile and execute the SystemVerilog testbench.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/sim"
mkdir -p ../results
simulator="${1:-xrun}"
case "$simulator" in
  xrun) executable=xrun ;;
  vcs) executable=vcs ;;
  questa) executable=vsim ;;
  *) echo "Usage: $0 {xrun|vcs|questa}" >&2; exit 2 ;;
esac
if ! command -v "$executable" >/dev/null 2>&1; then
  echo "Simulator $executable not found. Load your simulator environment first." >&2
  exit 127
fi
# Remove any old result, so a failed new run cannot be mistaken for an old pass.
rm -f ../results/simulation.log axi_interconnect.vcd
case "$simulator" in
  xrun)
    xrun -64bit -sv -f files.f -top tb_axi_interconnect -access +rwc -licqueue -l ../results/simulation.log
    ;;
  vcs)
    vcs -full64 -sverilog -f files.f -top tb_axi_interconnect -debug_access+all -o simv -l ../results/compile.log
    ./simv -l ../results/simulation.log
    ;;
  questa)
    if [ ! -d work ]; then vlib work; fi
    vlog -sv -f files.f 2>&1 | tee ../results/compile.log
    vsim -c -onfinish stop -voptargs=+acc work.tb_axi_interconnect -do 'onerror {quit -code 1}; run -all; quit -code 0' -l ../results/simulation.log
    ;;
esac
if ! grep -q 'TEST_RESULT=PASS SV_TESTS=18/18' ../results/simulation.log; then
  echo 'FAIL: complete testbench PASS marker not found' >&2; exit 1
fi
if grep -Eq '(\*F,|\*E,|\*\* Fatal:|\*\* Error:|Fatal:|Error-\[)' ../results/simulation.log; then
  echo 'FAIL: simulator reported errors; inspect log' >&2; exit 1
fi
echo 'Regression PASS: 18/18. Inspect results/simulation.log and sim/axi_interconnect.vcd.'
