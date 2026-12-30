#!/usr/bin/env bash
set -euo pipefail

ROJO="$(command -v rojo || echo "$HOME/.rokit/bin/rojo")"
RUN_IN_ROBLOX="$(command -v run-in-roblox || echo "$HOME/.rokit/bin/run-in-roblox")"
OUT_PLACE="/tmp/roblox_template_test.rbxl"

if [[ ! -x "$ROJO" ]]; then
  echo "error: rojo not found (checked PATH and ~/.rokit/bin/rojo)" >&2
  exit 1
fi

# Ensure empty Wally folders exist so rojo build does not fail
mkdir -p Packages ServerPackages DevPackages

"$ROJO" build test.project.json -o "$OUT_PLACE"

if [[ -x "$RUN_IN_ROBLOX" ]]; then
  "$RUN_IN_ROBLOX" --place "$OUT_PLACE" --script tests/integration/run.luau
  rm -f "$OUT_PLACE"
else
  echo "Built $OUT_PLACE."
  echo "run-in-roblox is not installed. Open $OUT_PLACE in Roblox Studio and run tests/integration/run.luau (or execute it via the Roblox Studio MCP)."
fi
