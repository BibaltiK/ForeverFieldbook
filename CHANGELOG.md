# Changelog

## v1.60.1-0.5.0 - Unreleased

## v1.60.1-0.4.0

- The bestiary records the abilities of mobs: spells that hurt or heal, debuffs and buffs,
  with what they do (stun, slow, fear, damage over time, ...) and how they can be
  dispelled. The client hides most of this during a fight, so it is read when the fight
  ends. Casts of your target are counted live. Spells that deal damage are only found while
  the damage meter of the client is turned on. Your death recap and control effects on
  you add abilities too, as far as the client lets addons read them. Mobs that try to run
  away are marked with "Flees at low health".
- A new window shows the recorded abilities of the targeted mob. Drag it to move it at any
  time, also in combat. `/ff target` or the button in the options shows it without a target
  for moving. It can be turned off in the options.
- Spells in the bestiary and in encounters show their tooltip.
- The **Filter** menus offer more filters, each with several choices at once: creature
  type, rarity and zone in the bestiary, quality and origin for items, the zone for
  quests, resources, fishing places and the library, the profession for recipes and the
  class for encounters. Zones include "Current zone". Filters combine, are saved, and a
  button on the menu clears them.
- The bestiary now records the type of a creature (beast, humanoid, undead, ...) and shows
  it in the list and the detail view. Creatures recorded earlier are listed as "Type
  unknown" until you meet them again.
- Creatures can be grouped by type and rarity and sorted by kills, highest and lowest
  level. Resources can be grouped by profession.
- The library sorts by title or by the last read writing, independent of the kind of
  writing shown.
- The library, items, resources and fishing places show when and by which character an entry
  was added and last read, found, gathered or caught, like the bestiary. Older entries get
  their character at its next login, as far as the records allow it. The overview counts new
  writings of today.
- The library shows writings in larger, dark letters on parchment that uses the whole width.
  All pages are on one sheet to scroll through, so there are no page buttons anymore.
  **Read aloud** starts at the page you scrolled to. Writings stored as web pages show
  their text without the format commands.
- Fixed the missing **Read aloud** button in the library for writings that Spoken Readables
  only knows from the audio pack of your language.

## v1.60.1-0.3.0

- The Fieldbook now also loads on Retail (12.1.7). Each client keeps its own records. Players
  of other realms are listed as "Name-Realm" there, and recipes list only their required
  reagents, not the optional ones.
- Redesigned the overview. Tiles show the number of recorded creatures, items, quests,
  recipes and documents and how many are new today. Below, round icons in loose
  groups show what is recorded for the current place: open quests, most killed
  creatures, resources, fishing places and merchants. A menu switches to any other place with records. The last line shows
  the five latest entries of all tabs. The page also shows your character with its
  guild. It replaces the ranking per category, the most seen creatures and the most
  found items.
- A tile of the overview with new entries opens its list with the newest first. Opening
  the tab on the left shows your saved sorting again, A-Z by default. Creatures and
  recipes can now be sorted by newest too.
- Lists are easier to read. Entries in the tabs have a large icon, a second line with
  details such as level, rarity, zone, class or profession, and counts that name what
  they count. The icon border shows the quality of an item or the rarity of a creature.
- Creatures show their portrait instead of one common icon in all lists and on the overview.
- Places show the piece of the world map around them instead of one common icon: fishing
  and gathering places in all lists and on the overview, and every row under
  "Locations". Their border has the color of the profession.
- Group headers use the client's own header bar and show the number of their entries.
- Drop, catch and gathering chances are also shown as bars.
- Added font sizes to the options: tabs, overview, lists, detail views, and books and
  notes can each be made larger or smaller, with samples and a button for the
  standard sizes.
- Merchant prices use the coin icons of the client instead of letters.
- Rows are separated by fine lines, and the hovered and the selected row stand out more.
- Renamed the compendium tab to "Items". It also opens with `/ff items`;
  `/ff compendium` keeps working.
- Added an encounters tab (`/ff encounters`): players you grouped, traded, whispered
  or dueled with, exchanged emotes with, or gave or received a buff, with class,
  race, level, guild, the number of each interaction, the exchanged buffs and the
  places. Whisper and emote texts are never stored. The overview, the search and
  linked notes cover players too, and the unit tooltip of a known player shows
  your encounters. Encounters count from this version on. Groups only count when you
  accepted the invite or invited someone yourself, not when a layer addon such as
  ForeverLayerSwapCombined did it.
- Reworked the tabs on the left. They have round icons and are ordered by topic: world
  (bestiary, quests, encounters), finds (items, resources, fishing, recipes,
  collection) and records (library, notes). The mark of the open tab glides to its
  place, and a green number shows how many entries a tab gained since you last opened
  it in this session. Recipes and the collection have icons of their own.
- The recipes tab now lists only recipes you learned or whose recipe item you came
  across, no longer everything a profession can teach, and names the right
  profession. Existing records are cleaned up once; open each profession window
  once to restore the professions, found recipes and recipes of other characters.
- Items in your mailbox, such as auction house purchases, are now recorded in the items
  tab without counting as finds. Browsing the auction house records nothing.
- Your worn equipment and the items in your bags, your bank (including the account bank)
  and the guild bank tabs you open are now recorded in the items tab without counting as
  finds, so it also lists what you owned before installing the addon. Larger batches are
  announced in the chat as one number.
- Added a resources tab (`/ff resources`) for herbalism, mining and skinning: every
  place where you gathered, by zone, with each herb, vein and skinned creature, the
  chance of its items, your skill at the gathers and the position of the finds on
  the map. The items tab, the overview, the search and linked notes cover these
  places too. Gathers count from this version on.
- Added a fishing tab (`/ff fishing`): every place where something was caught, by
  zone, with the number of catches, the catch chance of each item, the fishing
  skill at the catches and the spots on the map. The items tab lists where an item
  was caught; the overview, the search and linked notes cover fishing places too.
  Catches count from this version on and no longer name the bobber as their source.
- Added a quests tab: offered and accepted quests with their status, level,
  starter and ender, objectives, needed items, received rewards and places.
  Creatures list the quests they start and end, quests in the items tab open
  their entry, and the overview shows the newest quests and the open ones of a place.
  The footer counts the completed ones.
- Creatures, quest givers and gathered items now remember the places where they
  were met, with coordinates. "Show on map" opens the world map with a pin for
  every place; a right-click on a place or a click on a pin sets a waypoint.
- Map pins are round icons: they show the gathered herb, ore, leather or fish, or the
  kind of entry, with a ring in the color of that kind. The chosen place is larger
  and has a golden ring. Their size can be set in the options.
- Waypoints use the arrow of the TomTom addon when it is active. The option "Use the
  TomTom arrow" turns this off.
- Added a search tab that searches all categories at once.
- Search boxes now have an x at the right edge that clears them.
- Added a back button that returns to the entry that was open before.
- Notes can be linked to a creature, item, quest, recipe, fishing place,
  gathering place or player with "Add note". The
  record lists its notes and the note opens its record.
- The bestiary now shows the merchant value of the loot and the total value per
  kill, and can be sorted by it. Both count from this version on.
- The Fieldbook window is now at least 980 x 560 in size, so all tabs and buttons
  have room.
- The items tab now lists the sources and uses of an item in separate,
  collapsible groups with their own scroll list: merchants with their prices
  and creatures that drop it, both by zone, quests and recipes.
- Added a button to every grouped list and detail view that collapses or expands
  all groups at once.
- Quest items are now marked in the items tab, in creature loot, merchant stock
  and recipes, and form their own group when grouping by origin. Items that start
  a quest and ordinary items that a quest asks for have their own marks; the
  items tab lists the quests that need an item. Drop chances of quest items are
  shown without a reliability color, because they often drop only during the
  quest.
- Known items now refresh their name and quality on every new find.
- The bestiary can now be filtered to creatures with looted money and sorted by
  the average money per kill, which the list then shows.
- The bestiary now counts the money looted from each creature, in total and on
  average per kill. Only money that
  reaches the player counts, so a group records the own share. Corpses that only
  held money now also count as kills when they are looted.
- Creature details are easier to read: labels and values stand in aligned
  columns, money shows coin icons, and dates say today or yesterday.
- Dates now follow the date format of the game client instead of always being
  shown as year-month-day, and times follow its 12- or 24-hour clock setting.
- Entries in detail views are now clickable like on the overview: loot and
  merchant stock open the item, merchants and creatures that drop an item open
  the creature, and recipes open the recipe. Recipe results and reagents are now
  a list with icons, item tooltips and the same links.
- Recipe items that are not in the items tab yet are greyed out.
- Creatures that drop an item now show their drop chance and are sorted by it,
  highest first; zones are ordered by their best chance.
- Drop chances in the items tab and bestiary are now colored by how reliable
  they are: red below 15 drops, yellow from 15 and green from 60. The tooltip
  names the drops and kills behind the value.
- Fixed creature records naming only the first name of the character that first
  saw, last saw or last killed the creature; the surname is now stored as well.
- Fixed merchant stock being incomplete or missing until the merchant was opened
  a second or third time. Items the client loads late are now added while the
  window is open, and a partial read no longer replaces a fuller record.
- Extended the tests to the new tabs, services and both clients, and documented the
  new features in the README.
- Updated the development guidelines in AGENTS.md for two clients and the changelog
  and version rules; `wowlua_ls` now checks against WoW Forever and Retail.

## v1.60.1-0.2.0

- Added an overview tab that the Fieldbook now always opens on instead of the
  last used tab. It shows the three newest entries of every category, the five
  most seen creatures and the five most found items; clicking an entry opens it
  in its tab. `/ff dashboard` opens it directly.
- Newly acquired mounts and pets, newly recorded recipes and newly learned
  recipes are now stored with their date, so the overview can list the newest.
- Fixed notes getting a new change date when they were only viewed.
- Extended the tests to the overview, its rankings and unchanged notes, and
  documented the overview in the README.
- Removed the local editor settings (`.vscode/`) from the repository.

## v1.60.1-0.1.0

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
- Replaced the underlined filter tabs with WoW-style filter and grouping
  dropdowns in every list: bestiary status and grouping by zone or level,
  library partially recorded filter and grouping by zone, collection status
  and grouping by type, compendium sorting and grouping by quality or origin,
  recipe learned status and profession grouping, and note grouping by tag.
  Group headers collapse and expand, and their state is kept per account.
- Restyled the Fieldbook window to match the Forever spellbook, profession and
  talent windows: the Blizzard portrait frame with a centered title, gold
  accents on a warm wood palette, and spellbook-style page arrows in the library.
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
- Documented the push and changelog workflow in AGENTS.md, including the
  version bump after each push.
