#!/usr/bin/env python3
"""Write the Upstream Sync report and decide whether everything is green.

    python3 report.py --dir RESULTS --out report.md [--flutter success] \
        [--rust success] [--store success] [--github-output FILE]

RESULTS holds sync.json, brand.json, guard.json, store.json and analyze.json
(any may be missing).
"""
import argparse
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gemini import summary_markdown  # noqa: E402


def load(folder, name):
    path = os.path.join(folder, name)
    if not os.path.exists(path):
        return None
    with open(path, encoding="utf-8") as fh:
        return json.load(fh)


ICON = {True: "✅", False: "❌", None: "➖"}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--flutter", default="")
    ap.add_argument("--rust", default="")
    ap.add_argument("--store", default="")
    ap.add_argument("--branch", default="")
    ap.add_argument("--run-url", default="")
    ap.add_argument("--github-output")
    args = ap.parse_args()

    sync = load(args.dir, "sync.json")
    guard = load(args.dir, "guard.json") or {"block": [], "warn": []}
    brand = load(args.dir, "brand.json")
    store = load(args.dir, "store.json")
    analyze = load(args.dir, "analyze.json")

    checks = []
    if sync is None:
        checks.append(("Merge", False, "merge did not finish, see the sync job log"))
    else:
        clean = not sync["unresolved"] and not sync["leftover_markers"]
        checks.append(("Merge", clean,
                       f"{sync['conflicts']} conflicted files, all settled" if clean
                       else "conflicts or conflict markers are left"))
        checks.append(("No files to review", not sync["needs_review"],
                       f"{len(sync['needs_review'])} files to check" if sync["needs_review"] else "every conflict was settled with confidence"))
    checks.append(("Branding guard", not guard["block"],
                   f"{len(guard['block'])} findings" if guard["block"] else "clean"))
    ai_code_fixes = []
    for r in (analyze or {}).get("rounds", []):
        for a in r.get("ai", []):
            if a["kept"] and a["path"].startswith("lib/") and a.get("fixed_errors"):
                ai_code_fixes.append(a)
    if analyze is not None:
        checks.append(("No AI code changes to review", not ai_code_fixes,
                       f"{len(ai_code_fixes)} file{'' if len(ai_code_fixes) == 1 else 's'} in lib/ changed by AI to fix errors" if ai_code_fixes
                       else "AI changed no app code to fix errors"))
    if analyze is None:
        checks.append(("flutter analyze", False, "did not run"))
    else:
        checks.append(("flutter analyze", analyze["left"] == 0,
                       f"{analyze['left']} problems left (started with {analyze['start']})"))

    def test_check(name, value):
        if value in ("", "skipped"):
            return (name, None, "not run")
        return (name, value == "success", value)

    checks.append(test_check("Test Flutter", args.flutter))
    checks.append(test_check("Test Rust", args.rust))
    if store is not None and store.get("error", "").startswith("this checkout has no"):
        checks.append(("Extension store", None, "not in this branch"))
    elif store is not None:
        ok = store.get("ran") and args.store in ("success", "")
        checks.append(("Extension store", bool(ok),
                       f"{len(store.get('changed', []))} files changed, tests: {args.store or '-'}"
                       + (f" — {store['error']}" if store.get("error") else "")))

    green = all(ok is not False for _, ok, _ in checks) and any(ok for _, ok, _ in checks)

    lines = []
    title_to = sync["to"] if sync else "?"
    title_from = sync["from"] if sync else "?"
    lines.append(f"# Upstream Sync report: {title_from} → {title_to}\n")
    lines.append("**Result: " + ("ALL GREEN ✅" if green else "NOT GREEN ❌ (no automatic release)") + "**\n")
    if args.branch:
        lines.append(f"Result branch: `{args.branch}`  ")
    if args.run_url:
        lines.append(f"Full log: {args.run_url}\n")
    lines.append("| Check | Status | Details |\n|---|---|---|")
    for name, ok, note in checks:
        lines.append(f"| {name} | {ICON[ok]} | {note} |")
    lines.append("")

    if sync:
        lines.append("## AI (Gemini) during the merge\n")
        lines.extend(summary_markdown(sync.get("gemini")))
        lines.append("")
        if analyze and analyze.get("gemini"):
            lines.append("## AI (Gemini) while fixing flutter analyze\n")
            lines.extend(summary_markdown(analyze["gemini"]))
            lines.append("")

        lines.append(f"## Conflicts ({sync['conflicts']} files)\n")
        lines.append(f"Total change: {sync.get('changed') or '-'}\n")
        if sync["files"]:
            lines.append("| File | How it was settled | Review |\n|---|---|---|")
            for f in sync["files"]:
                lines.append(f"| `{f['path']}` | {f.get('method', '-')} | {'⚠️ yes' if f.get('needs_review') else 'no'} |")
            lines.append("")
        if sync["needs_review"]:
            lines.append("### Files to check\n")
            lines.append("These conflicts were settled without a confident AI answer (by the rules, "
                         "or by a Lite model on complex work), so Mosix changes there may be lost:\n")
            for p in sync["needs_review"]:
                lines.append(f"- `{p}`")
            lines.append("")

    lines.append("## Branding guard\n")
    if guard["block"]:
        for item in guard["block"][:60]:
            lines.append(f"- ❌ {item}")
    else:
        lines.append("- ✅ No new upstream names, and no removed feature came back.")
    for item in guard.get("warn", [])[:30]:
        lines.append(f"- ⚠️ {item}")
    if brand:
        lines.append(f"- Logos and icons redrawn with the Mosix logo: {'yes' if brand.get('ran') else 'no'}"
                     f" ({len(brand.get('files', []))} files changed)")
    lines.append("")

    if analyze:
        lines.append("## flutter analyze\n")
        for r in analyze.get("rounds", []):
            ai = r.get("ai", [])
            kept = sum(1 for a in ai if a["kept"])
            lines.append(f"- Round {r['round']}: {r['after_rules']} problems after the automatic fixes, "
                         f"AI fixed {kept}/{len(ai)} files, {r['after']} left")
        if ai_code_fixes:
            lines.append("### AI code changes to check\n")
            lines.append("These files in lib/ did not compile after the merge, usually because upstream "
                         "changed an API that Mosix code uses. The AI changed them so they compile, but "
                         "the result may not behave the same. Check each one in the result branch:\n")
            for a in ai_code_fixes:
                lines.append(f"- `{a['path']}` ({a['model']}), fixed: " + "; ".join(a["fixed_errors"][:3]))
            lines.append("")
        for note in analyze.get("rule_notes", [])[:30]:
            lines.append(f"- Rule fix: {note}")
        for r in analyze.get("rounds", []):
            for a in r.get("ai", []):
                if not a["kept"] and a.get("new_problems"):
                    lines.append(f"- AI answer for `{a['path']}` ({a['model']}) rejected, it added: "
                                 + "; ".join(a["new_problems"][:2]))
        for issue in analyze.get("issues", [])[:40]:
            lines.append(f"  - `{issue['path']}:{issue['line']}` {issue['code']}: {issue['message'][:150]}")
        lines.append("")

    if store and store.get("changed"):
        lines.append(f"## Extension store (upstream {store.get('commit', '')})\n")
        for p in store["changed"][:40]:
            lines.append(f"- `{p}`")
        lines.append("")

    lines.append("## What \"all green\" means\n")
    lines.append("The merge finished with no files to review, the branding guard is clean, "
                 "`flutter analyze` reports no problems, and the Flutter, Rust and extension store tests pass. "
                 "When all of that holds and automatic release is on, the workflow releases right away.")

    text = "\n".join(lines) + "\n"
    with open(args.out, "w", encoding="utf-8") as fh:
        fh.write(text)
    print(text)
    if args.github_output:
        with open(args.github_output, "a", encoding="utf-8") as fh:
            fh.write(f"green={'true' if green else 'false'}\n")


if __name__ == "__main__":
    main()
