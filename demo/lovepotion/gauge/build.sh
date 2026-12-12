#!/bin/bash
# Builds gauge.3dsx: a LÖVE game zip fused onto the LÖVE Potion 3DS runtime.
# Usage: ./build.sh   (needs zip, and LÖVE_POTION_3DSX pointing at lovepotion.3dsx,
# defaulting to the copy installed by bin/lovepotion-setup)
set -euo pipefail
cd "$(dirname "$0")"
RUNTIME="${LOVE_POTION_3DSX:-$HOME/.local/share/zenvegua-3ds/lovepotion/3.0.2/lovepotion.3dsx}"
OUT="${OUT:-build}"
rm -rf "$OUT" && mkdir -p "$OUT"
# zip follows the zenvegua symlink, so the library is stored in the game zip.
zip -qr "$OUT/gauge.love" main.lua conf.lua gauge.svg zenvegua
cat "$RUNTIME" "$OUT/gauge.love" > "$OUT/gauge.3dsx"
echo "built $OUT/gauge.3dsx ($(stat -c%s "$OUT/gauge.3dsx") bytes)"
