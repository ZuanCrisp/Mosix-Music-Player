#!/usr/bin/env python3
"""Check that a checkout still is Mosix: names, identifiers and house rules.

    python3 scripts/upstream/check_brand.py             # this checkout
    python3 scripts/upstream/check_brand.py --json FILE  # also write the results
    python3 scripts/upstream/check_brand.py --online     # also ask the extension server

An upstream merge can bring back something Mosix changed or removed without a
conflict. CI runs this on every pull request; the rules are explained in
docs/MOSIX.md. Exits with 1 when a rule is broken.
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CERTIFICATE = "F4:00:9D:B0:18:02:1C:BE:D8:A2:C0:CC:70:85:DE:43"
DISCORD_ID = "808019919231909898"
# Public list of the extension packages the verification server accepts.
CATALOG = "https://api.zarz.moe/.well-known/mornye-device-catalog.json"

# (rule, file, pattern, whether the pattern must be there)
RULES = [
    ("App ID is com.zuancrisp.mosix", "android/app/build.gradle.kts", r'applicationId = "com\.zuancrisp\.mosix"', True),
    ("App ID is com.zuancrisp.mosix", "linux/CMakeLists.txt", r"com\.zuancrisp\.mosix", True),
    ("App ID is com.zuancrisp.mosix", "macos/Runner/Configs/AppInfo.xcconfig", r"com\.zuancrisp\.mosix", True),
    ("Published by ZuanCrisp", "windows/installer/mosix.iss", r"AppPublisher=ZuanCrisp", True),
    ("Published by ZuanCrisp", "windows/runner/Runner.rc", r'"CompanyName", "ZuanCrisp"', True),
    ("Published by ZuanCrisp", "macos/Runner/Configs/AppInfo.xcconfig", r"PRODUCT_COPYRIGHT = .*ZuanCrisp", True),
    ("Published by ZuanCrisp", "lib/constants/app_info.dart", r"copyright = '.*ZuanCrisp'", True),
    ("Windows installer has its own ID", "windows/installer/mosix.iss", r"AppId=\{\{161CFA76-E04E-4C06-ADEC-C755046A6274\}", True),
    ("Android releases use the Mosix certificate", "scripts/apk_signing.py", re.escape(CERTIFICATE), True),
    ("Android releases use the Mosix certificate", "README.md", re.escape(CERTIFICATE), True),
    ("Discord shows the Mosix application", "rust_backend/crates/desktop/src/discord.rs", DISCORD_ID, True),
    ("Discord shows the Mosix application", "third_party/mosix_discord/android/src/main/cpp/presence.cpp", DISCORD_ID, True),
    ("Discord says \"Listening to\"", "rust_backend/crates/desktop/src/discord.rs", r"ACTIVITY_TYPE_LISTENING: u8 = 2", True),
    ("Discord says \"Listening to\"", "third_party/mosix_discord/android/src/main/cpp/presence.cpp", r"ActivityTypes::Listening", True),
    ("Discord keeps the card up between songs", "lib/services/discord_presence_service.dart", r"_loadingGrace", True),
    ("Discord keeps the card up between songs", "lib/services/discord_presence_service.dart", r"_resendAfter", True),
    ("Discord keeps the card up between songs", "rust_backend/crates/desktop/src/discord.rs", r"PeekNamedPipe", True),
    ("Discord finds covers for local songs", "lib/services/discord_artwork_resolver.dart", r"_plainTitle\(item\.album\)", True),
    ("Discord finds covers for local songs", "lib/services/discord_presence_service.dart", r"_retryArtwork", True),
    ("No donation page in the app", "lib/screens/settings/settings_tab.dart", r"DonatePage|_Page\.donate|settingsDonate", False),
    ("No donation page in the app", "lib/screens/settings/about_page.dart", r"DonatePage|settingsDonate", False),
    ("No donation page in the app", "lib/screens/main_shell_startup_prompts.dart", r"DonatePage", False),
    ("No Telegram links", "lib/screens/settings/about_page.dart", r"t\.me/|aboutTelegram", False),
    ("No Telegram links", "lib/utils/settings_search_catalog.dart", r"aboutTelegram", False),
    ("Updates are never forced", "lib/services/update_checker.dart", r"forceUpdateThreshold = 1 << 30;", True),
    ("Updates and announcements come from this repository", "lib/constants/app_info.dart", r"raw\.githubusercontent\.com/\$githubRepo/main/config/remote_config\.json", True),
    ("Updates and announcements come from this repository", "lib/constants/app_info.dart", r"githubRepo = 'ZuanCrisp/Mosix-Music-Player'", True),
    ("Sign-in keeps the callback the server expects", "lib/services/platform_bridge.dart", r"callbackScheme = 'mornye'", True),
    ("Sign-in keeps the callback the server expects", "ios/Runner/Info.plist", r"<string>mornye</string>", True),
    ("Sign-in keeps the callback the server expects", "macos/Runner/Info.plist", r"<string>mornye</string>", True),
    ("Only .mosix-ext and .sflx extensions install", "lib/screens/settings/extensions_page.dart", r"mornye-ext|spotiflac-ext", False),
    ("Online playlists can be sorted", "lib/screens/playlist_screen.dart", r"CatalogPlaylistSortButton\(", True),
    ("Create playlist from folder is still there", "lib/screens/settings/library_settings_page.dart", r"createPlaylistFromFolder\(", True),
    ("Desktop keeps the docked player bar", "lib/widgets/desktop/desktop_navigation.dart", r"DesktopPlayerBar\(docked: true\)", True),
    ("The style is called Mosix Theme", "lib/screens/settings/appearance_settings_page.dart", r"'Mosix Theme'", True),
    ("The upstream author stays credited (license)", "NOTICE", r"zarz", True),
]


# (rule, (pattern for code, pattern for texts), files that may have it). These look
# at the whole app, so a new screen or button from upstream is noticed too.
NOTHING = re.compile(r"(?!)")
EVERYWHERE = [
    ("Nothing asks for donations", (re.compile(
        r"ko-?fi\.com|patreon\.com|buymeacoffee|paypal\.(?:me|com)|saweria|trakteer|liberapay|opencollective"
        r"|DonatePage|\bl10n\.(?:settingsDonate|donate[A-Z])\w*", re.I), NOTHING), set()),
    ("No Telegram links", (re.compile(r"\bt\.me/|telegram\.(?:me|org)|\baboutTelegram\w*", re.I), NOTHING), set()),
    ("The app never says Mornye", (re.compile(r"\bMornye\b"), re.compile(r"\bMornye\b")),
     {"lib/models/extension.dart"}),
]


# Every picture that shows the app's logo.
ICONS = (
    "assets/images/*icon*",
    "android/app/src/main/res/mipmap*/ic_launcher*.png",
    "android/app/src/main/res/drawable*/ic_launcher*.png",
    "android/app/src/main/res/drawable*/tv_wordmark.png",
    "android/app/src/main/res/drawable/app_icon_*.xml",
    "android/app/src/main/res/drawable/opening_mark*.xml",
    "ios/Runner/Assets.xcassets/*.appiconset/*.png",
    "ios/Runner/Assets.xcassets/LaunchImage.imageset/*.png",
    "macos/Runner/Assets.xcassets/*Icon*/*.png",
    "windows/runner/resources/*.ico",
    "linux/packaging/icons/*",
)
# The upstream mark, drawn as strokes: its stem, its arrow head and its bars.
UPSTREAM_MARK = re.compile(
    r"M50,27 ?[VL]|M38,57 ?L50,69|M50,17 L50,67|moveTo\(50, 27|moveTo\(38, 57\)")


def icon_files(root: Path) -> list[Path]:
    return sorted({path for pattern in ICONS for path in root.glob(pattern) if path.is_file()})


def logo_problems(root: Path) -> list[str]:
    """Icons that scripts/generate_brand_assets.py did not write, or drawings
    of the upstream mark in the code."""
    known = json.loads((root / "scripts/brand_images.json").read_text(encoding="utf-8"))
    problems = [
        f"{name} is not the Mosix logo" for name, path in
        ((path.relative_to(root).as_posix(), path) for path in icon_files(root))
        if known.get(name) != hashlib.sha256(path.read_bytes()).hexdigest()
    ]
    for folder in ("lib", "android/app/src/main/res", "assets/brand", "ios/Runner", "macos/Runner"):
        for path in sorted((root / folder).rglob("*")):
            if path.suffix in {".dart", ".xml", ".svg", ".swift"} and UPSTREAM_MARK.search(
                    path.read_text(encoding="utf-8", errors="replace")):
                problems.append(f"{path.relative_to(root).as_posix()} draws the upstream logo")
    return problems


def original_extensions(root: Path) -> set[str]:
    """Extensions Mosix passes on exactly as upstream published them."""
    state = root / "scripts/upstream/upstream.json"
    if not state.is_file():
        return set()
    paths = json.loads(state.read_text(encoding="utf-8")).get("extension", {}).get("original", [])
    return {path.split("/")[1] for path in paths if path.startswith("sources/")}


def unapproved(root: Path, catalog: dict) -> list[str]:
    """Original packages that the server's public list does not name."""
    listed = {(package["id"], package["version"], package["sha256"])
              for scope in catalog["scopes"] for package in scope["packages"]}
    registry = json.loads((root / "extension-store/registry.json").read_text(encoding="utf-8"))
    entries = {entry["id"]: entry for entry in registry["extensions"]}
    problems = []
    for name in sorted(original_extensions(root)):
        manifest = json.loads((root / "extension-store/sources" / name / "manifest.json").read_text(encoding="utf-8"))
        entry = entries.get(manifest["name"])
        if not entry:
            problems.append(f"{name} is not in registry.json")
        elif (entry["id"], entry["version"], entry["sha256"]) not in listed:
            problems.append(f"{name} {entry['version']} is not approved by its server")
    return problems


def fetch_catalog() -> dict | None:
    try:
        request = urllib.request.Request(CATALOG, headers={"User-Agent": "Mosix"})
        with urllib.request.urlopen(request, timeout=20) as response:
            return json.load(response)
    except (OSError, ValueError) as error:
        print(f"note: the list of approved packages could not be read ({error})")
        return None


def check(root: Path = ROOT) -> dict[str, list[str]]:
    """The problems found for each rule; an empty list means it holds."""
    results: dict[str, list[str]] = {}
    for rule, name, pattern, wanted in RULES:
        problems = results.setdefault(rule, [])
        path = root / name
        if not path.is_file():
            problems.append(f"{name} is missing")
            continue
        text = path.read_text(encoding="utf-8", errors="replace")
        match = re.search(pattern, text)
        if wanted and not match:
            problems.append(f"{name} no longer has it")
        elif not wanted and match:
            line = text.count("\n", 0, match.start()) + 1
            problems.append(f"{name}:{line} has `{match[0]}`")

    for rule, pattern, allowed in EVERYWHERE:
        problems = results.setdefault(rule, [])
        for path in sorted((root / "lib").rglob("*")):
            name = path.relative_to(root).as_posix()
            texts = path.suffix == ".arb"
            if name in allowed or not (path.suffix == ".dart" and "lib/l10n/" not in name or texts):
                continue
            text = path.read_text(encoding="utf-8", errors="replace")
            for match in (pattern[1] if texts else pattern[0]).finditer(text):
                problems.append(f"{name}:{text.count(chr(10), 0, match.start()) + 1} has `{match[0]}`")

    originals = original_extensions(root)
    problems = results.setdefault("Extensions set no minimum app version", [])
    for manifest in sorted((root / "extension-store/sources").glob("*/manifest.json")):
        # The store decides what is offered; an original package keeps its text.
        if manifest.parent.name not in originals and '"minAppVersion"' in manifest.read_text(encoding="utf-8"):
            problems.append(f"{manifest.relative_to(root)} sets one")
    registry = root / "extension-store/registry.json"
    if registry.is_file() and '"min_app_version"' in registry.read_text(encoding="utf-8"):
        problems.append("extension-store/registry.json sets one")

    # The server accepts these checks only from the packages upstream published.
    problems = results.setdefault("Extensions with a server check are the original packages", [])
    for manifest in sorted((root / "extension-store/sources").glob("*/manifest.json")):
        if manifest.parent.name not in originals and '"sharedDeviceVerification"' in manifest.read_text(encoding="utf-8"):
            problems.append(f"{manifest.relative_to(root)} is not listed as original in upstream.json")

    results["Every logo is the Mosix M"] = logo_problems(root)

    problems = results.setdefault("No unresolved conflicts", [])
    skipped = {".git", "build", "target", ".dart_tool", "node_modules"}
    marker = re.compile(rb"^(<<<<<<<|>>>>>>>) ", re.M)
    for folder, folders, files in os.walk(root):
        folders[:] = [name for name in folders if name not in skipped]
        for name in files:
            path = Path(folder, name)
            if path.is_symlink() or path.stat().st_size > 4_000_000:
                continue
            data = path.read_bytes()
            if b"<<<<<<< " in data and marker.search(data):
                problems.append(str(path.relative_to(root)))
    return results


def main() -> int:
    args = sys.argv[1:]
    results = check()
    if "--online" in args:
        args.remove("--online")
        catalog = fetch_catalog()
        if catalog:
            results["The server accepts the original packages"] = unapproved(ROOT, catalog)
    if len(args) == 2 and args[0] == "--json":
        Path(args[1]).write_text(json.dumps(results), encoding="utf-8")
    elif args:
        sys.exit(__doc__)
    broken = 0
    for rule, problems in results.items():
        print(f"{'FAIL' if problems else 'ok  '} {rule}")
        for problem in problems[:20]:
            print(f"       {problem}")
        broken += bool(problems)
    if broken:
        print(f"\n{broken} Mosix rules are broken. See docs/MOSIX.md.")
    return 1 if broken else 0


if __name__ == "__main__":
    sys.exit(main())
