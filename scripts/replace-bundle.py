"""Install a verified, same-volume app bundle atomically on macOS."""
import ctypes
import errno
import os
from pathlib import Path
import plistlib
import sys

source, target = map(Path, sys.argv[1:])
rename = ctypes.CDLL(None, use_errno=True).renamex_np
rename.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_uint]
paths = (os.fsencode(source), os.fsencode(target))

# RENAME_EXCL creates the destination only if the name is available.
if rename(*paths, 0x00000004) == 0:
    sys.exit(0)
error = ctypes.get_errno()
if error != errno.EEXIST:
    raise OSError(error, os.strerror(error), str(target))

def bundle_id(app):
    with (app / "Contents/Info.plist").open("rb") as info:
        return plistlib.load(info)["CFBundleIdentifier"]

if target.is_symlink() or bundle_id(target) != bundle_id(source):
    sys.exit(f"Another item occupies {target}")

# RENAME_SWAP leaves the previous bundle in the caller's staging directory.
if rename(*paths, 0x00000002) != 0:
    error = ctypes.get_errno()
    raise OSError(error, os.strerror(error), str(target))
