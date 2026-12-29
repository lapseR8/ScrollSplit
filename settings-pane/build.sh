#!/bin/sh
# Builds the helper app and the System Settings pane into ./build
set -e
cd "$(dirname "$0")"
HELPER="build/ScrollSplit Helper.app"
PANE="build/ScrollSplit.prefPane"
mkdir -p "$HELPER/Contents/MacOS" "$PANE/Contents/MacOS" "$PANE/Contents/Resources"

plist() { # file, then the dict body
    printf '<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n<plist version="1.0"><dict>%s</dict></plist>\n' "$2" > "$1"
}

swiftc -O ../shared/Engine.swift ../shared/SelfTest.swift main.swift -o "$HELPER/Contents/MacOS/ScrollSplitHelper"
plist "$HELPER/Contents/Info.plist" '
<key>CFBundleIdentifier</key><string>local.scrollsplit.helper</string>
<key>CFBundleName</key><string>ScrollSplit Helper</string>
<key>CFBundleExecutable</key><string>ScrollSplitHelper</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>2.0</string>
<key>LSUIElement</key><true/>'

swiftc -O -emit-library -module-name ScrollSplitPane -framework PreferencePanes \
    -Xlinker -bundle Pane.swift -o "$PANE/Contents/MacOS/ScrollSplit"
swift icon.swift "$PANE/Contents/Resources/icon.png"
plist "$PANE/Contents/Info.plist" '
<key>CFBundleIdentifier</key><string>local.scrollsplit.pane</string>
<key>CFBundleName</key><string>ScrollSplit</string>
<key>CFBundleExecutable</key><string>ScrollSplit</string>
<key>CFBundlePackageType</key><string>BNDL</string>
<key>CFBundleShortVersionString</key><string>2.0</string>
<key>NSPrincipalClass</key><string>ScrollSplitPane</string>
<key>NSPrefPaneIconFile</key><string>icon.png</string>
<key>NSPrefPaneIconLabel</key><string>ScrollSplit</string>'

codesign --force --sign - "$HELPER"
codesign --force --sign - "$PANE"
echo "Built into build/"
