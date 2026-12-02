alias r := run
alias t := test
alias b := build
alias fmt := format

run:
    swipl src/main.pl

test:
    swipl test.pl

build:
    ./build.sh

format file="":
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -z "{{file}}" ]; then
        files="$(find src -name '*.pl' ! -name template.pl) test.pl"
    else
        files="{{file}}"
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
