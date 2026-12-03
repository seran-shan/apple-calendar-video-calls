#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
usage="Usage: scripts/test.sh"
if [[ ${1:-} == --help ]]; then echo "$usage"; exit 0; fi
if [[ $# -gt 0 ]]; then echo "$usage" >&2; exit 2; fi

mkdir -p build
test_dir="$(mktemp -d "$PWD/build/tests.XXXXXX")"
trap 'rm -rf "$test_dir"' EXIT
xcrun swiftc -swift-version 5 -target "$(uname -m)-apple-macos14.0" \
  -module-cache-path "$PWD/build/ModuleCache" -parse-as-library Sources/Shared/*.swift \
  Sources/Extension/*.swift Sources/Tests/*.swift -o "$test_dir/ProviderTests"
"$test_dir/ProviderTests"
