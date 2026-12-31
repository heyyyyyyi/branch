#!/bin/bash
# Usage: setup.sh [--check|--build|--start|--demo|--examples] [path-to-Branch]
set -euo pipefail
usage() { echo 'Usage: setup.sh [--check|--build|--start|--demo|--examples] [path-to-Branch]'; }
die() { printf 'Branch: %s\n' "$*" >&2; exit 1; }
mode="${1:---check}"
case "$mode" in
  --help|-h) usage; exit 0 ;;
  --check|--build|--start|--demo|--examples) ;;
  *) usage >&2; exit 2 ;;
esac
if (( $# > 2 )); then usage >&2; exit 2; fi

[[ "$(uname -s)" == Darwin ]] || die 'Run on the target Mac (Apple Silicon, macOS 14+).'
[[ "$(uname -m)" == arm64 || "$(sysctl -n hw.optional.arm64 2>/dev/null || true)" == 1 ]] || die 'The current build requires Apple Silicon.'
version="$(sw_vers -productVersion)"
(( ${version%%.*} >= 14 )) || die 'macOS 14 or later is required.'
echo "macOS $version · Apple Silicon"
xcode-select -p >/dev/null 2>&1 && xcrun --find swiftc >/dev/null 2>&1 && xcrun --sdk macosx --show-sdk-path >/dev/null 2>&1 ||
  die 'Install the Xcode Command Line Tools with xcode-select --install and retry.'
echo 'Swift compiler and macOS SDK found.'

# Match the app's discovery paths. Avoid starting agents or reading their state.
optional() {
  local name="$1" path
  shift
  for path in "$@"; do
    if [[ -f "$path" && -x "$path" ]]; then echo "$name found (optional)."; return; fi
  done
  echo "$name not found in supported locations (optional)."
}
optional 'Codex CLI' /opt/homebrew/bin/codex /usr/local/bin/codex "$HOME/.local/bin/codex" \
  /Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex /Applications/Codex.app/Contents/Resources/codex
optional 'herdr' "$HOME/.local/bin/herdr" /opt/homebrew/bin/herdr /usr/local/bin/herdr

repo="${2:-$PWD}"
if [[ "$mode" == --check && $# -lt 2 && ! -f "$repo/Sources/main.swift" ]]; then exit 0; fi
cd -- "$repo" || die 'Cannot enter checkout directory.'
[[ -f Sources/main.swift && -f Resources/index.html && -f build.sh && -f Info.plist ]] &&
  [[ "$(plutil -extract CFBundleIdentifier raw Info.plist)" == local.branch.workspace ]] ||
  die 'Pass the path to a Branch source checkout as the second argument.'
echo 'Branch source found.'
if [[ "$mode" == --check ]]; then exit 0; fi

if [[ "$mode" == --examples ]]; then
  mkdir -p .build/cache
  swiftc -swift-version 5 -module-cache-path .build/cache Sources/Tree.swift Sources/Destinations.swift Tools/Examples.swift -o .build/branch-examples
  .build/branch-examples
  exit 0
fi
if [[ "$mode" == --demo ]]; then
  [[ ! -e dist/Orbit.json ]] || die 'dist/Orbit.json already exists. Import that file or move it before regenerating.'
  mkdir -p .build/cache
  swiftc -swift-version 5 -module-cache-path .build/cache Sources/Tree.swift Sources/Destinations.swift Tools/Orbit.swift -o .build/branch-orbit
  .build/branch-orbit
  exit 0
fi
app="$PWD/dist/Branch.app"
if [[ "$mode" == --build || ! -e "$app" ]]; then
  bash ./build.sh
fi
[[ -x "$app/Contents/MacOS/Branch" && -f "$app/Contents/Resources/index.html" ]] &&
  [[ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" == local.branch.workspace ]] ||
  die 'Incomplete or unexpected app bundle. Inspect dist/Branch.app before rebuilding.'
codesign --verify --strict "$app"
echo "Verified $app"
if [[ "$mode" == --start ]]; then
  open "$app"
  echo 'Launch requested. Check the Branch window on the lower display.'
fi
