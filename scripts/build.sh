#!/bin/bash
# Builds dist/WhyBlurry.app and a zip of it. Usage: scripts/build.sh [version]
set -euo pipefail
cd "$(dirname "$0")/.."
version="${1:-0.1.0}"
app="dist/WhyBlurry.app"

swift build -c release
rm -rf dist
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp .build/release/WhyBlurry "$app/Contents/MacOS/"
cp docs/AppIcon.icns "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>WhyBlurry</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleIdentifier</key><string>io.github.kaanuunl.WhyBlurry</string>
    <key>CFBundleName</key><string>WhyBlurry</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$version</string>
    <key>CFBundleVersion</key><string>$version</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHumanReadableCopyright</key><string>MIT License</string>
</dict>
</plist>
PLIST
codesign --force --sign - "$app"
ditto -c -k --keepParent "$app" "dist/WhyBlurry-$version.zip"
echo "dist/WhyBlurry-$version.zip"
