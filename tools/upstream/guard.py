#!/usr/bin/env python3
"""Branding guard: look at what a merge adds to a Mosix checkout.

    python3 guard.py --mosix DIR --out guard.json [--since REF]

Compares the staged tree (or REF..HEAD with --since) with the Mosix tree from
before the merge and reports:

- block: new lines with upstream names (mornye, zarz) outside the allowed
  compatibility names, new file names with them, removed Mosix features that
  came back, leftover conflict markers, and new images in icon or brand
  folders. Any block stops an automatic release.
- warn: other new images, worth a look.
"""
import argparse
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sync import glob_match  # noqa: E402

IMAGE = re.compile(r"\.(png|jpe?g|webp|gif|svg|ico|icns|bmp)$", re.I)
MARKER = re.compile(r"^(<<<<<<< |>>>>>>> |\|\|\|\|\|\|\| )")


def git(repo, *args):
    return subprocess.run(["git", *args], cwd=repo, check=True, text=True,
                          stdout=subprocess.PIPE, errors="replace").stdout


def file_at(repo, spec):
    res = subprocess.run(["git", "show", spec], cwd=repo, stdout=subprocess.PIPE,
                         stderr=subprocess.DEVNULL)
    if res.returncode != 0:
        return ""
    return res.stdout.decode("utf-8", "replace")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--mosix", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--since", help="compare REF..HEAD instead of the staged tree")
    ap.add_argument("--brand", help="brand.json from brand.py: images it drew are Mosix's")
    args = ap.parse_args()
    redrawn = set()
    if args.brand and os.path.exists(args.brand):
        with open(args.brand, encoding="utf-8") as fh:
            data = json.load(fh)
        redrawn = set(data.get("files", [])) | set(data.get("owned", []))

    with open(os.path.join(HERE, "policy.json"), encoding="utf-8") as fh:
        guard = json.load(fh)["guard"]
    words = [w.lower() for w in guard["brand_words"]]
    allow = [a.lower() for a in guard["brand_allow_lines"]]
    feature_rules = guard["removed_features"]["rules"]
    image_globs = guard["brand_image_globs"]

    repo = args.mosix
    if args.since:
        rng, old, new = [args.since, "HEAD"], args.since, "HEAD"
    else:
        rng, old, new = ["--cached", "HEAD"], "HEAD", ""
    block, warn = [], []

    status = git(repo, "diff", "--name-status", "-M", *rng)
    changed = []
    for line in status.splitlines():
        parts = line.split("\t")
        kind, path = parts[0], parts[-1]
        changed.append((kind, path))
        lower = path.lower()
        if kind[0] in "AR" and any(w in lower for w in words):
            block.append(f"new file name with an upstream name: {path}")
        if kind[0] in "AR" and IMAGE.search(path):
            if path in redrawn:
                warn.append(f"new image redrawn with the Mosix logo: {path}")
            elif any(glob_match(path, g) for g in image_globs):
                block.append(f"new image in an icon or brand folder, check it is not an upstream logo: {path}")
            else:
                warn.append(f"new image: {path}")

    diff = git(repo, "diff", "-U0", "--no-color", "-M", *rng)
    current = None
    for line in diff.splitlines():
        if line.startswith("+++ "):
            current = line[6:] if line.startswith("+++ b/") else None
            continue
        if not current or not line.startswith("+") or line.startswith("+++"):
            continue
        added = line[1:]
        if MARKER.match(added):
            block.append(f"conflict marker left in {current}")
            continue
        low = added.lower()
        if any(w in low for w in words):
            cleaned = low
            for a in allow:
                cleaned = cleaned.replace(a, "")
            if any(w in cleaned for w in words):
                block.append(f"upstream name in {current}: {added.strip()[:160]}")

    for kind, path in changed:
        words_here = [w for w, g in feature_rules if glob_match(path, g)]
        if kind[0] == "D" or not words_here:
            continue
        before = file_at(repo, f"{old}:{path}")
        after = file_at(repo, f"{new}:{path}") if new else file_at(repo, f":{path}")
        for word in words_here:
            if after.count(word) > before.count(word):
                block.append(f"removed Mosix feature came back in {path}: {word}")

    # Keep the list readable.
    def uniq(items):
        seen, out = set(), []
        for item in items:
            if item not in seen:
                seen.add(item)
                out.append(item)
        return out

    result = {"block": uniq(block)[:200], "warn": uniq(warn)[:200]}
    with open(args.out, "w", encoding="utf-8") as fh:
        json.dump(result, fh, indent=2)
    print(f"guard: {len(result['block'])} blocking, {len(result['warn'])} warnings")
    for item in result["block"][:50]:
        print(f"  BLOCK {item}")


if __name__ == "__main__":
    main()
