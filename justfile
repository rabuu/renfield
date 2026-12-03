alias b := build
alias fmt := format
alias s := suite
alias v := verify

build:
    ./scripts/build.sh

format *args:
    ./scripts/format.sh {{args}}

suite *args:
    ./scripts/run_suite.sh {{args}}

verify:
    ./scripts/verify.sh
