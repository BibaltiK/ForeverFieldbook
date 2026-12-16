# Chapter 3: Tabs and their records

**Chapter 3 of 7** · [← Previous: Chapter 2](interface.md) · [Table of contents](index.md) · [Next: Chapter 4 →](recording.md)

With the shared tools covered, the tabs themselves come next. Each tab has a list and,
for most entries, a detail view. The same record is often reachable from several tabs;
clicking a linked entry opens its own record. This chapter walks through the tabs in
order.

## Goals

**Set goal** in the detail view of a creature, item, recipe, quest, fishing place or
gathering place marks that record with a star, also in its list. A tile on the overview
counts the open goals, names the newest one with its progress (for example "1 drop
missing" or the best drop chance) and lists all goals in its tooltip. A click opens the
goals tab (`/ff goals`), which lists all goals with open ones first.

Progress works differently by kind:

- **Items** show the best recorded drop chance or another source until the item is in
  your bags or bank.
- **Creatures** show how many goal items they still owe, when they were last seen and,
  for rare creatures, when they are due again. A kill after the goal was set completes
  the goal once no goal item they drop is missing.
- **Recipes** are reached when learned, **quests** when completed.
- **Fishing and gathering places** stay as bookmarks.

Reaching a goal is announced in chat. **Remove reached goals** clears them. Goals
belong to the active [data mode](getting-started.md#account-mode-and-character-mode)
and appear as their own data set on the [Data](data.md) page.

![Goals](../../Artwork/Screen/02_Goals.png)

## Search

The search tab finds notes, creatures, items, quests, recipes, fishing and gathering
places, players, writings and collection entries in one list, grouped by tab. The
[search prefixes](interface.md#search-prefixes) such as `mob:` or `zone:` also work
without further text.

![Search](../../Artwork/Screen/03_Search.png)

## Notes

Notes are free-form and belong to the active data mode; in character mode they are
per character. They auto-save while you type and can be
created, edited, tagged and searched. The notes list uses the same filter bar as the
other lists: filter by tag and date, group by first tag or by the zone of the note's
place, and sort like any other list.

With **New note**, **Save note in** chooses whether the new note belongs to account mode
(shared with all characters) or character mode (this character only). The view switches
to the chosen scope so the note appears at once. For an existing note the choice is
fixed. Notes created with **Add note** in the detail view of a creature, item, quest,
recipe, fishing or gathering place or player belong to the active mode. The record
lists its notes, and the note opens the record again.

Shift-clicking an item, quest or spell while the note text has the focus adds its link
to the text. The linked entries are listed below the text and open their own records.

**Set place** stores your current position with the note. `/ff note <text>` writes a
note with that text at your current position; `/ff note` on its own opens a new note.
Notes with a place are shown as [map pins](interface.md#places-and-the-world-map) when
that option is on.

![Notes](../../Artwork/Screen/13_Notes.png)

## Collection

Mounts and battle pets are read from the client journals. Items and toys can be
tracked by ID or item link. Ownership is recalculated on demand instead of being
stored in SavedVariables, so it always matches the client's current state. Tracked
items are written to the [data mode](getting-started.md#account-mode-and-character-mode)
that is active when you add them.

![Collection](../../Artwork/Screen/11_Collection.png)

## Bestiary

The bestiary belongs to the active data mode; character mode shows only this
character's creatures. It records target, mouseover and, if enabled, nameplate
creatures. Attackable creatures appear as **Mobs** with kill count, last kill, loot,
looted money and zones. They can be sorted by name, average money or total value per
kill (money plus the merchant value of the loot). Friendly creatures appear as
**NPCs** with sightings only. A 3D model preview is shown in the detail view.

Merchant NPCs record their merchant type — the dominant item class of their stock —
and their stock with sell prices. Limited items are highlighted with the remaining
amount, and the **Merchants** filter groups merchants by type.

![Bestiary](../../Artwork/Screen/04_Bestiary.png)

### Services and rare creatures

Opening the window of a flight master, trainer, banker, stable master or auctioneer,
a merchant who repairs, or confirming an inn as home records that service on the NPC
with its precise place. Innkeepers are recognised only when you bind your hearthstone
there. The **Service** filter lists NPCs by service, and the overview shows the
services of the current place.

Rare creatures keep the times of their last five sightings. The detail view tells how
long ago one was seen and, from at least two appearances five minutes apart, about how
often it appears. The bestiary can be sorted by last sighting, and the overview lists
the rare creatures of a place. Seeing a rare creature is reported in chat with a
warning sound, at most once every ten minutes per creature; **Report rare creatures**
turns this off.

### Abilities

Mobs also record their spells, debuffs and buffs with their effects (control, combat)
and dispel type. The abilities window shows them for the targeted mob. It can be
dragged unless the lock in its bottom right corner is closed. `/ff target` keeps it open
without a target until it is closed again, also after a reload, and the option
**Show abilities of the target** turns it off.

The client closes the combat log to addons and hides creature casts and auras during
combat, so there are several sources:

- casts of the target are counted live, usually without the spell name;
- auras still active when the fight ends are read then;
- spells that dealt damage or healed come from the client's own damage meter, which
  must be turned on for that;
- after your death, the death recap adds the spells that hit you.

An effect that does no damage and ends before the fight does is therefore only part
of the cast count. Control effects on you (stun, fear, silence, ...) are read when
they start, but the client documents them as hidden. They count for their caster or,
if that is unknown, for the only enemy with a nameplate that is fighting. Attackers that share their name with another
creature of the same fight are skipped.

A mob is marked as fleeing once its emote ("... attempts to run away in fear!")
appears in a fight. Effects are read from the spell text. Only the emote and spell
patterns of the **client language** are used, so a German client no longer checks the
English texts as well.

## Items

The items tab is an account-wide list of every item that has dropped, been rewarded by
a quest, sold by a merchant, arrived in your mailbox, is worn by you or lies in your
bags, your bank or a guild bank tab you opened. In character mode it shows only this
character's item observations. Items seen in the auction house are not recorded; a
purchase is recorded once it is in the mailbox. Mailed, merchant,
worn and stored items do not count as finds. Cash-on-delivery items are recorded once
you paid for them.

The detail view lists, in collapsible groups:

- the merchants that sell the item, by zone, with their prices;
- the mobs that drop it, by zone, with the highest drop chance first;
- the quests that need or reward it;
- the recipes that need it.

The colour of a drop chance shows how reliable it is: red below 15 drops, yellow from
15 (within about 50 %) and green from 60 (within about 25 %). Entries in the detail
views of items, bestiary and recipes open their own record.

Quest items, items that start a quest and ordinary items needed for a quest are
marked on their icon. Needed items are recognised from the quest log by name and from
the hand-in window, once they are in the items tab.

Quest rewards are counted when a turn-in is confirmed (`QUEST_TURNED_IN`). The chosen
option is taken from the reward dialogue; fixed rewards are always counted. Currency
and reputation rewards are not recorded.

![Items](../../Artwork/Screen/07_Items.png)

## Quests

Quests of the active data mode are recorded with their status, level, starter and
ender, objectives, needed items, received rewards and places. Quests already in your
log are added without their starter. Needed items are recognised from the quest log by
name and from the hand-in window once they are in the items tab.

![Quests](../../Artwork/Screen/05_Quests.png)

## Library

Every book and writing you open in the client is recorded. All pages are captured
automatically unless you turn that off; complete writings are not paged through again
on later visits. You can list them, search the page text and read all pages of a
writing on one sheet of parchment.

Mail and letters are ignored, and the automatic page turns step aside while the
DialogueUI book frame is open. When the optional **Spoken Readables** addon is
installed, a **Read aloud** button starts narration at the page you scrolled to.

**Copy and mark** opens the text of the writing in a window. The game cannot reach the
clipboard, so the whole text is shown selected: Ctrl+C copies it. Select a passage with
the mouse to copy only that one. The highlighter colors the selected passage in red,
green, blue or violet; **Remove marking** takes marks off the selection again. Marked
passages show in their ink on the parchment, and **Marked passages** lists all of them
to copy. A mark keeps its words, so it stays on them when the page is recorded again.

![Library](../../Artwork/Screen/12_Library.png)

## Recipes

Recipes are recorded when you learn a recipe or open a profession window: the result
item, the reagents with their amounts and whether the recipe is learned. Only learned
recipes and those whose recipe item is in the items tab are listed, not everything a
profession can teach. Like every record, recipes follow the data mode: character mode
lists only what this character recorded. The learned state is per character.

Every recipe names its source: **Trainer** when it was learned at a trainer, or the
recipe item with its origin (merchant, loot, quest). The detail view links the recipe
item and the merchants, creatures and quests it comes from. "Unknown source" marks a
recipe learned before it was recorded. The items tab shows which recipes need an item.

![Recipes](../../Artwork/Screen/10_Recipes.png)

## Fishing

Fishing records every place where you caught something, by zone and subzone: the
number of catches, the chance of each item with the same reliability colours as drop
chances, your fishing skill at the catches, and the spots on the map. The search finds
a place by its fish, and the items tab lists where an item was caught.

Only loot windows count as catches, so casts without a catch are not recorded. Schools
of fish are not told apart from open water.

![Fishing](../../Artwork/Screen/09_Fishing.png)

## Resources

Resources record every place where you gathered herbs, mined or skinned, by zone and
subzone: each herb, vein and creature with the number of gathers, the chance of its
items, your skill at the gathers, and the position of the finds (up to 20 per source
and place; finds close to each other are merged). The list can be filtered by
profession.

A gather counts when its spell opens a loot window, so each tap of a vein counts.
Chests and normal loot are not listed.

![Resources](../../Artwork/Screen/08_Resources.png)

## Encounters

Encounters are players you interacted with; simply seeing someone does not count.

- A group counts each member once until you leave it, except in battlegrounds and
  arenas. Only groups count in which you accepted the invite or invited someone
  yourself. Groups joined or formed by layer addons such as
  ForeverLayerSwapCombined never count, nor do players such an addon invites into
  your own group.
- Opened trade windows, whispers in both directions, duel requests, directed emotes
  and buffs count each time.
- Buffs are helpful auras of at least 60 seconds that you gave or received. The same
  spell between the same players counts once in ten minutes, and refreshing a running
  buff does not count. Buffs from players who only pass by count as well, even
  if you never targeted them.
- Auras and chat that the client hides, such as during combat in instances, are
  missing.

Only the names are stored in your SavedVariables; whisper and emote texts are not
stored at all. The unit tooltip of a known player shows the encounters.

Right-clicking a player in the list opens the game's player menu, as for a name in
chat: whisper, invite, add as friend, ignore and so on.

![Encounters](../../Artwork/Screen/06_Encounters.png)

## Chronicle

The chronicle is a diary of the active data mode, day by day and grouped by month.
New creatures, rare creatures, items, recipes, writings, fishing and gathering
places, players met, notes written and quests accepted or completed come from dates
the other tabs already keep, so the chronicle also covers the time before it existed.

Level ups, deaths (with the creature that hit you most often in the death recap),
discovered areas, new flight paths and the binding of the hearthstone are recorded
from this version on, together with the place where they happened.

Entries open their record or show their place on the map, and a filter chooses the
kinds of events.

![Chronicle](../../Artwork/Screen/14_Chronicle.png)

Everything shown here comes from the recording running in the background. The next
chapter explains how it works.

---

[← Chapter 2: The interface](interface.md) · [Table of contents](index.md) ·
[Chapter 4: Recording →](recording.md)
