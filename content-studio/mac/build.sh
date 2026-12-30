#!/bin/sh
# Builds "Watermelon Jellyfish.app" into content-studio/dist
set -eu
cd "$(dirname "$0")"
(cd .. && python3 build.py)
python3 icon.py
A="../dist/Watermelon Jellyfish.app/Contents"; T=$(mktemp -d); mkdir -p "$T/i.iconset" "$A/MacOS" "$A/Resources"
swift render.swift icon.svg "$T/i.iconset"
iconutil -c icns "$T/i.iconset" -o "$A/Resources/icon.icns"
cp ../dist/studio.html "$A/Resources/studio.html"
swiftc -O -target "$(uname -m)-apple-macos13.0" main.swift connect.swift -o "$A/MacOS/Watermelon Jellyfish"
cat > "$A/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Watermelon Jellyfish</string>
<key>CFBundleDisplayName</key><string>Watermelon Jellyfish</string>
<key>CFBundleExecutable</key><string>Watermelon Jellyfish</string>
<key>CFBundleIdentifier</key><string>com.watermelonjellyfish.studio</string>
<key>CFBundleIconFile</key><string>icon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
codesign --force --sign - "../dist/Watermelon Jellyfish.app"
echo "built dist/Watermelon Jellyfish.app"
