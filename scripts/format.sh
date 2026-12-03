#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

FILE="${1:-}"

if [ -z "$FILE" ]; then
    files="$(find src -name '*.pl' ! -name template.pl) suite.pl"
else
    files="$FILE"
fi

for f in $files; do
    echo "Formatting $f"
    swipl -q -g "
        use_module(library(lsp_formatter)),
        use_module(library(lsp_formatter_parser)),
        file_formatted('$f', Formatted),
        with_output_to(string(S), emit_reified(current_output, Formatted)),
        setup_call_cleanup(open('$f', write, Out), write(Out, S), close(Out))
    " -t halt
done
