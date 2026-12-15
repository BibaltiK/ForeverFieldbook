# Chapter 2: The interface

**Chapter 2 of 7** · [← Previous: Chapter 1](getting-started.md) · [Table of contents](index.md) · [Next: Chapter 3 →](tabs.md)

The first chapter opened the window. This one covers what works the same way in every
tab: navigation, lists, filters, search prefixes and map pins.

## Window and navigation

The Fieldbook opens on the **Overview** and can be reached with `/ff`, the addon
compartment icon, or the options button. The tabs on the left are grouped by topic:
overview, collection, bestiary, library, notes and documents, items, quests, recipes,
fishing, resources, encounters, chronicle, goals and search.

A green number beside a tab counts the entries added since you last opened that tab
in the current session. Clicking a tile on the overview opens its tab, with the newest
entries first if anything was added today. Clicking a record opens its detail view;
**Back** returns to the record you were looking at before.

The window is at least 980 × 600 pixels so that all tabs fit even in a small game
window. Its position and size are saved.

The **?** in the title bar, beside the close button, opens the in-game help. A topic
list on the left leads to a page for every tab and for the window, lists and filters,
search prefixes, detail views, the map, the abilities window, commands, and settings
and data. Each page explains every action of its part. The help starts with the open
tab and follows when you change tabs.

![Overview](../../Artwork/Screen/Overview.jpg)

## Lists

Every list has the same control bar in the style of the client's own list windows:

- a **search box**,
- a **Filter** dropdown,
- a **Group by** dropdown,
- a round reset button between them that clears filters and grouping at once,
- reset buttons on the Filter and Group by dropdowns themselves.

Group headers collapse and expand. The **-** / **+** button collapses or expands all
groups of a list at once. The choices of filters and grouping are saved per account.

Filters such as zone, creature type, rarity, quality, profession or class allow
several choices at once. Choices **within one filter widen** the list; **different
filters narrow** it. Zone filters show every zone; **Current zone** in their menu
keeps only the zone you are in. With the option **Zone filters follow the current
zone**, they follow the zone you are in until you choose zones in the menu yourself.
When filters hide every entry, the empty list says so.

Resetting keeps the sort order; with the option above, zone filters follow your zone
again.

![A list with filters](../../Artwork/Screen/Lists_DateFilter.jpg)

## The Date filter

The **Date** filter keeps records from today, yesterday, the last 7 or 30 days, or a
period typed into the **Period...** dialog, for example `01.03.2026` to
`15.03.2026`. An empty end date means today.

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
| `item:<name>` | Find records connected to an item. | `mob:wolf` in the items tab lists what wolves drop or sell. |
| `mob:<name>` / `npc:<name>` | Find records connected to a creature. | `item:linen` in the bestiary lists creatures that drop linen. |
| `zone:<name>` | Find records from a zone. | `zone:westfall` lists everything recorded there. |
| `tag:<name>` | Find notes with a tag. | `tag:quest` in notes. |

Values with spaces go in quotes, for example `zone:"Elwynn Forest"`. Several
prefixes must all match; the remaining text still searches names. A tab without a
matching connection shows nothing for that prefix. Prefixes also work on their own,
without further text, in the search tab.

![Search](../../Artwork/Screen/Search.jpg)

## Places and the world map

Creatures and gathered items remember up to 20 places each. The player's position is
used, so a sighting is approximate; looting, trading and quest windows make a place
precise. Dungeons have no coordinates.

A click on a place or **Show on map** opens the world map with a pin for every place
of the entry. A right-click sets a waypoint. Pins show the found item or the kind of
entry with a ring in the colour of that kind. Their size is set in the options.

Notes with a stored place can also be shown as pins; this is controlled by **Show
notes on the world map**. When **TomTom** is installed and enabled, waypoints are set
there and its arrow shows the way; otherwise the game's own map pin is used.

![Map pins](../../Artwork/Screen/MapPins.jpg)

## Tooltips and small windows

**Show records in tooltip** adds recorded kill counts and sightings of creatures, and
your encounters with players, to the Blizzard unit tooltip. Item and object tooltips
also show the Fieldbook information where it is relevant.

The abilities window for the targeted mob is a separate, draggable window. It is
described in [Tabs and their records](tabs.md#abilities) and can be turned on or
positioned in the [options](options.md).

With these tools in hand, the tabs themselves are next.

---

[← Chapter 1: Getting started](getting-started.md) · [Table of contents](index.md) ·
[Chapter 3: Tabs and their records →](tabs.md)
