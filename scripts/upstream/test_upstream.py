"""Tests for the scripts behind the Upstream update workflow."""

import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import check_brand  # noqa: E402
import merge_upstream  # noqa: E402
import pr_body  # noqa: E402
from rebrand import rebrand_path, rebrand_text  # noqa: E402

CHANGELOG = """# Changelog

## [5.6.0] - 2027-01-02

### Added

- **Radio**: Plays stations. Many of them.

### Improved

- **Settings**: Support Development moved beside About.

## [5.5.6] - 2027-01-01

### Added

- **Lyrics**: Bigger text.

## [5.5.5] - 2026-12-19

### Added

- **Backups**: Already in Mosix.
"""


class UpstreamTest(unittest.TestCase):
    def test_changelog_takes_only_new_versions_and_what_mosix_has(self):
        self.assertEqual(
            pr_body.changelog(CHANGELOG, "v5.5.5", "v5.6.0"),
            {"Added": ["- **Radio**: Plays stations. Many of them.", "- **Lyrics**: Bigger text."]},
        )

    def test_long_notes_keep_their_first_sentence(self):
        self.assertEqual(pr_body.shorten("- **Radio**: Plays stations. Many of them."),
                         "- **Radio**: Plays stations.")

    def test_nobody_is_notified(self):
        self.assertEqual(pr_body.quiet("Faster (#51, #52). Thanks @someone. Mail a@b.c"),
                         "Faster. Thanks someone. Mail a@b.c")

    def test_commits_are_grouped(self):
        self.assertEqual(
            pr_body.commits(["feat(tidal): add videos", "fix: keep covers", "docs: typo", "Merge things"]),
            {"Added": ["- **tidal**: Add videos"], "Fixed": ["- Keep covers"],
             "Other": ["- Typo", "- Merge things"]},
        )

    def store(self, root, versions):
        for name, version in versions.items():
            folder = Path(root, "extension-store/sources", name)
            folder.mkdir(parents=True)
            Path(folder, "manifest.json").write_text(json.dumps({"displayName": name.title(), "version": version}))
        return Path(root)

    def test_extension_pull_request(self):
        with tempfile.TemporaryDirectory() as old, tempfile.TemporaryDirectory() as new:
            before = self.store(old, {"tidal": "1.0", "deezer": "2.0"})
            after = self.store(new, {"tidal": "1.1", "deezer": "2.0", "qobuz": "1.0"})
            summary = {"part": "extension", "old_ref": "a" * 40, "new_ref": "b" * 40, "changed": 3,
                       "conflicts": [], "subjects": ["fix(tidal): find albums"]}
            title, body = pr_body.render(summary, {"Rule": []}, before, after)
        self.assertEqual(title, "Update the extension store (bbbbbbb)")
        self.assertIn("| Tidal | 1.0 | 1.1 |", body)
        self.assertIn("| Qobuz | new | 1.0 |", body)
        self.assertNotIn("Deezer", body)
        self.assertIn("No release is needed", body)
        self.assertIn("## Original packages", body)
        self.assertIn("No conflicts", body)

    def test_app_pull_request_warns_and_fits(self):
        with tempfile.TemporaryDirectory() as new:
            notes = "".join(f"- **Thing {i}**: First. {'Long ' * 60}\n" for i in range(400))
            Path(new, "CHANGELOG.md").write_text(f"## [5.6.0] - x\n\n### Added\n\n{notes}")
            summary = {"part": "app", "old_ref": "v5.5.5", "new_ref": "v5.6.0", "changed": 9,
                       "conflicts": ["lib/a.dart"], "subjects": []}
            title, body = pr_body.render(summary, {"No Telegram links": ["about.dart:1"]}, Path(new), Path(new))
        self.assertEqual(title, "Update Mosix to 5.6.0")
        self.assertLess(len(body), 65536)
        self.assertIn("Do not merge yet", body)
        self.assertIn("- `lib/a.dart`", body)
        self.assertIn("❌ No Telegram links", body)
        self.assertIn("- **Thing 399**: First.\n", body)
        self.assertLess(body.index("lib/a.dart"), body.index("Thing 0"))

    def test_endless_notes_never_hide_the_conflicts(self):
        with tempfile.TemporaryDirectory() as new:
            notes = "".join(f"- **Thing {i}**: {'Long ' * 60}\n" for i in range(900))
            Path(new, "CHANGELOG.md").write_text(f"## [5.6.0] - x\n\n### Added\n\n{notes}")
            summary = {"part": "app", "old_ref": "v5.5.5", "new_ref": "v5.6.0", "changed": 9,
                       "conflicts": [f"lib/{i}.dart" for i in range(300)], "subjects": []}
            _, body = pr_body.render(summary, {"No Telegram links": ["about.dart:1"]}, Path(new), Path(new))
        self.assertLess(len(body), 65536)
        self.assertIn("- `lib/0.dart`", body)
        self.assertIn("- and 100 more", body)
        self.assertIn("❌ No Telegram links", body)

    def test_extensions_lose_their_minimum_app_version(self):
        with tempfile.TemporaryDirectory() as tree:
            for name, text in {
                "middle/manifest.json": '{\n  "name": "a",\n  "minAppVersion": "5.6.0",\n  "type": []\n}\n',
                "last/manifest.json": '{\n  "name": "a",\n  "minAppVersion": "5.6.0"\n}\n',
                "line/manifest.json": '{"name":"a","minAppVersion":"5.6.0","type":[]}\n',
            }.items():
                path = Path(tree, name)
                path.parent.mkdir()
                path.write_text(text)
            Path(tree, "a.test.cjs").write_text("assert.equal(manifest.minAppVersion, '5.6.0');\n")
            merge_upstream.drop_min_app_version(tree)
            for path in Path(tree).glob("*/manifest.json"):
                self.assertNotIn("minAppVersion", json.loads(path.read_text()), path)
            self.assertEqual(Path(tree, "a.test.cjs").read_text(),
                             "assert.equal(manifest.minAppVersion, undefined);\n")

    def extension(self, root, name, checked):
        folder = Path(root, "sources", name)
        folder.mkdir(parents=True)
        Path(folder, "manifest.json").write_text(json.dumps(
            {"name": name, "version": "1.0", "signedSession": {"sharedDeviceVerification": checked}}))

    def test_extensions_with_a_server_check_stay_original(self):
        with tempfile.TemporaryDirectory() as tree:
            for name, checked in (("known-web", True), ("new-web", True), ("plain", False)):
                self.extension(tree, name, checked)
            Path(tree, "registry.json").write_text(json.dumps({"extensions": [
                {"id": name, "download_url": f"https://example.test/{name}.sflx"}
                for name in ("known-web", "new-web", "plain")]}))
            self.assertEqual(
                merge_upstream.original_paths(tree, ["sources/known-web/"]),
                ["sources/known-web/", "sources/new-web/", "extensions/new-web.sflx", "tests/new*.test.cjs"])

    def test_a_change_of_the_same_size_is_not_lost(self):
        for _ in range(10):
            with tempfile.TemporaryDirectory() as work:
                repository = Path(work, "repository")
                repository.mkdir()
                for command in (["init", "-q"], ["config", "user.email", "t@localhost"], ["config", "user.name", "t"]):
                    merge_upstream.run("git", *command, cwd=str(repository))
                for name, version in (("old", "1.0.16"), ("new", "1.0.17")):
                    for number in range(8):
                        path = Path(work, name, f"file{number}")
                        path.parent.mkdir(exist_ok=True)
                        path.write_text(version)
                    merge_upstream.replace_tree(str(repository), str(Path(work, name)))
                    merge_upstream.commit_all(str(repository), name)
                for number in range(8):
                    self.assertEqual(
                        merge_upstream.run("git", "show", f"HEAD:file{number}", cwd=str(repository)), "1.0.17")

    def test_the_store_list_follows_upstream_and_keeps_mosix_words(self):
        def store(*entries):
            return {"updated_at": "x", "extensions": [
                {"id": name, "version": version, "description": text, "min_app_version": "5.6.0"}
                for name, version, text in entries]}

        base = store(("a", "1", "old"), ("b", "1", "old"), ("gone", "1", "old"))
        theirs = store(("a", "2", "new"), ("b", "2", "new"), ("added", "1", "hello"))
        ours = store(("a", "1", "old"), ("b", "1", "by Mosix"), ("gone", "1", "old"), ("own", "1", "ours"))
        merged = merge_upstream.merge_registry(base, theirs, ours)
        self.assertEqual(
            [(entry["id"], entry["version"], entry["description"]) for entry in merged["extensions"]],
            [("a", "2", "new"), ("b", "2", "by Mosix"), ("own", "1", "ours"), ("added", "1", "hello")])
        self.assertNotIn("min_app_version", json.dumps(merged))

    def test_a_failed_step_makes_a_draft_that_says_what_to_do(self):
        summary = {"part": "app", "old_ref": "v5.5.5", "new_ref": "v5.6.0", "changed": 1,
                   "conflicts": [], "subjects": [], "problems": ["`build` failed: no entry"]}
        with tempfile.TemporaryDirectory() as new:
            Path(new, "CHANGELOG.md").write_text(CHANGELOG)
            _, body = pr_body.render(summary, {"Rule": []}, Path(new), Path(new))
        self.assertIn("Do not merge yet", body)
        self.assertIn("`build` failed: no entry", body)
        self.assertIn("branch: upstream/app-v5.6.0", body)

    def test_new_screens_are_checked_too(self):
        with tempfile.TemporaryDirectory() as root:
            Path(root, "scripts").mkdir()
            Path(root, "scripts/brand_images.json").write_text("{}")
            for name, text in (("new_card.dart", "Text('https://ko-fi.com/x https://t.me/y')"),
                               ("l10n/arb/app_en.arb", '{"hello": "Welcome to Mornye"}')):
                path = Path(root, "lib", name)
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(text)
            results = check_brand.check(Path(root))
        self.assertEqual(results["Nothing asks for donations"], ["lib/new_card.dart:1 has `ko-fi.com`"])
        self.assertIn("lib/new_card.dart:1 has `t.me/`", results["No Telegram links"])
        self.assertEqual(results["The app never says Mornye"], ["lib/l10n/arb/app_en.arb:1 has `Mornye`"])

    def test_an_original_package_must_be_approved(self):
        with tempfile.TemporaryDirectory() as root:
            self.extension(Path(root, "extension-store"), "tidal-web", True)
            state = Path(root, "scripts/upstream/upstream.json")
            state.parent.mkdir(parents=True)
            Path(root, "scripts/brand_images.json").write_text("{}")
            entry = {"id": "tidal-web", "version": "1.0", "sha256": "aa"}
            Path(root, "extension-store/registry.json").write_text(json.dumps({"extensions": [entry]}))
            state.write_text(json.dumps({"extension": {"original": []}}))
            rule = "Extensions with a server check are the original packages"
            self.assertTrue(check_brand.check(Path(root))[rule])
            state.write_text(json.dumps({"extension": {"original": ["sources/tidal-web/"]}}))
            self.assertEqual(check_brand.check(Path(root))[rule], [])
            self.assertEqual(check_brand.unapproved(Path(root), {"scopes": [{"packages": [entry]}]}), [])
            self.assertEqual(check_brand.unapproved(Path(root), {"scopes": [{"packages": [{**entry, "sha256": "bb"}]}]}),
                             ["tidal-web 1.0 is not approved by its server"])

    def test_renaming(self):
        self.assertEqual(rebrand_text("Mornye com.zarz.mornye"), "Mosix com.zuancrisp.mosix")
        self.assertEqual(rebrand_text("mornye://callback mornye_lyrics mornye_glass"),
                         "mornye://callback mornye_lyrics mosix_glass")
        for kept in ("x-mornye-device-key", "X-Mornye-Download-PoW", "MORNYE-V2-DEVICE-V1",
                     "MORNYE-DEVICE-LINK-1", "/.well-known/mornye-device-catalog.json",
                     "mornye-download-action-v1", "mornye-link-compare-v1"):
            self.assertEqual(rebrand_text(kept), kept)
        self.assertEqual(rebrand_text("String callbackScheme = 'mornye',"), "String callbackScheme = 'mornye',")
        self.assertEqual(rebrand_path("kotlin/com/zarz/mornye/Main.kt"), "kotlin/com/zuancrisp/mosix/Main.kt")

    def test_brand_rules_notice_what_is_missing(self):
        with tempfile.TemporaryDirectory() as empty:
            Path(empty, "scripts").mkdir()
            Path(empty, "scripts/brand_images.json").write_text("{}")
            icon = Path(empty, "ios/Runner/Assets.xcassets/AppIconNew.appiconset/AppIconNew.png")
            icon.parent.mkdir(parents=True)
            icon.write_bytes(b"upstream")
            results = check_brand.check(Path(empty))
        self.assertTrue(results["App ID is com.zuancrisp.mosix"])
        self.assertEqual(results["No unresolved conflicts"], [])
        self.assertEqual(results["Every logo is the Mosix M"], [
            "ios/Runner/Assets.xcassets/AppIconNew.appiconset/AppIconNew.png is not the Mosix logo"])


if __name__ == "__main__":
    unittest.main()
