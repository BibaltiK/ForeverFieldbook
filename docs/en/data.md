# Chapter 6: Data and backups

**Chapter 6 of 7** · [← Previous: Chapter 5](options.md) · [Table of contents](index.md) · [Next: Chapter 7 →](reference.md)

The Fieldbook keeps all of its records in SavedVariables. No files or clipboard
access are available to the game, so exports and imports use a text dialog. This
chapter shows how to back them up, merge them and clean them up.

## Data sets

The **Data** options page lists every data set with its current count:

notes, bestiary, library, items, quests, recipes, fishing, resources, encounters,
chronicle, goals and collection.

At the top of the page you choose whether operations work on the **account data** or
the **character data**. This is independent of the
[data mode](getting-started.md#account-mode-and-character-mode) the Fieldbook shows.
Resets and deletions can optionally include the other mode as well.

![Data options](../../Artwork/Screen/Settings_Data.jpg)

## Export

Each row has an **Export** button; **Export all** exports everything at once. The
export appears as selected text in a dialog so you can copy it with **Ctrl+C**.

An export string starts with `FFB1:`, followed by `Z:` when it was deflated with
`C_EncodingUtil` or `B:` for plain text, and then Base64. The content is written by
`Shared/Codec.lua` in a length-prefixed format and parsed without running code:
`{ v, addon, at, mode, sets }`, with the tables of each set coming from
`Services/DataSets.lua`.

## Import

**Import...** opens a dialog where the export is pasted with **Ctrl+V** and checked.
The dialog shows when the export was made and with which addon version. You then
choose which data sets to take and how to combine them:

- **Merge** — new entries are added, newer entries win, notes get new IDs and
  duplicates are skipped.
- **Replace** — the chosen sets are replaced; this asks for confirmation first.

![Import dialog](../../Artwork/Screen/Data_Import.jpg)

## Delete older...

**Delete older...** asks for a number of days and shows beforehand how many entries
would be deleted. It removes entries whose last activity lies more than that many days
in the past. Entries without a date stay. The operation can include the other data
mode on request.

## Reset

Each row has a **Reset** button, and **Reset all data** clears all notes, writings,
bestiary entries, encounters and recorded items after a confirmation. Resetting does
not change the options or the chosen data mode.

## SavedVariables and migration

The addon uses these SavedVariables:

| Variable | Scope | Content |
| --- | --- | --- |
| `ForeverFieldbookDB` | Account | Window position and size, filters and options. |
| `ForeverFieldbookItemsDB` | Account | Item entries with names, quality, total finds, quest links and gather spots. |
| `ForeverFieldbookSharedDB` | Account | Account notes, quests, gathering, encounters and chronicle (`bundle`), plus the account bestiary (`bestiary`). |
| `ForeverFieldbookRecipesDB` | Account | Account recipes, used in account mode. |
| `ForeverFieldbookCharDB` | Character | Notes, tracked items, opened writings, chronicle events, quests, gathering, encounters. |
| `ForeverFieldbookBestiaryDB` | Character | Mob and NPC records, loot, money, abilities, services, sightings and spots. |
| `ForeverFieldbookCharItemsDB` | Character | Character-specific item data. |
| `ForeverFieldbookCharRecipesDB` | Character | Character recipes, used in character mode. |

All databases carry a schema `version`. Migrations live exclusively in
`Core/Database.lua`: version 2 moved the former character bestiary into
`ForeverFieldbookBestiaryDB.npcs`; version 4 added the library.

## Privacy

Only what the Fieldbook needs is stored. Encounters keep player names, classes,
races, levels, guilds and counts, but never whisper or emote texts. Imports are parsed
as data, never executed as code.

This concludes the tour of everyday use. The final chapter collects commands,
troubleshooting and technical notes.

---

[← Chapter 5: Options](options.md) · [Table of contents](index.md) ·
[Chapter 7: Reference →](reference.md)
