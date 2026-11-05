#!/bin/bash
set -e

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." >/dev/null 2>&1 && pwd )"
cd "$DIR"

echo "======================================================"
echo "      CORTEX OS : ALWAYS-ON SERVICE INSTALLER"
echo "======================================================"

# 1. Package Cortex.app bundle
./scripts/package.sh

BINARY_PATH="$HOME/Applications/Cortex.app/Contents/MacOS/ObserverEngine"
LOG_DIR="$HOME/Library/Logs"
PLIST_DEST="$HOME/Library/LaunchAgents/com.cortex.observer.plist"

mkdir -p "$LOG_DIR"
mkdir -p "$HOME/Library/LaunchAgents"

# 2. Generate customized LaunchAgent plist for active user
echo "⚙️ Generating LaunchAgent configuration..."
sed \
  -e "s|{{BINARY_PATH}}|$BINARY_PATH|g" \
  -e "s|{{LOG_DIR}}|$LOG_DIR|g" \
  scripts/com.cortex.observer.plist > "$PLIST_DEST"

chmod 644 "$PLIST_DEST"

# 3. Register and bootstrap service into macOS User GUI domain
echo "🚀 Bootstrapping Cortex Observer into macOS launchd (User GUI Session)..."
CURRENT_UID=$(id -u)

# Stop any previously running instance
launchctl bootout "gui/$CURRENT_UID/com.cortex.observer" 2>/dev/null || true
sleep 1

# Bootstrap and enable
launchctl bootstrap "gui/$CURRENT_UID" "$PLIST_DEST"
launchctl enable "gui/$CURRENT_UID/com.cortex.observer"

sleep 1

echo ""
echo "======================================================"
echo "  ✅ Cortex Observer is INSTALLED & RUNNING 24/7!"
echo "======================================================"
echo "📍 Binary:     $BINARY_PATH"
echo "⚙️ Service:    $PLIST_DEST"
echo "📄 Logs:       $LOG_DIR/cortex_observer.log"
echo "🧠 Vault:      $HOME/Documents/CortexVault"
echo ""
echo "💡 The observer will automatically start every time you boot or log into your Mac."
echo "💡 To check status or stop anytime:"
echo "   ./scripts/cortex_service.sh status"
echo "   ./scripts/cortex_service.sh logs"
echo "   ./scripts/cortex_service.sh stop"
echo "======================================================"
