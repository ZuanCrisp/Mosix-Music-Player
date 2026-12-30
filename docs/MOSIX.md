# Mosix: branding, ketergantungan, dan rencana kalau Mornye tutup

Dokumen pemilik proyek. Kondisi per 29 Desember 2026, versi **5.6.1+185**.

Mosix adalah fork dari pemutar musik open source **Mornye** karya zarzet
(`mornyeapp/Mornye` untuk aplikasi, `mornyeapp/Mornye-Extension` untuk store
extension). Repo ini berisi seluruh source code Mosix dan bisa di-build tanpa
repo upstream.

---

## 1. Branding Mosix

### Identitas

| Bagian | Mornye (upstream) | Mosix |
|---|---|---|
| Nama aplikasi | Mornye | **Mosix** |
| ID aplikasi (semua platform) | `com.zarz.mornye` | `com.zuancrisp.mosix` |
| Nama program | `mornye.exe` / `mornye` | `mosix.exe` / `mosix` |
| Package Dart | `mornye` | `mosix` (`package:mosix/...`) |
| Crate Rust | `mornye-*` | `mosix-*` |
| Repo | `mornyeapp/Mornye` | `ZuanCrisp/Mosix-Music-Player` |
| Copyright di aplikasi | zarzet | `© 2026 ZuanCrisp` |

### Tampilan

- Logo **M** perak (`logo.svg`, `assets/brand/logo/`) dan tulisan "Mosix".
  Semua ikon platform, pilihan ikon warna, ikon Natal (15–31 Desember) dan tanda
  di layar pembuka dibuat oleh `scripts/generate_brand_assets.py`. Daftarnya ada di
  `scripts/brand_images.json`; CI gagal kalau ada ikon yang bukan M.
- Ikon notifikasi Android: M putih
  (`android/app/src/main/res/drawable/ic_notification_mosix.xml`).
- Gaya tampilan **"Mosix Theme"**, default di Android.
- **Player bar desktop** gaya Spotify, menempel penuh di bawah jendela
  (`lib/widgets/desktop/desktop_docked_bar.dart`). Jendela yang lebih sempit dari
  860 px memakai "capsule" upstream karena bar penuh tidak muat.

### Windows

- `CompanyName` dan publisher installer: **ZuanCrisp**.
- Installer punya ID sendiri: `{161CFA76-E04E-4C06-ADEC-C755046A6274}`.
  Installer otomatis meng-uninstall Mosix lama yang masih memakai ID Mornye.
- Data: `%AppData%\ZuanCrisp\Mosix` dan `%LocalAppData%\ZuanCrisp\Mosix`.

### Fitur yang berbeda dari upstream (dipertahankan di setiap merge)

- **Tidak ada paksaan update.** Dialog update selalu bisa ditunda.
- **Extension tidak punya syarat versi aplikasi minimum.**
- **Tanpa menu donasi/Support Development** dan tanpa bagian Social/Telegram di About.
- **Create playlist from folder**, urutan lagu di playlist online (A–Z dan Z–A),
  dan musik pause saat aplikasi
  lain memutar suara.
- Filter lagu di playlist memakai **Find in this list** dari upstream (sejak 5.6.0),
  yang mencari judul, artis dan album seperti filter Mosix dulu.
- **Enam extension memakai paket asli upstream** (Amazon, Apple Music, Beatport,
  Deezer, Qobuz, Tidal), tanpa diubah, karena server-nya hanya menerima paket itu.
  Di layar tetap tertulis Mosix. Penjelasan ada di `scripts/upstream/README.md`,
  bagian `original`.
- **Discord** (lihat bagian 3) di **desktop dan Android**, tidak ditawarkan di iPhone.
- **Backup** baru bernama `mosix_backup_`. Backup lama tetap bisa di-restore.
- **Format extension:** hanya `.mosix-ext` dan `.sflx`. Store resmi Mosix memakai `.sflx`,
  jadi format itu wajib tetap ada. `.mornye-ext` dan `.spotiflac-ext` sudah tidak diterima.
  File dengan akhiran itu cukup diganti namanya menjadi `.mosix-ext` karena isinya sama.

### Semua dilayani dari repo ini

- **Update aplikasi:** dari release repo ini. HP memakai tag `vX.Y.Z`, desktop memakai tag
  `vX.Y.Z-desktop`.
- **Pengumuman:** `config/remote_config.json` di branch `main`.
- **Store extension:** `extension-store/registry.json`. Pada instalasi baru, extension
  store dipasang otomatis.
- **Sumber AltStore:** `apps.json`, diperbarui otomatis setiap rilis.

### Nama lama yang sengaja tidak diganti

Nama-nama ini dibutuhkan server atau dipakai untuk kompatibilitas, jadi **jangan diganti**:

- skema login `mornye://` dan `spotiflac://`;
- id lirik `mornye_lyrics`;
- skema `mornye-preview:`;
- penanda backup `mornye-backup`;
- header `X-Zarz-Ticket` dan `zarz-v2`;
- id `ytmusic-spotiflac`;
- ID installer lama `{0FFEA5B8-69C1-423B-B38E-1E521494A286}`, yang hanya dipakai untuk
  menghapus instalasi lama.

Credit copyright zarzet di `NOTICE` dan `extension-store/NOTICE` adalah **kewajiban
lisensi** dan harus tetap ada.

---

## 2. Ketergantungan pada Mornye / server zarz

### Milik sendiri (tetap jalan walaupun Mornye tutup)

| Bagian | Keterangan |
|---|---|
| Source code | Lengkap di repo ini (aplikasi, backend Rust, plugin, store extension) |
| Build dan rilis | GitHub Actions di repo ini (`.github/workflows/`) |
| Tanda tangan APK | Keystore milik pemilik, tersimpan sebagai secret repo |
| Store extension | `extension-store/` di repo ini |
| Discord | Aplikasi Discord milik sendiri (ID `808019919231909898`) dan SDK terenkripsi di repo |
| Update aplikasi, pengumuman, AltStore | Dari repo ini |

### Bergantung pada server zarz (berhenti kalau server mati)

| Bagian | Server |
|---|---|
| Download lewat extension Amazon, Tidal, Qobuz, Deezer, Beatport, Apple Music | `api.zarz.moe` |
| Download YouTube Music | `api.zarz.moe/v1/dl/cobalt` |
| Lirik bawaan, termasuk lirik Apple Music | `lyrics.zarz.moe` |
| Cek status server dan bantuan cover di backend | `api.zarz.moe`, `status.zarz.moe` |
| Fitur baru dan perbaikan | Repo upstream Mornye |

### Tidak lewat zarz (seharusnya tetap jalan)

- Memutar musik lokal, library, playlist, dan penyimpanan jaringan (SMB, WebDAV,
  Subsonic, dan sebagainya).
- Extension yang langsung menghubungi layanannya: Spotify Web, metadata dan lirik Apple Music, JioSaavn,
  SoundCloud, Jellyfin, Melon, Bugs, Genie.
- Discord, Link (HP ↔ PC), Cast, equalizer, radio, podcast.

---

## 3. Discord

- Kartu di profil: **"Listening to Mosix"**, cover lagu, judul, artis, dan progress bar.
- Status singkat di daftar teman: **"Listening to [judul lagu]"**.
- Status hilang saat lagu di-pause atau di-stop, dan saat toggle dimatikan.
- Toggle ada di **Settings → Playback → Discord** dan mati secara default.
- **Desktop:** terhubung langsung ke aplikasi Discord di PC (backend Rust,
  `rust_backend/crates/desktop/src/discord.rs`).
- **Android:** memakai Discord Social SDK 1.11.24259.
  - SDK disimpan **terenkripsi** di `third_party/discord/discord-android-1.11.24259.zip.gpg`,
    dengan sidik jari di `third_party/discord/discord-android-sdk.json`.
  - Password enkripsinya adalah secret repo `DISCORD_MOBILE_SDK_PASSPHRASE`.
  - Tanpa secret itu, APK tetap ter-build, tetapi tanpa Discord.
- **Ganti versi SDK:** unduh SDK C++ dari Discord Developer Portal (aplikasi Mosix →
  Social SDK → Downloads), lalu jalankan di PowerShell:
  `scripts/setup_discord_sdk_windows.ps1 -SdkZip "<path zip>"`.
- iPhone tidak ditawarkan Discord (build iOS tanpa SDK).
- Status tetap tampil waktu ganti lagu, dikirim ulang berkala (30 detik di PC, 60 detik di
  HP) karena Discord melupakannya kalau restart, dan langsung hilang saat pause/stop.
- Discord hanya menerima alamat gambar di internet, jadi cover lagu lokal dicari lewat
  extension (`lib/services/discord_artwork_resolver.dart`): lagu yang sama, lalu album yang
  sama, lalu rilis lain. Kalau tidak ketemu, tampil logo M.

---

## 4. Cadangan yang wajib disimpan di luar GitHub

1. **Keystore Android dan password-nya.** Tanpa keystore, update Android tidak bisa
   dipasang di atas versi lama; pengguna harus uninstall dulu.
2. **`KEEP-THIS-SAFE.txt`**, berisi password SDK Discord (dibuat oleh script setup Discord
   di `%USERPROFILE%\mosix-discord\`).
3. **Salinan repo:** di GitHub, klik **Code → Download ZIP**, atau `git clone`. Simpan di
   tempat lain secara berkala.
4. **Akses akun:** GitHub (repo dan secrets) dan Discord Developer Portal (aplikasi Mosix).

---

## 5. Kalau Mornye / zarz tutup

1. **Aplikasi tetap bisa dipakai dan di-build.** Tidak ada yang perlu diubah agar Mosix
   tetap bisa dibuka.
2. **Versi:** aturan "versi mengikuti upstream" tidak berlaku lagi. Mosix merilis versinya
   sendiri, misalnya 5.6.0. Ubah `version` di `pubspec.yaml` dan di
   `lib/constants/app_info.dart`.
3. **Extension yang mati:** kalau server zarz mati, extension download (Amazon, Tidal,
   Qobuz, Deezer, Beatport, YouTube Music) akan error. Nonaktifkan atau hapus dari
   `extension-store/registry.json` supaya pengguna tidak melihat error, lalu umumkan lewat
   `config/remote_config.json`.
4. **Pengganti:** cari sumber download dan penyedia lirik lain (extension baru atau server
   sendiri). Ini butuh pengembangan baru.
5. **Lisensi:** kode berlisensi LGPL-3.0/GPL-3.0 dan boleh diteruskan selamanya, asal
   `NOTICE` (credit zarzet) tetap ada dan source code tetap terbuka.
6. **Update dari upstream** berhenti. Perbaikan selanjutnya dikerjakan langsung di repo
   ini.

---

## 6. Update dari Mornye (pipeline)

Versi Mornye baru dimasukkan dengan satu perintah:

```bash
python3 scripts/upstream/merge_upstream.py app v5.5.2
```

Script mengunduh versi lama dan baru, mengganti nama ke Mosix, lalu merge 3
arah sehingga kustomisasi Mosix tetap ada. Langkah lengkap (bentrok, tes,
versi, rilis) dan checklist kustomisasi ada di `scripts/upstream/README.md`.
Versi upstream terakhir yang dimasukkan tercatat di `scripts/upstream/upstream.json`.

Ini juga bisa lewat tombol: Actions → **Upstream update** → Run workflow (manual,
tidak terjadwal) mengecek versi baru dan membuka pull
request kalau ada versi baru (tanpa AI). PR-nya berbahasa Inggris: daftar perubahan,
versi extension, hasil cek aturan Mosix, dan file yang bentrok. Lu tinggal review,
Merge, lalu Release. Kalau ada yang bentrok atau aturan Mosix rusak, PR-nya dibuat
sebagai **draft** (tidak ada tombol Merge), dan Release menolak membangun. Aturan branding juga dicek CI di setiap PR lewat
`scripts/upstream/check_brand.py`.
Hapus `.github/workflows/upstream.yml` untuk mematikannya.

## 7. Catatan kerja

- Branch: kerja di `dev`, rilis dari `main`.
- Rilis: GitHub → Actions → **Release** → Run workflow. Versi dikosongkan saja (dibaca
  dari `pubspec.yaml`); desktop dan mobile sudah tercentang.
- Kalau GitHub kehabisan mesin macOS, `retry.yml` otomatis mengulang job yang tidak kebagian
  mesin (maksimal 3 kali). Job yang benar-benar gagal tidak diulang.
- Merge versi Mornye baru: branding di dokumen ini harus tetap utuh setelah merge.
- **Jam PC harus tepat** (Set time automatically). Kalau jam meleset lebih dari sekitar
  30 detik, extension Spotify Web gagal mendapat token (error 400) dan link Spotify menjadi
  "not supported".
