#!/usr/bin/env bash
set -euo pipefail

LUNE="$(command -v lune || echo "$HOME/.rokit/bin/lune")"

if [[ ! -x "$LUNE" ]]; then
  echo "error: lune not found (checked PATH and ~/.rokit/bin/lune)" >&2
  exit 1
fi

"$LUNE" run tests/unit/run.luau
