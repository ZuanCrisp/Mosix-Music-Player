#!/usr/bin/env python3
"""Bring a new upstream Mornye version into Mosix.

    python3 scripts/upstream/merge_upstream.py app v5.5.2
    python3 scripts/upstream/merge_upstream.py extension main

--summary FILE also writes what happened as JSON, for the pull request.

"app" is the player (github.com/mornyeapp/Mornye, a release tag),
"extension" is the extension store (github.com/mornyeapp/Mornye-Extension, a
branch or commit, merged into extension-store/).

What it does, without touching git history:
  1. Downloads the upstream version Mosix is based on (scripts/upstream/
     upstream.json) and the new one.
  2. Renames both to Mosix with rebrand.py.
  3. Merges three ways in a temporary repository: base = old upstream,
     ours = this Mosix checkout, theirs = new upstream. Mosix changes and
     upstream changes are combined; where both changed the same lines the file
     gets conflict markers (<<<<<<< ======= >>>>>>>).
  4. Writes the result into this checkout, stages it (also files upstream
     tracks that this repository's .gitignore would skip) and records the new
     upstream version in upstream.json.

Afterwards: resolve the conflicts it lists, check, test, commit. See
scripts/upstream/README.md. Needs git and Python 3.9+, and a clean checkout.
"""

from __future__ import annotations

import fnmatch
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from rebrand import rebrand_text, rebrand_tree  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
STATE = os.path.join(HERE, "upstream.json")


def run(*args: str, cwd: str | None = None, check: bool = True) -> str:
    result = subprocess.run(args, cwd=cwd, capture_output=True, text=True)
    if check and result.returncode != 0:
        sys.exit(f"command failed: {' '.join(args)}\n{result.stdout}{result.stderr}")
    return result.stdout


def export(repository: str, ref: str, target: str, prefix: str = "") -> None:
    """Every file git tracks at ref (ignored-but-tracked ones included)."""
    os.makedirs(target, exist_ok=True)
    tree = f"{ref}:{prefix}" if prefix else ref
    archive = os.path.join(target, "..", os.path.basename(target) + ".tar")
    run("git", "archive", "--format=tar", "-o", archive, tree, cwd=repository)
    run("tar", "-xf", archive, "-C", target)
    os.remove(archive)


def format_tree(tree: str) -> None:
    """Format a renamed upstream tree the way this repository is formatted.

    The new names are shorter, so many lines wrap differently. Without this
    every such line that upstream also changed would be a conflict.
    """
    pubspec = os.path.join(tree, "pubspec.yaml")
    if os.path.isfile(pubspec):
        folders = [name for name in ("lib", "test", "integration_test") if os.path.isdir(os.path.join(tree, name))]
        with open(pubspec, encoding="utf-8") as handle:
            sdk = re.search(r"^  sdk: \D*(\d+\.\d+)", handle.read(), re.M)
        if shutil.which("dart"):
            version = ["--language-version", sdk[1]] if sdk else []
            run("dart", "format", *version, *folders, cwd=tree, check=False)
        else:
            print("dart is not installed: expect conflicts that are only formatting.")
    rust = os.path.join(tree, "rust_backend")
    if os.path.isdir(rust):
        if shutil.which("cargo"):
            run("cargo", "fmt", "--all", cwd=rust, check=False)
        else:
            print("cargo is not installed: expect conflicts that are only formatting.")


def drop_min_app_version(tree: str) -> None:
    """Mosix extensions set no minimum app version. Upstream raises it with
    nearly every update, which would be a conflict each time."""
    for current, _, files in os.walk(tree):
        for name in files:
            path = os.path.join(current, name)
            if name != "manifest.json" and not name.endswith(".test.cjs"):
                continue
            with open(path, encoding="utf-8") as handle:
                text = handle.read()
            if name == "manifest.json":
                changed = re.sub(r'\n[ \t]*"minAppVersion"[ \t]*:[^\n]*,(?=[ \t]*\n)', "", text)
                changed = re.sub(r',\s*"minAppVersion"[ \t]*:[ \t]*"[^"]*"', "", changed)
            else:
                changed = re.sub(r"(\bminAppVersion, )(['\"])[^'\"]*\2", r"\1undefined", text)
            if changed != text:
                with open(path, "w", encoding="utf-8") as handle:
                    handle.write(changed)


def original_paths(tree: str, known: list[str]) -> list[str]:
    """The "original" list, with extensions that newly need to be on it.

    A manifest with sharedDeviceVerification means the server compares the
    package with what upstream published."""
    sources = os.path.join(tree, "sources")
    paths = list(known)
    if not os.path.isdir(sources):
        return paths
    with open(os.path.join(tree, "registry.json"), encoding="utf-8") as handle:
        packages = {entry["id"]: entry["download_url"].rsplit("/", 1)[-1] for entry in json.load(handle)["extensions"]}
    for name in sorted(os.listdir(sources)):
        manifest = os.path.join(sources, name, "manifest.json")
        if f"sources/{name}/" in paths or not os.path.isfile(manifest):
            continue
        with open(manifest, encoding="utf-8") as handle:
            data = json.load(handle)
        if (data.get("signedSession") or {}).get("sharedDeviceVerification") and data["name"] in packages:
            paths += [f"sources/{name}/", f"extensions/{packages[data['name']]}", f"tests/{name.split('-')[0]}*.test.cjs"]
    return paths


def merge_registry(base: dict, theirs: dict, ours: dict) -> dict:
    """The store list of Mosix with what upstream changed in its own.

    Both lists change with every update, so a line merge always conflicts and
    a new extension would be lost. What Mosix worded differently stays.
    Versions and hashes of the packages built here follow from build_packages.
    """
    before = {entry["id"]: entry for entry in base["extensions"]}
    after = {entry["id"]: entry for entry in theirs["extensions"]}
    result = []
    for entry in ours["extensions"]:
        name = entry["id"]
        if name in before and name not in after:
            continue  # upstream took it out of the store
        old, new = before.get(name, {}), after.get(name, {})
        for key in new:
            if new[key] != old.get(key) and entry.get(key) == old.get(key):
                entry[key] = new[key]
        result.append(entry)
    known = {entry["id"] for entry in ours["extensions"]}
    result += [entry for name, entry in after.items() if name not in known and name not in before]
    for entry in result:
        entry.pop("min_app_version", None)
    return {**ours, "extensions": result}


def read_json(*path: str) -> dict:
    with open(os.path.join(*path), encoding="utf-8") as handle:
        return json.load(handle)


def replace_tree(repository: str, source: str) -> None:
    for name in os.listdir(repository):
        if name != ".git":
            path = os.path.join(repository, name)
            shutil.rmtree(path) if os.path.isdir(path) and not os.path.islink(path) else os.remove(path)
    shutil.copytree(source, repository, dirs_exist_ok=True, symlinks=True)


def commit_all(repository: str, message: str) -> None:
    # Git skips files whose size and times look the same, and the trees here are
    # written within the same second: 1.0.16 -> 1.0.17 would silently be lost.
    # Without its index git reads every file.
    index = os.path.join(repository, ".git", "index")
    if os.path.exists(index):
        os.remove(index)
    run("git", "add", "-A", "-f", ".", cwd=repository)
    run("git", "commit", "-q", "--allow-empty", "-m", message, cwd=repository)


def files_under(directory: str) -> set[str]:
    found = set()
    for current, subdirectories, files in os.walk(directory):
        if ".git" in subdirectories:
            subdirectories.remove(".git")
        for name in files:
            found.add(os.path.relpath(os.path.join(current, name), directory))
    return found


def main() -> None:
    args = sys.argv[1:]
    summary = None
    if "--summary" in args[:-1]:
        at = args.index("--summary")
        summary = os.path.abspath(args[at + 1])
        del args[at:at + 2]
    if len(args) != 2 or args[0] not in ("app", "extension"):
        sys.exit(__doc__)
    part, new_ref = args
    with open(STATE, encoding="utf-8") as handle:
        state = json.load(handle)
    config = state[part]
    prefix = config.get("prefix", "")
    old_ref = config["ref"]
    problems: list[str] = []

    if run("git", "status", "--porcelain", "--untracked-files=no", cwd=ROOT).strip():
        sys.exit("The checkout has uncommitted changes. Commit or stash them first.")

    work = tempfile.mkdtemp(prefix="mosix-upstream-")
    try:
        print(f"Downloading {config['repository']} ...")
        upstream = os.path.join(work, "upstream")
        run("git", "clone", "-q", "--filter=blob:none", "--no-checkout", config["repository"], upstream)
        run("git", "fetch", "-q", "--tags", "origin", cwd=upstream)
        for ref in (old_ref, new_ref):
            run("git", "rev-parse", "--verify", "-q", f"{ref}^{{commit}}", cwd=upstream)
        new_commit = run("git", "rev-parse", f"{new_ref}^{{commit}}", cwd=upstream).strip()
        old_commit = run("git", "rev-parse", f"{old_ref}^{{commit}}", cwd=upstream).strip()
        # A tag can be moved to another commit later. What was merged is what counts.
        pinned = config.get("commit")
        if pinned and pinned != old_commit:
            run("git", "fetch", "-q", "origin", pinned, cwd=upstream, check=False)
            if run("git", "rev-parse", "--verify", "-q", f"{pinned}^{{commit}}", cwd=upstream, check=False).strip():
                print(f"{old_ref} was moved upstream; using the commit Mosix was merged from.")
                old_commit = pinned
        if old_commit == new_commit:
            print(f"Mosix already has {part} {old_ref}; nothing to merge.")
            return

        print(f"Renaming {old_ref} and {new_ref} to Mosix ...")
        trees = {}
        for name, ref in (("base", old_commit), ("theirs", new_commit)):
            raw = os.path.join(work, f"{name}-raw")
            export(upstream, ref, raw)
            trees[name] = os.path.join(work, name)
            rebrand_tree(raw, trees[name])
            format_tree(trees[name])
            if part == "extension":
                drop_min_app_version(trees[name])
        trees["ours"] = os.path.join(work, "ours")
        export(ROOT, "HEAD", trees["ours"], prefix)
        if part == "app":
            # The extension store has its own upstream.
            shutil.rmtree(os.path.join(trees["ours"], "extension-store"), ignore_errors=True)

        print("Merging ...")
        merge = os.path.join(work, "merge")
        os.makedirs(merge)
        run("git", "init", "-q", "-b", "base", cwd=merge)
        run("git", "config", "user.email", "mosix@localhost", cwd=merge)
        run("git", "config", "user.name", "Mosix upstream merge", cwd=merge)
        run("git", "config", "core.autocrlf", "false", cwd=merge)
        run("git", "config", "merge.renames", "true", cwd=merge)
        replace_tree(merge, trees["base"])
        commit_all(merge, f"upstream {old_ref}")
        run("git", "checkout", "-q", "-b", "theirs", cwd=merge)
        replace_tree(merge, trees["theirs"])
        commit_all(merge, f"upstream {new_ref}")
        run("git", "checkout", "-q", "-b", "ours", "base", cwd=merge)
        replace_tree(merge, trees["ours"])
        commit_all(merge, "mosix")
        run("git", "merge", "-q", "--no-edit", "theirs", cwd=merge, check=False)
        conflicts = sorted(
            line[3:]
            for line in run("git", "status", "--porcelain", cwd=merge).splitlines()
            if line[:2] in ("UU", "AA", "DU", "UD", "AU", "UA", "DD")
        )

        # Per-part rules from upstream.json (paths relative to the part):
        #   keep_deleted: files Mosix removed stay removed, even if upstream
        #                 changed them.
        #   original:     see below.
        #   ours:         generated files keep the Mosix side when both sides
        #                 changed; the "after" command regenerates them from
        #                 the merged sources.
        def matches(path: str, patterns: list[str]) -> bool:
            return any(fnmatch.fnmatch(path, pattern) or path.startswith(pattern.rstrip("/") + "/")
                       for pattern in patterns)

        ours_files = files_under(trees["ours"])
        for path in sorted(files_under(merge)):
            if path not in ours_files and matches(path, config.get("keep_deleted", [])):
                run("git", "rm", "-q", "-f", "--cached", "--ignore-unmatch", "--", path, cwd=merge)
                os.remove(os.path.join(merge, path))
        generated = [path for path in conflicts
                     if path in ours_files and matches(path, config.get("ours", []))]
        for path in generated:
            run("git", "checkout", "-q", "--ours", "--", path, cwd=merge)
        # "original": files taken from upstream exactly as they are, without
        # the new name. The server behind these extensions only accepts the
        # packages upstream published, byte for byte.
        published = os.path.join(work, "theirs-raw")
        originals = []
        if "original" in config:
            originals = config["original"] = original_paths(published, config["original"])
        for path in sorted(files_under(published) | files_under(merge)):
            if not matches(path, originals):
                continue
            source, target = os.path.join(published, path), os.path.join(merge, path)
            if os.path.lexists(target):
                os.remove(target)
            if os.path.lexists(source):
                os.makedirs(os.path.dirname(target), exist_ok=True)
                shutil.copy2(source, target, follow_symlinks=False)
        conflicts = [path for path in conflicts
                     if path not in generated and not matches(path, originals) and os.path.lexists(os.path.join(merge, path))]

        if part == "extension":
            registry = merge_registry(*(read_json(trees[name], "registry.json") for name in ("base", "theirs", "ours")))
            with open(os.path.join(merge, "registry.json"), "w", encoding="utf-8") as handle:
                handle.write(json.dumps(registry, indent=2, ensure_ascii=False) + "\n")

        print("Writing the result into the checkout ...")
        destination = os.path.join(ROOT, prefix) if prefix else ROOT
        before = files_under(trees["ours"])
        after = files_under(merge)
        for removed in sorted(before - after):
            path = os.path.join(destination, removed)
            os.remove(path)
            parent = os.path.dirname(path)
            while parent != destination and not os.listdir(parent):
                os.rmdir(parent)
                parent = os.path.dirname(parent)
        for relative in sorted(after):
            source = os.path.join(merge, relative)
            target = os.path.join(destination, relative)
            os.makedirs(os.path.dirname(target), exist_ok=True)
            if os.path.lexists(target):
                os.remove(target)
            # Not copy2: a file with a new time is one git looks at again.
            shutil.copy(source, target, follow_symlinks=False)

        config["ref"] = new_ref
        if "commit" in config:
            config["commit"] = new_commit
        with open(STATE, "w", encoding="utf-8") as handle:
            json.dump(state, handle, indent=2)
            handle.write("\n")

        if config.get("after"):
            if conflicts:
                # Generated files cannot be rebuilt from sources that still
                # carry conflict markers.
                print(f"Skipped {config['after']}: run it after resolving the conflicts.")
            else:
                print(f"Running {config['after']} ...")
                built = subprocess.run(config["after"], shell=True, cwd=destination, capture_output=True, text=True)
                print(built.stdout + built.stderr)
                if built.returncode != 0:
                    # Still worth a pull request: it shows what is missing.
                    reason = (built.stderr.strip() or built.stdout.strip() or "no message").splitlines()[-1]
                    problems.append(f"`{config['after']}` failed: {reason}")

        run("git", "add", "-A", cwd=ROOT)
        # Upstream tracks a few files this repository's .gitignore skips.
        candidates = [
            os.path.join(prefix, relative) if prefix else relative
            for relative in sorted(files_under(trees["theirs"]) & after)
        ]
        ignored = subprocess.run(
            ["git", "check-ignore", "--no-index", "--stdin"],
            cwd=ROOT, input="\n".join(candidates), capture_output=True, text=True,
        ).stdout
        forced = [path for path in ignored.splitlines() if path]
        for start in range(0, len(forced), 200):
            run("git", "add", "-f", "--", *forced[start:start + 200], cwd=ROOT)

        changed = run("git", "diff", "--cached", "--name-only", cwd=ROOT).splitlines()
        if summary:
            subjects = run("git", "log", "--no-merges", "--format=%s", f"{old_commit}..{new_commit}",
                           cwd=upstream).splitlines()
            with open(summary, "w", encoding="utf-8") as handle:
                json.dump({
                    "part": part,
                    "old_ref": old_ref,
                    "new_ref": new_ref,
                    "changed": len(changed),
                    "conflicts": [os.path.join(prefix, path) if prefix else path for path in conflicts],
                    "problems": problems,
                    "subjects": [rebrand_text(subject) for subject in subjects],
                }, handle)
        print()
        print(f"{part}: {old_ref} -> {new_ref}. {len(changed)} files changed and staged.")
        for problem in problems:
            print(f"Problem: {problem}")
        if conflicts:
            print(f"{len(conflicts)} files need a decision (search for <<<<<<<):")
            for path in conflicts:
                print("  " + (os.path.join(prefix, path) if prefix else path))
        else:
            print("No conflicts.")
        print("Next: resolve conflicts, then follow scripts/upstream/README.md (check, test, commit).")
    finally:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    main()
