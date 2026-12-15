#!/usr/bin/env python3
"""Write the CHANGELOG.md section of one release tag as packager release notes.

Usage: prepare_release_notes.py <tag> <output-file>

The tag must follow v<wow-forever-version>-<addon-version>[-alpha|-beta[.N]]. Its addon
version must match `## Version:` in ForeverFieldbook.toc at that tag, and CHANGELOG.md at
that tag must contain exactly one released heading for it: `## <tag>` or the range
`## <first-tag> - <tag>`.
"""

import re
import subprocess
import sys

TOC_PATH = "ForeverFieldbook.toc"
CHANGELOG_PATH = "CHANGELOG.md"
# Leave room below GitHub's 125,000-character release body limit.
MAX_NOTES_LENGTH = 120_000

TAG_PATTERN = re.compile(r"^v(\d+\.\d+\.\d+)-(\d+\.\d+\.\d+)(-alpha|-beta(\.\d+)?)?$")
VERSION_PATTERN = re.compile(r"^## Version:\s*(\S+)\s*$", re.MULTILINE)


class ReleaseNotesError(Exception):
    pass


def addon_version(tag):
    match = TAG_PATTERN.match(tag)
    if not match:
        raise ReleaseNotesError(
            f"Tag '{tag}' does not match v<wow-forever-version>-<addon-version>[-alpha|-beta[.N]]"
        )
    return match.group(2)


def check_version(toc, tag):
    expected = addon_version(tag)
    match = VERSION_PATTERN.search(toc)
    if not match:
        raise ReleaseNotesError(f"{TOC_PATH} has no '## Version:' line")
    if match.group(1) != expected:
        raise ReleaseNotesError(
            f"{TOC_PATH} has version {match.group(1)}, but tag '{tag}' needs {expected}"
        )


def heading_matches(heading, tag):
    return heading == tag or heading.endswith(" - " + tag)


def extract_notes(changelog, tag):
    lines = changelog.replace("\r\n", "\n").split("\n")
    starts = []
    unreleased = False
    for index, line in enumerate(lines):
        if not line.startswith("## "):
            continue
        heading = line[3:].strip()
        if heading_matches(heading, tag):
            starts.append(index)
        elif heading == "Unreleased":
            unreleased = True

    if not starts and unreleased:
        raise ReleaseNotesError(f"{CHANGELOG_PATH} has no heading for '{tag}': rename '## Unreleased' to '## {tag}'")
    if len(starts) != 1:
        raise ReleaseNotesError(
            f"{CHANGELOG_PATH} needs exactly one heading '## {tag}' or '## <first> - {tag}', found {len(starts)}"
        )

    body = []
    for line in lines[starts[0] + 1 :]:
        if line.startswith("## "):
            break
        body.append(line)

    notes = "\n".join(body).strip()
    if not notes:
        raise ReleaseNotesError(f"{CHANGELOG_PATH} section for '{tag}' is empty")
    if len(notes.replace("\n", "\r\n")) > MAX_NOTES_LENGTH:
        raise ReleaseNotesError(f"Release notes for '{tag}' exceed {MAX_NOTES_LENGTH} characters")
    return notes + "\n"


def read_at_tag(tag, path):
    result = subprocess.run(
        ["git", "show", f"refs/tags/{tag}:{path}"],
        check=True,
        capture_output=True,
        text=True,
        encoding="utf-8",
    )
    return result.stdout.replace("\r\n", "\n")


def main(argv):
    if len(argv) != 3:
        print(__doc__.strip(), file=sys.stderr)
        return 2

    tag, output = argv[1], argv[2]
    try:
        addon_version(tag)
        check_version(read_at_tag(tag, TOC_PATH), tag)
        notes = extract_notes(read_at_tag(tag, CHANGELOG_PATH), tag)
    except (ReleaseNotesError, subprocess.CalledProcessError) as error:
        message = error.stderr.strip() if isinstance(error, subprocess.CalledProcessError) else str(error)
        print(f"::error::{message}", file=sys.stderr)
        return 1

    with open(output, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(notes)
    print(f"Wrote {len(notes)} characters of release notes for {tag} to {output}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
