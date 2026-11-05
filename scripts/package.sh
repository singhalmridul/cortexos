#!/bin/bash
set -e

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." >/dev/null 2>&1 && pwd )"
cd "$DIR"

echo "🔨 Building Cortex for Production (Release)..."
swift build -c release --product ObserverEngine

INSTALL_DIR="$HOME/Applications"
mkdir -p "$INSTALL_DIR"

APP_BUNDLE="$INSTALL_DIR/Cortex.app"
echo "📦 Packaging native bundle into $APP_BUNDLE..."

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp .build/release/ObserverEngine "$APP_BUNDLE/Contents/MacOS/ObserverEngine"
cp Sources/ObserverEngine/Info.plist "$APP_BUNDLE/Contents/Info.plist"

# Code-sign with ad-hoc identity to satisfy macOS TCC permissions
echo "🔏 Signing application bundle for macOS Security & Privacy..."
codesign --force -s - --identifier com.cortex.observer "$APP_BUNDLE/Contents/MacOS/ObserverEngine"
codesign --force -s - --identifier com.cortex.observer "$APP_BUNDLE"

echo "✅ Cortex packaged successfully at: $APP_BUNDLE"
