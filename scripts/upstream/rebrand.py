#!/usr/bin/env python3
"""Rename an upstream Mornye tree to Mosix: file paths and file contents.

Both sides of an upstream merge (the old and the new upstream version) go
through this same transform, so their differences line up with the Mosix
tree. Identifiers that Mosix deliberately keeps under the old name (see
docs/MOSIX.md, "Nama lama yang sengaja tidak diganti") are already in the
Mosix tree, and a three-way merge keeps them as long as upstream does not
change those lines. The sign-in scheme and the lyrics source are kept here.

Usage: python3 scripts/upstream/rebrand.py SOURCE_DIR TARGET_DIR
"""

from __future__ import annotations

import os
import re
import shutil
import sys

# Order matters: the most specific names first.
CONTENT = [
    # The Android release certificate: Mosix signs with its own key. The colon
    # form is split over two lines in scripts/apk_signing.py.
    ("b23dfbb115ef3a8e10028f72a1f891ef0038d6ee93e8f4d905da04cca99d7316",
     "f4009db018021cbed8a2c0cc7085de43166965f64736df19a2c9e6382a535a0c"),
    ("B2:3D:FB:B1:15:EF:3A:8E:10:02:8F:72:A1:F8:91:EF",
     "F4:00:9D:B0:18:02:1C:BE:D8:A2:C0:CC:70:85:DE:43"),
    ("00:38:D6:EE:93:E8:F4:D9:05:DA:04:CC:A9:9D:73:16",
     "16:69:65:F6:47:36:DF:19:A2:C9:E6:38:2A:53:5A:0C"),
    (r"com\.zarz\.mornye", "com.zuancrisp.mosix"),
    (r"com/zarz/mornye", "com/zuancrisp/mosix"),
    (r"com_zarz_mornye", "com_zuancrisp_mosix"),
    # The store is served from this repository's extension-store folder.
    (
        r"raw\.githubusercontent\.com/mornyeapp/Mornye-Extension/(?:refs/heads/)?main/",
        "raw.githubusercontent.com/ZuanCrisp/Mosix-Music-Player/main/extension-store/",
    ),
    (r"mornyeapp/Mornye-Extension", "ZuanCrisp/Mosix-Music-Player"),
    (r"mornyeapp/Mornye-Desktop", "ZuanCrisp/Mosix-Music-Player"),
    (r"mornyeapp/Mornye", "ZuanCrisp/Mosix-Music-Player"),
    (r"mornyeapp", "ZuanCrisp"),
    # Some names stay as they are, also in new upstream code: the sign-in
    # address, headers and signature texts that the servers know, a text whose
    # hash the tests know, and the id
    # of a lyrics source that saved settings and the backend share.
    (r"MORNYE(?!-V\d-|-DEVICE-)", "MOSIX"),
    (r"(?<![Xx]-)Mornye", "Mosix"),
    (r"(?<![Xx]-)mornye(?!://|_lyrics\b|-device-catalog\b|-download-action-|-link-compare-)"
     r"(?<!callbackScheme = 'mornye)(?<!'callback_scheme': 'mornye)", "mosix"),
]
_CONTENT = [(re.compile(pattern), replacement) for pattern, replacement in CONTENT]


def rebrand_path(path: str) -> str:
    for old, new in (
        ("com/zarz/mornye", "com/zuancrisp/mosix"),
        ("com.zarz.mornye", "com.zuancrisp.mosix"),
        ("com_zarz_mornye", "com_zuancrisp_mosix"),
    ):
        path = path.replace(old, new)
    path = re.sub(r"com/zarz(?=/|$)", "com/zuancrisp", path)
    return path.replace("mornye", "mosix").replace("Mornye", "Mosix").replace("MORNYE", "MOSIX")


def rebrand_text(text: str) -> str:
    for pattern, replacement in _CONTENT:
        text = pattern.sub(replacement, text)
    return text


def _is_text(data: bytes) -> bool:
    if b"\0" in data[:8192]:
        return False
    try:
        data.decode("utf-8")
    except UnicodeDecodeError:
        return False
    return True


def rebrand_tree(source: str, target: str) -> None:
    for directory, subdirectories, files in os.walk(source):
        if ".git" in subdirectories:
            subdirectories.remove(".git")
        for name in files:
            source_path = os.path.join(directory, name)
            relative = os.path.relpath(source_path, source)
            target_path = os.path.join(target, rebrand_path(relative))
            os.makedirs(os.path.dirname(target_path), exist_ok=True)
            if os.path.islink(source_path):
                os.symlink(rebrand_path(os.readlink(source_path)), target_path)
                continue
            with open(source_path, "rb") as handle:
                data = handle.read()
            if _is_text(data):
                data = rebrand_text(data.decode("utf-8")).encode("utf-8")
            with open(target_path, "wb") as handle:
                handle.write(data)
            shutil.copymode(source_path, target_path)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    rebrand_tree(sys.argv[1], sys.argv[2])
