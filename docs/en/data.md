# Chapter 6: Data and backups

**Chapter 6 of 7** · [← Previous: Chapter 5](options.md) · [Table of contents](index.md) · [Next: Chapter 7 →](reference.md)

The Fieldbook keeps all of its records in SavedVariables. No files or clipboard
access are available to the game, so exports and imports use a text dialog. This
chapter shows how to back them up, merge them and clean them up.

## Data sets

The **Data** options page lists every data set with its current count:

notes, bestiary, library, items, quests, quest texts, recipes, fishing, resources,
professions, encounters, instances, chronicle, goals and collection.

Quest texts are kept once for the account, so both modes show and reset the same quest
texts.

The stories of the lore tab are not a data set: they are worked out again from these
records. Only your corrections of them are kept, with the options; **Correct...** in a
story undoes them.

At the top of the page you choose whether operations work on the **account data** or
the **character data**. This is independent of the
[data mode](getting-started.md#account-mode-and-character-mode) the Fieldbook shows.
Resets and deletions can optionally include the other mode as well.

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

## Delete older...

**Delete older...** asks for a number of days and shows beforehand how many entries
would be deleted. It removes entries whose last activity lies more than that many days
in the past. Entries without a date stay. The operation can include the other data
mode on request.

## Reset

Each row has a **Reset** button that clears that data set after a confirmation. It
works on the data chosen at the top of the page, or with **Also in the other mode** on
both, and does not change the options.

**Reset all data** clears every data set in the same way, after a confirmation: the
data chosen at the top of the page, or with **Also in the other mode** both. Options,
font sizes, window positions, filters and the data mode stay. Export what you want to
keep first.

Afterwards the Fieldbook reads bags, equipment, an open bank and the quest log again
at once, so what you carry shows up right away.

The errands are not a data set: they belong to the character, are not exported and
are kept by every reset. Remove them in their window.

## SavedVariables and migration

The addon uses these SavedVariables:

| Variable | Scope | Content |
| --- | --- | --- |
| `ForeverFieldbookDB` | Account | Options, filters, font sizes, your corrections of the lore stories, the data mode per character, and the place and size of the Fieldbook, the abilities window, the errands window and the minimap button. |
| `ForeverFieldbookItemsDB` | Account | Item entries with names, quality, total finds, quest links and gather spots. |
| `ForeverFieldbookSharedDB` | Account | The account records (`bundle`): notes, tracked items, writings with their origin and marks, quests, fishing, gathering, crafts, encounters, instances, chronicle and goals; the account bestiary (`bestiary`); the catalog of every recipe a profession window listed (`recipeCatalog`); the texts of quests (`questTexts`) and the game's quest lines (`questLines`). |
| `ForeverFieldbookRecipesDB` | Account | Account recipes, used in account mode. |
| `ForeverFieldbookCharDB` | Character | The same records as the account `bundle`, for this character only, plus the character's own data: known and learned recipes, the errands with their groups and folded rows, the state of the current group, the instance run in progress and the completed quests without a title. |
| `ForeverFieldbookBestiaryDB` | Character | Mob and NPC records, loot, money, abilities, services, sightings and spots. |
| `ForeverFieldbookCharItemsDB` | Character | Character-specific item data. |
| `ForeverFieldbookCharRecipesDB` | Character | Character recipes, used in character mode. |

All databases carry a schema `version`. Migrations live exclusively in
`Core/Database.lua`: version 2 moved the former character bestiary into
`ForeverFieldbookBestiaryDB.npcs`; version 4 added the library; version 5 keeps only
the recipes a character knows, because older versions stored every recipe of an opened
profession window. A character that gets its own recipe store
(`ForeverFieldbookCharRecipesDB`) for the first time takes over the recipes it learned.

## Privacy

Only what the Fieldbook needs is stored. Encounters keep player names, classes,
races, levels, guilds and counts, but never whisper or emote texts. Imports are parsed
as data, never executed as code.

## Shipped story data

The addon ships one data file of its own: `Data/Storylines.lua`, the storylines of the
[Warcraft Wiki](https://warcraft.wiki.gg/wiki/Category:Zone_storylines) as compiled by
[LoreForever](https://github.com/mliudev/LoreForever), licensed under
[CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). It holds quest ids in
story order, side quests, an English name and the faction; the lore tab uses it to bundle
and order the quests you recorded, never to show quests you have not met. With the
optional addon **QuestieDB**, the quests before a quest, missing titles and missing
objectives are read from it while the game runs and never stored. Neither is a data set: they are not exported and not reset.

This concludes the tour of everyday use. The final chapter collects commands,
troubleshooting and technical notes.

---

[← Chapter 5: Options](options.md) · [Table of contents](index.md) ·
[Chapter 7: Reference →](reference.md)
