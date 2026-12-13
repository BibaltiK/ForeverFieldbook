# Changelog

## v1.60.1-0.1.0 - Unreleased

- Initial release of Forever Fieldbook for WoW Forever 1.60.1 (Interface 16001).
- Added the addon skeleton: single namespace, module registry, event dispatcher
  with debouncing, and separate account/character SavedVariables with schema
  versioning.
- Added localization with English source keys and German translations, plus
  locale fallback for English variants and unsupported client locales.
- Added the main Fieldbook window with vertical tabs, lazy module building, a
  saved window position/size, resize grip, Escape handling and a `/ff` slash
  command (also `/fieldbook`).
- Added the notes module with creation, editing, tags, debounced auto-save,
  search and confirmed deletion.
- Added the collection module for mounts, battle pets, tracked items and toys,
  including search, filters, item tracking by ID/link, detail pane and item/
  mount tooltips. Collection ownership is recalculated instead of persisted.
- Added the bestiary module with target, mouseover and optional nameplate
  tracking, per-creature sightings, first/last seen dates, zones, a 3D creature
  model preview, and forget/reset actions.
- Added the data mode as a visibility switch: observations are always recorded
  into both the account and the character data, and the mode only chooses which
  one is shown. The Fieldbook header shows the active mode next to the version.
- Added the name of the character to the bestiary's first seen, last seen and
  last kill entries.
- Added the library module that records every writing you open, captures all
  pages automatically (optional), keeps complete writings from being paged
  through again, ignores mail, steps aside while the DialogueUI book frame is
  open, and offers search, filters, page navigation, forget/reset actions and
  optional read-aloud through Spoken Readables when that addon is installed.
- Added secret-value guards around unit identity, item, map and toy reads for
  restricted combat situations.
- Added a Blizzard settings panel with show-IDs, nameplate tracking and
  all-pages capture options, bestiary and library resets, and full data reset.
- Added an addon compartment button and localized status footer.
- Added a draggable minimap button: left-click opens the Fieldbook, right-click
  opens the settings; its angle is saved per account.
- Added a Lua 5.1 test runner with specs for utility helpers, locale completeness
  and placeholder parity, localization fallback, search and database resets, plus
  a WoW API mock that loads the full TOC and smoke-tests tabs, notes, bestiary,
  collection and the options panel.
- Added `stylua` configuration, Forever-only `.wowluarc.json`, README and this
  changelog.
