#!/bin/bash
set -e

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." >/dev/null 2>&1 && pwd )"
cd "$DIR"

echo "🔨 Building CortexObserver..."
swift build -c release

# Construct minimal macOS .app bundle to satisfy Apple TCC privacy requirements
APP_DIR=".build/Cortex.app"
mkdir -p "$APP_DIR/Contents/MacOS"
cp .build/release/CortexObserver "$APP_DIR/Contents/MacOS/CortexObserver"
cp Sources/CortexObserver/Info.plist "$APP_DIR/Contents/Info.plist"

# Ad-hoc sign the bundle so macOS TCC validates the Info.plist
codesign --force --deep -s - "$APP_DIR" >/dev/null 2>&1 || true

echo "🚀 Launching Cortex in interactive dev mode..."
exec "$APP_DIR/Contents/MacOS/CortexObserver"
