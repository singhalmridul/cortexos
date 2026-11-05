#!/bin/bash

CURRENT_UID=$(id -u)
PLIST_DEST="$HOME/Library/LaunchAgents/com.cortex.observer.plist"
LOG_FILE="$HOME/Library/Logs/cortex_observer.log"
ERR_LOG="$HOME/Library/Logs/cortex_observer_err.log"

case "$1" in
  status)
    echo "🔍 Checking Cortex Observer service status..."
    if launchctl print "gui/$CURRENT_UID/com.cortex.observer" 2>/dev/null | grep -q "state = running"; then
      PID=$(launchctl print "gui/$CURRENT_UID/com.cortex.observer" 2>/dev/null | grep "pid =" | awk '{print $3}')
      echo "🟢 Cortex Observer is RUNNING (PID: $PID)"
    else
      echo "🔴 Cortex Observer is STOPPED"
    fi
    ;;

  start)
    echo "🚀 Starting Cortex Observer service..."
    if [ ! -f "$PLIST_DEST" ]; then
      echo "⚠️ Service not installed. Run ./scripts/install_service.sh first."
      exit 1
    fi
    launchctl bootstrap "gui/$CURRENT_UID" "$PLIST_DEST" 2>/dev/null || true
    launchctl kickstart -k "gui/$CURRENT_UID/com.cortex.observer" 2>/dev/null || true
    echo "✅ Started."
    ;;

  stop)
    echo "🛑 Stopping Cortex Observer service..."
    launchctl bootout "gui/$CURRENT_UID/com.cortex.observer" 2>/dev/null || true
    echo "✅ Stopped."
    ;;

  restart)
    echo "🔄 Restarting Cortex Observer service..."
    launchctl bootout "gui/$CURRENT_UID/com.cortex.observer" 2>/dev/null || true
    sleep 1
    launchctl bootstrap "gui/$CURRENT_UID" "$PLIST_DEST" 2>/dev/null || true
    echo "✅ Restarted."
    ;;

  logs)
    echo "📋 Live tailing Cortex Observer logs ($LOG_FILE)..."
    echo "Press Ctrl+C to exit."
    touch "$LOG_FILE"
    tail -f "$LOG_FILE"
    ;;

  *)
    echo "Usage: ./scripts/cortex_service.sh {status|start|stop|restart|logs}"
    exit 1
    ;;
esac
