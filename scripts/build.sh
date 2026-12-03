#!/usr/bin/env bash
# Reconstructs a single, flat, submittable .pl file from src/main.pl's modules,
# in the order they're listed there -- main.pl is the single source of truth
# for build order, same as it was back when it used :- include/1 directives.
# module/2 is stripped from every module's body, since the result is one flat
# file with no module boundaries. use_module/1 directives are stripped too,
# EXCEPT in prelude.pl, whose library(...) loads (e.g. library(time)) need to
# stay since no other module re-declares them -- its :- module/2 line is
# always line 1, so it's dropped by just skipping that line instead.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC_DIR="$ROOT_DIR/src"
MAIN="$SRC_DIR/main.pl"
OUT_DIR="$ROOT_DIR/dist"
OUT_FILE="$OUT_DIR/renfield.pl"

mkdir -p "$OUT_DIR"

mapfile -t ORDER < <(grep -oP "^\s*:-\s*use_module\(\K[a-z_]+(?=[,)])" "$MAIN")

{
    for module in "${ORDER[@]}"; do
        file="$module.pl"
        if [[ "$module" == prelude ]]; then
            tail -n +2 "$SRC_DIR/$file"
        else
            grep -vP "^\s*:-\s*(module\(|use_module\()" "$SRC_DIR/$file"
        fi
        echo
    done
} > "$OUT_FILE"

echo "Wrote $OUT_FILE"
