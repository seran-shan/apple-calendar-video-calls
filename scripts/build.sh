#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

usage="Usage: scripts/build.sh [--generic-icons]"
if [[ ${1:-} == --help ]]; then echo "$usage"; exit 0; fi
if [[ $# -gt 1 || (${1:-} != "" && ${1:-} != --generic-icons) ]]; then
  echo "$usage" >&2
  exit 2
fi

mkdir -p build
stage="$(mktemp -d "$PWD/build/stage.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
compiler=(-swift-version 5 -target "$(uname -m)-apple-macos14.0" -module-cache-path "$PWD/build/ModuleCache" -O -parse-as-library)

xcrun swiftc "${compiler[@]}" Sources/Shared/*.swift Sources/App/*.swift -o "$stage/CalendarProviders"
xcrun swiftc "${compiler[@]}" -application-extension -Xlinker -e -Xlinker _NSExtensionMain \
  Sources/Shared/*.swift Sources/Extension/*.swift -o "$stage/CalendarConferenceProvider"
xcrun swiftc -module-cache-path "$PWD/build/ModuleCache" scripts/RenderIcon.swift -o "$stage/RenderIcon"
python3 scripts/package.py "$stage" "$@"
app="$stage/Calendar Providers.app"
scripts/verify.sh "$app"

python3 scripts/replace-bundle.py "$app" "$PWD/build/Calendar Providers.app"

echo "Built $PWD/build/Calendar Providers.app"
