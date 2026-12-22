#!/bin/bash
# Build GMK67.app — a lightweight menu-bar agent for the Zuoya GMK67.
set -euo pipefail
cd "$(dirname "$0")"

APP="GMK67.app"
BIN="GMK67"
ID="com.yungbae.gmk67"
VER="1.0"

echo "==> Building release binary"
swift build -c release

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp ".build/release/$BIN" "$APP/Contents/MacOS/$BIN"

# App icon (black-and-white GMK67 keyboard inside an apple). Regenerate with
# ./assets/build-icon.sh; the prebuilt .icns is committed so the build needs no
# SVG rasterizer.
cp "assets/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>GMK67</string>
    <key>CFBundleDisplayName</key><string>GMK67</string>
    <key>CFBundleIdentifier</key><string>$ID</string>
    <key>CFBundleExecutable</key><string>$BIN</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VER</string>
    <key>CFBundleVersion</key><string>$VER</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHumanReadableCopyright</key><string>Open-source GMK67 controller. Not affiliated with Zuoya.</string>
</dict>
</plist>
PLIST

# Prefer a stable local signing identity so the Input Monitoring grant SURVIVES
# rebuilds. Ad-hoc signing changes the code hash every build, which invalidates
# the TCC grant and makes the permission "always bugged". Run ./make-signing-cert.sh
# once to create the "GMK67 Local" identity.
IDENTITY="GMK67 Local"
# Note: no -v — a self-signed cert is "not trusted" so it's excluded from the
# valid-only list, but codesign still signs with it, giving a stable cert-based
# designated requirement (which is what makes the TCC grant persist).
if security find-identity -p codesigning 2>/dev/null | grep -q "$IDENTITY"; then
    echo "==> Code-signing with stable identity: $IDENTITY"
    codesign --force --sign "$IDENTITY" --identifier "$ID" "$APP"
else
    echo "==> Ad-hoc code-signing (grant will reset on each rebuild — run ./make-signing-cert.sh to fix)"
    codesign --force --sign - --identifier "$ID" "$APP" >/dev/null 2>&1 || \
        codesign --force --sign - "$APP"
fi

echo "==> Done: $(pwd)/$APP"
echo "    Launch with:  open \"$(pwd)/$APP\""
