#!/bin/sh
# Stops the helper and moves everything ScrollSplit installed to the Trash.
launchctl bootout "gui/$(id -u)/local.scrollsplit.helper" 2>/dev/null
for item in "$HOME/Library/LaunchAgents/local.scrollsplit.helper.plist" \
            "$HOME/Library/Application Support/ScrollSplit" \
            "$HOME/Library/PreferencePanes/ScrollSplit.prefPane"; do
    [ -e "$item" ] && mv "$item" "$HOME/.Trash/$(basename "$item").$(date +%s)"
done
echo "Removed."
