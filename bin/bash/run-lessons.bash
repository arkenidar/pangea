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
    en/stage1/hello.words
    en/stage1/literals.words
    en/stage2/arithmetic.words
    en/stage3/variables.words
    en/stage4/conditionals.words
    en/stage4/loops.words
    en/stage5/functions.words
    en/stage5/recursion.words
    en/stage6/strings.words
    en/stage8/includes.words
    en/stage8/help.words
    en/stage9/fizzbuzz.words
    en/stage9/prime.words
)

# cd into the lessons directory so relative file includes (e.g. ! "lib/...")
# resolve correctly.
cd "$REPO_ROOT/lessons"

for lesson in "${LESSONS[@]}"; do
    echo "=== $lesson ==="
    "$PANGEA" "$lesson"
    echo ""
done

echo "=== it/italiano.parole (Italian) ==="
"$PANGEA" it/italiano.parole
echo ""

echo "=== zh/hello.words (Chinese) ==="
"$PANGEA" zh/hello.words
echo ""
