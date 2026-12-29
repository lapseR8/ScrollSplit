#!/bin/sh
# Builds ScrollSplit.app into ./build
set -e
cd "$(dirname "$0")"
APP=build/ScrollSplit.app
mkdir -p "$APP/Contents/MacOS"
swiftc -O ../shared/Engine.swift ../shared/SelfTest.swift main.swift -o "$APP/Contents/MacOS/ScrollSplit"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>local.scrollsplit</string>
  <key>CFBundleName</key><string>ScrollSplit</string>
  <key>CFBundleExecutable</key><string>ScrollSplit</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
echo "Built $APP"
