# Mosix rules for upstream merges

Mosix Music Player is a rebranded fork. Every upstream release is merged in
with its features, while Mosix keeps its own name, look and the changes below.
Upstream Sync gives this file to the AI that settles merge conflicts, and the
rule-based resolver and the branding guard follow the same rules.

The upstream code you see has already been renamed to Mosix (package
`com.zuancrisp.mosix`, repository `ZuanCrisp/Mosix-Music-Player`). Keep that
naming.

## How to settle a conflict

1. Take the new upstream code (THEIRS) for features, fixes and refactors.
2. Keep every Mosix change listed below (OURS) on top of it. When upstream
   rewrote the code around a Mosix change, carry the change over to the new
   code instead of dropping it.
3. Never bring back something Mosix removed (donations, Telegram/social links,
   forced updates, minimum app versions for extensions).
4. Keep imports that the final code uses, drop the ones it no longer uses.
5. Keep the code compiling: names, parameters and types must match the rest
   of the file as it is after the merge.
6. Never write `Mornye`, `mornyeapp` or `zarz` in new user-visible text,
   links or identifiers. The compatibility names listed below stay.

## Mosix changes to keep

### Branding
- App name Mosix, application id `com.zuancrisp.mosix`, logo M from
  `assets/brand/logo`. Icons, launcher, notification icon (`ic_notification_mosix`),
  TV banner, iOS/macOS AppIcon, Windows `.ico` and Linux icons are Mosix's.
- Links point at `https://github.com/ZuanCrisp/Mosix-Music-Player`.
- Credits to the original author (zarzet) stay in README and NOTICE files.

### Compatibility names that stay as they are
- The `mornye://` URL scheme is registered next to `mosix://` (Android
  manifest, Linux `register_url_scheme("mornye")`, Windows
  `RegisterUrlScheme(L"mornye")`, desktop file `x-scheme-handler/mornye`).
- The lyrics provider id `mornye_lyrics`, the preview id `mornye-preview`,
  and legacy preference keys starting with `mornye_` (read once, then moved).

### Settings and About
- Settings has no Donate destination, no `DonatePage`, no donation progress,
  no monthly goal and no donation footer. `SettingsTab` and
  `showSettingsSheet` take no `remoteConfigService` argument.
- About has no Social section (no Telegram channel or chat).
- Appearance: the theme style row is labelled `'Mosix Theme'` (no
  `BetaBadge`).

### Updates
- No forced or mandatory update: `UpdateDialog` has no `forced` field, the
  dialog can always be closed.
- Phone and desktop releases live in the same repository. Phone tags are
  `vX.Y.Z`, desktop tags `vX.Y.Z-desktop`; the update checker picks the
  highest version for the platform.

### Extensions
- The default store is
  `https://raw.githubusercontent.com/ZuanCrisp/Mosix-Music-Player/main/extension-store/registry.json`
  (`_defaultRegistryUrl` in `lib/providers/repo_provider.dart`, seeded with
  `seedDefaultRegistry` at startup).
- Extensions have no minimum app version: no `minAppVersion`,
  `requiresNewerApp` or "needs a newer app" warning.

### Playlists and library
- Playlist screen: sort and filter button (`_sortMode`, `_filterQuery`,
  `_displayTracks`, `_buildSortButton`, `_showSortOptions`) passed to
  `CollectionHeaderActions(trailing: ...)`; `CollectionHeaderActions` has a
  `trailing` widget in every layout.
- Local playlists: filter by title, artist or album (`_playlistFilterQuery`,
  `_visibleEntries`, `_showPlaylistFilterSheet`, the
  `playlist-filter-button`). The filter field is `PlaylistFilterField`.
- "Create playlist from folder" names the playlist after the last folder
  (`playlistNameForFolder`).

### Playback
- When another app ducks the audio, Mosix pauses and resumes
  (`androidWillPauseWhenDucked: true`).

### Build and release
- The release workflow publishes phone and desktop releases in this
  repository, uses the `MOSIX_TOKEN` secret, keeps the Discord SDK optional,
  and posts to Telegram only when `vars.TELEGRAM_CHANNEL_ID` is set.
- Desktop FFmpeg comes from a pinned, dated FFmpeg-Builds release.
