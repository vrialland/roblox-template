#!/bin/sh
set -eu

# Supports either interactive prompts or non-interactive usage:
#   sh apply-template.sh "<owner>" "<project>"
if [ "$#" -ge 2 ]; then
  OWNER_NAME="$1"
  PROJECT_NAME="$2"
else
  printf "Enter the owner name (e.g., stubby-dog-games): "
  IFS= read -r OWNER_NAME
  printf "Enter the project name (e.g., my-roblox-game): "
  IFS= read -r PROJECT_NAME
fi

if [ -z "$OWNER_NAME" ] || [ -z "$PROJECT_NAME" ]; then
  echo "error: owner name and project name must not be empty." >&2
  exit 1
fi

# Escape characters that are special in sed replacement strings (\, &, and delimiter |).
escape_sed_replacement() {
  printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/&/\\&/g' -e 's/|/\\|/g'
}

OWNER_ESC="$(escape_sed_replacement "$OWNER_NAME")"
PROJECT_ESC="$(escape_sed_replacement "$PROJECT_NAME")"

replaced_count=0

# Process only text files outside VCS, installed packages, caches, and this script.
tmp_list="$(mktemp)"
trap 'rm -f "$tmp_list"' EXIT INT TERM

find . -type f \
  -not -path './.git/*' \
  -not -path './Packages/*' \
  -not -path './ServerPackages/*' \
  -not -path './DevPackages/*' \
  -not -path './.cache/*' \
  -not -path './apply-template.sh' \
  -not -path './setup-lfs.sh' \
  -print > "$tmp_list"

while IFS= read -r file; do
  if grep -IqE '\{\{(project|owner)\}\}' "$file" 2>/dev/null; then
    tmp_file="$(mktemp)"
    sed \
      -e "s|{{project}}|${PROJECT_ESC}|g" \
      -e "s|{{owner}}|${OWNER_ESC}|g" \
      "$file" > "$tmp_file"
    if [ -x "$file" ]; then
      chmod +x "$tmp_file"
    fi
    mv "$tmp_file" "$file"
    replaced_count=$((replaced_count + 1))
    echo "Updated $file"
  fi
done < "$tmp_list"

echo ""
echo "Applied template placeholders in ${replaced_count} file(s)."
echo "Next steps:"
echo "  1. Run 'sh setup-lfs.sh' if this project will track binary assets (images, audio, video, 3D, .rbxm)."
echo "  2. Run 'rokit install && wally install' to install toolchain and packages."
echo "  3. Run 'prek install' to enable pre-commit hooks (optional)."
