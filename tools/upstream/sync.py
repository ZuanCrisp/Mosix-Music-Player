#!/usr/bin/env python3
"""Merge one upstream release into a Mosix checkout.

    python3 sync.py --mosix DIR --upstream DIR --from v5.2.6 --to v5.3.1 \
        --work DIR --report report.json

Steps: export the old and the new upstream release, rebrand both, then a
three-way merge with the old release as base, the Mosix checkout as ours and
the new release as theirs. Conflicts are settled per policy.json: Mosix's
version, upstream's version, or Gemini (falling back to rules when Gemini is
not available). The merged tree replaces the files of the Mosix checkout; the
caller commits it.
"""
import argparse
import fnmatch
import json
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from gemini import Gemini, install_cancel_handler  # noqa: E402
from rebrand import rebrand_tree  # noqa: E402

HUNK = re.compile(
    r"^<<<<<<< [^\n]*\n(?P<ours>.*?)"
    r"(?:^\|\|\|\|\|\|\| [^\n]*\n(?P<base>.*?))?"
    r"^=======\n(?P<theirs>.*?)^>>>>>>> [^\n]*\n",
    re.S | re.M,
)
MARKER = re.compile(r"^(<<<<<<< |\|\|\|\|\|\|\| |=======$|>>>>>>> )", re.M)
IMPORT_LINE = re.compile(r"^\s*((import|export|part)\s|$)")
CONTEXT_LINES = 40
MAX_HUNKS = {"normal": 10, "complex": 4}
COMPLEX_HUNK_LINES = 25   # a side longer than this makes a conflict complex
COMPLEX_HUNKS_PER_FILE = 5
MAX_BATCH_TOKENS = 60000  # keeps the answer well inside the model's output limit


def log(msg):
    print(msg, flush=True)


def run(cmd, cwd=None, check=True, capture=False):
    res = subprocess.run(cmd, cwd=cwd, check=False, text=True,
                         stdout=subprocess.PIPE if capture else None,
                         stderr=subprocess.STDOUT if capture else None)
    if check and res.returncode != 0:
        out = res.stdout if capture else ""
        raise SystemExit(f"command failed ({res.returncode}): {' '.join(cmd)}\n{out}")
    return res.stdout if capture else res.returncode


def glob_match(path, pattern):
    if fnmatch.fnmatchcase(path, pattern):
        return True
    return pattern.startswith("**/") and fnmatch.fnmatchcase(path, pattern[3:])


class Policy:
    def __init__(self, path):
        with open(path, encoding="utf-8") as fh:
            data = json.load(fh)
        self.files = data["files"]
        self.binary = data.get("binary_conflicts", "ours")
        self.feature_rules = data["guard"]["removed_features"]["rules"]

    def removed_words(self, path):
        return [w for w, g in self.feature_rules if glob_match(path, g)]

    def strategy(self, path):
        for pattern, strategy in self.files:
            if glob_match(path, pattern):
                return strategy
        return "ai"


# --------------------------------------------------------------------------
# Trees


def export_tag(upstream, tag, dst):
    os.makedirs(dst, exist_ok=True)
    archive = subprocess.Popen(["git", "-C", upstream, "archive", "--format=tar", tag],
                               stdout=subprocess.PIPE)
    subprocess.run(["tar", "-x", "-C", dst], stdin=archive.stdout, check=True)
    if archive.wait() != 0:
        raise SystemExit(f"git archive {tag} failed")


def copy_tracked(src_repo, dst):
    """Copy the files git tracks in src_repo into dst."""
    os.makedirs(dst, exist_ok=True)
    files = subprocess.run(["git", "-C", src_repo, "ls-files", "-z"], check=True,
                           stdout=subprocess.PIPE).stdout
    tar = subprocess.Popen(["tar", "-C", src_repo, "--null", "-T", "-", "-cf", "-"],
                           stdin=subprocess.PIPE, stdout=subprocess.PIPE)
    untar = subprocess.Popen(["tar", "-C", dst, "-xf", "-"], stdin=tar.stdout)
    tar.stdin.write(files)
    tar.stdin.close()
    if tar.wait() != 0 or untar.wait() != 0:
        raise SystemExit(f"copying {src_repo} failed")


def clear_worktree(repo):
    for name in os.listdir(repo):
        if name == ".git":
            continue
        path = os.path.join(repo, name)
        if os.path.isdir(path) and not os.path.islink(path):
            shutil.rmtree(path)
        else:
            os.remove(path)


def copy_tree(src, dst):
    for name in os.listdir(src):
        if name == ".git":
            continue
        s, d = os.path.join(src, name), os.path.join(dst, name)
        if os.path.isdir(s) and not os.path.islink(s):
            shutil.copytree(s, d, symlinks=True, dirs_exist_ok=True)
        else:
            shutil.copy2(s, d, follow_symlinks=False)


def commit_tree(repo, src, message):
    clear_worktree(repo)
    copy_tree(src, repo)
    run(["git", "add", "-A"], cwd=repo)
    run(["git", "commit", "-q", "--allow-empty", "-m", message], cwd=repo)


# --------------------------------------------------------------------------
# Conflict handling


def unmerged(repo):
    out = run(["git", "ls-files", "-u", "-z"], cwd=repo, capture=True)
    stages = {}
    for entry in out.split("\0"):
        if not entry:
            continue
        meta, path = entry.split("\t", 1)
        stages.setdefault(path, set()).add(int(meta.split()[2]))
    return stages


def read_text(path):
    try:
        with open(path, "rb") as fh:
            data = fh.read()
    except FileNotFoundError:
        return None
    if b"\0" in data[:8192]:
        return None
    try:
        return data.decode("utf-8")
    except UnicodeDecodeError:
        return None


def write_text(path, text):
    with open(path, "w", encoding="utf-8", newline="") as fh:
        fh.write(text)


def norm(text):
    return re.sub(r"\s+", " ", text or "").strip()


def rule_resolve(ours, base, theirs, path):
    """Settle one conflict without AI. Returns (text, method, needs_review)."""
    base = base or ""
    if ours == base:
        return theirs, "rule: only upstream changed", False
    if theirs == base:
        return ours, "rule: only Mosix changed", False
    if ours == theirs or norm(ours) == norm(theirs):
        return theirs, "rule: same change on both sides", False
    lines_o = ours.splitlines(keepends=True)
    lines_t = theirs.splitlines(keepends=True)
    if path.endswith(".dart") and all(IMPORT_LINE.match(l) for l in lines_o + lines_t):
        merged = list(lines_t)
        for line in lines_o:
            if line.strip() and line not in merged:
                merged.append(line)
        return "".join(merged), "rule: imports from both sides", False
    return theirs, "rule: took upstream (Mosix change may be lost)", True


def git_show(repo, spec):
    res = subprocess.run(["git", "show", spec], cwd=repo, stdout=subprocess.PIPE,
                         stderr=subprocess.DEVNULL)
    if res.returncode != 0:
        return None
    try:
        return res.stdout.decode("utf-8")
    except UnicodeDecodeError:
        return None


def arb_merge(repo, path):
    """Three-way merge of a translation file, key by key, in upstream's layout.

    Upstream's file is the result; strings Mosix added are appended and
    strings only Mosix changed get Mosix's text. Returns None when a file is
    not plain JSON, so the normal conflict path handles it.
    """
    texts = [git_show(repo, f":{n}:{path}") for n in (1, 2, 3)]
    if texts[1] is None or texts[2] is None:
        return None
    try:
        base = json.loads(texts[0]) if texts[0] else {}
        ours = json.loads(texts[1])
        theirs = json.loads(texts[2])
    except ValueError:
        return None
    result = texts[2]
    added, replaced, skipped = [], 0, []
    for key, value in ours.items():
        if key in theirs:
            if key in base and base[key] == theirs[key] and value != base[key]:
                line = re.compile(r'^(\s*)' + re.escape(json.dumps(key)) + r':\s*(.*?)(,?)\s*$', re.M)
                m = line.search(result)
                try:
                    single = m is not None and json.loads(m.group(2)) == theirs[key]
                except ValueError:
                    single = False
                if single:
                    new = f"{m.group(1)}{json.dumps(key)}: {json.dumps(value, ensure_ascii=False)}{m.group(3)}"
                    result = result[:m.start()] + new + result[m.end():]
                    replaced += 1
                else:
                    skipped.append(key)
        elif key not in base:
            added.append((key, value))
    if added:
        end = result.rstrip().rfind("}")
        body = result[:end].rstrip()
        indent = "  "
        m = re.search(r'^(\s+)"', result, re.M)
        if m:
            indent = m.group(1)
        extra = "".join(f",\n{indent}{json.dumps(k)}: {json.dumps(v, ensure_ascii=False)}"
                        for k, v in added)
        result = body + extra + "\n" + result[end:]
    try:
        json.loads(result)
    except ValueError:
        return None
    note = f"rule: translations merged ({len(added)} Mosix string(s) kept, {replaced} Mosix text(s))"
    if skipped:
        note += f", {len(skipped)} Mosix change(s) not carried over: {', '.join(skipped[:5])}"
    return result, note, bool(skipped)


def strip_fence(text):
    m = re.match(r"^\s*```[^\n]*\n(.*?)\n?```\s*$", text, re.S)
    return m.group(1) if m else text


class Resolver:
    def __init__(self, repo, policy, rules_text, gemini):
        self.repo = repo
        self.policy = policy
        self.rules = rules_text
        self.gemini = gemini
        self.files = []
        self.ai_notes = {}

    def resolve_all(self):
        for path, stages in sorted(unmerged(self.repo).items()):
            entry = {"path": path, "stages": sorted(stages)}
            try:
                self.resolve(path, stages, entry)
            except Exception as exc:  # keep going, flag it
                entry.update(method=f"error: {exc}", needs_review=True)
                run(["git", "checkout", "--theirs", "--", path], cwd=self.repo, check=False)
                run(["git", "add", "-A", "--", path], cwd=self.repo, check=False)
            self.files.append(entry)
            log(f"  {path}: {entry.get('method')}{' [REVIEW]' if entry.get('needs_review') else ''}")
        return self.files

    def resolve(self, path, stages, entry):
        strategy = self.policy.strategy(path)
        entry["policy"] = strategy
        full = os.path.join(self.repo, path)
        if stages == {1, 2}:  # upstream deleted a file Mosix changed
            if strategy == "ours":
                run(["git", "checkout", "--ours", "--", path], cwd=self.repo)
                run(["git", "add", "--", path], cwd=self.repo)
                entry.update(method="kept Mosix file (policy)", needs_review=False)
            else:
                run(["git", "rm", "-q", "--", path], cwd=self.repo)
                entry.update(method="removed: upstream deleted it (Mosix had changed it)",
                             needs_review=True)
            return
        if stages == {1, 3}:  # Mosix deleted a file upstream changed
            run(["git", "rm", "-q", "--", path], cwd=self.repo)
            entry.update(method="kept deleted: Mosix removed it", needs_review=False)
            return
        if strategy in ("ours", "theirs"):
            run(["git", "checkout", f"--{strategy}", "--", path], cwd=self.repo)
            run(["git", "add", "--", path], cwd=self.repo)
            entry.update(method=f"took {'Mosix' if strategy == 'ours' else 'upstream'} file (policy)",
                         needs_review=False)
            return
        if path.endswith(".arb"):
            merged = arb_merge(self.repo, path)
            if merged is not None:
                text, note, review = merged
                write_text(full, text)
                run(["git", "add", "--", path], cwd=self.repo)
                entry.update(method=note, needs_review=review)
                return
        text = read_text(full)
        if text is None or not HUNK.search(text):
            side = self.policy.binary
            run(["git", "checkout", f"--{side}", "--", path], cwd=self.repo)
            run(["git", "add", "--", path], cwd=self.repo)
            entry.update(method=f"binary: took {'Mosix' if side == 'ours' else 'upstream'} file",
                         needs_review=False)
            return
        text, hunks = self.resolve_text(path, text)
        write_text(full, text)
        run(["git", "add", "--", path], cwd=self.repo)
        entry["hunks"] = hunks
        entry["needs_review"] = any(h["needs_review"] for h in hunks)
        methods = sorted({h["method"] for h in hunks})
        entry["method"] = "; ".join(methods)

    def resolve_text(self, path, text):
        matches = list(HUNK.finditer(text))
        decided = [None] * len(matches)
        pending = []
        for i, m in enumerate(matches):
            ours, base, theirs = m.group("ours"), m.group("base"), m.group("theirs")
            if base is not None and (ours == base or theirs == base or ours == theirs):
                decided[i] = dict(zip(("text", "method", "needs_review"),
                                      rule_resolve(ours, base, theirs, path)))
            else:
                pending.append(i)
        if pending and self.gemini.available:
            for kind, batch in self.plan_batches(path, text, matches, pending):
                self.settle(path, text, matches, batch, kind, decided, CONTEXT_LINES)
        for i, m in enumerate(matches):
            if decided[i] is None:
                t, method, review = rule_resolve(m.group("ours"), m.group("base"),
                                                 m.group("theirs"), path)
                words = self.policy.removed_words(path)
                if review and any(m.group("theirs").count(w) > m.group("ours").count(w)
                                  for w in words):
                    t = m.group("ours")
                    method = "rule: kept Mosix (upstream side brings back a removed feature)"
                if self.gemini.keys:
                    note = self.ai_notes.get(i) or "AI gave no usable answer"
                    method += f" ({note})"
                elif review:
                    method += " (no AI key set)"
                decided[i] = {"text": t, "method": method, "needs_review": review}
        out, last = [], 0
        hunks = []
        for i, m in enumerate(matches):
            out.append(text[last:m.start()])
            out.append(decided[i]["text"])
            last = m.end()
            line = text.count("\n", 0, m.start()) + 1
            hunks.append({"line": line, "method": decided[i]["method"],
                          "needs_review": decided[i]["needs_review"]})
        out.append(text[last:])
        return "".join(out), hunks

    def is_complex(self, path, matches, pending, i):
        """Complex: a long conflict, a file with many conflicts, or code that
        touches a feature Mosix removed."""
        m = matches[i]
        sides = [m.group("ours"), m.group("theirs"), m.group("base") or ""]
        if max(side.count("\n") for side in sides) > COMPLEX_HUNK_LINES:
            return True
        if len(pending) >= COMPLEX_HUNKS_PER_FILE:
            return True
        words = self.policy.removed_words(path)
        return any(w in side for w in words for side in sides)

    def plan_batches(self, path, text, matches, pending):
        """Group the open conflicts of a file into requests, by kind and size."""
        groups = {"complex": [], "normal": []}
        for i in pending:
            groups["complex" if self.is_complex(path, matches, pending, i) else "normal"].append(i)
        out = []
        for kind in ("complex", "normal"):
            batch, size = [], 0
            for i in groups[kind]:
                m = matches[i]
                cost = (len(m.group(0)) + 2 * CONTEXT_LINES * 80) // 3
                if batch and (len(batch) >= MAX_HUNKS[kind] or size + cost > MAX_BATCH_TOKENS):
                    out.append((kind, batch))
                    batch, size = [], 0
                batch.append(i)
                size += cost
            if batch:
                out.append((kind, batch))
        return out

    def settle(self, path, text, matches, batch, kind, decided, context, skip=()):
        """Ask the AI about a batch. A prompt or answer that is too big is split
        in halves; a single conflict is retried with less context. Conflicts
        missing from an answer are asked once more, without that model."""
        result, answers = self.ask_ai(path, text, matches, batch, kind, context, skip)
        if result.status in ("too_large", "truncated"):
            if len(batch) > 1:
                half = len(batch) // 2
                log(f"    {path}: {result.status}, splitting {len(batch)} conflicts")
                self.settle(path, text, matches, batch[:half], kind, decided, context, skip)
                self.settle(path, text, matches, batch[half:], kind, decided, context, skip)
                return
            if context > 0:
                smaller = 10 if context > 10 else 0
                log(f"    {path}: {result.status}, retrying with {smaller} lines of context")
                self.settle(path, text, matches, batch, kind, decided, smaller, skip)
                return
        for i in batch:
            if i in answers:
                review = bool(result.lite)
                decided[i] = {"text": answers[i],
                              "method": f"AI {kind} ({result.model})" + (" [Lite: check]" if review else ""),
                              "needs_review": review}
            elif result:
                self.ai_notes[i] = f"{result.model} answered without this conflict"
            else:
                self.ai_notes[i] = f"AI: {result.note or result.status}"
        missing = [i for i in batch if i not in answers]
        if result and missing and not skip:
            log(f"    {path}: {len(missing)} conflict(s) missing from the answer, asking again")
            self.settle(path, text, matches, missing, kind, decided, context, skip=(result.model,))

    def ask_ai(self, path, text, matches, batch, kind, context, skip=()):
        parts = [
            f"File: {path}\n",
            "Settle each numbered merge conflict below. OURS is the current Mosix code, "
            "BASE the old upstream code both sides started from, THEIRS the new upstream code. "
            "Follow the Mosix rules. Reply with every conflict in this exact form and nothing else:\n"
            "<<<RESOLVED n\n<final code that replaces the whole conflict>\nRESOLVED n>>>\n"
            "Write only code, no markdown fences and no conflict markers. "
            "If the conflict should become empty, put nothing between the two lines.\n",
        ]
        for n, i in enumerate(batch, 1):
            m = matches[i]
            before = text[:m.start()].splitlines(keepends=True)[-context:] if context else []
            after = text[m.end():].splitlines(keepends=True)[:context] if context else []
            parts.append(
                f"\n===== CONFLICT {n} =====\n"
                f"--- code before ---\n{''.join(before)}"
                f"--- OURS (Mosix) ---\n{m.group('ours')}"
                f"--- BASE (old upstream) ---\n{m.group('base') or '(file did not exist)'}\n"
                f"--- THEIRS (new upstream) ---\n{m.group('theirs')}"
                f"--- code after ---\n{''.join(after)}"
            )
        system = ("You merge upstream releases into Mosix Music Player, a Flutter and Rust app. "
                  "Be precise and keep the code compiling.\n\n" + self.rules)
        result = self.gemini.generate("".join(parts), system=system, kind=kind, skip=skip)
        answers = {}
        if not result:
            return result, answers
        for n, i in enumerate(batch, 1):
            m = re.search(rf"<<<RESOLVED {n}[ \t]*\n(.*?)\n?RESOLVED {n}>>>", result.text, re.S)
            if not m:
                continue
            code = strip_fence(m.group(1))
            if MARKER.search(code):
                continue
            answers[i] = code + "\n" if code.strip() else ""
        return result, answers


# --------------------------------------------------------------------------


def main():
    install_cancel_handler()
    ap = argparse.ArgumentParser()
    ap.add_argument("--mosix", required=True, help="Mosix checkout to update")
    ap.add_argument("--upstream", required=True, help="upstream clone with tags")
    ap.add_argument("--from", dest="from_tag", required=True)
    ap.add_argument("--to", dest="to_tag", required=True)
    ap.add_argument("--work", required=True)
    ap.add_argument("--report", required=True)
    args = ap.parse_args()

    work = os.path.abspath(args.work)
    if os.path.exists(work):
        shutil.rmtree(work)
    os.makedirs(work)
    policy = Policy(os.path.join(HERE, "policy.json"))
    with open(os.path.join(HERE, "MOSIX_RULES.md"), encoding="utf-8") as fh:
        rules = fh.read()

    log(f"Exporting upstream {args.from_tag} and {args.to_tag}")
    for tag, name in ((args.from_tag, "base"), (args.to_tag, "theirs")):
        export_tag(args.upstream, tag, os.path.join(work, f"{name}-raw"))
        rebrand_tree(os.path.join(work, f"{name}-raw"), os.path.join(work, name))
    copy_tracked(args.mosix, os.path.join(work, "ours"))

    repo = os.path.join(work, "merge")
    os.makedirs(repo)
    run(["git", "init", "-q", "-b", "base"], cwd=repo)
    for key, value in (("user.name", "Mosix Sync"), ("user.email", "sync@localhost"),
                       ("core.autocrlf", "false"), ("merge.conflictStyle", "diff3"),
                       ("merge.renameLimit", "50000"), ("diff.renameLimit", "50000")):
        run(["git", "config", key, value], cwd=repo)
    commit_tree(repo, os.path.join(work, "base"), f"upstream {args.from_tag}")
    run(["git", "checkout", "-q", "-b", "theirs"], cwd=repo)
    commit_tree(repo, os.path.join(work, "theirs"), f"upstream {args.to_tag}")
    run(["git", "checkout", "-q", "base"], cwd=repo)
    run(["git", "checkout", "-q", "-b", "ours"], cwd=repo)
    commit_tree(repo, os.path.join(work, "ours"), "mosix")

    log("Merging")
    run(["git", "merge", "--no-commit", "--no-ff", "theirs"], cwd=repo, check=False, capture=True)
    stats = run(["git", "diff", "--cached", "--shortstat", "HEAD"], cwd=repo, capture=True, check=False)
    conflicts = unmerged(repo)
    log(f"{len(conflicts)} conflicted file(s)")

    gemini = Gemini(job="sync")
    resolver = Resolver(repo, policy, rules, gemini)
    files = resolver.resolve_all()
    left = [p for p in unmerged(repo)]
    run(["git", "add", "-A"], cwd=repo)

    leftover_markers = []
    for path in run(["git", "diff", "--cached", "--name-only", "HEAD"], cwd=repo, capture=True).split("\n"):
        if not path:
            continue
        text = read_text(os.path.join(repo, path))
        if text and HUNK.search(text):
            leftover_markers.append(path)

    log("Writing the merged tree into the Mosix checkout")
    run(["git", "rm", "-rq", "--cached", "."], cwd=args.mosix, check=False)
    clear_worktree(args.mosix)
    copy_tracked(repo, args.mosix)
    run(["git", "add", "-A"], cwd=args.mosix)

    report = {
        "from": args.from_tag,
        "to": args.to_tag,
        "changed": stats.strip(),
        "conflicts": len(conflicts),
        "files": files,
        "unresolved": left,
        "leftover_markers": leftover_markers,
        "needs_review": [f["path"] for f in files if f.get("needs_review")],
        "gemini": gemini.summary(),
    }
    with open(args.report, "w", encoding="utf-8") as fh:
        json.dump(report, fh, indent=2)
    log(f"Done: {len(conflicts)} conflict(s), {len(report['needs_review'])} need review")


if __name__ == "__main__":
    main()
