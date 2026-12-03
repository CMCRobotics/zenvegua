#!/bin/bash
# Quick launcher for KOReader demo
# Usage: ./run-koreader-demo.sh [path-to-koreader]
# Example: ./run-koreader-demo.sh ~/koreader

set -e

ZENVEGUA_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KOREADER_DIR="${1:-./../koreader}"

if [ ! -d "$KOREADER_DIR" ]; then
    echo "Error: KOReader directory not found: $KOREADER_DIR"
    echo "Usage: $0 [path-to-koreader]"
    echo "Example: $0 ~/koreader"
    exit 1
fi

echo "Building plugin..."
"$ZENVEGUA_DIR/tests/build_koplugin.sh"

echo "Installing plugin..."
cp -r "$ZENVEGUA_DIR/demo/koreader/zenvegua.koplugin" "$KOREADER_DIR/plugins/"

echo "Starting KOReader..."

# Check if this is a source directory (has kodev) or built directory (has koreader.sh)
if [ -f "$KOREADER_DIR/kodev" ]; then
    cd "$KOREADER_DIR"
    ./kodev run
elif [ -f "$KOREADER_DIR/koreader.sh" ]; then
    cd "$KOREADER_DIR"
    ./koreader.sh
else
    echo "Error: Neither kodev nor koreader.sh found in $KOREADER_DIR"
    echo ""
    echo "This should be the KOReader source directory (from: git clone https://github.com/koreader/koreader.git)"
    echo "Or a built KOReader installation with koreader.sh"
    exit 1
fi
