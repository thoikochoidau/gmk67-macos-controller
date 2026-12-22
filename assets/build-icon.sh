#!/bin/bash
# Regenerate the app icon from source: gen_icon.py -> icon.svg -> AppIcon.icns.
# Black-and-white GMK67 keyboard inside an apple silhouette.
# Rasterizes with AppKit (via render_icon.swift) so no librsvg/inkscape is needed.
set -euo pipefail
cd "$(dirname "$0")"

echo "==> Generating icon.svg"
python3 gen_icon.py icon.svg

ICONSET="AppIcon.iconset"
rm -rf "$ICONSET"; mkdir -p "$ICONSET"

render() { swift render_icon.swift icon.svg "$1" "$2"; }

echo "==> Rendering iconset PNGs"
render "$ICONSET/icon_16x16.png"      16
render "$ICONSET/icon_16x16@2x.png"   32
render "$ICONSET/icon_32x32.png"      32
render "$ICONSET/icon_32x32@2x.png"   64
render "$ICONSET/icon_128x128.png"    128
render "$ICONSET/icon_128x128@2x.png" 256
render "$ICONSET/icon_256x256.png"    256
render "$ICONSET/icon_256x256@2x.png" 512
render "$ICONSET/icon_512x512.png"    512
render "$ICONSET/icon_512x512@2x.png" 1024

echo "==> Building AppIcon.icns"
iconutil -c icns "$ICONSET" -o AppIcon.icns

echo "==> Rendering icon.png (512, for README)"
render icon.png 512

rm -rf "$ICONSET"
echo "==> Done: $(pwd)/AppIcon.icns"
