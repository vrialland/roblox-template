#!/bin/sh
set -eu

# Configures Git LFS tracking for generic Roblox binary asset types.
# Intentionally NOT pre-initialized in the template repo because GitHub
# repository templates do not support Git LFS.

if ! git lfs version >/dev/null 2>&1; then
  echo "error: git-lfs is not installed." >&2
  echo "Install it first (e.g. 'brew install git-lfs' on macOS, or https://git-lfs.com) and re-run this script." >&2
  exit 1
fi

git lfs install

GITATTRIBUTES=".gitattributes"
touch "$GITATTRIBUTES"

added=0

add_section_header() {
  header="$1"
  if ! grep -Fqx "$header" "$GITATTRIBUTES"; then
    if [ -s "$GITATTRIBUTES" ]; then
      printf '\n' >> "$GITATTRIBUTES"
    fi
    printf '%s\n' "$header" >> "$GITATTRIBUTES"
  fi
}

add_lfs_pattern() {
  pattern="$1"
  rule="$pattern filter=lfs diff=lfs merge=lfs -text"
  if ! grep -Fqx "$rule" "$GITATTRIBUTES"; then
    printf '%s\n' "$rule" >> "$GITATTRIBUTES"
    added=$((added + 1))
  fi
}

add_section_header "# Images & Source Art"
for pat in '*.png' '*.jpg' '*.jpeg' '*.webp' '*.tga' '*.bmp' '*.tif' '*.tiff' '*.exr' '*.hdr' '*.psd' '*.kra' '*.xcf'; do
  add_lfs_pattern "$pat"
done

add_section_header "# Audio"
for pat in '*.wav' '*.mp3' '*.ogg' '*.flac' '*.aiff' '*.m4a'; do
  add_lfs_pattern "$pat"
done

add_section_header "# Video"
for pat in '*.mp4' '*.mov' '*.webm'; do
  add_lfs_pattern "$pat"
done

add_section_header "# 3D & Blender"
for pat in '*.blend' '*.fbx' '*.glb' '*.gltf' '*.obj' '*.dae' '*.stl'; do
  add_lfs_pattern "$pat"
done

add_section_header "# Binary Roblox Files"
for pat in '*.rbxl' '*.rbxm'; do
  add_lfs_pattern "$pat"
done

echo "Git LFS initialized (${added} new rule(s) added to ${GITATTRIBUTES})."
echo "Next step: git add .gitattributes && git commit -m \"chore: configure Git LFS tracking\""
