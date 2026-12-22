<div align="center">
  <img src="logo.svg" alt="Mosix logo" width="150">
  <h1>Mosix</h1>
  <p>A music player for your local library, offline listening, lyrics, and service extensions.</p>
  <p><strong>Flutter · Rust · Android · iOS · macOS · Windows · Linux</strong></p>
  <p>
    <a href="https://github.com/ZuanCrisp/Mosix-Music-Player/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/ZuanCrisp/Mosix-Music-Player?style=for-the-badge&label=release"></a>
    <a href="LICENSE"><img alt="License: LGPL-3.0-only" src="https://img.shields.io/badge/license-LGPL--3.0--only-blue?style=for-the-badge"></a>
    <a href="https://github.com/ZuanCrisp/Mosix-Music-Player/stargazers"><img alt="Stars" src="https://img.shields.io/github/stars/ZuanCrisp/Mosix-Music-Player?style=for-the-badge"></a>
  </p>
  <p>
    <img alt="Android" src="https://img.shields.io/badge/Android-7%2B-3DDC84?style=for-the-badge&logo=android&logoColor=white">
    <img alt="iOS" src="https://img.shields.io/badge/iOS-sideload-000000?style=for-the-badge&logo=apple&logoColor=white">
    <img alt="macOS" src="https://img.shields.io/badge/macOS-12%2B-000000?style=for-the-badge&logo=apple&logoColor=white">
    <img alt="Windows" src="https://img.shields.io/badge/Windows-10%2B-0078D4?style=for-the-badge&logo=windows11&logoColor=white">
    <img alt="Linux" src="https://img.shields.io/badge/Linux-x86__64%20%7C%20arm64-FCC624?style=for-the-badge&logo=linux&logoColor=black">
  </p>
  <p>
    <a href="https://github.com/ZuanCrisp/Mosix-Music-Player/releases/latest"><b>Download the latest release</b></a>
    &nbsp;·&nbsp;
    <a href="#install"><b>Install</b></a>
    &nbsp;·&nbsp;
    <a href="#faq"><b>FAQ</b></a>
  </p>
</div>

## Screenshots

<table>
  <tr>
    <td align="center"><strong>Your music</strong></td>
    <td align="center"><strong>Lyrics in sync with playback</strong></td>
  </tr>
  <tr>
    <td><img src="assets/readme/songs.png" alt="Mosix now playing screen" width="360"></td>
    <td><img src="assets/readme/lyrics.png" alt="Mosix lyrics screen" width="360"></td>
  </tr>
</table>

## What Mosix can do

| | |
|---|---|
| **Built-in player** | Full-screen cover art, a detailed audio quality label, queue controls and a sleep timer. AutoMix blends tracks with beat detection, and home screen widgets follow your wallpaper colors. |
| **Hi-res output** | USB bit-perfect playback on Android 14 and later, AAudio exclusive mode for DAPs at each track's original rate, and a direct USB driver with native DSD on compatible DACs. A DAC that rejects a track's rate gets it resampled. |
| **Equalizer and loudness** | A graphic equalizer with presets and a parametric equalizer with up to 20 filters, importable from AutoEQ-style lists. Volume normalization and EBU R128 ReplayGain scanning for tracks or whole selections. |
| **Lyrics** | Synced lyrics with word-by-word timing, translation and romanization lines, a reorderable chain of lyrics providers, online search for files without lyrics, and shareable lyric cards. |
| **Local library** | Scan your music folders and browse songs, albums, artists and playlists. Review duplicates, edit tags and artwork, sort by file size, create a playlist from a folder, filter playlists by title, artist or album, and export collections as M3U8. |
| **Radio, podcasts and audiobooks** | Play live radio stations, follow podcasts with new episodes on Home, and play audiobooks from your folders with chapters and bookmarks. Albums kept as one file with a `.cue` sheet play track by track. |
| **Network storage** | Play music from SMB, WebDAV, HTTP / HTTPS and Subsonic / OpenSubsonic servers. HTTPS connections can trust a single approved certificate fingerprint. |
| **Made for you** | A personal Home with mixes, recommendations and shortcuts you can pin and reorder, Rewind recaps, a full listener profile, personalized autoplay that learns on your device, and upcoming concerts on artist pages. |
| **Cast and Link** | Cast your queue to Google Cast, DLNA / UPnP and FCast devices. Mosix Link connects your phone and computer on the local network. |
| **Downloads** | Download tracks, albums and playlists with configurable quality, naming and metadata, and review the download history. Android download folders use the system picker. |
| **Your look** | Material 3 Expressive or the Mosix theme, Dynamic Color, an AMOLED mode, and layouts for tablets and large screens, in multiple languages. |
| **Extensions** | Add metadata, lyrics and download sources from extension repositories and choose their priority. The official store is part of this repository. |
| **Yours to keep** | Back up and restore settings, history and playlists. Mosix is open source and offers an AltStore / SideStore source on iOS. |

## Install

Phone packages and computer packages are published as two separate releases of
the same version, both on the [Releases](https://github.com/ZuanCrisp/Mosix-Music-Player/releases)
page. The phone release is tagged `vX.Y.Z`; the desktop one is tagged
`vX.Y.Z-desktop` and carries the same notes.

| Platform | Release | Package |
|---|---|---|
| Android | `vX.Y.Z` | `Mosix-vX.Y.Z-arm64.apk` (recommended), `Mosix-vX.Y.Z-arm32.apk` for older devices |
| iOS | `vX.Y.Z` | `Mosix-vX.Y.Z-ios-unsigned.ipa` |
| macOS | `vX.Y.Z-desktop` | `.dmg` for Apple silicon, Intel, or universal |
| Windows | `vX.Y.Z-desktop` | Installer and portable ZIP, for x64 and ARM64 |
| Linux | `vX.Y.Z-desktop` | AppImage, `.deb` and Flatpak, for x86_64 and aarch64 |

`SHA256SUMS.txt` in each release lists the SHA-256 of every file.

<details>
<summary><b>Android</b></summary>
<br>

1. Download the arm64 APK (use arm32 only on an older 32-bit device).
2. Open it and allow **Install from unknown sources** when asked.
3. `*.apk.idsig` files are only for `adb install --incremental`; a normal install does not need them.

</details>

<details>
<summary><b>iOS</b></summary>
<br>

The IPA is unsigned, so it has to be sideloaded with AltStore, SideStore or
Sideloadly. The repository ships an AltStore source: add
`https://raw.githubusercontent.com/ZuanCrisp/Mosix-Music-Player/main/apps.json`
in AltStore to install and update Mosix from there.

</details>

<details>
<summary><b>macOS</b></summary>
<br>

Open the `.dmg` and drag Mosix to Applications. Mosix is not notarized yet, so
the first launch is blocked: open **System Settings > Privacy & Security**,
scroll to Security, click **Open Anyway** next to the Mosix message and confirm.
Later updates open the new dmg for you.

</details>

<details>
<summary><b>Windows</b></summary>
<br>

Run the setup (no administrator rights needed), or extract the portable ZIP and
run `mosix.exe`. If SmartScreen shows "Windows protected your PC", click
**More info**, then **Run anyway**.

</details>

<details>
<summary><b>Linux</b></summary>
<br>

AppImage: `chmod +x Mosix-*.AppImage` and run it; it updates itself. Debian and
Ubuntu: `sudo apt install ./Mosix-vX.Y.Z-linux-amd64.deb` (or the arm64 file).
Flatpak: `flatpak install --user ./Mosix-vX.Y.Z-linux-x86_64.flatpak` (or the
aarch64 file), then open Mosix from the application menu.
If choosing a folder does nothing, install `xdg-desktop-portal` and the portal
for your desktop (`xdg-desktop-portal-gtk` or `-kde`).

</details>

### APK signature verification

The ARM64 and ARM32 APKs from [Mosix releases](https://github.com/ZuanCrisp/Mosix-Music-Player/releases)
share one package name and signing certificate. Compare them with
[AppVerifier](https://github.com/soupslurpr/AppVerifier), or with
`apksigner verify --print-certs`:

```text
com.zuancrisp.mosix
F4:00:9D:B0:18:02:1C:BE:D8:A2:C0:CC:70:85:DE:43:16:69:65:F6:47:36:DF:19:A2:C9:E6:38:2A:53:5A:0C
```

## Extensions

Mosix reads this extension repository by default:

```text
https://raw.githubusercontent.com/ZuanCrisp/Mosix-Music-Player/main/extension-store/registry.json
```

The official store lives in [`extension-store/`](extension-store/): the registry,
the provider sources, their offline tests and the built `.sflx` packages. You can
also add a repository yourself from **Extensions → Add Extension Repository**
with the URL above or any GitHub repository that hosts a `registry.json`.
Extensions do not impose a minimum Mosix version. See
[`extension-store/README.md`](extension-store/README.md) to build or submit one.

## Build

Requirements: the Flutter version pinned in [`.fvmrc`](.fvmrc), a Rust toolchain
(pinned in `rust_backend/rust-toolchain.toml`), and for Android the Android SDK
and NDK.

```sh
flutter pub get
dart scripts/gen_l10n.dart
```

Android APKs (add `MOSIX_DISCORD_SDK=0` and `--lite` for a build without the
Discord Social SDK):

```sh
MOSIX_RUST_ANDROID_ABIS=arm64-v8a,armeabi-v7a MOSIX_DISCORD_SDK=0 ./scripts/build_android.sh --lite
```

Release APKs are written under `build/app/outputs/flutter-apk/`. Releases for
every platform are built by the [Release workflow](.github/workflows/release.yml)
when a `v*` tag is pushed. See [CONTRIBUTING.md](CONTRIBUTING.md) for the full
setup, iOS and desktop builds, validation and pull request guidelines.

## Project layout

- `lib/` — Flutter application
- `rust_backend/` — Rust backend and provider integrations
- `android/`, `ios/`, `macos/`, `windows/`, `linux/` — native platform bridges
- `extension-store/` — official extension registry, provider sources, tests and packages
- `assets/readme/` — screenshots used in this README
- `third_party/` — bundled Flutter plugins and their required notices

## FAQ

<details>
<summary><b>Why does the Repo tab ask me to enter a URL?</b></summary>
<br>

Extensions are hosted independently, so anyone can host a compatible
repository. The official Mosix store is added on a fresh install. To add
another, open the **Repo** tab, tap **Add Repository** and enter the URL of a
`registry.json`.

</details>

<details>
<summary><b>Why is my download failing with "Song not found"?</b></summary>
<br>

The track may not be available from your enabled providers. Under
**Settings > Extensions > Provider Priority**, reorder providers and choose
which download extensions may be used as a fallback; the app tries them from
top to bottom.

</details>

<details>
<summary><b>Can I play music I already have?</b></summary>
<br>

Yes. Add your music folders under **Settings > Local Library**. The app scans
them, merges them with your downloads in the Library tab, and plays everything
in the built-in player. **Create playlist from folder** turns a folder into a
playlist in one step.

</details>

<details>
<summary><b>Can I play music from my NAS or home server?</b></summary>
<br>

Yes. Open **Settings > Network storage** and connect to an SMB, WebDAV,
HTTP / HTTPS or Subsonic / OpenSubsonic server. Sign-in details are stored
securely on your device.

</details>

<details>
<summary><b>Why doesn't the equalizer change the sound?</b></summary>
<br>

Bit-perfect, Direct USB and exclusive Hi-Res outputs bypass the equalizer so
the audio reaches your DAC untouched. Turn bit-perfect output off to use the
equalizer, which lives in **Settings > Playback** and in the Now Playing menu.

</details>

<details>
<summary><b>Where do the lyrics come from?</b></summary>
<br>

From the providers in **Settings > Lyrics > Lyrics Provider Priority**, tried
top to bottom until one has the song. Lyrics already in a file always come
first. If a file has none, tap **Search online** on the player's lyrics page.

</details>

<details>
<summary><b>Where are my listening statistics stored?</b></summary>
<br>

Only on your device. A play counts after 30 seconds, and pauses, buffering and
seeking add no listening time.

</details>

<details>
<summary><b>Which download folder should I choose?</b></summary>
<br>

On Android, **App Folder** saves to `Music/Mosix` by default. You can instead
pick any folder with the system folder picker. If Android later revokes access
to that folder, select it again under **Settings > Files & Folders**.

</details>

<details>
<summary><b>Is this app safe?</b></summary>
<br>

Mosix is open source, so its code and build workflows can be inspected
directly in this repository.

</details>

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md)
and the [code of conduct](CODE_OF_CONDUCT.md). Translations live in
`lib/l10n/arb/`.

## Maintainer

**ZuanCrisp**

## Credits

Mosix builds on open-source work by [zarzet](https://github.com/zarzet) and
contributors, which descends from SpotiFLAC Mobile. Their copyright and
license notices are kept in [NOTICE](NOTICE). Third-party components retain their own licenses and notices.

## License

Mosix is distributed under LGPL-3.0-only, with the incorporated GPL-3.0 terms. See [LICENSE](LICENSE), [COPYING](COPYING), and [NOTICE](NOTICE).

## Disclaimer

This project is provided for educational and research purposes, "as-is" and
without warranty of any kind. No copyrighted content is hosted or distributed
by this repository. Make sure your use of the software is authorized and
complies with applicable laws and third-party terms of service. Mosix is an
independent project and is not affiliated with any streaming service.
