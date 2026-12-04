#!/usr/bin/env python3
"""Redraw every Mosix logo and app icon in a merged checkout.

    python3 brand.py --mosix DIR --out brand.json

Runs scripts/generate_brand_assets.py (the checkout's own copy, or this
repository's when the checkout has none) so icons or banners an upstream
release adds come out with the Mosix logo. Writes the list of files the
generator touched, which the branding guard accepts as Mosix artwork.
Needs Pillow and fontTools.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = "scripts/generate_brand_assets.py"


def tracked_changes(repo):
    out = subprocess.run(["git", "status", "--porcelain", "-z", "--untracked-files=all"],
                         cwd=repo, check=True, stdout=subprocess.PIPE).stdout.decode()
    return {entry[3:] for entry in out.split("\0") if entry}


def snapshot(repo, paths):
    data = {}
    for path in paths:
        full = os.path.join(repo, path)
        if os.path.isfile(full):
            with open(full, "rb") as fh:
                data[path] = fh.read()
    return data


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--mosix", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    repo = os.path.abspath(args.mosix)
    result = {"ran": False, "files": [], "note": ""}

    if not os.path.isdir(os.path.join(repo, "assets/brand/logo")):
        result["note"] = "no assets/brand/logo in this checkout; icons not redrawn"
    else:
        own = os.path.join(repo, SCRIPT)
        temp = None
        if not os.path.isfile(own):
            temp = os.path.join(repo, "scripts", "_mosix_brand_assets.py")
            shutil.copy(os.path.join(HERE, "..", "..", SCRIPT), temp)
        script = own if temp is None else temp
        listed = subprocess.run(["git", "ls-files", "-z"], cwd=repo, check=True,
                                stdout=subprocess.PIPE).stdout.decode().split("\0")
        before = snapshot(repo, [p for p in listed if p])
        res = subprocess.run([sys.executable, script], cwd=repo, text=True,
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if temp:
            os.remove(temp)
        result["ran"] = res.returncode == 0
        result["note"] = res.stdout[-2000:]
        if res.returncode == 0:
            touched = []
            for path in sorted(tracked_changes(repo) | set(before)):
                full = os.path.join(repo, path)
                if not os.path.isfile(full):
                    continue
                with open(full, "rb") as fh:
                    now = fh.read()
                if before.get(path) != now:
                    touched.append(path)
            result["files"] = touched
            # The generator also writes every icon it owns, changed or not.
            result["owned"] = [p for p in listed if p and p.startswith((
                "assets/brand/", "ios/Runner/Assets.xcassets/AppIcon.appiconset/",
                "macos/Runner/Assets.xcassets/AppIcon.appiconset/", "linux/packaging/icons/",
                "windows/runner/resources/app_icon.ico",
                "android/app/src/main/res/drawable-nodpi/tv_wordmark.png"))]
    with open(args.out, "w", encoding="utf-8") as fh:
        json.dump(result, fh, indent=2)
    print(f"brand: ran={result['ran']}, {len(result['files'])} file(s) redrawn")


if __name__ == "__main__":
    main()
