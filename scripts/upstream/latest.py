#!/usr/bin/env python3
"""Print the newest upstream version that Mosix does not have yet.

    python3 scripts/upstream/latest.py app        # newest stable tag, e.g. v5.5.2
    python3 scripts/upstream/latest.py extension  # newest commit of the main branch

Prints nothing when Mosix is already up to date (scripts/upstream/upstream.json).
Used by .github/workflows/upstream.yml.
"""

from __future__ import annotations

import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
STABLE_TAG = re.compile(r"^v(\d+)\.(\d+)\.(\d+)$")


def remote_refs(repository: str, *patterns: str) -> list[tuple[str, str]]:
    out = subprocess.run(
        ["git", "ls-remote", repository, *patterns],
        check=True, capture_output=True, text=True,
    ).stdout
    return [tuple(line.split("\t", 1)) for line in out.splitlines() if "\t" in line]


def version(tag: str) -> tuple[int, ...] | None:
    match = STABLE_TAG.match(tag)
    return tuple(int(part) for part in match.groups()) if match else None


def main() -> None:
    if len(sys.argv) != 2 or sys.argv[1] not in ("app", "extension"):
        sys.exit(__doc__)
    part = sys.argv[1]
    with open(os.path.join(HERE, "upstream.json"), encoding="utf-8") as handle:
        config = json.load(handle)[part]
    current = config["ref"]

    if part == "app":
        tags = [ref.rsplit("/", 1)[1] for _, ref in remote_refs(config["repository"], "refs/tags/v*")]
        stable = sorted({tag for tag in tags if version(tag)}, key=version)
        if not stable:
            sys.exit("no stable upstream tags found")
        newest = stable[-1]
        known = version(current)
        if known is not None and version(newest) <= known:
            return
        print(newest)
    else:
        heads = remote_refs(config["repository"], "refs/heads/main")
        if not heads:
            sys.exit("upstream main branch not found")
        newest = heads[0][0]
        if newest != current:
            print(newest)


if __name__ == "__main__":
    main()
