#!/bin/bash
set -e

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." >/dev/null 2>&1 && pwd )"
cd "$DIR"

echo "🔨 Building ObserverEngine (Layer 1)..."
swift build -c release --product ObserverEngine

# Construct unhidden macOS .app bundle so LaunchServices & TCC recognize the executable
APP_DIR="build/Cortex.app"
mkdir -p "$APP_DIR/Contents/MacOS"
cp .build/release/ObserverEngine "$APP_DIR/Contents/MacOS/ObserverEngine"
cp Sources/ObserverEngine/Info.plist "$APP_DIR/Contents/Info.plist"

# Code-sign inner binary and bundle so macOS TCC validates the Info.plist
codesign --force -s - --identifier com.cortex.observer "$APP_DIR/Contents/MacOS/ObserverEngine"
codesign --force -s - --identifier com.cortex.observer "$APP_DIR"

# Pre-prime speech recognition prompt via LaunchServices if not yet authorized
open "$APP_DIR" --args --request-speech-permissions 2>/dev/null || true

echo "🚀 Launching Layer 1: ObserverEngine in interactive dev mode..."
exec "$APP_DIR/Contents/MacOS/ObserverEngine"
