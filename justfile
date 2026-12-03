app := "Video Calls for Calendar.app"
bundle_id := "io.github.seran-shan.video-calls"
install_dir := home_directory() / "Applications"

# List recipes.
default:
    @just --list

# Run the unit tests.
test:
    swift test

# Build, sign and check build/{{app}}.
build:
    swift build -c release
    swift run -c release bundle

# Build, install into ~/Applications, register the extensions and open the settings.
install: build
    rm -rf "{{install_dir}}/{{app}}"
    ditto "build/{{app}}" "{{install_dir}}/{{app}}"
    just register "{{install_dir}}"
    open "{{install_dir}}/{{app}}"

# Register the app's Calendar extensions and fail unless macOS lists every one.
register dir="build":
    #!/usr/bin/env bash
    set -euo pipefail
    plugins=("{{dir}}/{{app}}"/Contents/PlugIns/*.appex)
    # PlugInKit drops a replaced bundle's old registration asynchronously, which can
    # undo a fresh add, so keep adding until the path is listed.
    for path in "${plugins[@]}"; do
      for _ in {1..20}; do
        pluginkit -a "$path"
        pluginkit -m -A -v -p com.apple.calendar.virtualconference | grep -qF "$path" && continue 2
        sleep 0.5
      done
      echo "macOS did not register $path" >&2; exit 1
    done
    echo "Registered ${#plugins[@]} Calendar providers."

# Stream extension errors while you use Calendar.
logs:
    log stream --level debug --predicate 'subsystem == "{{bundle_id}}"'
