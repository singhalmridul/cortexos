#!/bin/bash
set -e

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." && pwd )"
cd "$DIR"

echo "🧠 Building Cortex OS Native Application..."
swift build -c debug --product CortexApp

BIN_PATH="$DIR/.build/debug/CortexApp"

echo "🚀 Launching Cortex OS Application from $BIN_PATH..."
"$BIN_PATH"
