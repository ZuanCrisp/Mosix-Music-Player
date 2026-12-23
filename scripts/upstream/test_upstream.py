"""Tests for the scripts behind the Upstream update workflow."""

import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import check_brand  # noqa: E402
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

    def test_renaming(self):
        self.assertEqual(rebrand_text("Mornye com.zarz.mornye"), "Mosix com.zuancrisp.mosix")
        self.assertEqual(rebrand_path("kotlin/com/zarz/mornye/Main.kt"), "kotlin/com/zuancrisp/mosix/Main.kt")

    def test_brand_rules_notice_what_is_missing(self):
        with tempfile.TemporaryDirectory() as empty:
            results = check_brand.check(Path(empty))
        self.assertTrue(results["App ID is com.zuancrisp.mosix"])
        self.assertEqual(results["No unresolved conflicts"], [])


if __name__ == "__main__":
    unittest.main()
