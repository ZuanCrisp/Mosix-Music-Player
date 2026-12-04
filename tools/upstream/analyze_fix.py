#!/usr/bin/env python3
"""Make a merged checkout pass `flutter analyze`, as far as it safely can.

    python3 analyze_fix.py --mosix DIR --out analyze.json [--rounds 3]

Each round: `dart fix --apply`, remove unused imports, format, analyze. What
is left goes to Gemini one file at a time (the lines around the problems);
an answer is kept only when the file has fewer problems afterwards. Run after
`flutter pub get` and the l10n generator.
"""
import argparse
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from gemini import Gemini, install_cancel_handler  # noqa: E402

FORMAT_PATHS = ["lib", "test", "integration_test"]
IMPORT_CODES = {"unused_import", "unnecessary_import", "duplicate_import"}
GENERATED = re.compile(r"(\.g\.dart|\.freezed\.dart|lib/l10n/app_localizations[^/]*\.dart)$")
WINDOW = 30
MAX_FILES_PER_ROUND = 25


def sh(cmd, cwd):
    return subprocess.run(cmd, cwd=cwd, text=True, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT)


def analyze(repo):
    res = sh(["dart", "analyze", "--format=machine"], repo)
    issues = []
    for line in res.stdout.splitlines():
        parts = line.split("|")
        if len(parts) < 8 or parts[0] not in ("ERROR", "WARNING", "INFO"):
            continue
        path = os.path.relpath(parts[3], repo)
        issues.append({"severity": parts[0], "code": parts[2].lower(), "path": path,
                       "line": int(parts[4]), "col": int(parts[5]),
                       "message": "|".join(parts[7:]).strip()})
    return issues


def remove_imports(repo, issues):
    by_file = {}
    for issue in issues:
        if issue["code"] in IMPORT_CODES:
            by_file.setdefault(issue["path"], set()).add(issue["line"])
    removed = 0
    for path, lines in by_file.items():
        full = os.path.join(repo, path)
        with open(full, encoding="utf-8") as fh:
            src = fh.read().splitlines(keepends=True)
        drop = set()
        for line in lines:
            i = line - 1
            if i >= len(src) or not src[i].lstrip().startswith(("import ", "export ")):
                continue
            j = i
            while j < len(src) and ";" not in src[j]:
                j += 1
            drop.update(range(i, j + 1))
        if drop:
            removed += 1
            with open(full, "w", encoding="utf-8") as fh:
                fh.write("".join(l for k, l in enumerate(src) if k not in drop))
    return removed


def fmt(repo):
    paths = [p for p in FORMAT_PATHS if os.path.isdir(os.path.join(repo, p))]
    if paths:
        sh(["dart", "format", *paths], repo)


def ai_fix(repo, gemini, rules, issues):
    by_file = {}
    for issue in issues:
        if GENERATED.search(issue["path"]):
            continue
        by_file.setdefault(issue["path"], []).append(issue)
    changed = []
    for path, file_issues in list(by_file.items())[:MAX_FILES_PER_ROUND]:
        if not gemini.available:
            break
        full = os.path.join(repo, path)
        with open(full, encoding="utf-8") as fh:
            lines = fh.read().splitlines(keepends=True)
        errors = sum(1 for i in file_issues if i["severity"] == "ERROR")
        kind = "complex" if errors or len(file_issues) > 3 else "normal"
        problems = "\n".join(f"line {i['line']}: {i['severity']} {i['code']}: {i['message']}"
                             for i in file_issues[:40])
        result, first, last = None, 0, 0
        for window in (WINDOW, 8):  # a prompt that is too large is retried with a smaller window
            first = max(0, min(i["line"] for i in file_issues) - 1 - window)
            last = min(len(lines), max(i["line"] for i in file_issues) + window)
            if last - first > 600:  # very spread out: send the whole file if small enough
                if len(lines) > 1500:
                    break
                first, last = 0, len(lines)
            imports = [l for l in lines[:first] if l.lstrip().startswith(("import ", "export ", "part "))]
            prompt = (
                f"File: {path}\n"
                "This Flutter file was just merged from a new upstream release and `dart analyze` "
                "reports the problems below. Fix them with the smallest change, following the Mosix "
                "rules (for example drop arguments and code for features Mosix removed rather than "
                "adding the features back).\n\n"
                f"Problems:\n{problems}\n\n"
                f"Imports at the top of the file (for reference):\n{''.join(imports)}\n"
                f"Lines {first + 1} to {last} of the file:\n<<<CODE\n{''.join(lines[first:last])}CODE>>>\n\n"
                "Reply with the corrected version of exactly those lines, in this form and nothing else:\n"
                "<<<FIXED\n<corrected lines>\nFIXED>>>\n"
            )
            result = gemini.generate(prompt, system="You fix Dart analyzer problems.\n\n" + rules,
                                     kind=kind)
            if result.status not in ("too_large", "truncated") or (first == 0 and last == len(lines)):
                break
        if not result:
            continue
        model = result.model
        m = re.search(r"<<<FIXED[ \t]*\n(.*?)\n?FIXED>>>", result.text, re.S)
        if not m:
            continue
        fixed = m.group(1)
        fixed = re.sub(r"^\s*```[^\n]*\n(.*?)\n?```\s*$", r"\1", fixed, flags=re.S)
        new_text = "".join(lines[:first]) + fixed.rstrip("\n") + "\n" + "".join(lines[last:])
        with open(full, encoding="utf-8") as fh:
            old_text = fh.read()
        with open(full, "w", encoding="utf-8") as fh:
            fh.write(new_text)
        changed.append({"path": path, "model": model, "problems": len(file_issues),
                        "old": old_text})
    return changed


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--mosix", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--rounds", type=int, default=3)
    args = ap.parse_args()
    install_cancel_handler()
    repo = os.path.abspath(args.mosix)
    with open(os.path.join(HERE, "MOSIX_RULES.md"), encoding="utf-8") as fh:
        rules = fh.read()
    gemini = None
    log = []

    issues = analyze(repo)
    start = len(issues)
    print(f"analyze: {start} problem(s) after the merge", flush=True)
    for rnd in range(1, args.rounds + 1):
        if not issues:
            break
        sh(["dart", "fix", "--apply"], repo)
        issues = analyze(repo)
        removed = remove_imports(repo, issues)
        fmt(repo)
        issues = analyze(repo)
        entry = {"round": rnd, "after_rules": len(issues), "imports_removed_in": removed, "ai": []}
        if issues:
            if gemini is None:
                gemini = Gemini(job="analyze")
            per_file_before = {}
            for issue in issues:
                per_file_before[issue["path"]] = per_file_before.get(issue["path"], 0) + 1
            changed = ai_fix(repo, gemini, rules, issues)
            fmt(repo)
            issues = analyze(repo)
            per_file_after = {}
            for issue in issues:
                per_file_after[issue["path"]] = per_file_after.get(issue["path"], 0) + 1
            for change in changed:
                before = per_file_before.get(change["path"], 0)
                after = per_file_after.get(change["path"], 0)
                kept = after < before
                if not kept:  # the answer did not help: put the file back
                    with open(os.path.join(repo, change["path"]), "w", encoding="utf-8") as fh:
                        fh.write(change["old"])
                entry["ai"].append({"path": change["path"], "model": change["model"],
                                    "before": before, "after": after, "kept": kept})
            if any(not a["kept"] for a in entry["ai"]):
                fmt(repo)
                issues = analyze(repo)
        entry["after"] = len(issues)
        log.append(entry)
        print(f"analyze round {rnd}: {entry['after']} problem(s) left", flush=True)
        if gemini is not None and not gemini.available and entry["after"] == entry["after_rules"]:
            break

    result = {
        "start": start,
        "left": len(issues),
        "issues": issues[:200],
        "rounds": log,
        "gemini": gemini.summary() if gemini else None,
    }
    with open(args.out, "w", encoding="utf-8") as fh:
        json.dump(result, fh, indent=2)
    print(f"analyze: {result['left']} problem(s) left")


if __name__ == "__main__":
    main()
