#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

shopt -s nullglob
SOLUTIONS=(solutions/*.s)

if [ ${#SOLUTIONS[@]} -eq 0 ]; then
    echo "No solution files in solutions/" >&2
    exit 0
fi

FAILED=0

for SOLUTION in "${SOLUTIONS[@]}"; do
    NAME=$(basename "$SOLUTION" .s)
    PROBLEM="problems/$NAME.p"

    echo "== $NAME =="

    if [ ! -f "$PROBLEM" ]; then
        echo "  missing problem file $PROBLEM" >&2
        FAILED=$((FAILED + 1))
        continue
    fi

    if ! GDV -p "$PROBLEM" "$SOLUTION"; then
        FAILED=$((FAILED + 1))
    fi
    echo
done

if [ "$FAILED" -gt 0 ]; then
    echo "$FAILED solution(s) failed verification" >&2
    exit 1
fi

echo "All solutions verified"
