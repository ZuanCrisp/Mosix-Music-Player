# Update Mosix dari versi Mornye baru

Panduan untuk memasukkan versi baru Mornye (aplikasi) dan Mornye-Extension
(store extension) ke Mosix, tanpa kehilangan branding dan fitur khas Mosix.
Bisa dikerjakan oleh manusia atau agent AI yang punya terminal.

## Isi folder ini

| File | Gunanya |
|---|---|
| `merge_upstream.py` | Satu perintah: unduh versi lama + baru, ganti nama ke Mosix, merge 3 arah, tulis hasilnya ke repo |
| `rebrand.py` | Aturan ganti nama Mornye → Mosix (ID `com.zarz.mornye` → `com.zuancrisp.mosix`, path file, nama repo) |
| `check_brand.py` | Mengecek branding dan aturan Mosix masih utuh (dipakai juga oleh CI) |
| `pr_body.py` | Menulis judul dan isi pull request |
| `test_upstream.py` | Tes untuk script-script ini (jalan di CI) |
| `latest.py` | Mencari versi upstream terbaru yang belum masuk |
| `upstream.json` | Versi upstream yang terakhir dimasukkan. Diperbarui otomatis oleh `merge_upstream.py` |

Butuh: `git`, Python 3.9+, Flutter dan Rust (untuk tes). Checkout harus bersih
(tidak ada perubahan yang belum di-commit).

## Lewat tombol di GitHub (tanpa AI)

Workflow `.github/workflows/upstream.yml` dijalankan manual (tidak terjadwal):
Actions → Upstream update → Run workflow. Aplikasi dan store extension dicek
sendiri-sendiri. Kalau ada versi baru, workflow:

1. memformat versi Mornye lama dan baru dengan cara yang sama seperti Mosix,
   supaya beda format tidak dihitung bentrok, lalu menggabungkannya di branch `upstream/app-vX.Y.Z` atau
   `upstream/extension-<commit>`;
2. merapikan format kode Dart dan Rust;
3. mengecek aturan branding Mosix (`check_brand.py`), termasuk semua gambar
   dan gambar vektor logo;
4. membuka **pull request** berbahasa Inggris: ringkasan, daftar perubahan
   (Added / Improved / Fixed), versi extension lama dan baru, hasil cek
   branding, file yang bentrok, dan langkah setelah merge;
5. menjalankan CI di branch itu, kalau tidak ada bentrok.

Kalau ada bentrok atau aturan yang rusak, PR dibuat sebagai **draft**. PR draft
tidak punya tombol Merge, jadi update yang belum jadi tidak bisa masuk ke
`main` karena salah klik. Workflow Release juga berhenti di langkah pertama
kalau `check_brand.py` gagal.

Cara membaca PR-nya:

- **"No conflicts and all Mosix checks passed"** dan centang CI di bawah hijau:
  klik Merge. Untuk aplikasi, lanjut Actions → Release → Run workflow dengan
  versi dikosongkan.
- **Draft / "Do not merge yet"**: ada bentrok, langkah yang gagal, atau aturan
  Mosix yang rusak. Jangan klik "Ready for review". Mosix yang sekarang tetap
  jalan normal, jadi PR ini boleh dibiarkan atau ditutup. Kalau mau dibereskan,
  isi PR-nya sudah memuat teks siap salin untuk AI apa pun yang bisa mengedit
  repo (Claude Code, Codex, Copilot, Cursor, Gemini CLI). Setelah beres: tunggu
  CI hijau, klik "Ready for review", lalu Merge.
- **CI merah**: jangan Merge. Klik "Re-run failed jobs" sekali; kalau tetap merah,
  berikan log-nya ke AI seperti di atas.

Tidak ada yang masuk ke `main` sebelum PR di-merge. PR yang ditutup dibuat ulang
dari `main` terbaru kalau workflow dijalankan lagi, jadi PR yang macet cukup
ditutup lalu dijalankan ulang. PR lama otomatis ditutup kalau ada versi yang
lebih baru. Salah merge? Klik **Revert** di PR itu, lalu Merge PR revert-nya;
versi tadi akan ditawarkan lagi.

`MOSIX_TOKEN` hanya dipakai untuk push file workflow yang berubah. Kalau
kedaluwarsa, update tetap jalan tanpa perubahan `.github/workflows` dan muncul
peringatan di halaman run. Release tidak memakai token itu.

Untuk mematikan otomatisasi, hapus file workflow itu.

Aturan branding ada di `check_brand.py` dan juga dicek CI di setiap PR. Kalau
ada kustomisasi Mosix baru yang tidak boleh hilang, tambahkan satu baris di
`RULES`. Cek sendiri: `python3 scripts/upstream/check_brand.py`.

## Langkah singkat (manual)

```bash
git checkout dev && git pull
python3 scripts/upstream/merge_upstream.py app v5.5.2        # ganti dengan tag baru
```

Untuk store extension (branch `main` atau commit tertentu):

```bash
python3 scripts/upstream/merge_upstream.py extension main
```

Script mencetak jumlah file yang berubah dan **daftar file yang bentrok**.
Semua hasil sudah di-stage, tapi belum di-commit.

## Setelah script selesai

1. **Selesaikan bentrok.** Cari penanda di file yang didaftar script:
   ```bash
   git grep -n -e '^<<<<<<<' -e '^>>>>>>>'
   ```
   Bagian `ours` = Mosix, bagian `theirs` = Mornye baru. Ambil perbaikan dari
   Mornye, tapi pertahankan kustomisasi Mosix (lihat checklist di bawah).
2. **Cek kode ganda.** Merge yang "bersih" pun bisa membuat blok kode yang
   sama muncul dua kali (pernah terjadi di `windows/runner/main.cpp` dan tes
   link settings). Karena itu langkah 3–5 wajib walaupun tidak ada bentrok.
3. **Regenerasi dan cek Flutter:**
   ```bash
   dart scripts/gen_l10n.dart
   flutter pub get
   flutter analyze
   dart format lib test integration_test
   flutter test
   ```
4. **Cek Rust:**
   ```bash
   cd rust_backend && cargo fmt --all && cargo test --workspace && cd ..
   ```
5. **Cari nama lama yang bocor ke tampilan:**
   ```bash
   git grep -n -i "mornye" -- lib android ios macos windows linux | grep -v "mornye://\|mornye_lyrics\|mornye-preview\|mornye-backup"
   ```
   Yang tersisa harus termasuk daftar "Nama lama yang sengaja tidak diganti"
   di `docs/MOSIX.md`.
6. **Versi dan catatan rilis:** `pubspec.yaml` mengikuti versi Mornye
   (misal `5.5.2+183`), tambahkan entri di `CHANGELOG.md`.
7. **Commit di `dev`, lalu push ke `main`:**
   ```bash
   git commit -m "Merge upstream 5.5.2"
   git push origin dev && git push origin dev:main
   ```
   Pesan commit **jangan menyebut "Mornye"** (pakai "upstream").
8. **Rilis:** GitHub → Actions → Release → Run workflow. Versi dikosongkan saja:
   dibaca dari `pubspec.yaml`. Versi yang tidak cocok ditolak.

## Checklist kustomisasi Mosix (jangan sampai hilang)

- ID `com.zuancrisp.mosix`, nama Mosix, `mosix.exe`, logo M, Mosix Theme.
- Installer Windows: publisher ZuanCrisp, AppId `{161CFA76-E04E-4C06-ADEC-C755046A6274}`,
  folder data `ZuanCrisp\Mosix` (dan pemindahan folder lama di `windows/runner/main.cpp`).
- Tanpa paksaan update (`UpdateChecker.forceUpdateThreshold` dibuat tidak
  pernah tercapai) dan tanpa menu donasi atau Telegram.
- Logo M di semua ikon, layar pembuka, onboarding dan QR. Kalau upstream
  menambah ikon baru: `python3 scripts/generate_brand_assets.py`, yang juga
  memperbarui `scripts/brand_images.json`.
- Kode khas Mosix ada di file sendiri supaya jarang bentrok:
  `lib/widgets/desktop/desktop_docked_bar.dart` (bar pemutar bawah),
  `lib/widgets/playlist_from_folder.dart`, `lib/widgets/catalog_playlist_sort.dart`.
- Update, pengumuman (`config/remote_config.json`), store extension dan
  AltStore dari repo ZuanCrisp/Mosix-Music-Player.
- Format extension hanya `.mosix-ext` dan `.sflx`.
- Discord: Application ID `808019919231909898`, "Listening to Mosix", SDK
  Android di `third_party/discord/`.
- Folder playlist ("Create playlist from folder") jangan disentuh.
- Server zarz dan identitas kompatibilitas (`mornye://`, `X-Zarz-Ticket`,
  `x-mornye-...`, `MORNYE-V2-...`) tetap seperti upstream.
- `NOTICE` (credit zarzet) wajib tetap ada.

## Kalau ada yang salah

Sebelum commit, semua perubahan bisa dibatalkan dengan:

```bash
git reset --hard HEAD && git clean -fd
```

Perintah ini juga mengembalikan `upstream.json`. Lalu jalankan ulang script.
Hati-hati: perintah ini membuang **semua** perubahan yang belum di-commit.

## Catatan teknis

- Base merge = versi upstream di `upstream.json`, versi Mornye baru di-rebrand
  dulu sebelum digabung, jadi yang tampil sebagai bentrok hanya baris yang
  diubah oleh Mosix **dan** oleh Mornye.
- File yang sengaja dihapus Mosix tetap terhapus, kecuali Mornye mengubahnya
  lagi (muncul sebagai bentrok `DU`/`UD`).
- Store extension Mosix memang berbeda dari upstream (misal `minAppVersion`
  dihapus, user agent `Mosix`). Perbedaan itu dipertahankan oleh merge.
- Kalau aturan ganti nama perlu ditambah, ubah `rebrand.py`.
- Aturan per bagian di `upstream.json`:
  - `keep_deleted`: file yang dihapus Mosix tetap terhapus walaupun upstream
    mengubahnya (misal `registry-unified.json`, tes Python, `.github/`);
  - `ours`: file hasil generate (`registry.json`, `extensions/*.sflx`) tetap
    versi Mosix kalau bentrok, lalu dibuat ulang oleh perintah `after`
    (`python3 scripts/build_packages.py`), jadi versi dan hash ikut terbaru.
- Kalau `after` tidak jalan karena masih ada bentrok, jalankan sendiri setelah
  bentrok selesai: `cd extension-store && python3 scripts/build_packages.py`.
- Setelah merge store, bandingkan versi tiap extension dengan upstream. Kalau
  ada yang tertinggal (pernah terjadi pada Apple Music), ambil versi upstream
  utuh lalu terapkan lagi kustomisasi Mosix (homepage, deskripsi, tanpa
  `minAppVersion`, user agent `Mosix`).
- `original` di `upstream.json`: file yang diambil **persis** dari upstream, tanpa
  ganti nama. Isinya extension yang server-nya mengecek paket
  (`sharedDeviceVerification` di manifest): Amazon, Apple Music, Beatport,
  Deezer, Qobuz, Tidal. Server hanya menerima paket yang hash-nya ada di daftar
  publiknya, dan itu paket asli upstream. Jangan mengubah satu huruf pun di
  `sources/` atau `.sflx`-nya. Extension baru yang mulai memakai pengecekan ini
  dimasukkan ke daftar secara otomatis oleh `merge_upstream.py`.
- `check_brand.py --online` mencocokkan paket itu dengan daftar server. Workflow
  Upstream update menjalankannya; kalau ada yang belum disetujui, PR-nya Draft.
- `registry.json` store digabung per extension (`merge_registry`): extension baru
  ikut masuk, yang dihapus upstream ikut hilang, dan kata-kata Mosix tetap.
- `commit` di `upstream.json`: commit yang benar-benar digabung, supaya tetap
  benar walaupun upstream memindahkan tag-nya.
- `latest.py` mencari versi upstream terbaru yang belum masuk (tag stabil
  `vX.Y.Z` untuk aplikasi, commit terbaru `main` untuk store extension).
