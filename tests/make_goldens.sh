#!/bin/sh
# Regenerates tests/golden/*.ppm from tests/svg/*.svg using rsvg-convert (reference
# renderer) on a white background, then converts PNG -> binary PPM with ImageMagick.
# Run from the repository root. Requires rsvg-convert and convert on PATH.
set -e
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$here/golden"
tmp=$(mktemp -d)
for svg in "$here"/svg/*.svg; do
  name=$(basename "$svg" .svg)
  rsvg-convert -b white -o "$tmp/$name.png" "$svg"
  convert "$tmp/$name.png" -background white -flatten -depth 8 "PPM:$here/golden/$name.ppm"
  echo "golden: $name"
done
rm -rf "$tmp"
