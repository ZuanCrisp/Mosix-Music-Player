#!/usr/bin/env python3
"""Write the title and the description of an upstream update's pull request.

    python3 scripts/upstream/pr_body.py SUMMARY BRAND OLD_ROOT TITLE BODY

SUMMARY is written by merge_upstream.py --summary, BRAND by check_brand.py
--json, OLD_ROOT is a checkout from before the merge. TITLE and BODY are the
files to write. Prints "ready" when the pull request can be merged as it is and
"draft" when something still has to be fixed. Used by .github/workflows/upstream.yml.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
STATE = ROOT / "scripts/upstream/upstream.json"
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


def help_text(summary: dict) -> list[str]:
    """What the owner can do with a draft, also without knowing the code."""
    new = summary["new_ref"]
    branch = f"upstream/app-{new}" if summary["part"] == "app" else f"upstream/extension-{new[:7]}"
    return [
        "## What to do with this draft", "",
        "**Nothing is broken.** Mosix keeps working as it is, and you can leave this open or close it. "
        "The next upstream version gets a new pull request, which often solves it.", "",
        "To finish it now, give this to an AI assistant that can edit the repository "
        "(Claude Code, Codex, Copilot, Cursor, Gemini CLI):", "",
        "```text",
        f"Repository: ZuanCrisp/Mosix-Music-Player, branch: {branch}.",
        "Read docs/MOSIX.md and scripts/upstream/README.md first. This branch merges a new",
        "upstream version into Mosix. Finish it: resolve every conflict marker, take the",
        "upstream fixes, and keep everything of Mosix that docs/MOSIX.md lists.",
        "Do not edit files listed as \"original\" in scripts/upstream/upstream.json.",
        "Then run: python3 scripts/upstream/check_brand.py",
        "(for extensions also: cd extension-store && python3 scripts/build_packages.py)",
        "Push to the same branch, not to main. Start the CI workflow on it and fix what fails.",
        "Do not mention the upstream project's name in commit messages.",
        "```", "",
        "When the CI checks are green: **Ready for review**, then **Merge**.",
    ]


def render(summary: dict, brand: dict[str, list[str]], old: Path, new: Path) -> tuple[str, str]:
    app = summary["part"] == "app"
    before, after = summary["old_ref"], summary["new_ref"]
    conflicts = summary["conflicts"]
    broken = {rule: problems for rule, problems in brand.items() if problems}
    failures = summary.get("problems", [])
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
        head.append(f"> [!WARNING]\n> **Do not merge yet.** {len(conflicts)} file(s) need a decision, listed below. "
                    "The app cannot be built until they are resolved, so this pull request is a draft.")
    elif failures:
        head.append("> [!WARNING]\n> **Do not merge yet.** A step of the update failed, see *What failed*, "
                    "so this pull request is a draft.")
    elif broken:
        head.append("> [!WARNING]\n> **Do not merge yet.** The merge broke a Mosix rule, see *Mosix checks*, "
                    "so this pull request is a draft.")
    else:
        head.append("> [!NOTE]\n> No conflicts and all Mosix checks passed. "
                    "Merge when the checks at the bottom of the page are green.")

    if conflicts or failures or broken:
        head += ["", *help_text(summary)]
    if failures:
        head += ["", "## What failed", "", *(f"- {failure}" for failure in failures)]

    table = [] if app else extension_table(old, new)
    if table:
        head += ["", "## Extension versions", "", *table]
    originals = sorted(name.split("/")[1] for name in json.loads(STATE.read_text(encoding="utf-8"))[summary["part"]]
                       .get("original", []) if name.startswith("sources/"))
    if originals and not app:
        head += ["", "## Original packages", "",
                 "The server of these extensions only accepts the packages upstream published, so Mosix "
                 "passes them on unchanged: " + ", ".join(f"`{name}`" for name in originals) + "."]

    # What decides about merging comes before the notes, which can be cut.
    if conflicts:
        head += ["", "## Files that need a decision", "",
                 "Both Mosix and upstream changed these. In a file, the part after `<<<<<<<` is "
                 "Mosix and the part after `=======` is upstream. Binary files hold the Mosix version.", ""]
        head += [f"- `{path}`" for path in conflicts[:200]]
        if len(conflicts) > 200:
            head.append(f"- and {len(conflicts) - 200} more")
    head += ["", "## Mosix checks", ""]
    for rule, problems in brand.items():
        head.append(f"- {'❌' if problems else '✅'} {rule}")
        head += [f"  - {problem}" for problem in problems[:10]]
    head += ["", "## After merging", ""]
    if app:
        head.append(f"Run **Actions → Release → Run workflow**. Leave the version empty: it releases `{after}`.")
    else:
        head.append("No release is needed. Mosix offers the new extension versions from `main` by itself.")
    head += ["", "Guide: `scripts/upstream/README.md`"]

    def body(items: dict[str, list[str]]) -> str:
        lines = ["", "## What changed", ""]
        for heading, entries in items.items():
            lines += [f"### {heading}", "", *map(quiet, entries), ""]
        if not items:
            lines.append("Upstream published no notes for this update.")
        return "\n".join(head + lines) + "\n"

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
    result = json.loads(summary.read_text(encoding="utf-8"))
    rules = json.loads(brand.read_text(encoding="utf-8"))
    title, body = render(result, rules, old, ROOT)
    title_file.write_text(title, encoding="utf-8")
    body_file.write_text(body, encoding="utf-8")
    print("draft" if result["conflicts"] or result.get("problems") or any(rules.values()) else "ready")


if __name__ == "__main__":
    main()
