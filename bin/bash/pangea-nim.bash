#!/usr/bin/env bash

# This file is part of Pangea, released under the MIT License (see LICENSE).
# Entry point for the Nim port of the Pangea/Pang interpreter.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$SCRIPT_DIR/../.."
BIN="$REPO_ROOT/pangea"

if [ ! -x "$BIN" ]; then
  echo "building pangea (Nim) binary..." >&2
  (cd "$REPO_ROOT" && nimble build) || exit 1
fi

exec "$BIN" "$@"
