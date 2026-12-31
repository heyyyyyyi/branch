#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export CLANG_MODULE_CACHE_PATH="$PWD/.build/cache"
export SWIFT_MODULECACHE_PATH="$CLANG_MODULE_CACHE_PATH"
app="$PWD/dist/Branch.app"
mkdir -p .build/cache "$app/Contents/"{MacOS,Resources}
swiftc -swift-version 5 -target arm64-apple-macos14 -module-cache-path ".build/cache" Sources/*.swift -o "$app/Contents/MacOS/Branch"
cp Info.plist "$app/Contents/"
cp Resources/* "$app/Contents/Resources/"
swift Tools/Icon.swift
if [ -f .build/Branch.icns ]; then cp .build/Branch.icns "$app/Contents/Resources/"; fi
codesign --force --sign - "$app"
echo "$app"
