#!/bin/bash
# Runs every headless suite in parallel. Usage: GODOT=/path/to/Godot tests/run.sh [suite...]
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-$HOME/Documents/TONY-STANK-Tools/editor/Godot.app/Contents/MacOS/Godot}"
OUT="$(mktemp -d)"
"$GODOT" --headless --path . --import > "$OUT/import.log" 2>&1
if grep -E "SCRIPT ERROR|Parse Error|Failed to load" "$OUT/import.log"; then echo "IMPORT FAILED"; exit 1; fi
suites=("$@"); [ $# -eq 0 ] && suites=($(cd tests && ls test_*.tscn | sed 's/.tscn//'))
pids=()
for s in "${suites[@]}"; do
  timeout 60 "$GODOT" --headless --path . --fixed-fps 120 "res://tests/$s.tscn" > "$OUT/$s.log" 2>&1 & pids+=($!)
done
rc=0; i=0
for s in "${suites[@]}"; do
  wait "${pids[$i]}" || rc=1; i=$((i+1))
  [ -n "$VERBOSE" ] && cat "$OUT/$s.log" || grep -E "FAIL|RESULT" "$OUT/$s.log"
  if grep -E "SCRIPT ERROR|Parse Error" -A3 "$OUT/$s.log"; then rc=1; fi
done
[ $rc -eq 0 ] && echo "ALL SUITES PASSED" || echo "SUITES FAILED (logs in $OUT)"
exit $rc
