#!/usr/bin/env python3
"""Make a merged checkout pass `flutter analyze`, as far as it safely can.

    python3 analyze_fix.py --mosix DIR --out analyze.json [--rounds 3]

Each round: `dart fix --apply`, the rule-based fixes below, format, analyze.
What is left goes to Gemini one file at a time, with hints from the project
(where a missing file moved to, the methods a class really has). An answer is
kept only when the file has fewer problems and no new kind of problem
afterwards. An AI fix of an error in lib/ usually adapts Mosix code to an
upstream API change; it compiles, but may not do the same thing, so the
report lists it for review. Run after `flutter pub get` and the l10n
generator.

Rule-based fixes:
- unused, unnecessary and duplicate imports are removed;
- a file under lib/ that nothing imports, that has errors, and whose name
  exists elsewhere in lib/ is an old copy left behind by a move: it is deleted;
- an import of a file that no longer exists is pointed at the only file in
  lib/ with the same name;
- a named argument of a feature Mosix removed (policy.json
  analyze.removed_parameters) that the analyzer reports as undefined is deleted.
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
WHOLE_FILE_LINES = 1200   # complex work sends the whole file up to this size
MAX_FILES_PER_ROUND = 25
DIRECTIVE = re.compile(r"""^\s*(?:import|export|part)\s+['"]([^'"]+)['"]""", re.M)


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


def package_name(repo):
    try:
        with open(os.path.join(repo, "pubspec.yaml"), encoding="utf-8") as fh:
            m = re.search(r"^name:\s*(\S+)", fh.read(), re.M)
            return m.group(1) if m else None
    except OSError:
        return None


def dart_files(repo):
    out = []
    for top in ("lib", "test", "integration_test", "bin", "tool"):
        for root, _, files in os.walk(os.path.join(repo, top)):
            for name in files:
                if name.endswith(".dart"):
                    out.append(os.path.relpath(os.path.join(root, name), repo))
    return out


def resolve(repo, pkg, src, uri):
    if uri.startswith("package:"):
        name, _, rest = uri[len("package:"):].partition("/")
        return os.path.normpath(os.path.join("lib", rest)) if name == pkg else None
    if ":" in uri:
        return None
    return os.path.normpath(os.path.join(os.path.dirname(src), uri))


def referenced_files(repo, pkg, files):
    refs = set()
    for path in files:
        try:
            with open(os.path.join(repo, path), encoding="utf-8") as fh:
                text = fh.read()
        except OSError:
            continue
        for uri in DIRECTIVE.findall(text):
            target = resolve(repo, pkg, path, uri)
            if target:
                refs.add(target)
    return refs


def same_name(files, path):
    base = os.path.basename(path)
    return [f for f in files if f != path and os.path.basename(f) == base and f.startswith("lib/")]


def delete_stale_copies(repo, pkg, issues, notes):
    """Delete lib/ files nobody imports that have errors and whose name exists
    elsewhere in lib/: old copies left behind when upstream moved a file."""
    files = dart_files(repo)
    refs = referenced_files(repo, pkg, files)
    broken = {i["path"] for i in issues if i["severity"] == "ERROR"}
    deleted = 0
    for path in sorted(broken):
        if not path.startswith("lib/") or GENERATED.search(path) or os.path.basename(path).startswith("main"):
            continue
        if path in refs or not same_name(files, path):
            continue
        os.remove(os.path.join(repo, path))
        notes.append(f"deleted `{path}`: nothing imports it and it is an old copy of "
                     f"`{same_name(files, path)[0]}`")
        deleted += 1
    return deleted


def fix_moved_imports(repo, pkg, issues, notes):
    """Point an import of a missing file at the only lib/ file with that name."""
    files = dart_files(repo)
    fixed = 0
    for issue in issues:
        if issue["code"] != "uri_does_not_exist":
            continue
        m = re.search(r"Target of URI doesn't exist: '([^']+)'", issue["message"])
        if not m:
            continue
        uri = m.group(1)
        target = resolve(repo, pkg, issue["path"], uri)
        if not target:
            continue
        candidates = same_name(files, target)
        if len(candidates) != 1:
            continue
        new_uri = f"package:{pkg}/" + os.path.relpath(candidates[0], "lib").replace(os.sep, "/")
        full = os.path.join(repo, issue["path"])
        with open(full, encoding="utf-8") as fh:
            text = fh.read()
        if uri not in text:
            continue
        text = text.replace(f"'{uri}'", f"'{new_uri}'").replace(f'"{uri}"', f'"{new_uri}"')
        with open(full, "w", encoding="utf-8") as fh:
            fh.write(text)
        notes.append(f"`{issue['path']}`: import `{uri}` now points at `{new_uri}`")
        fixed += 1
    return fixed


def _argument_end(text, start):
    """Index just past a named argument that starts at ``start`` (its trailing
    comma included), or None when it cannot be found safely."""
    depth, i, quote = 0, start, None
    while i < len(text):
        ch = text[i]
        if quote:
            if ch == "\\":
                i += 2
                continue
            if text.startswith(quote, i):
                i += len(quote)
                quote = None
                continue
        elif text.startswith("'''", i) or text.startswith('"""', i):
            quote = text[i:i + 3]
            i += 3
            continue
        elif ch in "'\"":
            quote = ch
        elif ch in "([{":
            depth += 1
        elif ch in ")]}":
            if depth == 0:
                return i  # last argument without a trailing comma
            depth -= 1
        elif ch == "," and depth == 0:
            return i + 1
        i += 1
    return None


def remove_removed_arguments(repo, issues, removed_params, notes):
    """Delete named arguments of features Mosix removed."""
    by_file = {}
    for issue in issues:
        if issue["code"] != "undefined_named_parameter":
            continue
        m = re.search(r"named parameter '([^']+)'", issue["message"])
        if m and m.group(1) in removed_params:
            by_file.setdefault(issue["path"], []).append((issue["line"], issue["col"], m.group(1)))
    fixed = 0
    for path, spots in by_file.items():
        full = os.path.join(repo, path)
        with open(full, encoding="utf-8") as fh:
            text = fh.read()
        starts = [0]
        for line in text.splitlines(keepends=True):
            starts.append(starts[-1] + len(line))
        for line, col, name in sorted(spots, reverse=True):
            begin = starts[line - 1] + col - 1
            if not text.startswith(name, begin):
                continue
            end = _argument_end(text, begin + len(name))
            if end is None:
                continue
            line_start = text.rfind("\n", 0, begin) + 1
            if text[line_start:begin].strip() == "":
                begin = line_start
                nl = text.find("\n", end)
                if nl != -1 and text[end:nl].strip() == "":
                    end = nl + 1
            text = text[:begin] + text[end:]
            notes.append(f"`{path}:{line}`: removed the `{name}` argument (feature removed in Mosix)")
            fixed += 1
        with open(full, "w", encoding="utf-8") as fh:
            fh.write(text)
    return fixed


def class_members(repo, files, class_name):
    """Signature lines of a class, for hints."""
    pattern = re.compile(rf"^\s*(?:abstract\s+|final\s+|base\s+|sealed\s+)*(?:class|mixin|extension)\s+{re.escape(class_name)}\b", re.M)
    for path in files:
        if not path.startswith("lib/"):
            continue
        try:
            with open(os.path.join(repo, path), encoding="utf-8") as fh:
                text = fh.read()
        except OSError:
            continue
        m = pattern.search(text)
        if not m:
            continue
        body = text[m.start():].splitlines()
        sigs = [l.strip() for l in body[1:2500]
                if re.match(r"^  (?:static\s+)?(?:Future<.*>|Stream<.*>|[A-Za-z_][\w<>?, ]*)\s+[a-zA-Z_]\w*\s*[(<]", l)
                or re.match(r"^  (?:static\s+)?(?:Future<.*>|[A-Za-z_][\w<>?, ]*)\s+get\s+\w+", l)]
        return path, sigs[:80]
    return None, []


def definitions(repo, files, name):
    """Where a top-level name is defined, for hints."""
    pattern = re.compile(rf"^(?:abstract\s+|final\s+)?(?:class|mixin|enum|extension|typedef)\s+{re.escape(name)}\b|^[\w<>?, ]+\s+{re.escape(name)}\s*\(", re.M)
    found = []
    for path in files:
        if not path.startswith("lib/"):
            continue
        try:
            with open(os.path.join(repo, path), encoding="utf-8") as fh:
                if pattern.search(fh.read()):
                    found.append(path)
        except OSError:
            continue
    return found[:5]


def hints_for(repo, files, file_issues):
    out = []
    seen = set()
    for issue in file_issues:
        msg, code = issue["message"], issue["code"]
        key = (code, msg)
        if key in seen:
            continue
        seen.add(key)
        if code == "uri_does_not_exist":
            m = re.search(r"'([^']+)'", msg)
            if m:
                base = os.path.basename(m.group(1))
                cands = [f for f in files if os.path.basename(f) == base and f.startswith("lib/")]
                out.append(f"- {m.group(1)} does not exist. " + (
                    f"Files with that name: {', '.join(cands)}." if cands else
                    "No file with that name exists in the project any more."))
        elif code in ("undefined_method", "undefined_getter", "undefined_setter"):
            m = re.search(r"'([^']+)' isn't defined for the type '([^']+)'", msg)
            if m:
                path, sigs = class_members(repo, files, m.group(2))
                if sigs:
                    out.append(f"- {m.group(2)} (in {path}) has no '{m.group(1)}'. Its members are:\n    "
                               + "\n    ".join(sigs))
        elif code in ("undefined_identifier", "undefined_class", "undefined_function", "creation_with_non_type"):
            m = re.search(r"'([^']+)'", msg)
            if m:
                where = definitions(repo, files, m.group(1))
                out.append(f"- '{m.group(1)}' " + (f"is defined in: {', '.join(where)}." if where else
                                                   "is not defined anywhere in the project any more."))
    return "\n".join(out)


def ai_fix(repo, gemini, rules, issues):
    by_file = {}
    for issue in issues:
        if GENERATED.search(issue["path"]):
            continue
        by_file.setdefault(issue["path"], []).append(issue)
    changed = []
    files = dart_files(repo)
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
        hints = hints_for(repo, files, file_issues)
        result, first, last = None, 0, 0
        windows = (None, WINDOW, 8) if kind == "complex" and len(lines) <= WHOLE_FILE_LINES else (WINDOW, 8)
        for window in windows:  # a prompt that is too large is retried with a smaller window
            if window is None:
                first, last = 0, len(lines)
            else:
                first = max(0, min(i["line"] for i in file_issues) - 1 - window)
                last = min(len(lines), max(i["line"] for i in file_issues) + window)
            if last - first > 600 and window is not None:  # very spread out: send the whole file if small enough
                if len(lines) > 1500:
                    break
                first, last = 0, len(lines)
            imports = [l for l in lines[:first] if l.lstrip().startswith(("import ", "export ", "part "))]
            prompt = (
                f"File: {path}\n"
                "This Flutter file was just merged from a new upstream release and `dart analyze` "
                "reports the problems below. Fix them with the smallest change, following the Mosix "
                "rules (for example drop arguments and code for features Mosix removed rather than "
                "adding the features back). Never call a method, class or file that is not in the "
                "code below or in the facts.\n\n"
                f"Problems:\n{problems}\n\n"
                + (f"Facts from the project (use only names that exist):\n{hints}\n\n" if hints else "")
                + f"Imports at the top of the file (for reference):\n{''.join(imports)}\n"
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
    notes = []
    pkg = package_name(repo)
    with open(os.path.join(HERE, "policy.json"), encoding="utf-8") as fh:
        removed_params = set(json.load(fh).get("analyze", {}).get("removed_parameters", []))

    issues = analyze(repo)
    start = len(issues)
    print(f"analyze: {start} problem(s) after the merge", flush=True)
    for rnd in range(1, args.rounds + 1):
        if not issues:
            break
        sh(["dart", "fix", "--apply"], repo)
        issues = analyze(repo)
        rule_fixes = 0
        if pkg:
            rule_fixes += delete_stale_copies(repo, pkg, issues, notes)
            if rule_fixes:
                issues = analyze(repo)
            rule_fixes += fix_moved_imports(repo, pkg, issues, notes)
        rule_fixes += remove_removed_arguments(repo, issues, removed_params, notes)
        if rule_fixes:
            issues = analyze(repo)
        removed = remove_imports(repo, issues)
        fmt(repo)
        issues = analyze(repo)
        entry = {"round": rnd, "after_rules": len(issues), "rule_fixes": rule_fixes,
                 "imports_removed_in": removed, "ai": []}
        if issues:
            if gemini is None:
                gemini = Gemini(job="analyze")
            before_issues = issues
            changed = ai_fix(repo, gemini, rules, issues)
            fmt(repo)
            issues = analyze(repo)
            reverted = False
            for change in changed:
                path = change["path"]
                old = [(i["code"], i["message"]) for i in before_issues if i["path"] == path]
                new = [(i["code"], i["message"]) for i in issues if i["path"] == path]
                introduced = sorted({sig for sig in new if sig not in old})
                kept = len(new) < len(old) and not introduced
                if not kept:  # the answer did not help, or brought new problems: put the file back
                    with open(os.path.join(repo, path), "w", encoding="utf-8") as fh:
                        fh.write(change["old"])
                    reverted = True
                fixed_errors = [f"{i['code']}: {i['message']}" for i in before_issues
                                if i["path"] == path and i["severity"] == "ERROR"]
                entry["ai"].append({"path": path, "model": change["model"], "before": len(old),
                                    "after": len(new), "kept": kept,
                                    "fixed_errors": fixed_errors[:5],
                                    "new_problems": [f"{c}: {m}" for c, m in introduced][:5]})
            if reverted:
                fmt(repo)
                issues = analyze(repo)
            if len(issues) > len(before_issues):  # an accepted change broke another file
                for change in changed:
                    with open(os.path.join(repo, change["path"]), "w", encoding="utf-8") as fh:
                        fh.write(change["old"])
                for a in entry["ai"]:
                    a["kept"] = False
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
        "rule_notes": notes,
        "gemini": gemini.summary() if gemini else None,
    }
    with open(args.out, "w", encoding="utf-8") as fh:
        json.dump(result, fh, indent=2)
    print(f"analyze: {result['left']} problem(s) left")


if __name__ == "__main__":
    main()
