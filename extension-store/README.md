# Mosix Extension Store

The official extension store of [Mosix Music Player](../README.md). It lives in the
`extension-store/` folder of the player repository, so one repository holds the
app, the bundled provider sources, their tests, the built `.sflx` packages and
the registry. Mosix reads this registry by default:

```text
https://raw.githubusercontent.com/ZuanCrisp/Mosix-Music-Player/main/extension-store/registry.json
```

## Submit Your Extension

1. Fork the Mosix Music Player repository
2. Add your `.sflx` package to the `extension-store/extensions/` folder
3. Add your icon image (PNG/JPG, 512x512 recommended) to the `extension-store/icons/` folder
4. Add an entry to `extension-store/registry.json`
   - Ensure `icon_url` points to the raw file in the repository (e.g. `https://raw.githubusercontent.com/ZuanCrisp/Mosix-Music-Player/main/extension-store/icons/your-icon.png`)
5. Create Pull Request

## Requirements

- Extension must follow [Extension Development Guide](https://spotiflac.zarz.moe/docs)
- No malicious code
- Clear description of what extension does
- Working download URL and icon URL

## Developing the bundled providers

Spotify, Amazon, Apple Music, YouTube Music, SoundCloud, Tidal, Qobuz, Deezer, JioSaavn, Bugs Music,
Melon, Genie, Beatport, and Jellyfin have reviewable source in `sources/<provider>/` and
offline regression tests in `tests/`. Edit the source, bump its manifest
version, and run the commands below.

Amazon, Apple Music, Beatport, Deezer, Qobuz and Tidal are the exception. Their
server only accepts the packages upstream published, so their sources and
`.sflx` files are passed on byte for byte. Do not edit them: the build script
refuses a package that differs from its source, and only updates the registry.

```sh
node --test tests/*.test.cjs
python3 scripts/build_packages.py
python3 scripts/build_packages.py --check
```

The tests use Node.js 22 or newer and mock provider responses; they do not
contact music services. The Python 3 script creates reproducible `.sflx`
archives and updates their versions and SHA-256 digests in `registry.json`.
Pass provider directory names to rebuild a subset, for example
`python3 scripts/build_packages.py spotify-web soundcloud`.

Spotify, Amazon Music, Apple Music, Deezer, Qobuz, TIDAL and YouTube Music each
offer **Prefer explicit versions** in their extension settings. It defaults to
on. Switch it off to prefer clean versions. This ranks versions returned for
the same song and artist and keeps the available track when only one edition
is found. It does not filter explicit content. Direct links, exact recording
matches and album or playlist order keep their existing behavior.

Edit shared ranking logic in `scripts/track_versions.js`. Run the package build
before testing changes to that file. It refreshes the marked block in each
participating standalone `index.js`, and `--check` detects stale copies.

Commit source, tests, packages, and registry changes together. Other providers
remain package-only until their source is added to this layout. Run the commands
above from the `extension-store/` folder. Keep `host_app_version.txt` aligned
with `version` in the player's `pubspec.yaml`; it records the host release the
packages were last checked against. Extension manifests and registry entries
omit minimum app-version restrictions, and `scripts/build_packages.py` rejects
them. The original packages keep the text they came with; Mosix ignores it.

The Python runtime package and shared catalogs of the upstream project are not
part of this store: `registry.json` stays JavaScript-only.

`tidal-web`, `qobuz-web` and `amazon` have an optional **Custom download endpoint**
setting. It is tried before the default download API, and the default API is
still used if it fails. `tidal-web` expects a server compatible with
[hifi-api](https://github.com/binimum/hifi-api) (`/track/?id=…&quality=…`).
`qobuz-web` expects one compatible with
[qobuz-rest-api](https://github.com/BartolomeoRusso9/qobuz-rest-api)
(`/download-url/{id}?quality=…`, with an optional `X-API-Key`). `amazon`
expects one compatible with
[amazon-music](https://github.com/AmineSoukara/amazon-music)
(`/tracks/{asin}/streams/{quality}` and `POST /widevine/key`, with the
server's session JWT sent as `Authorization: Bearer` over HTTPS). If a token
is set with an HTTP endpoint, Amazon downloads use the default API. The setting
uses `"grantsNetwork": true`, so the app allows the host typed in it; a server
on a home network also needs Allow Local Network Access.

Signed-session providers omit `callbackUrl` so the host application supplies
its own session-grant callback. This lets Mosix and older host versions
return to the application that started verification. Package-only fixes keep
the gateway's `appVersion` unchanged to preserve its existing session scope.

Beatport requires the existing Beatport signed V2 gateway.
Its original FLAC and AAC downloads are prepared on that server. See
[`sources/beatport/README.md`](sources/beatport/README.md) for its runtime
requirements and the bundled host-contract fixture provenance.

Bugs Music, Melon, and Genie provide catalog metadata and URL imports. Their
enrichment reads their own track details; it does not call the deprecated
Songlink public API. Audio downloads and cross-service matching remain the
responsibility of the app's configured download providers. None of the three
services publishes ISRC codes, so matching relies on titles, artists, and
running times. Track and album lookups read running times from each service's
player or mobile metadata; search results and charts do not carry them.

### K-Music 2.0.7 review

The third-party 2.0.6 archive was reviewed before updating these providers.
Its SHA-256 is `8b629c145f44ad857fe7e48a661f7e09950d65b09354e8b8006bd1f6b1150c5c`.
The archive contains readable JavaScript, manifests, and the same PNG icons
already in this repository. No native executables, install scripts, dynamic
code loading, file access, or persistent storage are included.

The original submission fails 28 of the 97 existing provider regression tests.
The reviewed update retains running times, mobile imports, complete album
lists, source metadata, artwork fallbacks, and Bugs related tracks. It adds
period charts, Bugs Music PD albums, and Genie DJ playlist imports. Genie home
cards defer playlist and additional chart reads until opened.

The submission's automatic cross-service ISRC/link search is excluded: relaxed
artist-and-duration matching can select another recording and rewrite source
titles. Requests remain on the declared service domains, and rate limits are
not immediately retried. Source changes are rebuilt locally as `.sflx` packages
with matching registry digests, rather than distributing the original archives.

Run the offline checks and explicit read-only service checks separately:

```sh
node --test tests/k_music_*.test.cjs tests/bugs-music_related_tracks.test.cjs
node scripts/check_k_music_live.cjs bugs-music melon-music genie-music
node scripts/check_k_music_live.cjs --home bugs-music melon-music genie-music
```

Live checks never run as part of the offline tests. Cold home feeds took
approximately 19 to 21 seconds on the review connection; these pages make
multiple service requests and retain their existing five-minute cache.

The ZIP and upstream repository do not include a license. On 2026-11-06 the
Mosix maintainer confirmed that the author has granted redistribution
permission. Static review establishes the inspected code paths; it is not a
malware certification. The 114 K-Music regression tests pass, and live read-only
checks verified search, track running times, daily/weekly charts, Bugs Music PD
albums, and Genie DJ playlists. The locally rebuilt archives pass the package
reproducibility and registry checksum checks.

## Review Process

All submissions are reviewed before being added to the store.

## License

Copyright 2026 zarzet (original extension store work); Mosix changes Copyright 2026 ZuanCrisp

This project is licensed under the [GNU Lesser General Public License v3.0 only (LGPL-3.0-only)](LICENSE), together with the incorporated [GNU GPL v3.0 terms](COPYING).

Source-backed extension packages include LICENSE, COPYING, and NOTICE. Third-party components retain their own license notices.
