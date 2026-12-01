# Setting up the desktop release repository

The Release workflow of Mosix Music Player publishes the macOS, Windows and
Linux packages as their own releases in `ZuanCrisp/Mosix-Music-Player-Desktop`,
the way Mornye keeps Mornye-Desktop. One-time setup:

1. Create the public repository `ZuanCrisp/Mosix-Music-Player-Desktop`.
2. Copy the contents of this folder (without this file) into it and push.
3. Create a fine-grained personal access token that has read and write access
   to **Contents** on that repository, and save it in the Mosix Music Player
   repository as the Actions secret `MOSIX_TOKEN`.

The source of the desktop app is the `main` branch of Mosix Music Player (same
code as the phone app), so there is no separate source branch.

Pushing a `v*` tag in the main repository then builds everything: the phone
release stays in Mosix Music Player and the desktop packages, notes and
`SHA256SUMS.txt` appear in the desktop repository. The desktop updater reads
that repository (`AppInfo.desktopGithubRepo`).
