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
  range `## <first-tag> - <tag>`, without ` - Unreleased`, and `## Version:` in the
  TOC at that tag must equal the tag's addon version. Otherwise the release fails.
- The repository secret `CF_API_TOKEN` holds the CurseForge API token.
- To publish an existing tag again, run the workflow manually with `release_tag`;
  this does not move the tag.
- Tests (`tests/run.lua` under Lua 5.1, `stylua --check .` and
  `tests/release_notes_test.py`) also run on every push to `master` via
  `.github/workflows/tests.yml`.

## Push & Changelog Workflow

### Before `git push`
1. Remove ` - Unreleased` from the current version heading in `CHANGELOG.md` (e.g., `## v1.60.1-0.1.0 - Unreleased` → `## v1.60.1-0.1.0`).
2. Commit the change, then push.

### After `git push`
1. Ask the user which version level to bump for the next cycle (**Major**, **Minor**, or **Patch**).
2. Update the `MAJOR.MINOR.PATCH` segment (preserving any prefix such as `v1.60.1-`):
   - **Patch:** Increment patch only.
   - **Minor:** Increment minor and reset patch to `0`.
   - **Major:** Increment major and reset minor and patch to `0`.
3. Insert `## <new-version> - Unreleased` at the top of `CHANGELOG.md` (directly under `# Changelog`).
4. Set `## Version:` in `ForeverFieldbook.toc` to the same addon version in the same change.

### Version consistency

The addon version is the same everywhere in the project. Whenever the newest version in
`CHANGELOG.md` changes, change `## Version:` in `ForeverFieldbook.toc` with it. The TOC holds
only the addon version: `## v1.60.1-0.3.0` in the changelog is `## Version: 0.3.0` in the TOC.
Before a push, check that both match.

## Changelog coverage

Group consecutive patch versions that each contain only one or two changes
under one version-range heading, rather than giving every small patch its own
heading. For example:


```markdown
## v1.60.1-0.1.0 - v1.60.1-0.2.0 - Unreleased

- First change.
- Second change.
- Further changes from the grouped patches.
```

Keep all changes represented in the combined bullet list. Related adjustments
may be combined when the final result remains clear. Extend an existing range
when another qualifying patch follows it; keep larger change sets under their
own headings. Do not combine released and unreleased entries. Grouping changes
only the changelog presentation: version changes require the user's
authorization, and the range must include every version it represents.

Every push must include changelog coverage for **all changes since the previous
push**, not just the latest local version or the most recent user request. Local
iteration often spans many version increments before one public push.

Before committing and pushing a batch:

- Verify and record the current remote commit of `master` as the previous-push
  baseline **before** updating it. Review all commits and intended working-tree
  changes since that baseline, including staged, unstaged and new files.
- Cross-check that complete change set against every intervening local changelog
  entry. Include features, fixes, UI changes, behavior/default changes, tests,
  documentation and workflow changes; group related items for readability.
- Make the latest version's release entry a self-contained cumulative summary
  of the whole batch. Do not rely on readers finding older local-version entries
  to learn what the new release contains. Preserve historical entries and do not
  invent changes or describe superseded intermediate behavior as current.
- If any push since the last public release was push-only, the next published
  release must also cover those still-unreleased changes. Use the last published
  release tag as the additional baseline so they are not omitted.
- Ensure the changelog actually supplied to the packager, GitHub Release and
  CurseForge contains this complete summary. Check the publication configuration
  (`.pkgmeta`, `.github/scripts/prepare_release_notes.py`): only the section of the
  tag's own heading is published, not older local entries.

Changelog completeness is a required pre-push check, including for push-only
requests. A version bump or a final small fix must never hide the rest of the
accumulated batch. This requirement does not itself authorize a push or release.