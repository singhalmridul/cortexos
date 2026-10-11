#!/bin/bash
set -e

# Change directory to project root
DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." >/dev/null 2>&1 && pwd )"
cd "$DIR"

echo "🔨 Building CortexObserver..."
swift build -c release

echo "🚀 Launching CortexObserver in interactive dev mode..."
exec .build/release/CortexObserver
