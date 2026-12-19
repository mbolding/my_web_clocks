#!/bin/zsh
# Builds the playtest bot against the game's own sources and runs it: playtest.sh [games per style], or playtest.sh edge for the edge cases, a keyboard-only game and wandering players
set -e
cd "$(dirname "$0")/../.."
mkdir -p build
srcs=(Rails/*.swift)
swiftc -O -target arm64-apple-macos14 Shared/DesktopClock.swift Shared/Accent.swift Shared/EdgeDrawer.swift \
    ${srcs:#*/App.swift} Rails/tools/main.swift Rails/tools/edge.swift -o build/rails-playtest 2>&1 | grep -v warning || true
build/rails-playtest "$@"
