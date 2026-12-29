#!/bin/sh
# Installs the helper (started at login) and the System Settings pane for this user.
set -e
cd "$(dirname "$0")"
SUPPORT="$HOME/Library/Application Support/ScrollSplit"
AGENT="$HOME/Library/LaunchAgents/local.scrollsplit.helper.plist"
mkdir -p "$SUPPORT" "$HOME/Library/PreferencePanes" "$HOME/Library/LaunchAgents"

launchctl bootout "gui/$(id -u)/local.scrollsplit.helper" 2>/dev/null || true
ditto "build/ScrollSplit Helper.app" "$SUPPORT/ScrollSplit Helper.app"
ditto build/ScrollSplit.prefPane "$HOME/Library/PreferencePanes/ScrollSplit.prefPane"

cat > "$AGENT" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>local.scrollsplit.helper</string>
  <key>ProgramArguments</key><array>
    <string>$SUPPORT/ScrollSplit Helper.app/Contents/MacOS/ScrollSplitHelper</string>
  </array>
  <key>AssociatedBundleIdentifiers</key><string>local.scrollsplit.helper</string>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>LimitLoadToSessionType</key><string>Aqua</string>
</dict></plist>
PLIST
launchctl bootstrap "gui/$(id -u)" "$AGENT"
echo "Installed."
