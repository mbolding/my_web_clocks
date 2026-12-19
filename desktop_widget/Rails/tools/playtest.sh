#!/bin/zsh
# Builds the playtest bot against the game's own sources and runs it: playtest.sh [games per style]
set -e
cd "$(dirname "$0")/../.."
mkdir -p build
srcs=(Rails/*.swift)
swiftc -O -target arm64-apple-macos14 Shared/DesktopClock.swift Shared/Accent.swift Shared/EdgeDrawer.swift \
    ${srcs:#*/App.swift} Rails/tools/main.swift -o build/rails-playtest 2>&1 | grep -v warning || true
build/rails-playtest "$@"
