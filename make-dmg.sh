#!/bin/bash
# Build GMK67.app and package it into a drag-to-Applications disk image.
# Produces GMK67.dmg in the project root.
set -euo pipefail
cd "$(dirname "$0")"

APP="GMK67.app"
VOL="GMK67"
DMG="GMK67.dmg"

# 1. Build (and code-sign) the app bundle.
./build-app.sh

# 2. Stage the DMG contents: the app + a symlink to /Applications so the
#    user can drag the app straight across in the Finder window.
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
cp -R "$APP" "$STAGE/$APP"
ln -s /Applications "$STAGE/Applications"

# 3. Build a compressed, read-only disk image.
rm -f "$DMG"
hdiutil create \
  -volname "$VOL" \
  -srcfolder "$STAGE" \
  -fs HFS+ \
  -format UDZO \
  -ov \
  "$DMG" >/dev/null

echo "==> Built $DMG ($(du -h "$DMG" | cut -f1))"
echo "    Open it and drag GMK67 onto the Applications folder."
