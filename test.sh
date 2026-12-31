#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p .build/cache
run_test() {
  local name="$1"
  shift
  swiftc -swift-version 5 -module-cache-path .build/cache "$@" "Tests/${name}Tests.swift" -o ".build/test-$name"
  ".build/test-$name"
}
run_test CodexIndex Sources/CodexIndex.swift
if command -v codex >/dev/null; then
  run_test CodexServer Sources/{CodexIndex,CodexServer}.swift
fi
run_test Tree Sources/{Tree,Destinations}.swift
run_test Herdr Sources/Herdr.swift
run_test Binding Sources/{Tree,Herdr,Binding,Destinations}.swift
run_test Activity Sources/{Tree,Destinations,Herdr,Binding,CodexIndex,Activity}.swift
run_test Destination Sources/{Tree,Destinations}.swift
if command -v node >/dev/null; then
  for script in Resources/*.js; do node --check "$script"; done
  node Tests/LayoutTests.js
  node Tests/ActivityTests.js
  node Tests/CaptureTests.js
  swiftc -swift-version 5 -module-cache-path .build/cache Sources/{Tree,Destinations}.swift Tools/Examples.swift -o .build/test-examples
  node Tests/ExamplesTests.js
fi
