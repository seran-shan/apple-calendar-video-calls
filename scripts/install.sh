#!/bin/bash
set -euo pipefail

project_dir=$(cd "$(dirname "$0")/.." && pwd)
install_dir=${CALENDAR_PROVIDERS_INSTALL_DIR:-"$HOME/Applications"}
launch=true
case "${1:-}" in
  -h|--help)
    echo 'Usage: scripts/install.sh [--no-open]'
    echo 'Build and install Calendar Providers in ~/Applications or CALENDAR_PROVIDERS_INSTALL_DIR.'
    exit 0 ;;
  --no-open) launch=false; shift ;;
esac
if [ "$#" -ne 0 ]; then
  echo 'Usage: scripts/install.sh [--no-open]' >&2
  exit 2
fi

"$project_dir/scripts/build.sh"
mkdir -p "$install_dir"
staging=$(mktemp -d "$install_dir/.calendar-providers.XXXXXX")
trap 'rm -rf "$staging"' EXIT
name='Calendar Providers.app'
target="$install_dir/$name"
ditto "$project_dir/build/$name" "$staging/$name"
"$project_dir/scripts/verify.sh" "$staging/$name"

python3 "$project_dir/scripts/replace_bundle.py" "$staging/$name" "$target"

echo "Installed $target"
if "$launch"; then
  open "$target"
fi
