# Chapter 7: Reference

**Chapter 7 of 7** · [← Previous: Chapter 6](data.md) · [Table of contents](index.md)

The previous chapters explained everyday use. This last one collects commands,
keyboard shortcuts, troubleshooting and development notes.

## Slash commands

`/fieldbook` is an alias of `/ff`. Commands are case-insensitive.

| Command | Action |
| --- | --- |
| `/ff` | Toggle the Fieldbook window. |
| `/ff dashboard` | Open the overview. |
| `/ff search` | Open the search. |
| `/ff goals` | Open the goals tab. |
| `/ff notes` | Open the notes tab. |
| `/ff collection` | Open the collection tab. |
| `/ff bestiary` | Open the bestiary tab. |
| `/ff books` | Open the library tab. |
| `/ff lore` | Open the lore tab. |
| `/ff items` | Open the items tab (`/ff compendium` also works). |
| `/ff quests` | Open the quests tab. |
| `/ff recipes` | Open the recipes tab. |
| `/ff crafting` | Open the professions tab (`/ff professions` also works). |
| `/ff fishing` | Open the fishing tab. |
| `/ff resources` | Open the resources tab (`/ff gathering` also works). |
| `/ff encounters` | Open the encounters tab. |
| `/ff instances` | Open the instances tab. |
| `/ff chronicle` | Open the chronicle. |
| `/ff note <text>` | Write a note at your current position; without text, open a new note. |
| `/ff target` | Keep the abilities window open without a target, or close it again. |
| `/ff errands` | Open or close the errands. |
| `/ff pause` | Pause or resume all recording. |
| `/ff settings` | Open the options. |
| `/ff debug` | Toggle debug mode (developers). |
| `/ff timing` | Toggle timing output (developers). |

The Fieldbook can also be opened with the minimap button or from the addon
compartment.

## Mouse and keyboard

| Input | Action |
| --- | --- |
| **Left-click** on the minimap button | Open or close the Fieldbook. |
| **Right-click** on the minimap button | Open the options. |
| **Drag** the minimap button | Move it around the minimap. |
| **Escape** | Close the Fieldbook; in a search box, clear the search. |
| **Ctrl+C** | Copy a selected export text, or the text in **Copy and mark** of the library. |
| **Ctrl+V** | Paste an export into the import dialog. |
| **Enter** / **Escape** in the period dialog | Apply or cancel the period of the date filter. |
| **Shift-click** | Add an item, quest or spell link to a focused note. |
| **Shift-click** on a list row with an item, spell or quest, or on the big icon of an item or collection entry | Put its link into the chat; opens the chat input if none is open. |
| **Right-click** on a place or a list row with a place | Set a waypoint. |
| **Click** a Fieldbook pin on the world map | Set a waypoint. |
| **Right-click** a player in the encounters | Open the game's player menu. |
| **- / +** | Collapse or expand all groups of a list. |
| **Back** | Return to the entry that was open before. |
| **Ctrl-click** an item in the errands | Open it in the Fieldbook. |
| **Right-click** an errand, quest or group in the errands | Open its menu: track, untrack, hide, show, move to group, rename, dissolve, remove. |
| **Right-click** the abilities window | Close it when it is kept open with `/ff target`. |

## Troubleshooting

- **Nothing is being recorded.** Check **Pause recording** and the nine switches on
  the [Recording](recording.md#categories) page. A login reminder appears while
  recording is paused.
- **Kills are missing.** A corpse counts once per session, and kills whose GUIDs the
  client hides as secret values are skipped.
- **Abilities look incomplete.** The client hides creature casts and auras during
  combat; damaging and healing spells require the client's own damage meter to be on.
  Short effects without damage may only appear in the cast count. See
  [Abilities](tabs.md#abilities).
- **Rare creatures are not reported.** The bestiary category and **Report rare
  creatures** must both be on; a creature is reported at most once in ten minutes.
- **Library pages are not turning automatically.** **Capture all pages when opening**
  must be on, and the automatic turns pause while the DialogueUI book frame is open.
- **A record disappeared after switching modes.** Account and character mode show
  different views; nothing is deleted. Check the switch on the main options page.
- **The language did not change.** The choice needs an interface reload. Client texts
  such as emotes and spell descriptions are recognised only in the client language.
- **No waypoint arrow.** **Use the TomTom arrow** is only available when TomTom is
  installed; otherwise the game's own map pin is used.
- **No coordinates in a dungeon.** The client does not expose dungeon positions, so
  no place pins are stored there.
- **Show on map shows only some places.** Pins appear only on the map of their zone;
  switch the open world map to another zone to see its places. The continent and
  world map show none.
- **Text is too small or too large.** Use the [Font sizes](options.md#font-sizes)
  page; books and notes allow a larger offset than other groups.
- **A note lost its changes.** Notes are kept only with **Save**; leaving a note with
  unsaved changes asks first.
- **The errands window is gone.** `/ff errands` or **Show errands** on the
  [Errands](options.md#errands) page opens it again. Check **Hide in combat**, and the
  filter behind the gear in its title, which can hide done, hidden or certain kinds of
  errands.
- **The abilities window cannot be moved.** The lock in its bottom right corner is
  closed; click it to free the window.

## Localization

English source strings are used as keys, so English clients need no translation table.
`Locales/deDE.lua` provides German, grouped by area and sorted alphabetically, and a
test checks that every literal `L["..."]` key in the sources is translated.

The addon language is chosen in the options: client language (default), English or
German. The choice is stored in `ForeverFieldbookDB.options.language` and read at
`ADDON_LOADED`, before any window is built, so changing it asks for a reload. Module
titles are English keys translated where they are shown.

Client texts the addon has to recognise — the fleeing emote, emotes addressing you
and spell effects — are patterns in `ns.LocalePatterns.<locale>`, also kept in the
locale files. `Locales/enUS.lua` holds only the English patterns. Only the patterns of
the client language become `ns.Patterns`, whatever language the addon displays;
clients without their own patterns use the English ones. Adding a new language needs
one locale file and its entry in `ns.languages` / `ns.languageNames` in
`Core/Localization.lua`. Item, creature and zone names always come from the client.

## Development notes

- Target clients are WoW Forever `1.60.1` (Interface `16001`) and Retail `12.1.7`
  (Interface `120107`), both using Lua 5.1 and the mainline API.
- Client differences are handled only in `Core/Compat.lua`, detected by the API that
  differs rather than by client version. Modern `C_*` namespaces are used, and secret
  values are guarded before being used in conditions. The restricted combat log is
  never queried.
- `stylua .` formats the sources, `stylua --check .` verifies them.
- `lua tests/run.lua` (Lua 5.1; `luajit` works as well) runs the unit specs with a
  WoW API mock that loads the full TOC and smoke-tests the UI paths.
  `python -m unittest discover -s tests -p "release_notes_test.py"` tests the
  release notes script. Both run with `stylua --check .` on every push to `master`.
- Load order: bootstrap → locales → localization → core → shared → services → UI base
  and widgets → modules → help, Fieldbook window, tooltips and small windows → options.

```
Core/      Bootstrap, Localization, Util, Compat, Events, Announce, Database
Shared/    Constants, Cache, Grouping, Codec
Services/  Search, Notes, Collection, Bestiary, Abilities, NpcServices, Books,
           BookOrigins, BookMarks, Items, Loot, Vendor, Mail, Inventory, Quests,
           QuestItems, Recipes, Crafting, Errands, Overview, Chronicle, Goals,
           DataSets, Backup, …
Modules/   Notes/, Collection/, Bestiary/, Books/, Compendium/, Recipes/, Crafting/,
           Quests/, Fishing/, Gathering/, Encounters/, Chronicle/, Dashboard, Goals,
           Search, Toolbar
UI/        Theme, Book, Help, HelpTopics, Minimap, MapPins, MapCrops, Portraits,
           TargetInfo, Errands, Unit/Item/Book/ObjectTooltip, Widgets/
Options/   Settings panel, font sizes, windows, errands, recording, data, debug
Locales/   enUS (patterns only), deDE
tests/     Runner, mocks, specs, release notes test
```

Releases are built from tags by `.github/workflows/release.yml`; the naming of tags
and the changelog rules are described in `AGENTS.md`.

---

[← Chapter 6: Data and backups](data.md) · [Table of contents](index.md)
