#!/bin/bash
set -e

if [ "$EUID" -ne 0 ]; then
  echo "❌ Please run as root: sudo ./scripts/uninstall_daemon.sh"
  exit 1
fi

echo "🛑 Stopping com.cortex.observer daemon..."
launchctl bootout system/com.cortex.observer 2>/dev/null || true

echo "🗑️ Removing LaunchDaemon plist..."
rm -f /Library/LaunchDaemons/com.cortex.observer.plist

echo "🗑️ Removing binary..."
rm -f /usr/local/bin/ObserverEngine
rm -f /usr/local/bin/CortexObserver

echo "✅ Cortex Observer Daemon completely uninstalled."
