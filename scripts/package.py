"""Assemble a native host app and sign its two Calendar extensions."""
import argparse
from pathlib import Path
import plistlib
import shutil
import subprocess

parser = argparse.ArgumentParser()
parser.add_argument("stage", type=Path)
parser.add_argument("--generic-icons", action="store_true")
options = parser.parse_args()

resources = Path(__file__).resolve().parent.parent / "Resources"
host_id = "io.github.seran-shan.calendar-providers"
app = options.stage / "Calendar Providers.app"
plugins = app / "Contents/PlugIns"
providers = {
    "Zoom": ("zoom", "zoom.us.app", "ZPLogo.icns"),
    "Microsoft Teams": ("teams", "Microsoft Teams.app", "AppIcon.icns"),
}


def write_bundle(bundle, executable, icon, icon_name, metadata):
    contents = bundle / "Contents"
    for folder in ("MacOS", "Resources"):
        (contents / folder).mkdir(parents=True, exist_ok=True)
    shutil.copy2(options.stage / executable, contents / "MacOS" / executable)
    destination = contents / "Resources" / (icon_name + ".icns")
    if icon.suffix == ".svg":
        raster = options.stage / (icon_name + ".tiff")
        subprocess.run([options.stage / "RenderIcon", icon, raster], check=True)
        subprocess.run(["tiff2icns", raster, destination], check=True)
    else:
        shutil.copyfile(icon, destination)
    info = {
        "CFBundleExecutable": executable,
        "CFBundleIconFile": icon_name,
        "CFBundleDevelopmentRegion": "en",
        "CFBundleInfoDictionaryVersion": "6.0",
        "CFBundleShortVersionString": "0.1.0",
        "CFBundleVersion": "1",
        "CFBundleSupportedPlatforms": ["MacOSX"],
        "LSMinimumSystemVersion": "14.0",
        **metadata,
    }
    (contents / "Info.plist").write_bytes(plistlib.dumps(info))


entitlements = options.stage / "extension.entitlements"
entitlements.write_bytes(plistlib.dumps({
    "com.apple.security.app-sandbox": True,
    "com.apple.security.temporary-exception.shared-preference.read-only": [host_id],
}))

for name, (key, vendor_app, vendor_icon) in providers.items():
    extension = plugins / (key + ".appex")
    icon = resources / "Fallback" / (key.title() + ".svg")
    if not options.generic_icons:
        for directory in (Path.home() / "Applications", Path("/Applications")):
            installed = directory / vendor_app / "Contents/Resources" / vendor_icon
            if installed.is_file():
                icon = installed
                break
    print(f"{name} icon: {icon}", flush=True)
    write_bundle(extension, "CalendarConferenceProvider", icon, key.title(), {
        "CFBundleDisplayName": name,
        "CFBundleName": name,
        "CFBundleIdentifier": host_id + "." + key,
        "CFBundlePackageType": "XPC!",
        "CalendarProvider": key,
        "CalendarProvidersSettingsDomain": host_id,
        "NSExtension": {
            "NSExtensionPrincipalClass": "CalendarConferenceProvider",
            "NSExtensionPointIdentifier": "com.apple.calendar.virtualconference",
        },
    })
    subprocess.run(["codesign", "--force", "--sign", "-", "--timestamp=none", "--entitlements",
                    entitlements, extension], check=True)

write_bundle(app, "CalendarProviders", resources / "AppIcon.svg", "AppIcon", {
    "CFBundleDisplayName": "Calendar Providers",
    "CFBundleName": "Calendar Providers",
    "CFBundleIdentifier": host_id,
    "CFBundlePackageType": "APPL",
    "NSPrincipalClass": "NSApplication",
})
subprocess.run(["codesign", "--force", "--sign", "-", "--timestamp=none", app], check=True)
