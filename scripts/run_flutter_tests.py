#!/usr/bin/env python3
"""Run the Flutter tests, and the files with a failure once more.

    python3 scripts/run_flutter_tests.py [--part 1/4] [flutter test arguments]

--part takes every fourth test file, so four machines can share the work.

Hundreds of tests wait for real files, sockets and timers. On a busy CI
machine a different one of them now and then runs out of time. A test that is
really broken fails the second time as well and fails the run. What only
passed the second time is reported as a warning, not hidden.
"""

from __future__ import annotations

import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

# More than this is a broken build, not bad luck.
MOST_RETRIED = 10


def failures(report: Path) -> dict[str, list[str]]:
    """The failed tests of each test file in a JSON report."""
    suites: dict[int, str] = {}
    tests: dict[int, tuple[int, str]] = {}
    failed: dict[str, list[str]] = {}
    for line in report.read_text(encoding="utf-8", errors="replace").splitlines():
        try:
            event = json.loads(line)
        except ValueError:
            continue
        if not isinstance(event, dict):
            continue
        if event.get("type") == "suite":
            suites[event["suite"]["id"]] = event["suite"]["path"]
        elif event.get("type") == "testStart":
            tests[event["test"]["id"]] = (event["test"]["suiteID"], event["test"]["name"])
        elif event.get("type") == "testDone" and event["result"] != "success":
            suite, name = tests[event["testID"]]
            failed.setdefault(os.path.relpath(suites[suite]), []).append(name)
    return failed


def run(arguments: list[str], report: Path) -> int:
    return subprocess.run(["flutter", "test", f"--file-reporter=json:{report}", *arguments]).returncode


def part(value: str) -> list[str]:
    """The test files of one part, such as 2/4."""
    index, total = map(int, value.split("/"))
    if not 1 <= index <= total:
        sys.exit(__doc__)
    return sorted(path.as_posix() for path in Path("test").rglob("*_test.dart"))[index - 1::total]


def main() -> int:
    arguments = sys.argv[1:]
    if arguments[:1] == ["--part"]:
        files = part(arguments[1])
        print(f"Part {arguments[1]}: {len(files)} test files", flush=True)
        arguments = arguments[2:] + files
    with tempfile.TemporaryDirectory() as folder:
        first, second = Path(folder, "first.json"), Path(folder, "second.json")
        code = run(arguments, first)
        if code == 0:
            return 0
        failed = failures(first) if first.exists() else {}
        if not failed or len(failed) > MOST_RETRIED:
            return code
        print(f"\nRunning {len(failed)} test files with a failure once more.\n", flush=True)
        code = run(sorted(failed), second)
        if code == 0:
            for path, names in sorted(failed.items()):
                for name in names:
                    print(f"::warning file={path}::Passed only the second time: {name}")
        return code


if __name__ == "__main__":
    sys.exit(main())
