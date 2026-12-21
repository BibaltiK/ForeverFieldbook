# AGENTS.md — Forever Fieldbook

## Target Environment
- Target interfaces: 16001 (WoW Forever / Build 1.60+) and 120107 (Retail / Build 12.1.7), Lua 5.1.
- One package serves both clients. Handle client differences only in `Core/Compat.lua`, and detect
  them by the API that differs instead of by the client version.
- Use the mainline API. Where a `C_*` namespace replaces a deprecated global, call the namespace:
  - `C_Spell.GetSpellInfo` instead of `GetSpellInfo`
  - `C_UnitAuras` instead of `UnitAura`
  - `C_Item` and `C_Container` instead of the old item and bag globals
- Be mindful of the modern Secret/Restricted restrictions (C_Secrets, restricted CombatLog during combat).
- **Quality Assurance:**
  - Always verify unknown APIs and event payloads using the WoW MCP tools or `wowlua_ls` instead of guessing.
  - After making code changes, run `wowlua_ls check .` (if the CLI is installed) or check the LSP diagnostics for errors.
- **Language:** Respond in German; keep code comments and identifiers in English.
- **Lua Clean Code & Performance:**
  - Keep everything `local` by default; share state between files exclusively via the addon namespace (`local addonName, ns = ...`). Only `SavedVariables` may be global.
  - Keep modules small and focused by responsibility (e.g., Data, UI, Options) and prefer flat control flow with early returns.
  - Never overwrite or taint Blizzard globals/secure frames; use `hooksecurefunc` when hooking Blizzard behavior.
  - **Hot-path rule:** Avoid allocating throwaway tables (`{}`), closures (`function()`), or heavy string concatenation inside `OnUpdate` handlers or high-frequency combat/frame loops; reuse tables with `wipe()` and prefer simple loops over over-engineered abstractions.
  - **Code style:** Write clean, idiomatic Lua 5.1 without dead code, unused variables, or unnecessary OOP wrappers.
  - After editing Lua files, run `stylua .` before running `wowlua_ls check .`.
  - Run stylua . and wowlua_ls check . after editing Lua files.

## DEBUG.md

`DEBUG.md` is the reference of every expected behavior of Forever Fieldbook for AI agents
that debug it or write checks for the debug addon `ForeverFieldbookDebug`: triggers
(events, hooks), recording gates, written SavedVariables fields, conditions and
exclusions, delays and debounces, limits, chat and debug output, options and defaults,
slash commands, the debug bridge, and known gaps between code and docs.

- Keep it current automatically: every change that alters behavior updates `DEBUG.md`
  in the same commit, without being asked. This covers new or changed events, fields,
  gates, timings, limits, chat messages, options, defaults, commands and migrations.
- Describe the behavior the code has, not the intended one. When code and docs disagree,
  record it under *Bekannte Abweichungen Doku ↔ Code* instead of guessing; remove
  the entry once it is resolved.
- Update the "Stand" line at the top when the covered release changes.
- Checking that `DEBUG.md` matches the change set is part of the pre-push check, like
  changelog coverage.
- `DEBUG.md` is a development file and is excluded from the package (`.pkgmeta`).

## Releases
Current release naming convention:

Format: `v<wow-forever-version>-<addon-version>[-channel]`

- `<wow-forever-version>`: the WoW Forever client version targeted by this build
  (for example, `1.60.1`)
- `<addon-version>`: the personal addon version (for example, `0.19.0` or `1.0.0`)
- optional channel suffix: `-alpha`, `-beta`, or `-beta.<N>`

Examples:

- `v1.60.1-0.19.0-alpha` = Alpha/prerelease for WoW Forever 1.60.1
- `v1.60.1-0.19.0-beta` = Beta/prerelease for WoW Forever 1.60.1
- `v1.60.1-0.19.0-beta.1` = numbered Beta/prerelease for WoW Forever 1.60.1
- `v1.60.1-0.19.0` = stable Release for WoW Forever 1.60.1, including pre-1.0 addon versions
- `v1.60.1-1.0.0` = stable Release for WoW Forever 1.60.1

Do not use `+` as a separator; keep `-` between `<wow-forever-version>` and
`<addon-version>` so tag names, archive filenames, and packager parsing stay
consistent.

### Publishing

Pushing a release tag `v<wow-forever-version>-<addon-version>[-channel]` starts
`.github/workflows/release.yml`: it runs the tests, then `BigWigsMods/packager@v2`
builds the zip and publishes it as a GitHub Release and on CurseForge (project ID in
`## X-Curse-Project-ID:` of the TOC). `-alpha` and `-beta[.N]` tags become alpha/beta
files on CurseForge and prereleases on GitHub. Files excluded from the package are
listed in `.pkgmeta`.

- The release notes are only the `CHANGELOG.md` section of the tag, cut out by
  `.github/scripts/prepare_release_notes.py`: the heading must be `## <tag>` or the
  range `## <first-tag> - <tag>` (a `## Unreleased` section is never published), and
  `## Version:` in the TOC at that tag must equal the tag's addon version. Otherwise the
  release fails.
- The repository secret `CF_API_TOKEN` holds the CurseForge API token.
- To publish an existing tag again, run the workflow manually with `release_tag`;
  this does not move the tag.
- Tests (`tests/run.lua` under Lua 5.1, `stylua --check .` and the Python tests
  `tests/*_test.py`) also run on every push to `master` via
  `.github/workflows/tests.yml`.

## Push & Changelog Workflow

Unreleased changes carry no version. They are collected under one `## Unreleased`
heading directly under `# Changelog`, and `## Version:` in `ForeverFieldbook.toc` keeps
the addon version of the last release until the next release.

### Plain push (no release)
1. Add every change of the batch to the `## Unreleased` section (see *Changelog coverage*).
2. Do not touch any version: neither the `## Unreleased` heading nor `## Version:` in the TOC.
3. Commit, then push.

### Release
1. Ask the user which version level to bump (**Major**, **Minor** or **Patch**) and which
   channel, if any (`-alpha`, `-beta`, `-beta.<N>`), starting from the version of the last
   release:
   - **Patch:** Increment patch only.
   - **Minor:** Increment minor and reset patch to `0`.
   - **Major:** Increment major and reset minor and patch to `0`.
2. Rename `## Unreleased` to `## <tag>` (e.g., `## Unreleased` → `## v1.60.1-0.6.0`).
3. Set `## Version:` in `ForeverFieldbook.toc` to the same addon version in the same commit.
4. Commit, push, then create and push the tag `<tag>`.
5. Do not add a new `## Unreleased` heading afterwards; the next change adds it.

### Version consistency

The addon version is the same everywhere in the project. The TOC holds only the addon
version: `## v1.60.1-0.3.0` in the changelog is `## Version: 0.3.0` in the TOC. The newest
released heading in `CHANGELOG.md` and `## Version:` in the TOC must always match;
`## Unreleased` does not count. Check this before every push.

## Changelog coverage

Small patch releases that each contain only one or two changes may be grouped under
one version-range heading, rather than giving every small patch its own heading. For
example:


```markdown
## v1.60.1-0.1.0 - v1.60.1-0.2.0

- First change.
- Second change.
- Further changes from the grouped patches.
```

Keep all changes represented in the combined bullet list. Related adjustments
may be combined when the final result remains clear. Extend an existing range
when another qualifying patch release follows it; keep larger change sets under
their own headings. Never combine released entries with the `## Unreleased`
section. Grouping changes only the changelog presentation: version changes
require the user's authorization, and the range must include every version it
represents.

Every push must include changelog coverage for **all changes since the previous
push**, not just the most recent user request.

Before committing and pushing a batch:

- Verify and record the current remote commit of `master` as the previous-push
  baseline **before** updating it. Review all commits and intended working-tree
  changes since that baseline, including staged, unstaged and new files.
- Cross-check that complete change set against the `## Unreleased` section.
  Include features, fixes, UI changes, behavior/default changes, tests,
  documentation and workflow changes; group related items for readability.
- Because plain pushes leave everything under `## Unreleased`, that section
  always covers every change since the last release tag. Keep it a
  self-contained cumulative summary; do not describe superseded intermediate
  behavior as current and do not invent changes.
- For a release, use the last published release tag as the baseline as well, so
  that no change since that release is missing from the section that becomes
  `## <tag>`. Only the section of the tag's own heading is published
  (`.github/scripts/prepare_release_notes.py`), not older entries.

Changelog completeness is a required pre-push check, including for push-only
requests. This requirement does not itself authorize a push or release.
