<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/brand/logo/png/mosix-lockup-horizontal-light@2x.png">
    <img src="assets/brand/logo/png/mosix-lockup-horizontal-dark@2x.png" alt="Mosix" height="72">
  </picture>
  <p><strong>Your music on your phone and your computer.</strong><br>
  Local library, synced lyrics, hi-res output, radio, podcasts and extensions, in one open source player.</p>
  <p>
    <a href="https://github.com/ZuanCrisp/Mosix-Music-Player/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/ZuanCrisp/Mosix-Music-Player?style=flat-square&label=release&color=2563eb"></a>
    <a href="https://github.com/ZuanCrisp/Mosix-Music-Player/actions/workflows/ci.yml"><img alt="CI" src="https://img.shields.io/github/actions/workflow/status/ZuanCrisp/Mosix-Music-Player/ci.yml?branch=main&style=flat-square&label=tests"></a>
    <a href="LICENSE"><img alt="License: LGPL-3.0-only" src="https://img.shields.io/badge/license-LGPL--3.0--only-555?style=flat-square"></a>
  </p>
  <p>
    <a href="#download"><b>Download</b></a> &nbsp;·&nbsp;
    <a href="#features"><b>Features</b></a> &nbsp;·&nbsp;
    <a href="#extensions"><b>Extensions</b></a> &nbsp;·&nbsp;
    <a href="#faq"><b>FAQ</b></a> &nbsp;·&nbsp;
    <a href="CHANGELOG.md"><b>Changelog</b></a>
  </p>
  <img src="assets/readme/hero.webp" alt="Mosix on a laptop and an Android phone" width="900">
</div>

## Download

| | Get it | Pick this file | Needs |
|---|---|---|---|
| **Android** | [Phone release](https://github.com/ZuanCrisp/Mosix-Music-Player/releases) | `…-arm64.apk` (older 32-bit phones: `…-arm32.apk`) | Android 7 |
| **Windows** | [Desktop release](https://github.com/ZuanCrisp/Mosix-Music-Player/releases/latest) | `…-windows-x64-setup.exe`, or the portable `.zip` | Windows 10 (1809) |
| **macOS** | [Desktop release](https://github.com/ZuanCrisp/Mosix-Music-Player/releases/latest) | `…-macos-arm64.dmg` (Apple silicon) or `…-macos-x64.dmg` (Intel) | macOS 12 |
| **Linux** | [Desktop release](https://github.com/ZuanCrisp/Mosix-Music-Player/releases/latest) | `.AppImage`, `.deb` or `.flatpak`, for x86_64 and ARM64 | A current desktop distribution |
| **iOS** | [AltStore source](https://raw.githubusercontent.com/ZuanCrisp/Mosix-Music-Player/main/apps.json) | `…-ios-unsigned.ipa`, sideloaded | iOS 15 |

Each version has two releases with the same notes: `vX.Y.Z` for phones and
`vX.Y.Z-desktop` for computers. Once installed, Mosix tells you about new
versions itself; you can always choose *Later*.

<details>
<summary><b>First start on each system</b></summary>
<br>

- **Android**: open the APK and allow *Install from unknown sources*. The
  `.idsig` files are only for `adb install --incremental`.
- **Windows**: the setup needs no administrator rights. If SmartScreen shows
  *Windows protected your PC*, click **More info**, then **Run anyway**.
- **macOS**: drag Mosix to Applications. It is not notarized, so the first start
  is blocked: open **System Settings > Privacy & Security** and click
  **Open Anyway**.
- **Linux**: the AppImage needs `chmod +x` and `libmpv` (`libmpv2` on Debian and
  Ubuntu); the `.deb` installs it for you. If choosing a folder does nothing,
  install `xdg-desktop-portal` and the portal of your desktop.
- **iOS**: add the AltStore source above in AltStore or SideStore, or sideload
  the IPA with Sideloadly.

`SHA256SUMS.txt` in each release lists the checksum of every file.

</details>

<details>
<summary><b>Check that an APK is really from Mosix</b></summary>

### APK signature verification

The ARM64 and ARM32 APKs from [Mosix releases](https://github.com/ZuanCrisp/Mosix-Music-Player/releases)
share one package name and signing certificate. Compare them with
[AppVerifier](https://github.com/soupslurpr/AppVerifier), or with
`apksigner verify --print-certs`:

```text
com.zuancrisp.mosix
F4:00:9D:B0:18:02:1C:BE:D8:A2:C0:CC:70:85:DE:43:16:69:65:F6:47:36:DF:19:A2:C9:E6:38:2A:53:5A:0C
```

</details>

## Android

<div align="center">
  <img src="assets/readme/android.webp" alt="Albums, the player and synced lyrics on an Android phone" width="900">
</div>

- The Mosix theme or Material 3 Expressive with colors from your wallpaper
- Home screen widgets, media controls and a player for the lock screen
- USB bit-perfect output, exclusive hi-res output and a direct USB driver for DACs
- Shows what you play on Discord, with the album cover

## Desktop

<div align="center">
  <img src="assets/readme/desktop.webp" alt="Albums and synced lyrics side by side on a computer" width="900">
</div>

- A player bar along the bottom, with lyrics or Up Next beside your library
- Mini player, media keys and keyboard shortcuts
- **Mosix Link** connects your phone and computer on your own network: play, send
  songs and keep your profile in step
- Shows what you play on Discord, with the album cover

## Features

| | |
|---|---|
| **Library** | Scan folders and browse songs, albums, artists, genres and playlists. Turn a folder into a playlist, find songs in a list, review duplicates and edit tags and covers. |
| **Sound** | Graphic and parametric equalizer with AutoEQ import, ReplayGain, volume normalization and AutoMix, which blends songs by their beat. |
| **Lyrics** | Synced line by line or word by word, with translation and romanization, from the file or from the sources you choose. |
| **More to hear** | Live radio, podcasts and audiobooks with chapters and bookmarks. |
| **Your servers** | Plays from SMB, WebDAV, HTTP(S) and Subsonic / OpenSubsonic. |
| **Casting** | Google Cast, DLNA / UPnP and FCast. |
| **For you** | Mixes, autoplay that learns on your device, listening statistics and a yearly Rewind. |
| **Yours** | No account and no ads. Backups hold your settings, history and playlists. |

## Extensions

Extensions add search, song details, lyrics and download sources. A new install
already has the official store; add another one in the **Repo** tab with
**Add Repository**.

```text
https://raw.githubusercontent.com/ZuanCrisp/Mosix-Music-Player/main/extension-store/registry.json
```

The store, its sources and its tests live in [`extension-store/`](extension-store/),
with [a guide](extension-store/README.md) to build your own.

## FAQ

<details>
<summary><b>Can I play music I already have?</b></summary>
<br>

Yes. Pick your folder during setup, or add one later under **Settings > Local
Library**. **Create playlist from folder** makes a playlist from it in one step.

</details>

<details>
<summary><b>Can I play music from my NAS?</b></summary>
<br>

Yes. Open **Settings > Network storage** and connect to an SMB, WebDAV, HTTP(S)
or Subsonic / OpenSubsonic server. Sign-in details stay on your device.

</details>

<details>
<summary><b>A download says "Song not found"</b></summary>
<br>

None of your enabled sources has it. Under **Settings > Extensions** you can
change the download priority and which extensions may step in for each other.

</details>

<details>
<summary><b>The equalizer does nothing</b></summary>
<br>

Bit-perfect, direct USB and exclusive outputs send the audio to your DAC
untouched. Turn them off to use the equalizer.

</details>

<details>
<summary><b>A Spotify link is "not supported"</b></summary>
<br>

Check that the Spotify Web extension is on and that your computer sets its clock
automatically. A clock that is more than about 30 seconds off is refused.

</details>

<details>
<summary><b>Where is my data?</b></summary>
<br>

Your library, statistics and playlists stay on your device. A play counts after
30 seconds.

</details>

## Build it yourself

You need the Flutter version in [`.fvmrc`](.fvmrc), the Rust toolchain in
`rust_backend/rust-toolchain.toml` and, for Android, the Android SDK and NDK.

```sh
flutter pub get
dart scripts/gen_l10n.dart
MOSIX_RUST_ANDROID_ABIS=arm64-v8a,armeabi-v7a MOSIX_DISCORD_SDK=0 ./scripts/build_android.sh --lite
```

The APKs land in `build/app/outputs/flutter-apk/`. [CONTRIBUTING.md](CONTRIBUTING.md)
covers iOS, desktop, the Discord SDK and the checks to run before a pull request.

| Folder | What is in it |
|---|---|
| `lib/` | The app, in Flutter |
| `rust_backend/` | The backend, in Rust |
| `android/` `ios/` `macos/` `windows/` `linux/` | What each system needs |
| `extension-store/` | The official extension store |
| `scripts/` | Build, release and update scripts |
| `third_party/` | Bundled plugins and their notices |

Issues, pull requests and translations are welcome. Please read the
[code of conduct](CODE_OF_CONDUCT.md) first.

## Credits

Mosix builds on open-source work by [zarzet](https://github.com/zarzet) and
contributors, which descends from SpotiFLAC Mobile. Their copyright and
license notices are kept in [NOTICE](NOTICE). Third-party components retain their own licenses and notices.

Mosix is maintained by **ZuanCrisp**.

## License

Mosix is distributed under LGPL-3.0-only, with the incorporated GPL-3.0 terms. See [LICENSE](LICENSE), [COPYING](COPYING), and [NOTICE](NOTICE).

## Disclaimer

This project is provided for educational and research purposes, "as-is" and
without warranty of any kind. No copyrighted content is hosted or distributed
by this repository. Make sure your use of the software is authorized and
complies with applicable laws and third-party terms of service. Mosix is an
independent project and is not affiliated with any streaming service.
