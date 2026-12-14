# Forever Fieldbook

A small field journal for **WoW Forever** (Interface `16001`) and **Retail** (Interface
`120107`): personal notes, a collection browser, a bestiary of the creatures you meet, a
library of the writings you open, the places where you fished, and the players you met.

The same package runs on both clients and is intentionally dependency-free. Each client
keeps its own records. Everything is resolved through the addon namespace; no Ace3 or
other libraries are bundled.

## Features

The Fieldbook opens on the **Overview**: how many creatures, items, quests, recipes and
documents are recorded and how many of them are new today, the open quests,
creatures, resources, fishing places and merchants of the current place, and the latest
entries of all tabs. A menu switches to any other place with records. Clicking a tile
opens its tab, with the newest entries first if any were added today, until you open the
tab in another way. Clicking anything else opens its entry. **Back** returns to the entry that was open before.

The tabs on the left are grouped by topic. A green number beside a tab shows how many
entries were added since you last opened it in this session.

Every list has a search box, a **Filter** dropdown and a **Group by** dropdown in
the style of the client's list windows. Group headers collapse and expand, the
**-** / **+** button does so for all groups of a list at once; the
choice of grouping and filters is saved per account. Filters such as zone, creature type,
rarity, quality, profession or class allow several choices at once: choices within one
filter widen the list, different filters narrow it. The reset button on the menu clears
all filters and keeps the sort order.

- **Search** – finds notes, creatures, items, quests, recipes, fishing and gathering places, players, writings and
  collection entries in one list, grouped by tab.
- **Notes** – create, edit, tag and search free-form notes. Notes are saved per
  character and auto-save while typing. Notes can be grouped by their first tag.
  **Add note** in the detail view of a creature, item, quest, recipe, fishing or gathering place or player creates a
  note that is linked to it; the record lists its notes, and the note opens its
  record.
- **Collection** – mounts and battle pets are read from the client journals;
  items and toys can be tracked by ID or item link. Ownership is recalculated on
  demand instead of being stored in SavedVariables.
- **Bestiary** – records target, mouseover and (optionally) nameplate creatures
  per character. Attackable creatures are listed as **Mobs** with kill count,
  last kill, loot, looted money and zones, sortable by name, by average money or by
  total value per kill (money plus the merchant value of the loot); friendly creatures are listed as **NPCs** with
  sightings only. A 3D model preview is shown in the detail pane. Merchant NPCs
  record their merchant type (the dominant item class of their stock) and their
  stock with sell prices; limited items are highlighted with the remaining
  amount. The **Merchants** filter groups merchants by their type.
- **Abilities** – mobs also record their spells, debuffs and buffs, with their effects
  (control, combat) and dispel type. A window shows them for the targeted mob. It can be
  dragged at any time, `/ff target` shows it for moving without a target, and it can be
  turned off in the options. The client closes the combat log to addons and hides the
  casts and auras of creatures during combat, so there are several sources: casts of the
  target are counted live, usually without the name of the spell; auras that are still
  active are read when the fight ends; spells that dealt damage or healed come from the
  client's own damage meter, which must be turned on for that. An effect that does no
  damage and ends before the fight does is therefore only part of the cast count.
  After your death, the death recap adds the spells that hit you. Control effects on you
  (stun, fear, silence, ...) are read when they start, but the client documents them as
  hidden; the debug mode prints whether they could be read. They count for their caster
  or, if that is unknown, for the only enemy with a nameplate that is fighting.
  Attackers that share their name with another creature of the same fight are skipped.
  A mob is marked as fleeing once its emote ("... attempts to run away in fear!") appears
  in a fight; only the English and German texts are recognized.
  Effects are read from the spell text, in English and German.
- **Places** – creatures and gathered items remember where they were met, up to
  20 places each. The player's position is used, so a sighting is approximate;
  looting, trading and quest windows make the place precise. A click on a place
  or **Show on map** opens the world map with a pin for every place of the entry;
  a right-click sets a waypoint. There are no coordinates in dungeons.
  Pins show the found item or the kind of entry, with a ring in the color of that
  kind. Their size can be set in the options.
  When the **TomTom** addon is active, waypoints are set there and its arrow shows
  the way. This can be turned off in the options.
- **Quests** – every offered or accepted quest of the active data mode with its
  status, level, starter and ender, objectives, needed items, received rewards
  and places. Quests that are already in the log are added without their starter.
- **Library** – records every book and writing you open in the client. All pages
  are captured automatically (can be turned off), and complete writings are not
  paged through again on later visits. List, search the page text and read all
  pages of a writing on one sheet of parchment. Mail and letters are
  ignored, and the automatic page turns step aside while the DialogueUI book
  frame is open. When the optional **Spoken Readables** addon is installed, a
  **Read aloud** button starts narration at the page you scrolled to.
- **Recipes** – recorded when you learn a recipe or open a profession window: the
  result item, the reagents with their amounts, and whether the recipe is learned.
  Only learned recipes and those whose recipe item is in the items tab are listed,
  not everything the profession can teach. Recipe
  data is account-wide; the learned state is per character. The items tab
  shows which recipes need an item.
- **Fishing** – every place where you caught something, by zone and subzone: the
  number of catches, the chance of each item with the same reliability colors as
  drop chances, your fishing skill at the catches, and the spots on the map. The
  search also finds a place by its fish, and the items tab lists where an item
  was caught. Only loot windows count as catches, so casts without a catch are not
  recorded. Schools of fish are not told apart from open water.
- **Resources** – every place where you gathered herbs, mined or skinned, by zone and
  subzone: each herb, vein and creature with the number of gathers, the chance of
  its items, your skill at the gathers, and the position of the finds (up to 20 per
  source and place; finds close to each other are merged). Can be filtered by
  profession. A gather counts when its spell opens a loot window, so each tap of a
  vein counts. Chests and normal loot are not listed.
- **Encounters** – players you interacted with; seeing someone does not count.
  A group counts each member once until you leave it, except in battlegrounds and
  arenas. Only groups count in which you accepted the invite or invited someone
  yourself. Groups joined or formed by layer addons such as ForeverLayerSwapCombined
  never count, nor do players such an addon invites into your own group. Opened trade windows, whispers in both directions, duel requests,
  directed emotes and buffs count each time. Buffs are helpful auras of at least
  60 seconds that you gave or received; the same spell between the same players
  counts once in 10 minutes, and refreshing a running buff does not count. Auras
  and chat that the client hides, such as during combat in instances, are missing.
  Names are stored in your SavedVariables only; whisper and emote texts are not
  stored at all. The unit tooltip of a known player shows the encounters.
- **Data mode** – per character, in the options. It is a visibility switch:
  every observation (sightings, kills, loot, vendors, finds, quest rewards and
  library pages) is recorded into the account data and the character data at
  the same time. **Account** (default) shows the account data, **Character
  mode** shows only what this character found, killed, saw or looted. Notes
  and tracked collection items are written to the mode that is active when
  you create them. Switching never deletes or changes data.
- **Items** – account-wide list of every item that has dropped, been
  rewarded by a quest, been sold by a merchant, arrived in your mailbox, is worn
  by you or lies in your bags, your bank or a guild bank tab you opened, with total finds across all
  characters. Items seen in the auction house are not
  recorded; a purchase is recorded once it is in the mailbox. Mailed, merchant,
  worn and stored items do not count as finds, and cash on delivery items are
  recorded once you paid for them. The detail view lists the merchants that sell the item by zone
  with their prices, the mobs that drop it by zone with the highest drop chance
  first, the quests that need or reward it and the recipes that need it in
  collapsible groups. The color of a drop chance shows how reliable it is: red
  below 15 drops, yellow from 15 (within about 50 %) and green from 60 (within
  about 25 %). Entries in the detail views of the items, bestiary and
  recipes open their record. Quest items, items that start a quest and ordinary
  items needed for a quest are marked on their icon. Needed items are recognized
  from the quest log by name and from the hand-in window, once they are in the
  items tab.

Quest rewards are counted when a turn-in is confirmed (`QUEST_TURNED_IN`). The
chosen option is taken from the reward dialogue; fixed rewards are always
counted. Currency and reputation rewards are not recorded.
- **Options** – integrated into the Blizzard settings (`Settings` canvas
  category) with bestiary and full data resets. The page "Font sizes" changes the
  size of the texts per group: tabs, overview, lists, detail views, books and notes.

Kills are counted from your own `PARTY_KILL` events, which also covers mobs that
drop nothing. Loot is read from loot windows. A corpse counts once per session,
and kills whose GUIDs the client hides as secret values are skipped. Use
`/ff killdebug` to print the `PARTY_KILL` payloads and check whether they are
readable in your current situation.

Hovering a recorded mob shows its kill count in the Blizzard unit tooltip. This
can be disabled under the options ("Show records in tooltip").

## Usage

| Command | Action |
| --- | --- |
| `/ff` | Toggle the Fieldbook |
| `/ff dashboard` | Open the overview |
| `/ff search` | Open the search |
| `/ff notes` | Open the notes tab |
| `/ff collection` | Open the collection tab |
| `/ff bestiary` | Open the bestiary tab |
| `/ff books` | Open the library tab |
| `/ff items` | Open the items tab (`/ff compendium` still works) |
| `/ff quests` | Open the quests tab |
| `/ff recipes` | Open the recipes tab |
| `/ff fishing` | Open the fishing tab |
| `/ff resources` | Open the resources tab (`/ff gathering` works too) |
| `/ff encounters` | Open the encounters tab |
| `/ff target` | Show the target window for moving it, or finish moving |
| `/ff settings` | Open the options |

The Fieldbook can also be opened from the addon compartment.

## Data

- `ForeverFieldbookDB` (account): window position/size, filters and options.
- `ForeverFieldbookItemsDB` (account): item entries (`n` name, `q`
  quality, `f` total finds, `u` quests that need the item as
  `questID:count,...`, `b` quest the item starts, `w` flagged by the loot window
  as needed for a quest, `spots` places where it was gathered).
- `ForeverFieldbookCharDB` (per character): notes, tracked items and the opened
  writings (`books`). A writing is keyed by its normalized title and a djb2
  checksum of its first page; pages keep the raw client text, and `reads`,
  `lastRead`, `maps`, `finished` and `partial` describe the history. Display
  text is derived on demand (`$B`/`|n` become line breaks, `$N` becomes the
  player name). A linked note keeps `link` as `moduleID:target`. `quests` holds
  `n` title, `l` level, `m` map, `s` first seen, `t` accepted, `d` handed in,
  `turnins`, `items` rewards, `o` objectives, `g`/`gn` starter (creature id or
  object name), `i` starting item, `e`/`en` ender and `spots`.
  `gathering` is keyed by `mapID:subzone`: `gathers`, `firstSeen`, `lastSeen` and
  `sources`, keyed by `profession:id`, with `kind`, `name`, `count`, `loot` as
  `itemID:gathers,...`, `skillMin`, `skillMax` and `spots`.
  `encounters` is keyed by player GUID: `name`, `class`, `race`, `level`, `guild`,
  `firstSeen`, `lastSeen`, `lastKind`, `counts` per interaction, `buffsOut` and
  `buffsIn` as `spellID:count,...` and `spots`.
- `ForeverFieldbookBestiaryDB` (per character): `mobs` and `npcs`. Mob loot is
  stored as the compact string `itemID:drops,...`, where `drops` is the number
  of corpses that dropped the item. The drop chance shown in the bestiary is
  `drops / kills`. `money` is the looted money in copper,
  `moneyKills` the kills since money is counted; `abilities` is keyed by spell id with the
  observed kinds (`cast`, `damage`, `heal`, `debuff`, `buff`), `dispel` and `control`; `casts` counts
  `cast`, `channel` and `instant`; `flees` is set for mobs that run away; `lootValue` and `valueKills` do
  the same for the merchant value of the loot. `spots` lists places as
  `mapID:x:y,...` in tenths of a percent. Refers to item entries by item id.

All databases carry a schema `version`; migrations live exclusively in
`Core/Database.lua`. Version 2 moves the former character bestiary into
`ForeverFieldbookBestiaryDB.npcs`; version 4 adds the library.

## Localization

English is the canonical key set in `Locales/enUS.lua`. Keys are the English
source strings, so a missing translation falls back to readable English.
`Locales/deDE.lua` provides German. Item, creature and zone names are always
resolved from the client and never translated.

## Development

- `stylua .` for formatting, `stylua --check .` for CI-style verification.
- `luajit tests/run.lua` runs the unit specs (Lua 5.1 compatible), including a
  WoW API mock that loads the full TOC and smoke-tests the UI paths.
- The TOC load order is: bootstrap → locales → localization → core → shared →
  services → UI → modules → book → options.

### Structure

```
Core/      Bootstrap, Localization, Util, Compat, Events, Database
Shared/    Constants, Cache
Services/  Search, Notes, Collection, Bestiary, Books, Items, Loot, Locations, Quests, …
Modules/   Notes/, Collection/, Bestiary/, Books/, Compendium/, Recipes/, Quests/,
           Fishing/, Gathering/, Encounters/,
           Dashboard, Search, Toolbar
UI/        Theme, Book, MapPins, MapCrops, Portraits, Widgets/
Options/   Settings panel, font sizes
Locales/   enUS, deDE
tests/     Runner, mock, specs
```

### Compatibility notes

- Target clients: WoW Forever, build `1.60.1`, Interface `16001`, and Retail, build
  `12.1.7`, Interface `120107`. Both use Lua 5.1 and the mainline API.
- Differences between the clients are handled in `Core/Compat.lua`, such as the second
  value of `UnitName`: a surname on Forever, a realm on Retail.
- Only the modern `C_*` API is used (`C_Item`, `C_Map`, `C_MountJournal`,
  `C_PetJournal`, `C_ToyBox`, `C_CreatureInfo`, `C_Timer`, `C_Secrets`, …).
- Unit identity and item reads are routed through `Core/Compat.lua`, which
  guards secret values before using them in conditions.
- Restricted combat data is never queried from the combat log.
