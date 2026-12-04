# Upstream Sync

Upstream Sync membawa rilis baru dari upstream ke Mosix, lengkap sampai
rilis, tanpa mengubah branding Mosix. Semuanya jalan di GitHub Actions dan
gratis, karena memakai API key Google Gemini Anda sendiri. Kalau kuota
Gemini habis, workflow tetap jalan dengan resolver aturan (non-AI).

## Alurnya

1. Cek versi upstream terbaru, atau versi yang Anda tulis.
2. Rebrand kode upstream versi lama dan baru ke nama Mosix (`rebrand.py`).
3. Merge 3 arah: upstream lama (base), Mosix sekarang (ours), dan upstream
   baru (theirs).
4. Selesaikan konflik (`sync.py`), sesuai `policy.json`:
   - file milik Mosix (README, logo, ikon, extension store) selalu versi Mosix;
   - file terjemahan `.arb` digabung per teks;
   - sisanya oleh Gemini, memakai aturan di `MOSIX_RULES.md`.

   Gemini dicoba dari model terbaik (Pro) sampai Lite, dengan semua key. Kalau
   kena limit, pindah ke key atau model berikutnya. Kalau semua habis, dipakai
   resolver aturan, dan file itu ditandai "perlu review".
5. Update extension store dari upstream (`store_sync.py`).
6. Gambar ulang logo dan ikon dengan logo Mosix (`brand.py`).
7. Perbaiki error `flutter analyze`, dengan aturan dan Gemini
   (`analyze_fix.py`).
8. Penjaga branding (`guard.py`) membuat hasilnya tidak hijau kalau ada:
   - nama upstream baru,
   - fitur yang sudah dihapus muncul lagi (donasi, Telegram, forced update,
     min versi extension),
   - gambar baru di folder ikon.
9. Hasil di-push ke branch `upstream-sync/<branch>/<versi>`.
10. Test Flutter, Rust dan extension store dijalankan.
11. Laporan dibuat sebagai Issue di repo. Kalau **semua hijau**, hasil
    di-merge ke branch tujuan lalu workflow Release dijalankan otomatis.

## Arti "semua hijau"

Semua ini harus lulus:

| Cek | Artinya |
|---|---|
| Merge | Semua konflik selesai, tidak ada tanda konflik tersisa |
| Tanpa file "perlu review" | Tidak ada konflik yang terpaksa diselesaikan tanpa AI dengan menebak |
| Penjaga branding | Tidak ada nama upstream baru, fitur yang dihapus tidak kembali, tidak ada logo asing |
| flutter analyze | 0 masalah |
| Test Flutter, Rust, extension store | Lulus semua |

Kalau satu saja merah, tidak ada yang dirilis. Anda dapat Issue berisi
laporan: apa yang merah dan file mana yang perlu dicek.

## Persiapan (sekali saja)

1. **API key Gemini.** Buat di https://aistudio.google.com/apikey (gratis).
   Di repo GitHub buka **Settings → Secrets and variables → Actions → New
   repository secret**, lalu isi:
   - `GEMINI_API_KEY_1`
   - `GEMINI_API_KEY_2`
   - `GEMINI_API_KEY_3`
   - `GEMINI_API_KEY_4`

   Satu key per secret. Bisa sampai `GEMINI_API_KEY_5`, dan boleh kurang dari 4.
2. **`MOSIX_TOKEN`** sudah ada. Token ini perlu izin **workflow** (token
   classic: centang `workflow`; fine-grained: *Workflows: Read and write*),
   karena update upstream biasanya ikut mengubah file workflow.
3. Opsional: variable `GEMINI_MODELS` (tab *Variables*) untuk menentukan
   sendiri urutan model, misalnya `gemini-2.5-pro,gemini-2.5-flash,gemini-2.5-flash-lite`.
   Kalau kosong, model dipilih otomatis dari yang tersedia untuk key Anda.

## Cara pakai setiap ada rilis upstream baru

1. Buka tab **Actions**, pilih **Upstream Sync**, lalu klik **Run workflow**.
2. Biarkan isian default:
   - `to_version`: `latest`
   - `target_branch`: `main`
   - `auto_release`: aktif
3. Klik **Run workflow**. Sekitar 1–2 jam kemudian ada Issue berisi laporan.
   Kalau semua hijau, workflow Release sudah jalan otomatis.

Isian lain:

| Isian | Kegunaan |
|---|---|
| `to_version` | Versi upstream yang diambil, misalnya `v5.6.0`. `latest` = rilis stabil terbaru |
| `target_branch` | Branch Mosix yang diupdate |
| `from_version` | Versi upstream yang sekarang dipakai. Kosong = isi file `UPSTREAM_VERSION` |
| `release_version` | Tag rilis. Kosong = sama dengan versi upstream. Akhiran `-preview` membuat pre-release: tidak ditawarkan sebagai update dan tidak mengubah AltStore |
| `auto_release` | Rilis otomatis kalau semua hijau |
| `force_release` | Rilis walaupun tidak hijau. Hanya untuk uji coba |
| `sync_store` | Ikut update extension store |

## Kalau hasilnya tidak hijau

Buka Issue laporannya. Ada tiga pilihan:
- perbaiki sendiri file yang ditandai di branch `upstream-sync/...`, lalu
  merge ke `main` dan jalankan **Release**;
- jalankan ulang besok, karena kuota Gemini gratis reset tiap hari;
- minta bantuan AI chat (gratis) dengan menempel file yang ditandai beserta
  isi `MOSIX_RULES.md`.

## Menghapus atau membatalkan

Buka **Actions**, pilih **Upstream Sync Cleanup**, lalu **Run workflow**:
- `remove_prereleases`: hapus semua pre-release (rilis uji coba) beserta tagnya;
- `remove_branches`: hapus branch `upstream-sync/*` dan `trial`;
- `uninstall`: copot sistem ini dari repo (folder `tools/upstream` dan kedua
  workflow-nya).

Kalau `uninstall` gagal karena izin token, hapus manual di github.com: folder
`tools/upstream/`, `.github/workflows/upstream-sync.yml` dan
`.github/workflows/upstream-cleanup.yml`. Aplikasi Mosix tidak bergantung
pada sistem ini, jadi menghapusnya tidak mengubah apa pun di aplikasi.

## File di folder ini

| File | Isi |
|---|---|
| `MOSIX_RULES.md` | Aturan branding dan kustomisasi Mosix (dibaca Gemini) |
| `policy.json` | File mana selalu Mosix, mana selalu upstream, dan aturan penjaga branding |
| `UPSTREAM_VERSION` | Versi upstream yang sedang dipakai `main` |
| `sync.py`, `gemini.py`, `rebrand.py` | Merge dan penyelesaian konflik |
| `store_sync.py`, `brand.py`, `analyze_fix.py`, `guard.py`, `report.py` | Langkah setelah merge |
