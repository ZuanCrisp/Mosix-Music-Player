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

   Urutan model dan cara pindah key/model dijelaskan di bagian
   [Sistem fallback AI](#sistem-fallback-ai). Kalau semua habis, dipakai
   resolver aturan, dan file itu ditandai "perlu review".
5. Update extension store dari upstream (`store_sync.py`).
6. Gambar ulang logo dan ikon dengan logo Mosix (`brand.py`).
7. Perbaiki error `flutter analyze` (`analyze_fix.py`):
   - aturan non-AI dulu: hapus import yang tidak dipakai, hapus salinan file
     lama yang tidak dipakai di mana pun, arahkan import ke file yang pindah,
     dan hapus argumen fitur yang sudah dihapus Mosix (`policy.json` →
     `analyze.removed_parameters`);
   - sisanya oleh Gemini, dengan petunjuk dari kode (method yang benar-benar
     ada di class, lokasi file yang pindah). Jawaban AI hanya dipakai kalau
     masalah berkurang dan tidak ada masalah jenis baru.

   Kode Rust juga dirapikan dengan `cargo fmt`, karena penggantian nama
   mengubah panjang baris.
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
| Tanpa perubahan kode AI yang perlu dicek | AI tidak mengubah kode aplikasi (`lib/`) untuk memperbaiki error. Perubahan seperti itu biasanya menyesuaikan kode Mosix ke API upstream yang berubah: lolos compile, tapi belum tentu perilakunya sama |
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
3. Cek key: buka **Actions → Upstream Sync Key Check → Run workflow**. Hasilnya
   tabel model × key di halaman run (aktif, ditolak, atau model tidak tersedia).
4. Opsional: urutan model diatur di `models.json`. Variable `GEMINI_MODELS`
   (tab *Variables*, id dipisah koma, terbaik dulu) menggantikan daftar itu
   untuk sementara tanpa mengubah file.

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

## Sistem fallback AI

Pengaturannya ada di `models.json`. Kodenya di `gemini.py`.

### 1. Urutan model

| No | Model | Id API |
|---|---|---|
| 1 | Gemini 4 Hydrogen | `gemini-4-hydrogen` |
| 2 | Gemini 3.8 Flash | `gemini-3.8-flash` |
| 3 | Gemini 3.7 Flash | `gemini-3.7-flash` |
| 4 | Gemini 3.6 Flash | `gemini-3.6-flash` |
| 5 | Gemini 3.5 Flash | `gemini-3.5-flash` |
| 6 | Gemini 3 Flash | `gemini-3-flash` |
| 7 | Gemini 3.5 Flash Lite | `gemini-3.5-flash-lite` |

Urutan ini berlaku di **setiap** API key, karena kuota Google dihitung per key
per model. Saat mulai, sistem membaca daftar model milik tiap key dan mencari
id yang cocok. Contohnya, kalau yang ada `gemini-3.8-flash-preview`, versi itu
yang dipakai. Model yang tidak ada di sebuah key dilewati khusus untuk key itu.

### 2. Reasoning biasa dan reasoning kompleks

| | Biasa (`normal`) | Kompleks (`complex`) |
|---|---|---|
| Dipakai untuk | Konflik kecil; file analyzer yang hanya punya ≤ 3 warning/info | Konflik > 25 baris; file dengan ≥ 5 konflik; kode yang menyentuh fitur yang sudah dihapus Mosix; file analyzer yang punya ERROR atau > 3 masalah |
| Urutan | 2 → 3 → 4 → 5 → 6 → 7, lalu 1 sebagai cadangan terakhir | 1 → 2 → 3 → 4 → 5 → 6 → 7 |
| Thinking | `low` (cepat) | `high` (berpikir lebih dalam) |
| Batas waktu per request | 180 detik | 300 detik |
| Kalau model sedang kena limit | Langsung turun ke model berikutnya | Tunggu model yang lebih bagus sampai 65 detik, baru turun |
| Konflik per request | sampai 10 | sampai 4 |
| Jawaban dari Lite (7) | Dipakai biasa | Dipakai, tapi ditandai **perlu review** (tidak hijau) |

Biasa mulai dari Flash supaya kuota Hydrogen tersisa untuk pekerjaan yang
sulit.

### 3. Rotasi key (`GEMINI_API_KEY_1` sampai `_4`)

- Satu request mencoba model satu per satu sesuai urutan. Untuk setiap model,
  semua key dicoba dulu sebelum turun ke model berikutnya. Jadi model bagus
  dipakai di semua key dulu, baru model yang lebih rendah.
- Key bergilir (round-robin). Request berikutnya mulai dari key setelah key
  yang terakhir menjawab, jadi limit per menit terbagi ke 4 key.
- Setiap pasangan model+key punya status sendiri: siap, istirahat sampai jam
  tertentu, kuota harian habis, atau tidak tersedia. Key yang ditolak Google
  tidak dipakai lagi untuk semua model.
- Kalau semua key di semua model habis atau ditolak, AI berhenti dan sisa
  pekerjaan memakai resolver aturan.

### 4. Retry, cooldown dan kapan berhenti

| Kondisi | Yang dilakukan | Cooldown |
|---|---|---|
| 429, limit per menit (RPM/TPM) | Pindah ke key berikutnya di model yang sama | Sesuai `retryDelay` dari Google, atau 60 detik |
| 429 empat kali beruntun di model+key yang sama | Dianggap habis | Sampai proses selesai |
| 429, kuota harian (RPD), atau `retryDelay` > 5 menit | Model+key itu habis, pindah key | Sampai proses selesai (kuota reset tengah malam waktu Pasifik) |
| 429 dengan limit 0 | Key ini tidak punya kuota untuk model ini, dilewati | Sampai proses selesai |
| 429 karena prompt lebih besar dari batas token per menit | Turun ke model berikutnya, atau prompt dipecah | Tanpa cooldown |
| 500 / error server lain | Ulang 2× di key yang sama (2 dan 4 detik), lalu pindah key | 30 detik |
| 503 (server penuh) | Ulang 1× setelah 5 detik, lalu turun model | 60 detik untuk model itu di semua key |
| 504 / request habis waktu | Pindah key; kalau terjadi 2× di model yang sama, turun model | 120 detik |
| 499 (dibatalkan server) | Ulang 1× setelah 2 detik, lalu pindah key | 30 detik |
| Error jaringan | Ulang sampai 3× (2, 4, 8 detik) | Tanpa cooldown |
| 400 "thinking tidak didukung" | Ulang langsung tanpa pengaturan thinking, dan diingat untuk model itu | Tanpa cooldown |
| Jawaban kosong | Turun model | Tanpa cooldown |
| Jawaban diblokir (safety, recitation) | Turun model | Tanpa cooldown |

**Langsung berhenti, tanpa fallback**:

- Untuk satu request: 400 (request salah) dua kali, atau jawaban diblokir dua
  kali. Konflik itu diselesaikan dengan aturan dan ditandai perlu review.
- Untuk satu key: 400 `API_KEY_INVALID`, 401, 403, atau `FAILED_PRECONDITION`
  (misalnya region atau billing). Key itu tidak dipakai lagi.
- Untuk seluruh AI:
  - tidak ada key;
  - semua key ditolak;
  - semua model di semua key habis;
  - jaringan ke Google gagal 6× berturut-turut;
  - batas waktu AI habis (merge 50 menit, analyze 30 menit).

  Sisa pekerjaan dikerjakan dengan aturan.
- Untuk seluruh workflow: run dibatalkan dari tab Actions (tombol *Cancel*).
  Proses langsung berhenti tanpa fallback. Tidak ada push, tidak ada rilis.

Satu request menunggu total maksimal 4 menit untuk slot yang sedang
istirahat. Lewat dari itu, request menyerah dan konflik itu memakai aturan.

### 5. Request dibatalkan dan prompt terlalu besar

- **Request dibatalkan atau habis waktu**: jawaban yang terpotong dibuang dan
  tidak pernah dipakai, lalu request diulang sesuai tabel di atas.
- **Run dibatalkan**: sinyal pembatalan GitHub langsung menghentikan Python.
  Langkah rilis juga tidak jalan saat run dibatalkan, walaupun
  `force_release` aktif.
- **Prompt melebihi batas input**:
  - Sebelum mengirim, ukuran prompt dihitung dengan perkiraan sekitar 3,2
    karakter per token.
  - Hasilnya dibandingkan dengan `inputTokenLimit` tiap model dari daftar
    model Google.
  - Model yang tidak muat dilewati tanpa cooldown.
  - Prompt di atas 200.000 token tidak dikirim sama sekali.
- **Kalau tetap terlalu besar, atau jawaban terpotong** (`MAX_TOKENS`):
  - Untuk merge:
    1. kumpulan konflik dibagi dua, terus sampai tinggal 1 konflik;
    2. lalu konteks di sekitar konflik dikurangi: 40 baris, lalu 10, lalu 0;
    3. kalau masih tidak muat, konflik diselesaikan dengan aturan dan ditandai
       perlu review.
  - Untuk analyze: jendela kode dikecilkan dari ±30 baris ke ±8 baris. Kalau
    masih tidak muat, file itu dilewati.
- **Batas output**: `maxOutputTokens` diisi dengan `outputTokenLimit` model
  itu. Satu permintaan merge dibatasi sekitar 60.000 token, supaya jawabannya
  muat.
- **Jawaban tanpa sebagian konflik**: konflik yang hilang ditanyakan sekali
  lagi ke model lain.

Laporan di Issue menampilkan tabel model × key: berapa jawaban per slot, mana
yang habis, mana yang ditolak, dan kejadian terakhir.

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
- `uninstall`: copot sistem ini dari repo (folder `tools/upstream` dan semua
  workflow `upstream-*.yml`).

Kalau `uninstall` gagal karena izin token, hapus manual di github.com: folder
`tools/upstream/`, `.github/workflows/upstream-sync.yml`,
`.github/workflows/upstream-check.yml` dan `.github/workflows/upstream-cleanup.yml`. Aplikasi Mosix tidak bergantung
pada sistem ini, jadi menghapusnya tidak mengubah apa pun di aplikasi.

## File di folder ini

| File | Isi |
|---|---|
| `MOSIX_RULES.md` | Aturan branding dan kustomisasi Mosix (dibaca Gemini) |
| `policy.json` | File mana selalu Mosix, mana selalu upstream, dan aturan penjaga branding |
| `UPSTREAM_VERSION` | Versi upstream yang sedang dipakai `main` |
| `models.json` | Urutan model Gemini, beda biasa/kompleks, batas waktu dan limit |
| `sync.py`, `gemini.py`, `rebrand.py` | Merge dan penyelesaian konflik |
| `store_sync.py`, `brand.py`, `analyze_fix.py`, `guard.py`, `report.py` | Langkah setelah merge |
