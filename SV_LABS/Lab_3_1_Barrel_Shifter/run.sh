#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
SIM="${1:-vcs}"
TOP="testbench"
case "$SIM" in
    vcs)
        command -v vcs >/dev/null || { echo "VCS is not on PATH" >&2; exit 127; }
        rm -f compile.log run.log
        vcs -full64 -sverilog -f files.f -top "$TOP" -o simv -l compile.log
        ./simv -l run.log
        ;;
    xrun)
        command -v xrun >/dev/null || { echo "Xcelium is not on PATH" >&2; exit 127; }
        rm -f run.log
        xrun -64bit -sv -f files.f -top "$TOP" -l run.log -licqueue
        ;;
    *) echo "Usage: bash run.sh [vcs|xrun]" >&2; exit 2 ;;
esac
# A normal simulator exit is not enough; require the self-check completion marker.
if ! grep -q '^PASS:' run.log || grep -Eiq '(^ERROR:|^FAIL:|Fatal:|\*F,|\*E,)' run.log; then
    echo "FAIL: inspect run.log" >&2
    exit 1
fi
