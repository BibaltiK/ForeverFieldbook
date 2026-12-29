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

The search tab finds notes, creatures, items, quests, recipes, crafts, fishing and
gathering places, players, writings, stories and collection entries in one list, grouped by tab. The
[search prefixes](interface.md#search-prefixes) such as `mob:` or `zone:` also work
without further text.

![Search](../../Artwork/Screen/03_Search.png)

## Notes

Notes are free-form and belong to the active data mode; in character mode they are
per character. They have a title, tags (separated by commas) and a text, and can be
created, edited and searched. The notes list uses the same filter bar as the other
lists: filter by tag and date, group by first tag or by the zone of the note's place,
and sort like any other list.

Changes are kept only when you press **Save**. Leaving a note with unsaved changes asks
whether to save them, discard them or stay on the note. **Delete** deletes the note
after a question.

With **New note**, **Save note in** chooses whether the new note belongs to account mode
(shared with all characters) or character mode (this character only). The view switches
to the chosen scope so the note appears at once. For an existing note the choice is
fixed. Notes created with **Add note** in the detail view of a creature, item, quest,
recipe, fishing or gathering place or player belong to the active mode. The record
lists its notes, and the note opens the record again; **Unlink** removes that link.

Shift-clicking an item, quest or spell while the note text has the focus adds its link
to the text. The linked entries are listed under **Mentioned** and open their own
records.

**Set place** stores your current position with the note. A click on the place shows
it on the world map, a right-click sets a waypoint, and **Remove** takes the place off
the note again. `/ff note <text>` writes a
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

The buttons above the list switch between all entries, mounts, pets and tracked items;
the filter shows collected or missing entries. To track an item or toy, enter its item
ID or link and press **Enter** or **Track item**. **Untrack** in the detail view stops
tracking it.

![Collection](../../Artwork/Screen/11_Collection.png)

## Bestiary

The bestiary belongs to the active data mode; character mode shows only this
character's creatures. It records target, mouseover and, if enabled, nameplate
creatures. Attackable creatures appear as **Mobs** with kill count, last kill, loot,
looted money and zones. They can be sorted by name, average money or total value per
kill (money plus the merchant value of the loot you took: an item still rolled for
counts once it is yours, and inside an instance once it reaches your bags). Friendly
creatures appear as
**NPCs** with sightings only. A 3D model preview is shown in the detail view.
**Forget** deletes a creature at once, without a question.

Merchant NPCs record their merchant type — the dominant item class of their stock —
and their stock with sell prices. Limited items are highlighted with the remaining
amount, and the **Merchants** filter groups merchants by type.

When quest texts or writings name a creature, its detail view lists it under **Named
in**: its entry in the register of the [lore tab](#lore) and the stories whose quests
name it.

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
without a target until it is closed again, also after a reload; it starts kept open
this way. The option **Show abilities of the target** turns it off.

The client closes the combat log to addons and hides creature casts and auras during
combat, so there are several sources:

- casts of the target are counted live, usually without the spell name;
- auras still active when the fight ends are read then;
- spells that dealt damage or healed come from the client's own damage meter, which
  must be turned on for that;
- after your death, the death recap adds the spells that hit you.

An effect that does no damage and ends before the fight does is therefore only part
of the cast count. Control effects on you (stun, fear, disarm, ...) almost always keep
their spell and kind secret. The fieldbook still notices that one started and marks
the mob with **Uses crowd control**: the effect counts for its caster or, if that is unknown,
for the only enemy with a nameplate that is fighting. Once the spell itself is known
from another source, its text or the client names the kind, such as stun or fear.
Attackers that share their name with another creature of the same fight are skipped.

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

The detail view shows the cheapest merchant price and, when **Show auction prices**
is on, the auction price of the price addon you use: Auctionator, TradeSkillMaster,
AuctionMaster, Auction House DataBase or Auctioneer, asked in that order. The addon
and the age of its price follow in brackets, such as "Auctionator, 3 d ago". The
Fieldbook does not scan the auction house and stores no auction prices.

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
the hand-in window, once they are in the items tab. A start item is recognised from
the loot window or from the quest window it opens. The detail view of an item names
the quest it starts and lists the quests that need it, handed it over on accepting
and rewarded it. **Received from** names the quest giver who handed it over when you
accepted the quest, also for quests accepted automatically.

Quest rewards are counted when a turn-in is confirmed (`QUEST_TURNED_IN`). The chosen
option is taken from the reward dialogue; fixed rewards are always counted. Currency
and reputation rewards are not recorded.

![Items](../../Artwork/Screen/07_Items.png)

## Quests

Quests of the active data mode are recorded with their status, level, starter and
ender, objectives, items handed over on accepting, needed items, received rewards and
places. Quests already in your
log are added without their starter. Needed items are recognised from the quest log by
name and from the hand-in window once they are in the items tab. An objective that
names a recorded recipe or the item it makes opens that recipe; a recipe you learned
wins over one you have only seen. The bag button at the top right adds what the
quest needs to your errands: its needed items, the result of a recipe you know for an
objective that names one, or that recipe to learn while you do not know it. An item
you have never seen is added by its name, because quests do not tell its item id; it
becomes a normal errand with stock and sources as soon as it is in the items tab, or as
soon as a recipe of that name is recorded: crafted once you know it, learned first
otherwise. The
errands of a quest are grouped below its name, which tells how many of them are done
and opens the quest. The window shows only quests for which you craft something or
learn a recipe, with everything they need, as the objective tracker shows the others;
the option **Show quests without crafting** shows all of them. Its right-click menu hides or removes all of them. Adding a quest
that is already on the list asks first, as its amounts add up. With the option **Add
errands of accepted quests** (on by default), accepting a quest adds its needs by
itself; turning a
quest in or abandoning it always removes its errands.

### Quest texts and quest lines

The Fieldbook keeps what a quest's windows say: its **description** and **objective**
when it is offered, the text of the **progress** window and that of the **completion**
window. For quests already in your log the description and objective come from the log.
The game shows these texts only while the window is open or the quest is in the log, so
they are kept for the whole account; a quest shows them when it is recorded in the
active data mode. Your character's name is stored as a placeholder and shows the name of
the character who reads it. The detail view lists the parts under **Quest text**: the
tooltip shows a part, a click opens it in a window to read and copy. A quest that has
left the log shows its stored objective in its tooltip. With the optional addon
**QuestieDB** installed, a recorded quest without a stored objective shows the objective
QuestieDB has, as **Objective (QuestieDB)**; it is not stored, and a text from the quest
window wins. QuestieDB gives no description or completion.

A part the quest window has not given yet shows a **stored text** of the Fieldbook,
marked for example **Description (stored)**: texts recorded in WoW Forever by Spoken, filled
up from vmangos and AzerothCore (WoW Forever's own quests without objective), in German for German clients and in English for all
others. They come in the load-on-demand addons
`ForeverFieldbook_QuestTexts_deDE` and `ForeverFieldbook_QuestTexts_enUS`, which load only
when a quest's text, a story or a lore search needs them, never in combat. The stored
progress and completion appear only once you have turned the quest in, so they never give
away how a quest ends. Stored texts are never saved: as soon as the quest window gives a part, the game's text replaces it.

Where the game names a **quest line**, the detail view shows it and links the recorded
quests **before** and **after** it; quests of the line you never met are not shown.
Without a quest line, a quest follows the one before it when you accept it from the
character who took that quest within two minutes of handing it in, when it starts from
an item that quest gave as a reward or handed over, or when that quest handed over an
item it needs.

Quests your character completed before they were recorded are added once after login,
with their title and quest line but without a date, so they do not appear in the
chronicle. Their texts cannot be added afterwards.

With the optional addon **Spoken** and its quest voices, **Read aloud** at the bottom
left of the detail view plays the quest as Spoken's compendium does; **Stop** ends it.

The group **Story** links the story of the [lore tab](#lore) the quest belongs to. A
quest in no story shows **In no story** there; a right-click on that row, or on the quest
in the list, moves it into a story or a new one.

![Quests](../../Artwork/Screen/05_Quests.png)

## Library

Every book and writing you open in the client is recorded. All pages are captured
automatically unless you turn that off; complete writings are not paged through again
on later visits. You can list them, search the page text and read all pages of a
writing on one sheet of parchment; each page shows its number.

**Show** in the Filter menu lists all writings, only books, only single-page documents or the
writings that are only partially recorded. The list sorts A-Z or by the last read. By
default it groups by continent and zone, like Azeroth's Compendium of Spoken Readables:
each continent folds open into its zones, and writings without a zone come last. **Group
by** also offers zone alone or no grouping. A search opens every group, so no hit stays
hidden below a folded header. The reset button next to **Filter** returns the library to
all writings, A-Z and continent and zone. Documents with a single page show a scroll icon, books with several
pages a book, also in links from other tabs and in the chronicle. **Forget** deletes a
writing after a question.

Mail and letters are ignored, and the automatic page turns step aside while the
DialogueUI book frame is open. When the optional **Spoken Readables** addon is
installed, a **Read aloud** button starts narration at the page you scrolled to.

Above the pages the detail view shows where a writing comes from:

- **Origin:** the item it was read from, or the place with coordinates where it was
  found in the world, and the dungeon when it was read inside one. Writings recorded
  before this was kept only name their zones.
- **Received from:** for an item, the quest giver who handed it over when you accepted
  the quest, the quest that rewarded it, merchants, creatures that dropped it, or the
  object it was gathered from.
- **Quests:** the quests the item starts, came with, is needed for or was rewarded by;
  for an object, the quests that start or are handed in there.
- **Handed in to:** whom the item goes back to, once the end of its quest is known.
- **Stories:** the stories of the [lore tab](#lore) that show the writing as their
  background, because it names their rare persons, places, groups or items.

A click opens the entry in its tab or shows the place on the map; a right-click on a
place sets a waypoint. **Show on map** below the list shows the places where the
writing was found together with the creatures it is handed in to, as far as their
places are known.

**Copy and mark** opens the text of the writing in a window. The game cannot reach the
clipboard, so the whole text is shown selected: Ctrl+C copies it. Select a passage with
the mouse to copy only that one. The highlighter colors the selected passage in red,
green, blue or violet; **Remove marking** takes marks off the selection again. Marked
passages show in their ink on the parchment, and **Marked passages** lists all of them
to copy. A mark keeps its words, so it stays on them when the page is recorded again.

![Library](../../Artwork/Screen/12_Library.png)

## Lore

The lore tab tells the stories behind your quests. Everything in it comes from what you
recorded yourself: quest texts, quest lines, the creatures of the bestiary, the zones
and items you know and the writings of your library. Nothing is shipped with the addon,
and parts of a story you have not met yet do not show.

**Stories** bundle quests that belong together:

- Quests of one storyline of the Warcraft Wiki, shipped with the addon (see
  [shipped story data](data.md#shipped-story-data)), always form one story. It is named
  after the first quest of it you recorded, and its chapters follow the story's order,
  side quests last. Only quests you recorded appear. Chains, quest lines or shared terms
  never join two different storylines; only your corrections can.
- Quests of one quest line, or of a chain you accepted one after another, always form
  one story, named after the quest line. With the optional addon QuestieDB, a quest also
  follows the quest QuestieDB names before it.
- Other quests join a story when their texts name the same **rare** persons, places,
  groups or items. A term counts when at least two and at most a tenth of your quest
  texts (or six) name it, so names like a capital city bind nothing. A shared quest
  giver or hand-in and the same objective add to the score.
- Groups are parts that the names of several creatures share, such as "Defias".

The list shows each story with its main zone and number of quests, grouped by continent
or zone, sorted A-Z, by size or by when you last met it, and filtered by date. The
search also finds the titles and texts of the quests. On the parchment every quest is a
chapter with its description and completion (without both, with its objective), using
the stored text where you have not opened the quest's window yet; such a chapter says so:
storylines first in story order with side quests last, then quest lines in their order,
then the other quests in the order you met them. Below the facts the detail lists the
**Chapters**, the **Participants** (the rare terms of the story, which open the
register) and the **Background**: writings of your library that name the same rare
terms.

The bundling is automatic and can be corrected; your corrections always win and are
kept for the account:

- A right-click on a chapter moves it into another story or a new one, takes it out of
  every story, gives it back to the automatic bundling, or reads it aloud.
- A quest in no story gets into one by hand: right-click it in the list of the quests
  tab, or right-click **In no story** in its detail view, and choose **Move to story**.
- **Correct...** renames the story, merges it into another, or undoes every correction.
- A right-click on a participant stops bundling by that term, or allows it again.

**Register** lists every person, place, group and item that your quest texts and
writings name, filtered by kind in **Register shows**. A term opens its record in the
bestiary or the items tab, the stories it appears in, the quests a person gives and
takes back, and the quests and writings that name it. The details of the bestiary, the
library and the quests link back: **Named in** for a creature, **Stories** for a
writing and **Story** for a quest; a quest taken out of every story can be given back
there with a click.

With the optional **Spoken** addon and its quest voices, **Read aloud** plays every
chapter of a story in order; **Stop** ends it.

![Lore](../../Artwork/Screen/17_Lore.png)

## Recipes

Recipes are recorded when you learn a recipe or open a profession window: the result
item, the reagents with their amounts and whether the recipe is learned. Only learned
recipes, those whose recipe item is in the items tab and those a quest not handed in
yet names as objective are listed, not everything a profession can teach. For the
latter, every recipe a profession window listed is remembered for the account, so a
quest accepted later or a recipe item met later (for example at a merchant or in
loot) finds its recipe without opening the window again, also one another
character's window listed. Recipe items of a profession whose window was never open
(also one you cannot learn) still list their recipe as seen: named after the item
("Plans: …"), under the profession of the item and with the item as source. Result
and reagents come from the item's tooltip; a reagent whose item is not known yet is
shown greyed out by its name until the client knows it. If the tooltip says "Already
known", the recipe counts as learned for that character. Once a profession window lists the recipe, the full
entry replaces it. Like every record, recipes follow the data mode: character mode
lists only what this character recorded. The learned state is per character. A
recipe you unlearn, for example by dropping its profession, stays recorded but no
longer counts as learned.

A profession trainer also lists its recipes as seen when you talk to them, including
those you cannot learn (yet), for example of another profession or above your skill.
Recipes the trainer shows as already known count as learned. Only what the trainer's
filter shows is recorded.

Every recipe names its source: **Trainer** when a trainer teaches it, or the
recipe item with its origin (merchant, loot, quest). The detail view links the recipe
item and the merchants, creatures and quests it comes from. "Unknown source" marks a
recipe learned before it was recorded. The items tab shows which recipes need an item.

![Recipes](../../Artwork/Screen/10_Recipes.png)

## Professions

The professions tab counts what you craft, from the moment it is installed: every
recipe with the number of crafts and the items they made, including extra items from
multicraft. Enchantments count as crafts without items. Crafts follow the data mode
like every record; in account mode the detail view also lists the crafts per character.

A bar above the list shows each crafting profession of this character with its skill; its
tooltip names the known recipes and the crafts so far. A click on a profession lists
only its recipes, a second click lists all again. The list itself holds only recipes. The status filter shows crafted
recipes, known recipes that were **never crafted**, or both. The value of a row is
coloured like the difficulty of the recipe at the last craft.

The detail view shows the first and last craft, your skill at the last craft and how
many skill points the recipe gave. Under **Crafts to plan** you enter a number of
crafts: the reagents are listed with the amount needed and the amount you carry, below
each reagent the merchants, gathering places and creatures it comes from. **Cost and
profit** compares the merchant price of the reagents with what the result fetches at a
merchant and, when **Show auction prices** is on and a price addon knows it, at the
auction house (before its cut). The profit uses the better of the two and says which;
reagents without a known merchant price are counted separately. The item tooltip shows
how many of an item you crafted.

![Professions](../../Artwork/Screen/16_Professions.png)

### Errands

**To the errands** next to the number of crafts adds the planned items to the errands
of this character. The bag button at the top right of the items and recipes tabs does
the same for any item you can craft, buy, gather or loot: it asks for the amount and
adds it with **Add** or Enter. For a learned recipe it plans the result, for a recipe
you have not learned yet the recipe itself. The quests tab adds what a quest needs.

A recipe to learn is an errand of its own: it shows where the recipe is learned and,
when its recipe item is recorded, that item below with its merchant or the creature
that drops it best. It counts as done once you learned the recipe.

The errands open in a small window whose height fits its content and that can be moved and locked like the abilities
window and, while unlocked, resized with the grip in its lower right corner;
`/ff errands` or **Show errands** in the options open and close it, a right-click into
it closes it. Every errand is a tree:

- the item with the amount in your bags and bank against the amount wanted, and how
  many crafts are left,
- below it its reagents, and below a reagent you can craft yourself its own reagents,
- for everything else where it comes from: the cheapest merchant with the price of what
  is missing, a gathering place, or the creature with the best drop chance and how many
  others drop it ("Stonetusk Boar (+7)"); the item's page lists all of them.

Each item takes one line. Instead of its own icon it shows a plain mark of how it is
obtained: a hammer for crafting, a coin for buying, a pick for gathering, a skull for
loot, a book for a recipe to learn, a question mark for an item never seen or without a
known source, and a tick once it is done. Then come its name, its source and the
amount. The tooltip of an item tells its source in words. Quests and groups head their
errands without an icon on a band, in gold, with a short bar of how many are done. A
done amount is green; red marks only what blocks an errand, an item never seen or one
without a known source.

Stock is counted once for all errands, so what one errand uses is not counted again for
another. Crafted reagents count on the items one craft surely makes, without extra items
from multicraft. The top line adds up the merchant prices.

An item with reagents below it has a plus or a minus left of its mark; a click on it
folds them in or out, Ctrl-click opens it in the Fieldbook, and the two small buttons
at the right end of the top line fold all of them. What you fold in stays folded per character,
also after a reload; new errands start folded out. The big button in the title minimizes the window to its title, like the quest
tracker; it stays so until you click the button again. While errands are tracked
(see the menu below), the window gives way to a small tracker without a scroll bar that
shows only them, with their reagents, and is as high as its rows; its plus shows the whole list again, and the big button of the list then
goes back to the tracker. A click on any other
entry opens it. The errands update when your
bags change.

Like the quest tracker, the window has sections, **Quests** and **Own errands** with
your groups and the errands without one. Hidden errands that the filter shows follow
grey in a section **Hidden** at the end; a quest with shown and hidden errands heads
its rows in both. Hovering a quest shows its summary from the
quest log and its objectives with their progress. A click on a section header folds it, and it
stays folded after a reload. A folded quest or group tells in its line how many errands
it keeps below ("2 folded in"). When a filter behind the gear brings errands to show
below a folded section, quest or group, that one unfolds, so the filter never seems to do
nothing; everything else stays folded.

A right-click on an errand, a quest or a group of your own opens a menu:

- **Track** tracks it, like the quest tracker: a quest or group tracks all of its
  errands. Tracking brings up the tracker in place of the list; **Untrack** stops it,
  and once nothing is tracked the list is back.
- **Hide** takes it out of the window, **Show** brings it back. With the option **Show
  hidden errands where they can be obtained** (on by default), a hidden errand comes
  back while you are in a zone where a recorded merchant sells, a gathering place
  yields or a creature drops something it still needs, the item itself or one of its
  reagents. It shows among the others, marked "Obtainable here", and leaves again in
  another zone.
  A hidden errand that is done shows with the done errands, even while hidden errands
  are filtered out.
- **Move to group** puts an errand of no quest into a group of your own, which says
  what it is for, or into a **New group...** that you name. The same item in the same
  group adds up. A group shows how many of its errands are done; its menu renames or
  dissolves it, and errands of a dissolved group stay on the list.
- **Remove** removes it after a question, which the option **Ask before removing an
  errand** turns off; a quest or a group goes with all of its errands.

The gear in the title filters the window like the quest log: done and hidden errands;
quests, own groups and errands without a group; and how an open errand is obtained
(crafting, merchants, gathering, loot, recipes to learn, items never seen or unknown
sources). **Reset filters** shows everything except hidden errands again. Hidden errands
that the filter shows gather in the section **Hidden** with a grey background and grey
letters, together with the rows below them. Done amounts such as 1/1 stay green on them.
The top line tells how many errands the filter hides; errands of quests the window
leaves to the objective tracker do not count. The options page **Errands** limits quests
to those the quest log tracks (on by default), can show quests without crafting, shows
hidden errands where they can be obtained, and hides the window in combat and lets
clicks through it (both on by default).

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
items, your skill at the gathers, and the position of the finds (up to 30 per source
and place; finds close to each other are merged). Each resource of a place is listed once,
with its sources below. The list can be filtered by profession and grouped by zone,
resource or profession; grouped by resource, it shows all places of an item together. A click on a location shows only the finds of the same source on the map,
such as only the tin veins.

A gather counts when its spell opens a loot window, so each tap of a vein counts.
Chests and normal loot are not listed.

![Resources](../../Artwork/Screen/08_Resources.png)

## Encounters

Encounters are players you interacted with; simply seeing someone does not count.

- A group counts each member once until you leave it, except in battlegrounds and
  arenas. Only groups count in which you accepted the invite or invited someone
  yourself. Groups joined or formed by layer addons such as
  ForeverLayerSwapCombined never count, nor do players such an addon invites into
  your own group. Members met while encounters are not recorded count once the
  recording is back on.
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

The list filters by class, kind of interaction and date, sorts by the latest
encounter, A-Z or most encounters, and groups by class or guild; the search box also
finds guilds. **Forget** deletes all encounters with a player after a question.

Right-clicking a player in the list opens the game's player menu, as for a name in
chat: whisper, invite, add as friend, ignore and so on.

![Encounters](../../Artwork/Screen/06_Encounters.png)

## Instances

Dungeons, raids and scenarios you visited, one record per instance. Battlegrounds and
arenas are not recorded.

- Every visit is a **run** with its date, difficulty, duration, boss kills, deaths,
  loot and money. Going back in within 15 minutes, for example as a ghost after a
  wipe, continues the run; a reload inside keeps it as well. A reset of the instance,
  from the portrait menu or reported by the message "… has been reset", makes the next
  visit a new run; a failed reset does not. The last 30 runs
  are kept.
- **Boss fights** come from the start and end of an encounter: kills, wipes and the
  fastest kill. Clicking a boss opens it in the bestiary: the creature the end of the
  fight named, else the first creature that died within five seconds of the end, else
  the creature of the bestiary with the boss's name. When the encounter has a name of
  its own, the boss shows both, as in "Magmatus (Infurnus)". The creature also tells
  which corpse is the boss's.
- **Loot** is what reaches your bags or worn slots inside, including items won by a
  roll. Items still rolled for or left in the corpse only count as seen (for the drop
  chance of the creature); purchases, trades, mail, the bank and quest rewards are no
  loot. **Money** is what arrives from loot windows, with your share in a group.
- **Boss loot** shows under its boss: items from the boss's corpse, items rolled for
  within five minutes of the kill, and items that arrive within a minute of the kill
  without a loot window (personal loot). Everything else is listed as other loot.
  Items that dropped but went to others or stayed in the corpse follow as **seen
  only**, in the colour of their quality with a grey icon.
- **Deaths** inside count for the run and the instance.
- The **entrance** is the place where the loading screen began. Teleports of the
  dungeon finder leave it out.

The detail pane also shows your level on your visits, the time spent inside and, where
the client knows instance locks, the current lock with its reset and the bosses
killed. Below follow the creatures, quests and documents found on the maps of the
instance, its entrances and the notes linked to it.

With the optional addon **Spoken** and its voices for places and bosses, **Read aloud**
at the bottom left plays the story of the instance, and a right click on a boss plays
the boss's story. Spoken decides which stories are available: those of its voice packs,
with the module switched on and the story unlocked.

The list filters by kind, zone of the entrance and date, sorts by the last visit, A-Z
or most visits, and groups by kind or continent; the search box also finds bosses and
loot. The chronicle shows the first visit and the first kill of every boss.

![Instances](../../Artwork/Screen/15_Instance.png)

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
