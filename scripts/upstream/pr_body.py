#!/usr/bin/env python3
"""Write the title and the description of an upstream update's pull request.

    python3 scripts/upstream/pr_body.py SUMMARY BRAND OLD_ROOT TITLE BODY

SUMMARY is written by merge_upstream.py --summary, BRAND by check_brand.py
--json, OLD_ROOT is a checkout from before the merge. TITLE and BODY are the
files to write. Used by .github/workflows/upstream.yml.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
# GitHub takes 65536 characters.
LIMIT = 60000
# Things upstream has and Mosix does not offer.
NOT_IN_MOSIX = re.compile(r"support development|donat|ko-fi|telegram", re.I)
SUBJECT = re.compile(r"^(?P<type>\w+)(?:\((?P<scope>[^)]*)\))?!?: (?P<text>.+)$")


def quiet(text: str) -> str:
    """Upstream's thanks and issue numbers, without notifying people or
    linking to unrelated pull requests here."""
    text = re.sub(r"(?<![\w`/])@(?=[A-Za-z0-9])", "", text)
    return re.sub(r"\s*\((?:#\d+(?:,\s*)?)+\)|(?<!\w)#(?=\d)", "", text)


def version(text: str) -> tuple[int, ...]:
    return tuple(int(part) for part in re.findall(r"\d+", text)[:3])


def changelog(text: str, old: str, new: str) -> dict[str, list[str]]:
    """The notes of the versions after [old] up to [new], by heading."""
    sections: dict[str, list[str]] = {}
    wanted, heading = False, ""
    for line in text.splitlines():
        if release := re.match(r"## \[(\d+\.\d+\.\d+)\]", line):
            wanted = version(old) < version(release[1]) <= version(new)
        elif line.startswith("## "):
            wanted = False
        elif wanted and line.startswith("### "):
            heading = line[4:].strip()
        elif wanted and line.startswith("- "):
            if not NOT_IN_MOSIX.search(line) and line not in sections.setdefault(heading, []):
                sections[heading].append(line)
    return {name: items for name, items in sections.items() if items}


def shorten(item: str) -> str:
    """A note's title and its first sentence."""
    match = re.match(r"(- \*\*.+?\*\*:? ?)(.*)", item)
    lead, rest = (match[1], match[2]) if match else ("- ", item[2:])
    return lead + re.split(r"(?<=[.!?])\s", rest, maxsplit=1)[0]


def commits(subjects: list[str]) -> dict[str, list[str]]:
    """Commit subjects by kind, for a part without a changelog."""
    names = {"feat": "Added", "perf": "Improved", "fix": "Fixed"}
    sections: dict[str, list[str]] = {"Added": [], "Improved": [], "Fixed": [], "Other": []}
    for subject in subjects:
        match = SUBJECT.match(subject)
        if not match:
            sections["Other"].append(f"- {subject}")
            continue
        text = match["text"][0].upper() + match["text"][1:]
        scope = f"**{match['scope']}**: " if match["scope"] else ""
        sections[names.get(match["type"], "Other")].append(f"- {scope}{text}")
    return {name: list(dict.fromkeys(items)) for name, items in sections.items() if items}


def extensions(root: Path) -> dict[str, tuple[str, str]]:
    found = {}
    for path in (root / "extension-store/sources").glob("*/manifest.json"):
        try:
            manifest = json.loads(path.read_text(encoding="utf-8"))
        except ValueError:  # still has conflict markers
            continue
        found[path.parent.name] = (manifest.get("displayName") or path.parent.name, manifest["version"])
    return found


def extension_table(old: Path, new: Path) -> list[str]:
    before, after = extensions(old), extensions(new)
    rows = []
    for name in sorted(before.keys() | after.keys()):
        was, now = before.get(name), after.get(name)
        if was and now and was[1] == now[1]:
            continue
        label = (now or was)[0]
        rows.append(f"| {label} | {was[1] if was else 'new'} | {now[1] if now else 'see conflicts'} |")
    return ["| Extension | Before | After |", "|---|---|---|", *rows] if rows else []


def render(summary: dict, brand: dict[str, list[str]], old: Path, new: Path) -> tuple[str, str]:
    app = summary["part"] == "app"
    before, after = summary["old_ref"], summary["new_ref"]
    conflicts = summary["conflicts"]
    broken = {rule: problems for rule, problems in brand.items() if problems}
    if app:
        title = f"Update Mosix to {after.lstrip('v')}"
        notes = changelog((new / "CHANGELOG.md").read_text(encoding="utf-8"), before, after)
    else:
        title = f"Update the extension store ({after[:7]})"
        notes = commits(summary["subjects"])

    head = ["## Summary", ""]
    if app:
        head.append(f"Brings Mosix from **{before.lstrip('v')}** to **{after.lstrip('v')}**. "
                    f"{summary['changed']} files changed.")
    else:
        head.append("Updates the extensions that Mosix offers in its store. "
                    f"{summary['changed']} files changed.")
    head += ["", "Nothing reaches `main` until you merge this pull request.", ""]
    if conflicts:
        head.append(f"> [!WARNING]\n> **Do not merge yet.** {len(conflicts)} files need a decision, listed below.")
    elif broken:
        head.append("> [!WARNING]\n> **Do not merge yet.** The merge broke a Mosix rule, see *Mosix checks*.")
    else:
        head.append("> [!NOTE]\n> No conflicts and all Mosix checks passed. "
                    "Merge when the checks at the bottom of the page are green.")

    table = [] if app else extension_table(old, new)
    if table:
        head += ["", "## Extension versions", "", *table]

    tail = ["", "## Mosix checks", ""]
    for rule, problems in brand.items():
        tail.append(f"- {'❌' if problems else '✅'} {rule}")
        tail += [f"  - {problem}" for problem in problems[:10]]
    if conflicts:
        tail += ["", "## Files that need a decision", "",
                 "Both Mosix and upstream changed these. In a file, the part after `<<<<<<<` is "
                 "Mosix and the part after `=======` is upstream. Binary files hold the Mosix version.", ""]
        tail += [f"- `{path}`" for path in conflicts]
    tail += ["", "## After merging", ""]
    if app:
        tail.append(f"Run **Actions → Release** with version `{after}`, desktop and mobile.")
    else:
        tail.append("No release is needed. Mosix offers the new extension versions from `main` by itself.")
    tail += ["", "Guide: `scripts/upstream/README.md`"]

    def body(items: dict[str, list[str]]) -> str:
        lines = ["", "## What changed", ""]
        for heading, entries in items.items():
            lines += [f"### {heading}", "", *map(quiet, entries), ""]
        if not items:
            lines.append("Upstream published no notes for this update.")
        return "\n".join(head + lines + tail) + "\n"

    text = body(notes)
    if len(text) > LIMIT:
        text = body({name: [shorten(item) for item in items] for name, items in notes.items()})
    if len(text) > LIMIT:
        text = text[:LIMIT].rsplit("\n", 1)[0] + "\n\nThe rest is in `CHANGELOG.md`.\n"
    return title, text


def main() -> None:
    if len(sys.argv) != 6:
        sys.exit(__doc__)
    summary, brand, old, title_file, body_file = map(Path, sys.argv[1:])
    title, body = render(json.loads(summary.read_text(encoding="utf-8")),
                         json.loads(brand.read_text(encoding="utf-8")), old, ROOT)
    title_file.write_text(title, encoding="utf-8")
    body_file.write_text(body, encoding="utf-8")


if __name__ == "__main__":
    main()
