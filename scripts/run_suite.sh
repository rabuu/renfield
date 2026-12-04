#!/usr/bin/env bash
set -euo pipefail

usage() {
    echo "Usage: $0 <time-limit-seconds> [--only cat1,cat2,...] [--exclude cat1,cat2,...] [--no-log]" >&2
    exit 1
}

[ $# -lt 1 ] && usage

TIMEOUT="$1"
shift

ONLY=""
EXCLUDE=""
NO_LOG=0

while [ $# -gt 0 ]; do
    case "$1" in
        --only)
            ONLY="$2"
            shift 2
            ;;
        --exclude)
            EXCLUDE="$2"
            shift 2
            ;;
        --no-log)
            NO_LOG=1
            shift
            ;;
        *)
            usage
            ;;
    esac
done

if [ -n "$ONLY" ] && [ -n "$EXCLUDE" ]; then
    echo "Can't pass both --only and --exclude" >&2
    exit 1
fi

cd "$(dirname "$0")/.."

mkdir -p solutions

if [ "$NO_LOG" -eq 0 ]; then
    exec > >(tee results.txt) 2>&1
fi

COMMIT=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")
echo "Renfield suite -- commit $COMMIT -- time limit ${TIMEOUT}s"
echo

CATEGORIES=$(swipl -q -g "consult('suite.pl'), categories(Cs), forall(member(C,Cs), writeln(C)), halt." 2>/dev/null)

if [ -n "$ONLY" ]; then
    CATEGORIES=$(echo "$CATEGORIES" | grep -F -x -f <(echo "$ONLY" | tr ',' '\n') || true)
elif [ -n "$EXCLUDE" ]; then
    CATEGORIES=$(echo "$CATEGORIES" | grep -v -F -x -f <(echo "$EXCLUDE" | tr ',' '\n') || true)
fi

TOTAL=0
TOTAL_SOLVED=0

for CATEGORY in $CATEGORIES; do
    echo "== $CATEGORY =="
    PROBLEMS=$(swipl -q -g "consult('suite.pl'), forall(problem($CATEGORY, N), writeln(N)), halt." 2>/dev/null)
    SOLVED=0
    COUNT=0

    for NAME in $PROBLEMS; do
        COUNT=$((COUNT + 1))
        OUTPUT=$(timeout "$((TIMEOUT + 10))" swipl -q -g "consult('suite.pl'), run_problem('$NAME', $TIMEOUT), halt." 2>&1 || true)
        LINE=$(echo "$OUTPUT" | grep '% SZS status' || true)
        STATUS=$(echo "$LINE" | sed -n 's/.*SZS status \([A-Za-z]*\) for.*/\1/p')
        CPU=$(echo "$LINE" | sed -n 's/.*CPU = \([0-9.e+-]*\).*/\1/p')
        STATUS="${STATUS:-ERROR}"
        CPU="${CPU:-?}"

        if [ "$STATUS" = "Unsatisfiable" ]; then
            SOLVED=$((SOLVED + 1))
            echo "$OUTPUT" > "solutions/$NAME.s"
        fi

        printf "  %-20s %-14s %ss\n" "$NAME" "$STATUS" "$CPU"
    done

    if [ "$CATEGORY" != "sat" ]; then
        echo "  -> $SOLVED/$COUNT solved"
        TOTAL=$((TOTAL + COUNT))
        TOTAL_SOLVED=$((TOTAL_SOLVED + SOLVED))
    fi
    echo
done

echo "Overall: $TOTAL_SOLVED/$TOTAL solved"
