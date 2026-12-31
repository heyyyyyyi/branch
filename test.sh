#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p .build/cache
for name in Tree Herdr; do
  swiftc -swift-version 5 -module-cache-path .build/cache "Sources/$name.swift" "Tests/${name}Tests.swift" -o ".build/test-$name"
  ".build/test-$name"
done
if command -v node >/dev/null; then
  node --check Resources/board.js
  node --check Resources/capture.js
fi
swiftc -swift-version 5 -module-cache-path .build/cache Sources/{Tree,Herdr,Binding}.swift Tests/BindingTests.swift -o .build/test-binding
.build/test-binding
