#!/bin/bash
set -e

# Must be run with sudo
if [ "$EUID" -ne 0 ]; then
  echo "❌ Please run as root: sudo ./scripts/install_daemon.sh"
  exit 1
fi

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." >/dev/null 2>&1 && pwd )"
cd "$DIR"

echo "🔨 Building release binary..."
swift build -c release --product ObserverEngine

echo "📦 Installing binary to /usr/local/bin/ObserverEngine..."
mkdir -p /usr/local/bin
cp .build/release/ObserverEngine /usr/local/bin/ObserverEngine
chmod +x /usr/local/bin/ObserverEngine

echo "⚙️ Installing LaunchDaemon to /Library/LaunchDaemons/com.cortex.observer.plist..."
cp scripts/com.cortex.observer.plist /Library/LaunchDaemons/com.cortex.observer.plist
chown root:wheel /Library/LaunchDaemons/com.cortex.observer.plist
chmod 644 /Library/LaunchDaemons/com.cortex.observer.plist

echo "🚀 Bootstrapping and starting background daemon..."
launchctl bootout system/com.cortex.observer 2>/dev/null || true
launchctl bootstrap system /Library/LaunchDaemons/com.cortex.observer.plist
launchctl enable system/com.cortex.observer

echo "✅ Cortex Observer Daemon is installed and running permanently in the background!"
echo "📋 Logs: /var/log/cortex_observer.log"
