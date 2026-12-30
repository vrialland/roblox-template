#!/usr/bin/env bash
set -euo pipefail

ROJO="$(command -v rojo || echo "$HOME/.rokit/bin/rojo")"
LUAU_LSP="$(command -v luau-lsp || echo "$HOME/.rokit/bin/luau-lsp")"

if [[ ! -x "$ROJO" ]]; then
  echo "error: rojo not found (checked PATH and ~/.rokit/bin/rojo)" >&2
  exit 1
fi
if [[ ! -x "$LUAU_LSP" ]]; then
  echo "error: luau-lsp not found (checked PATH and ~/.rokit/bin/luau-lsp)" >&2
  exit 1
fi

# Ensure empty Wally folders exist so rojo sourcemap does not fail
mkdir -p Packages ServerPackages

GLOBAL_TYPES=".cache/luau-lsp/globalTypes.d.luau"
if [[ ! -f "$GLOBAL_TYPES" ]]; then
  mkdir -p "$(dirname "$GLOBAL_TYPES")"
  echo "Downloading Roblox type definitions to $GLOBAL_TYPES..."
  curl -fsSL "https://luau-lsp.pages.dev/type-definitions/globalTypes.None.d.luau" -o "$GLOBAL_TYPES"
fi

"$ROJO" sourcemap default.project.json --output sourcemap.json

# Use the stable Luau solver (matches Roblox Studio).
"$LUAU_LSP" analyze \
  --platform=roblox \
  --flag:LuauSolverV2=false \
  --sourcemap=sourcemap.json \
  --definitions="$GLOBAL_TYPES" \
  --ignore="Packages/**" \
  --ignore="ServerPackages/**" \
  --ignore="DevPackages/**" \
  src/
