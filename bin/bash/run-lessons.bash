#!/usr/bin/env bash

# Run every lesson under lessons/ through the Nim port, in stage order.
#
#   bash bin/bash/run-lessons.bash     (or: make lessons)

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
PANGEA="$REPO_ROOT/pangea"

if [[ ! -x "$PANGEA" ]]; then
    echo "Building pangea first (no binary at $PANGEA)..."
    (cd "$REPO_ROOT" && nimble build)
fi

# English .words lessons, in stage order. stage6/input.words is excluded from
# the automatic run because it reads from stdin; run it manually with piped
# input (see the file's header) if you want to exercise read_text.
LESSONS=(
    stage1/hello.words
    stage1/literals.words
    stage2/arithmetic.words
    stage3/variables.words
    stage4/conditionals.words
    stage4/loops.words
    stage5/functions.words
    stage5/recursion.words
    stage6/strings.words
    stage8/includes.words
    stage8/help.words
    stage9/fizzbuzz.words
    stage9/prime.words
)

# cd into the lessons directory so relative file includes (e.g. ! "lib/...")
# resolve correctly.
cd "$REPO_ROOT/lessons"

for lesson in "${LESSONS[@]}"; do
    echo "=== $lesson ==="
    "$PANGEA" "$lesson"
    echo ""
done

echo "=== stage7/italiano.parole (Italian) ==="
"$PANGEA" italian stage7/italiano.parole
echo ""
