#!/bin/sh
# Builds demo/koreader/zenvegua.koplugin/: copies the current zenvegua core and
# backend and the demo gauge into the plugin folder. Run from anywhere.
set -e
root=$(cd "$(dirname "$0")/.." && pwd)
dst="$root/demo/koreader/zenvegua.koplugin"
rm -rf "$dst/zenvegua"
mkdir -p "$dst/zenvegua"
cp -r "$root/zenvegua/." "$dst/zenvegua/"
cp "$root/demo/love/gauge/gauge.svg" "$dst/gauge.svg"
echo "built $dst"
