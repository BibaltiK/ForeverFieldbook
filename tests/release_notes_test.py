import importlib.util
import os
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPEC = importlib.util.spec_from_file_location(
    "prepare_release_notes", os.path.join(ROOT, ".github", "scripts", "prepare_release_notes.py")
)
notes = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(notes)

CHANGELOG = """# Changelog

## Unreleased

- Work in progress.

## v1.60.1-0.4.0 - v1.60.1-0.5.0

- Grouped change.

## v1.60.1-0.3.0

- Single change.
- Second line.

## v1.60.1-0.3.0-beta.1

- Beta change.
"""


class ExtractNotesTest(unittest.TestCase):
    def test_single_heading(self):
        self.assertEqual(notes.extract_notes(CHANGELOG, "v1.60.1-0.3.0"), "- Single change.\n- Second line.\n")

    def test_range_heading_uses_last_version(self):
        self.assertEqual(notes.extract_notes(CHANGELOG, "v1.60.1-0.5.0"), "- Grouped change.\n")

    def test_range_start_is_not_a_match(self):
        with self.assertRaises(notes.ReleaseNotesError):
            notes.extract_notes(CHANGELOG, "v1.60.1-0.4.0")

    def test_beta_heading(self):
        self.assertEqual(notes.extract_notes(CHANGELOG, "v1.60.1-0.3.0-beta.1"), "- Beta change.\n")

    def test_unreleased_heading_is_rejected(self):
        with self.assertRaisesRegex(notes.ReleaseNotesError, "rename '## Unreleased'"):
            notes.extract_notes(CHANGELOG, "v1.60.1-0.6.0")

    def test_released_unreleased_section(self):
        changelog = CHANGELOG.replace("## Unreleased", "## v1.60.1-0.6.0")
        self.assertEqual(notes.extract_notes(changelog, "v1.60.1-0.6.0"), "- Work in progress.\n")

    def test_crlf_is_normalized(self):
        result = notes.extract_notes(CHANGELOG.replace("\n", "\r\n"), "v1.60.1-0.3.0")
        self.assertNotIn("\r", result)


class CheckVersionTest(unittest.TestCase):
    TOC = "## Interface: 16001\n## Version: 0.3.0\n"

    def test_matching_version(self):
        notes.check_version(self.TOC, "v1.60.1-0.3.0")
        notes.check_version(self.TOC, "v1.60.1-0.3.0-alpha")
        notes.check_version(self.TOC, "v1.60.1-0.3.0-beta.2")

    def test_mismatching_version(self):
        with self.assertRaisesRegex(notes.ReleaseNotesError, "needs 0.4.0"):
            notes.check_version(self.TOC, "v1.60.1-0.4.0")

    def test_invalid_tag(self):
        for tag in ("v0.3.0", "v1.60.1+0.3.0", "v1.60.1-0.3.0-alpha.1", "1.60.1-0.3.0"):
            with self.assertRaises(notes.ReleaseNotesError):
                notes.addon_version(tag)


if __name__ == "__main__":
    unittest.main()
