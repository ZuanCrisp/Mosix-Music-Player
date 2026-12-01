<div align="center">
  <img src="https://raw.githubusercontent.com/ZuanCrisp/Mosix-Music-Player/main/logo.svg" alt="Mosix logo" width="150">
  <h1>Mosix Desktop</h1>
  <h3>Your music library, now on the big screen.</h3>
  <p>
    <img alt="macOS" src="https://img.shields.io/badge/macOS-12%2B-000000?style=for-the-badge&logo=apple&logoColor=white">
    <img alt="Windows" src="https://img.shields.io/badge/Windows-10%2B-0078D4?style=for-the-badge&logo=windows11&logoColor=white">
    <img alt="Linux" src="https://img.shields.io/badge/Linux-x86__64%20%7C%20arm64-FCC624?style=for-the-badge&logo=linux&logoColor=black">
  </p>
  <p>
    <a href="https://github.com/ZuanCrisp/Mosix-Music-Player-Desktop/releases/latest"><b>Download the latest release</b></a>
  </p>
  <p>Source code available on <a href="https://github.com/ZuanCrisp/Mosix-Music-Player"><b>Mosix Music Player</b></a></p>
</div>

## Screenshots

<img src="assets/screenshots/desktop-light.png" width="360" alt="Mosix on the desktop: the Library and Now Playing">

---

## Downloads

This repository only hosts the desktop releases. Phone releases (Android and
iOS) are in [Mosix Music Player](https://github.com/ZuanCrisp/Mosix-Music-Player/releases).

| OS | Packages |
|---|---|
| macOS 12+ | `.dmg` for Apple silicon, Intel, or universal |
| Windows 10+ | Installer (no administrator rights needed) and portable ZIP, x64 and ARM64 |
| Linux | AppImage (self-updating) and `.deb`, x86_64 and aarch64 |

`SHA256SUMS.txt` in each release lists the SHA-256 of every file.

---

## Features

- **Made for the desktop.** A sidebar with your Library pages and playlists, a floating player, a native menu bar, and the Mosix theme or Material 3 Expressive.
- **A player that fills the room.** Lyrics and Up Next open in a panel beside whatever you browse; in full screen the cover and controls sit on one side and large lyrics on the other.
- **A library that keeps up.** Add your music folders and Mosix watches them for new albums. Browse songs in a sortable table, review duplicates, edit metadata, filter playlists and export collections as M3U8.
- **Lyrics.** Synced lyrics with word-by-word timing, translation and romanization lines, and a reorderable chain of lyrics providers.
- **Keyboard first.** Space to play or pause, arrows with Cmd / Ctrl to skip and set the volume, Cmd / Ctrl + 1 to 5 to switch pages, Escape to step back.
- **Network storage.** SMB, WebDAV, HTTP / HTTPS and Subsonic servers.
- **Extensions.** The official Mosix extension store is added by default.
- **Yours to keep.** Back up and restore settings, history and playlists, and carry them between your phone and your computer.

---

## FAQ

<details>
<summary><b>macOS says Mosix cannot be opened. What now?</b></summary>
<br>

If macOS stops the first launch, open **System Settings > Privacy & Security**,
scroll down and click **Open Anyway** next to the message about Mosix. You
only need to do this once.

</details>

<details>
<summary><b>Windows shows "Windows protected your PC".</b></summary>
<br>

SmartScreen warns about apps it has not seen often. Click **More info**, then
**Run anyway**. You can also use the portable zip if you prefer not to install
anything.

</details>

<details>
<summary><b>How do I run the AppImage?</b></summary>
<br>

Mark it as executable and start it:

```sh
chmod +x Mosix-*-linux-x86_64.AppImage
./Mosix-*-linux-x86_64.AppImage
```

The folder picker uses your desktop's portal, so install `xdg-desktop-portal`
(and the one for your desktop, such as `xdg-desktop-portal-gtk` or `-kde`) if
choosing a folder does nothing.

</details>

<details>
<summary><b>How do I add my music?</b></summary>
<br>

Open **Settings > Local Library** and add your music folders. Mosix scans
them, then keeps watching for new and changed files while it is open.

</details>

<details>
<summary><b>Can I move my library from the phone app?</b></summary>
<br>

Yes. Back up from the phone app, then restore the backup on the desktop.
Settings, history and playlists come along.

</details>

<details>
<summary><b>Is this app safe?</b></summary>
<br>

Mosix is open source. Its code and the build workflows that produce these
releases can be inspected in
[Mosix Music Player](https://github.com/ZuanCrisp/Mosix-Music-Player).

</details>

---

## Development

The desktop app is built from the same Flutter/Dart UI and Rust backend as the
phone app. Source code, issues and pull requests live in
[Mosix Music Player](https://github.com/ZuanCrisp/Mosix-Music-Player); see its
[Contributing Guide](https://github.com/ZuanCrisp/Mosix-Music-Player/blob/main/CONTRIBUTING.md).

## Credits

Mosix builds on the open-source Mornye player by zarzet and contributors.
Lyrics and metadata come from services such as Paxsenix, lrc.red, LyricsPlus,
LRCLIB, BetterLyrics, Deezer, MusicBrainz, Song.link, UniTune and Squigly.

## Disclaimer

This repository and its contents are provided for educational and research
purposes, "as-is" without warranty of any kind. No copyrighted content is
hosted or distributed here. Users must make sure their use of the software is
authorized and complies with applicable laws and third-party terms. The
author(s) disclaim all liability for damages arising from its use.

> **Star the repo** to get notified about every new desktop release.
