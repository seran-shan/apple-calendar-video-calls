#!/bin/bash
set -euo pipefail
project="$(cd "$(dirname "$0")/.." && pwd)"
usage="Usage: scripts/verify.sh [--registered] [app-path]"
if [[ ${1:-} == --help ]]; then echo "$usage"; exit 0; fi
registered=false
if [[ ${1:-} == "--registered" ]]; then
  registered=true
  shift
fi
if [[ $# -gt 1 || ${1:-} == --* ]]; then
  echo "$usage" >&2
  exit 2
fi
app="${1:-$project/build/Calendar Providers.app}"
codesign --verify --deep --strict "$app"
python3 - "$app" <<'PY'
import plistlib
from pathlib import Path
import subprocess
import sys

app = Path(sys.argv[1]).resolve()
contents = app / "Contents"
host_id = plistlib.loads((contents / "Info.plist").read_bytes())["CFBundleIdentifier"]
plugins = contents / "PlugIns"
providers = ["teams", "zoom"]
if sorted(x.stem for x in plugins.glob("*.appex")) != providers:
    sys.exit("Expected separate Teams and Zoom extensions")
icons = []
for key in providers:
    extension = plugins / (key + ".appex")
    info = plistlib.loads((extension / "Contents/Info.plist").read_bytes())
    if (info["CalendarProvider"] != key
        or info["CalendarProvidersSettingsDomain"] != host_id
        or info["CFBundleIdentifier"] != host_id + "." + key
        or info["NSExtension"]["NSExtensionPrincipalClass"] != "CalendarConferenceProvider"
        or info["NSExtension"]["NSExtensionPointIdentifier"] != "com.apple.calendar.virtualconference"):
        sys.exit(f"Incorrect {key} provider metadata")
    entitlements = plistlib.loads(subprocess.check_output(
        ["codesign", "-d", "--entitlements", "-", "--xml", extension], stderr=subprocess.DEVNULL))
    if (entitlements.get("com.apple.security.app-sandbox") is not True
        or entitlements.get("com.apple.security.temporary-exception.shared-preference.read-only") != [host_id]):
        sys.exit(f"Incorrect {key} provider entitlements")
    icon = (extension / "Contents/Resources" / (info["CFBundleIconFile"] + ".icns")).read_bytes()
    if icon[:4] != b"icns" or len(icon) < 256:
        sys.exit(f"Missing {key} provider icon")
    icons.append(icon)
if icons[0] == icons[1]:
    sys.exit("Zoom and Teams use an identical icon")
PY
echo "Verified both signed providers and their distinct icons."
if $registered; then
  # Match each extension's identifier and exact app path. Stale builds can
  # register the same ID alongside the version that was just installed.
  app="$(cd "$app" && pwd -P)"
  host_id=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Contents/Info.plist")
  for key in zoom teams; do
    extension="$app/Contents/PlugIns/$key.appex"
    pluginkit -a "$extension"
    found=false
    for _ in 1 2 3 4 5; do
      result="$(pluginkit -m -A -v -i "$host_id.$key")"
      if [[ "$result" == *"$extension"* ]]; then
        found=true
        break
      fi
      sleep 1
    done
    if ! $found; then
      echo "Could not verify registration of $extension" >&2
      exit 1
    fi
  done
  echo "PlugInKit lists both installed providers."
fi
