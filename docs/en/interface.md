# Chapter 2: The interface

**Chapter 2 of 7** · [← Previous: Chapter 1](getting-started.md) · [Table of contents](index.md) · [Next: Chapter 3 →](tabs.md)

The first chapter opened the window. This one covers what works the same way in every
tab: navigation, lists, filters, search prefixes, detail views, map pins and tooltips.

## Window and navigation

The Fieldbook opens on the **Overview** and can be reached with `/ff`, the minimap
button, the addon compartment icon, or the options button. A left-click on the
minimap button opens or closes the window, a right-click opens the options, and
dragging the button moves it around the minimap; its place is saved. **Escape** closes
the window.

The tabs on the left start with
overview, goals and search, followed by four groups: **World** (bestiary, quests,
encounters), **Finds** (items, collection), **Crafting** (resources, fishing, recipes,
professions) and **Records** (library, lore, notes, chronicle).

A green number beside a tab counts the entries added since you last opened that tab
in the current session. Clicking a tile on the overview opens its tab, with the newest
entries first if anything was added today. Clicking a record opens its detail view;
**Back** returns to the tab and record you were looking at before. Up to 50 steps are
kept; opening the window anew starts over.

Drag the window to move it and its bottom right corner to resize it, from 980 × 630
up to 1400 × 900 pixels, so that all tabs fit even in a small game window. Position
and size are saved. The window has an opaque background, so other windows, the chat
and nameplates do not shine through its pages. The line below the title shows the
addon version and whether account or character mode is active; the line at the bottom
counts notes, documents, mobs, NPCs, items, recipes and completed quests. The button
at the bottom right opens the options.

The **?** in the title bar, beside the close button, opens the in-game help. A topic
list on the left leads to a page for every tab and for the window, lists and filters,
search prefixes, detail views, the map, the abilities window, the errands, commands, and settings
and data. Each page explains every action of its part. The help starts with the open
tab and follows when you change tabs.

![Overview](../../Artwork/Screen/01_Overview.png)

## Lists

Every list has the same control bar in the style of the client's own list windows:

- a **search box**; its grey hint tells what it searches, the **X** or **Escape**
  clears it,
- a **Filter** dropdown with the filters and the sort order of the tab,
- a **Group by** dropdown,
- a round reset button between them that clears filters and grouping at once,
- reset buttons on the Filter and Group by dropdowns themselves.

Some tabs also have buttons above the list that split it into kinds, such as mobs,
NPCs and merchants in the bestiary.

Group headers collapse and expand. The **-** / **+** button collapses or expands all
groups of a list at once. Filters, sort order and grouping are saved per account.

Clicking a row opens its details on the right; hovering it shows the tooltip of its
item or spell, and a right-click on a row with a place sets a waypoint. A star on an
icon marks a [goal](tabs.md#goals); a mark on an item icon shows a quest item, an item
that starts a quest or an item needed for a quest.

Filters such as zone, creature type, rarity, quality, profession or class allow
several choices at once. Choices **within one filter widen** the list; **different
filters narrow** it. Zone filters show every zone; **Current zone** in their menu
keeps only the zone you are in, and **No zone** the entries without one. With the option **Zone filters follow the current
zone**, they follow the zone you are in until you choose zones in the menu yourself.
When filters hide every entry, the empty list says so.

Resetting keeps the sort order; with the option above, zone filters follow your zone
again.

## The Date filter

The **Date** filter keeps records from today, yesterday, the last 7 or 30 days, or a
period typed into the **Period...** dialog, for example `01.03.2026` to
`15.03.2026`. The dates are written like the example in the dialog, which follows the
date format of the client. An empty end date means today; **Enter** applies,
**Escape** cancels.

**Date of** chooses what is compared:

- **First record** — when the entry was first seen, caught, learned or written;
- **Last activity** — the last sighting, loot, gather or change.

The filter works on the stored timestamps, so it does not ask the client for the
current time or zone for every row.

## Search prefixes

Every search box, including the search tab, understands prefixes that find records
through their connections:

| Prefix | Meaning | Example |
| --- | --- | --- |
| `item:<name>` | Find records connected to an item. | `item:linen` in the bestiary lists creatures that drop linen. |
| `mob:<name>` / `npc:<name>` | Find records connected to a creature. | `mob:wolf` in the items tab lists what wolves drop or sell. |
| `zone:<name>` | Find records from a zone. | `zone:westfall` lists everything recorded there. |
| `tag:<name>` | Find notes with a tag. | `tag:quest` in notes. |

Values with spaces go in quotes, for example `zone:"Elwynn Forest"`. Several
prefixes must all match; the remaining text still searches names. A tab without a
matching connection shows nothing for that prefix. Prefixes also work on their own,
without further text, in the search tab.

![Search](../../Artwork/Screen/03_Search.png)

## Detail views

The detail view on the right shows the selected record. Its parts are grouped; a click
on a group heading folds or unfolds it. A click on a linked entry, such as the creature
that drops an item, opens that entry's own record, and **Back** returns. Hovering an
item or spell shows the game's tooltip. Drop chances are coloured by how reliable they
are: red below 15 drops, yellow from 15 and green from 60.

Most detail views share the buttons at the bottom:

- **Set goal** marks the record as a [goal](tabs.md#goals); **Goal set** removes it
  again.
- **Show on map** opens the world map with a pin for every recorded place.
- **Add note** opens a new note linked to the record. It is stored when you save it;
  the record lists its notes, and the note opens the record again.
- **Forget** in the bestiary, the library and the encounters deletes the record. In the
  bestiary this happens at once; the library and encounters ask first.

## Places and the world map

Creatures and gathered items remember up to 30 places per zone. Places less than 3 %
of the map apart count as one place. The player's position is used, so a sighting is
approximate; looting, trading and quest windows make a place precise and replace the
places around it. When a zone is full, a precise place replaces the oldest place of
that zone, and a sighting is not added; the places of other zones stay. Dungeons have
no coordinates.

A click on a place opens the world map at its zone and highlights it. **Show on map**
shows every place of the entry: it opens your current zone if the entry has a place
there, otherwise the zone of its first place. Pins appear only on the zone map, not on
the continent or world map; switch the open map to another zone to see the places
there. Items also show the places of the creatures that drop or sell them. A
right-click on a place sets a waypoint. Pins show the found item or the kind of
entry with a ring in the colour of that kind; hovering a pin names it, and a click on
it sets a waypoint. Their size is set in the options. The map cannot be opened during
combat.

Notes with a stored place can also be shown as pins; this is controlled by **Show
notes on the world map**. When **TomTom** is installed and enabled, waypoints are set
there and its arrow shows the way; otherwise the game's own map pin is used.

## Tooltips and small windows

**Show records in tooltip** adds a **Fieldbook** section to the game's tooltips:

- **Creatures:** the recorded kills and sightings.
- **Players:** your last encounter with them.
- **Items:** how many of the item you crafted (in account mode with the number of
  characters) and up to eight recipes that need it, each with its amount, profession
  and whether it is learned or only seen.
- **Books, pages and readable items:** "In your library" once the writing is fully
  recorded, "Read, partially recorded" while pages are missing.

Two small windows stay on the screen outside the Fieldbook: the abilities window for
the targeted mob, described under [Abilities](tabs.md#abilities), and the window of the
[errands](tabs.md#errands). Both are open from the start and can be moved, locked
and set up on the [Windows](options.md#windows) options page.

With these tools in hand, the tabs themselves are next.

---

[← Chapter 1: Getting started](getting-started.md) · [Table of contents](index.md) ·
[Chapter 3: Tabs and their records →](tabs.md)
