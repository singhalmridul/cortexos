#!/bin/bash
set -e

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." >/dev/null 2>&1 && pwd )"
cd "$DIR"

echo "🔨 Building CortexApp UI..."
swift build -c release --product CortexApp

echo "🚀 Launching CortexApp in macOS Menu Bar..."
exec .build/release/CortexApp
