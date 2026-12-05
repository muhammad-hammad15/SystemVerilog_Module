#!/usr/bin/env bash
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SIM="${1:-vcs}"
if [[ "$SIM" != vcs && "$SIM" != xrun ]]; then
    echo "Usage: bash run_all.sh [vcs|xrun]" >&2
    exit 2
fi
if ! command -v "$SIM" >/dev/null; then
    echo "$SIM is not on PATH. Configure your simulator first." >&2
    exit 127
fi
passed=0
failed=0
for folder in "$ROOT"/Lab_*; do
    echo "Running $(basename "$folder")"
    if bash "$folder/run.sh" "$SIM" 2>&1 | tee "$folder/runner.log"; then
        echo "PASS: $(basename "$folder")"
        passed=$((passed + 1))
    else
        echo "FAIL: $(basename "$folder") (inspect runner.log, compile.log or run.log)"
        failed=$((failed + 1))
    fi
done
echo "Summary: $passed passed, $failed failed"
(( failed == 0 ))
