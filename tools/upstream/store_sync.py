#!/usr/bin/env python3
"""Bring the upstream extension store into extension-store/ with Mosix names.

    python3 store_sync.py --mosix DIR --upstream DIR --out store.json

Copies sources, tests, icons and other files from the upstream extension
repository, renamed for Mosix, keeps the Mosix README, NOTICE, build script
and registry, removes minimum app versions from manifests, then rebuilds every
package and the registry with extension-store/scripts/build_packages.py.
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys

KEEP = {
    "README.md", "NOTICE", "LICENSE", "COPYING", "registry.json", "host_app_version.txt",
    "scripts/build_packages.py",
}
SKIP = {
    "registry-python.json", "registry-unified.json", "scripts/build_unified_registry.py",
    "extensions/utilities.sflx", "extensions/spotify-web.spotiflac-ext",
    "extensions/ytmusic-spotiflac.spotiflac-ext", "scripts/check_k_music_live.cjs",
}
RAW_OLD = "https://raw.githubusercontent.com/mornyeapp/Mornye-Extension/main/"
RAW_NEW = "https://raw.githubusercontent.com/ZuanCrisp/Mosix-Music-Player/main/extension-store/"
SUBS = [
    (RAW_OLD, RAW_NEW),
    ("https://github.com/mornyeapp/Mornye-Extension",
     "https://github.com/ZuanCrisp/Mosix-Music-Player/tree/main/extension-store"),
    ("https://github.com/zarzet/SpotiFLAC-Mobile", "https://github.com/ZuanCrisp/Mosix-Music-Player"),
    ("https://github.com/zarzet/SpotiFLAC-Extension", "https://github.com/ZuanCrisp/Mosix-Music-Player"),
    ("https://github.com/mornyeapp/Mornye", "https://github.com/ZuanCrisp/Mosix-Music-Player"),
    ('"SpotiFLAC-Mobile"', '"Mosix"'),
    ("MORNYE", "MOSIX"), ("Mornye", "Mosix"), ("mornye", "mosix"),
]


def is_text(data):
    if b"\0" in data[:8192]:
        return False
    try:
        data.decode("utf-8")
        return True
    except UnicodeDecodeError:
        return False


def keep_dates(path, old):
    """Keep updated_at for extensions whose entry did not otherwise change."""
    with open(path, encoding="utf-8") as fh:
        text = fh.read()
    data = json.loads(text)
    entries = data.get("extensions", [])
    spots = list(re.finditer(r'"updated_at":\s*"([^"]*)"', text))
    top = None
    if "updated_at" in data and len(spots) == len(entries) + 1:
        top, spots = spots[0], spots[1:]
    if len(spots) != len(entries):
        return
    before = {e.get("id"): e for e in old.get("extensions", [])}
    out, last = [], 0
    all_same = True
    if top is not None:
        out.append(text[:top.start()])
        out.append("\0TOP\0")
        last = top.end()
    for entry, spot in zip(entries, spots):
        prev = before.get(entry.get("id"))
        date = spot.group(1)
        if prev and "updated_at" in prev:
            same = {k: v for k, v in entry.items() if k != "updated_at"} == \
                {k: v for k, v in prev.items() if k != "updated_at"}
            if same:
                date = prev["updated_at"]
            else:
                all_same = False
        else:
            all_same = False
        out.append(text[last:spot.start()])
        out.append(f'"updated_at": "{date}"')
        last = spot.end()
    out.append(text[last:])
    result = "".join(out)
    if top is not None:
        date = old.get("updated_at") if all_same and old.get("updated_at") else top.group(1)
        result = result.replace("\0TOP\0", f'"updated_at": "{date}"', 1)
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(result)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--mosix", required=True)
    ap.add_argument("--upstream", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    store = os.path.join(args.mosix, "extension-store")
    result = {"ran": False, "commit": "", "changed": [], "error": ""}
    if not os.path.isdir(store):
        result["error"] = "this checkout has no extension-store folder; skipped"
        json.dump(result, open(args.out, "w"), indent=2)
        print(result["error"])
        return

    result["commit"] = subprocess.run(["git", "-C", args.upstream, "rev-parse", "--short", "HEAD"],
                                      text=True, stdout=subprocess.PIPE).stdout.strip()
    for d, dirs, files in os.walk(args.upstream):
        dirs[:] = [x for x in dirs if x != ".git"]
        rel_d = os.path.relpath(d, args.upstream)
        if rel_d.startswith(".github"):
            continue
        for name in files:
            rel = os.path.normpath(os.path.join(rel_d, name)).replace(os.sep, "/")
            if rel in SKIP or rel in KEEP or rel.startswith("tests/python") or \
                    (rel.startswith("tests/") and rel.endswith(".py")):
                continue
            with open(os.path.join(d, name), "rb") as fh:
                data = fh.read()
            if not rel.endswith(".sflx") and is_text(data):
                text = data.decode("utf-8")
                for a, b in SUBS:
                    text = text.replace(a, b)
                if re.fullmatch(r"sources/[^/]+/manifest\.json", rel):
                    text = re.sub(r'\n\s*"minAppVersion":\s*"[^"]*",', "", text)
                    text = re.sub(r',\n\s*"minAppVersion":\s*"[^"]*"(?=\n)', "", text)
                if rel.startswith("tests/"):
                    text = re.sub(r"(manifest\.minAppVersion,\s*)'[^']*'", r"\1undefined", text)
                data = text.encode("utf-8")
            rel = rel.replace("mornye", "mosix").replace("Mornye", "Mosix")
            dst = os.path.join(store, rel)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            with open(dst, "wb") as fh:
                fh.write(data)

    pubspec = open(os.path.join(args.mosix, "pubspec.yaml"), encoding="utf-8").read()
    m = re.search(r"^version:\s*(\d+\.\d+\.\d+)", pubspec, re.M)
    if m:
        with open(os.path.join(store, "host_app_version.txt"), "w") as fh:
            fh.write(m.group(1) + "\n")

    registry_path = os.path.join(store, "registry.json")
    with open(registry_path, encoding="utf-8") as fh:
        old_registry = json.load(fh)
    build = subprocess.run([sys.executable, "scripts/build_packages.py"], cwd=store, text=True,
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if build.returncode != 0:
        result["error"] = "build_packages.py failed:\n" + build.stdout[-3000:]
    else:
        result["ran"] = True
        keep_dates(registry_path, old_registry)
    status = subprocess.run(["git", "status", "--porcelain", "--", "extension-store"],
                            cwd=args.mosix, text=True, stdout=subprocess.PIPE).stdout
    result["changed"] = [line[3:] for line in status.splitlines()]
    json.dump(result, open(args.out, "w"), indent=2)
    print(f"store: ran={result['ran']}, {len(result['changed'])} file(s) changed {result['error']}")


if __name__ == "__main__":
    main()
