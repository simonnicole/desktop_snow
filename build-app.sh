#!/bin/bash
# Builds "Desktop Snow.app" into ./build and opens it.
# Needs Apple's command line tools (install once with: xcode-select --install).
set -euo pipefail
cd "$(dirname "$0")"

echo "Building…"
# Compile with swiftc directly (no Swift Package Manager needed).
# Builds for both Apple silicon and Intel Macs, so the app can be shared with anyone.
mkdir -p build
SDK="$(xcrun --sdk macosx --show-sdk-path)"
for ARCH in arm64 x86_64; do
    xcrun --sdk macosx swiftc -O -parse-as-library \
        -target "$ARCH-apple-macos13.0" -sdk "$SDK" \
        Sources/DesktopSnow/*.swift \
        -o "build/DesktopSnow-$ARCH"
done
lipo -create build/DesktopSnow-arm64 build/DesktopSnow-x86_64 -output build/DesktopSnow
BIN="build/DesktopSnow"

APP="build/Desktop Snow.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/DesktopSnow"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Desktop Snow</string>
    <key>CFBundleDisplayName</key><string>Desktop Snow</string>
    <key>CFBundleIdentifier</key><string>local.desktopsnow</string>
    <key>CFBundleExecutable</key><string>DesktopSnow</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$APP"
echo "Built $APP"

if [[ "${1:-}" == "--share" ]]; then
    # Makes a zip to send to a friend: the app plus a READ ME.
    STAGE="build/share/Desktop Snow"
    rm -rf build/share
    mkdir -p "$STAGE"
    cp -R "$APP" "$STAGE/"
    cp "share/READ ME.txt" "$STAGE/"
    ditto -c -k --keepParent "$STAGE" "build/Desktop Snow.zip"
    rm -rf build/share
    open -R "build/Desktop Snow.zip"
    echo "Made build/Desktop Snow.zip. Send that file to your friend."
    exit 0
fi

if [[ "${1:-}" == "--install" ]]; then
    rm -rf "/Applications/Desktop Snow.app"
    cp -R "$APP" /Applications/
    APP="/Applications/Desktop Snow.app"
    echo "Installed to /Applications"
fi

pkill -x DesktopSnow 2>/dev/null || true
open "$APP"
echo "Look for the snowflake in your menu bar."
