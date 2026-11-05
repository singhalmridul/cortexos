#!/bin/bash
set -e

CURRENT_UID=$(id -u)
PLIST_DEST="$HOME/Library/LaunchAgents/com.cortex.observer.plist"

echo "🛑 Stopping Cortex Observer service..."
launchctl bootout "gui/$CURRENT_UID/com.cortex.observer" 2>/dev/null || true

echo "🗑️ Removing LaunchAgent configuration..."
rm -f "$PLIST_DEST"

echo "🗑️ Removing application bundle from ~/Applications/Cortex.app..."
rm -rf "$HOME/Applications/Cortex.app"

echo "✅ Cortex Observer service has been completely uninstalled."
echo "ℹ️ Note: Your memory vault notes in ~/Documents/CortexVault/ remain untouched."
