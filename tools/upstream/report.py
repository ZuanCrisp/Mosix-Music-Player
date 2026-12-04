#!/usr/bin/env python3
"""Write the Upstream Sync report and decide whether everything is green.

    python3 report.py --dir RESULTS --out report.md [--flutter success] \
        [--rust success] [--store success] [--github-output FILE]

RESULTS holds sync.json, brand.json, guard.json, store.json and analyze.json
(any may be missing). The report is in Indonesian, for the owner of Mosix.
"""
import argparse
import json
import os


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
        checks.append(("Merge", False, "merge tidak selesai, lihat log job sync"))
    else:
        clean = not sync["unresolved"] and not sync["leftover_markers"]
        checks.append(("Merge", clean,
                       f"{sync['conflicts']} file konflik, semua selesai" if clean
                       else "masih ada konflik atau tanda konflik"))
        checks.append(("Tanpa file yang perlu review", not sync["needs_review"],
                       f"{len(sync['needs_review'])} file perlu dicek" if sync["needs_review"] else "semua konflik diselesaikan dengan yakin"))
    checks.append(("Penjaga branding", not guard["block"],
                   f"{len(guard['block'])} temuan" if guard["block"] else "bersih"))
    if analyze is None:
        checks.append(("flutter analyze", False, "tidak jalan"))
    else:
        checks.append(("flutter analyze", analyze["left"] == 0,
                       f"{analyze['left']} masalah tersisa (awal {analyze['start']})"))

    def test_check(name, value):
        if value in ("", "skipped"):
            return (name, None, "tidak dijalankan")
        return (name, value == "success", value)

    checks.append(test_check("Test Flutter", args.flutter))
    checks.append(test_check("Test Rust", args.rust))
    if store is not None and store.get("error", "").startswith("this checkout has no"):
        checks.append(("Extension store", None, "tidak ada di branch ini"))
    elif store is not None:
        ok = store.get("ran") and args.store in ("success", "")
        checks.append(("Extension store", bool(ok),
                       f"{len(store.get('changed', []))} file berubah, test: {args.store or '-'}"
                       + (f" — {store['error']}" if store.get("error") else "")))

    green = all(ok is not False for _, ok, _ in checks) and any(ok for _, ok, _ in checks)

    lines = []
    title_to = sync["to"] if sync else "?"
    title_from = sync["from"] if sync else "?"
    lines.append(f"# Laporan Upstream Sync: {title_from} → {title_to}\n")
    lines.append("**Hasil: " + ("SEMUA HIJAU ✅" if green else "TIDAK HIJAU ❌ (tidak dirilis otomatis)") + "**\n")
    if args.branch:
        lines.append(f"Branch hasil: `{args.branch}`  ")
    if args.run_url:
        lines.append(f"Log lengkap: {args.run_url}\n")
    lines.append("| Cek | Status | Keterangan |\n|---|---|---|")
    for name, ok, note in checks:
        lines.append(f"| {name} | {ICON[ok]} | {note} |")
    lines.append("")

    if sync:
        g = sync.get("gemini") or {}
        lines.append("## AI (Gemini)\n")
        if g.get("keys"):
            lines.append(f"- API key terpasang: {g['keys']}")
            lines.append(f"- Model (urutan dipakai): {', '.join(g.get('models') or []) or '-'}")
            used = g.get("answers_by_model") or {}
            lines.append(f"- Jawaban dipakai per model: {', '.join(f'{k}: {v}' for k, v in used.items()) or 'tidak ada'}")
            for event in (g.get("events") or [])[-10:]:
                lines.append(f"- {event}")
        else:
            lines.append("- Tidak ada API key Gemini, semua konflik diselesaikan dengan aturan (non-AI).")
        lines.append("")

        lines.append(f"## Konflik ({sync['conflicts']} file)\n")
        lines.append(f"Perubahan total: {sync.get('changed') or '-'}\n")
        if sync["files"]:
            lines.append("| File | Cara diselesaikan | Perlu review |\n|---|---|---|")
            for f in sync["files"]:
                lines.append(f"| `{f['path']}` | {f.get('method', '-')} | {'⚠️ ya' if f.get('needs_review') else 'tidak'} |")
            lines.append("")
        if sync["needs_review"]:
            lines.append("### File yang perlu Anda cek\n")
            lines.append("Di file ini konflik diselesaikan tanpa AI dengan mengambil versi upstream, "
                         "jadi perubahan khas Mosix di bagian itu mungkin hilang:\n")
            for p in sync["needs_review"]:
                lines.append(f"- `{p}`")
            lines.append("")

    lines.append("## Penjaga branding\n")
    if guard["block"]:
        for item in guard["block"][:60]:
            lines.append(f"- ❌ {item}")
    else:
        lines.append("- ✅ Tidak ada nama upstream baru, fitur yang dihapus tidak kembali.")
    for item in guard.get("warn", [])[:30]:
        lines.append(f"- ⚠️ {item}")
    if brand:
        lines.append(f"- Logo & ikon digambar ulang dengan logo Mosix: {'ya' if brand.get('ran') else 'tidak'}"
                     f" ({len(brand.get('files', []))} file berubah)")
    lines.append("")

    if analyze:
        lines.append("## flutter analyze\n")
        for r in analyze.get("rounds", []):
            ai = r.get("ai", [])
            kept = sum(1 for a in ai if a["kept"])
            lines.append(f"- Putaran {r['round']}: {r['after_rules']} masalah setelah perbaikan otomatis, "
                         f"AI memperbaiki {kept}/{len(ai)} file, sisa {r['after']}")
        for issue in analyze.get("issues", [])[:40]:
            lines.append(f"  - `{issue['path']}:{issue['line']}` {issue['code']}: {issue['message'][:150]}")
        lines.append("")

    if store and store.get("changed"):
        lines.append(f"## Extension store (upstream {store.get('commit', '')})\n")
        for p in store["changed"][:40]:
            lines.append(f"- `{p}`")
        lines.append("")

    lines.append("## Arti \"semua hijau\"\n")
    lines.append("Merge selesai tanpa file yang perlu review, penjaga branding bersih, "
                 "`flutter analyze` tanpa masalah, dan test Flutter, Rust serta extension store lulus. "
                 "Kalau semua itu terpenuhi dan rilis otomatis aktif, workflow langsung merilis.")

    text = "\n".join(lines) + "\n"
    with open(args.out, "w", encoding="utf-8") as fh:
        fh.write(text)
    print(text)
    if args.github_output:
        with open(args.github_output, "a", encoding="utf-8") as fh:
            fh.write(f"green={'true' if green else 'false'}\n")


if __name__ == "__main__":
    main()
