# Changelog

## Unreleased

- Overview, resources: a card is named after the item it yields, as its icon shows, and its
  second line tells the source. Sources of the same item, such as several creatures skinned
  for one leather, share a card; its tooltip lists them.
- Resources tab: a place lists each resource once, with the creatures, herbs and veins that
  yield it below, their chance and your skill. Skinned creatures open in the bestiary, the
  resources in the items tab.
- Resources tab: the list names the resources of each place, and the grouping menu has
  **Resource**, which lists all places of an item together.

## v1.60.1-0.8.5

- Overview: every record of a place is now a **card** in the color of its kind, with room for
  longer names. Creatures, resources, fishing places and services stand at the left; quests,
  rare creatures and merchants in a column at the right. A bar at the lower edge compares
  kills, gathers and catches within the group.
- Overview: a bar heads the place, the portrait has a golden ring, tiles carry the color of
  their kind, and tiles without records are grey. In a small window the tiles and the newest
  entries use smaller icons or texts, so their names stay readable.
- All tabs and windows: panels have a soft light at the top; on floating windows it follows
  the opacity and border options.
- Errands and target abilities windows: a bar with a round icon and a golden title at the top,
  and every row as a **card** tinted by how an errand is obtained or what an ability does. A
  bar on the card shows how much of an errand is done, and the target window shows the
  portrait of the target.
- Errands window: the number of open errands stands beside the title, also while minimized. The
  scroll bar only shows when there is something to scroll.
- Errands window: an empty list no longer always blames the filter. It tells whether the filter,
  quests without crafting or quests not tracked in the quest log are the reason, and has a
  button to show the errands where that helps.
- All lists, linked records, search, goals, notes and the profession bar: every row is a
  **card**, tinted by quality, class or rarity, or else in the color of its tab. The selected
  card has a golden border, creature portraits are round, and rows are slightly higher to
  leave a gap between the cards.
- Group headers, detail views, help, the text window and dialogs: a golden bar with a line
  heads them. The newest entries of the overview are tinted by their kind.
- Detail views of all tabs: the head sorts its facts into groups with a golden heading, such as
  **Creature**, **Yield** and **History** in the bestiary or **Item**, **Prices** and
  **History** in the compendium. Values stand at the right edge and wrap when they are long, and
  dates, zones and IDs belong to the groups instead of loose lines below. In a narrow window the
  groups stand one below the other. Unknown levels say so instead of showing a question mark.
- Detail views: a click on the **zone** opens the overview with everything recorded there;
  with several zones a menu asks which one.
- Tests cover the two columns of the overview, the groups of the detail heads, the cards of
  all lists and both windows, and the reasons of an empty errands list; `DEBUG.md` describes
  the new behavior.

## v1.60.1-0.8.4

- Item lists: items the character cannot use (class, armor or weapon type, level) show a
  red icon, like in the bags; items never received, such as loot only seen in an instance,
  keep the colour of their quality instead of a grey name.
- Lore and quest details: the stored progress and completion texts of a quest appear only
  once it is turned in, so an accepted quest no longer gives away how it ends.
- Library: letters and books show the gendered form for the reading character instead of
  the raw placeholder (`$gjunger Druide;junge Druidin;`), and fill in class and race like
  quest texts.
- CurseForge description: headings and feature groups in colour, feature groups with an
  icon; the screenshots are left out (they are in the gallery), and the language jump
  links are replaced by a plain note, because CurseForge does not support anchors within
  the page.
- Python caches (`__pycache__/`) are ignored by git.

## v1.60.1-0.8.3

- Quests (Retail): completed quests added afterwards no longer include account quests of
  the warband (for example trading post, pet battle or warband quests), which made a new
  character start with dozens of quests, nor hidden markers titled "Tracking Quest". Such
  entries added before are removed at login.
- Recipes: in character mode, a recipe no longer appears because an open quest of
  **another character** names it or its result (for example the blacksmithing quests for
  copper axes or heavy copper maces). Only the character's own quests list a recipe as
  seen. Such recipes listed before are removed once after the update.
- Lore and quests: **stored quest texts** in English and German fill the chapters of a
  story and the quest text of a quest whose window you have not opened yet, for example
  quests added from your completed quests. The texts come first from Spoken, recorded in
  WoW Forever, in English and German, including WoW Forever's own quests (1682, without objective); then from
  vmangos via wow-forever-kb and last from AzerothCore, for every quest QuestieDB lists for
  WoW Forever. Parts still missing in
  one language are translated for the Fieldbook from the other, in the names WoW Forever
  uses. The README and the guides name the sources.
  They come as two load-on-demand addons, `ForeverFieldbook_QuestTexts_deDE` for German
  clients and `ForeverFieldbook_QuestTexts_enUS` for all others, loaded only when a story,
  a quest's text or a lore search needs them and never in combat. They are never saved:
  the game's text replaces a part as soon as the quest window gives it. The quest details
  mark these parts as "(stored)", and a chapter that reads them says so. Lore still bundles
  stories only by texts you recorded.
- New build tool `tools/questtexts/build_questtexts.py` for the stored quest texts. It reads
  vmangos' SQLite database, AzerothCore's SQL
  and Spoken's English and German texts, with the translations in
  `tools/questtexts/translations_deDE.json` and `translations_enUS.json`. It turns `<name>`,
  `‹class›` and the names of recording characters into the game's tokens, repairs broken gender
  tokens and drops placeholder texts and quests marked as unused.
- Screenshots updated, with new ones of Lore, Instances and Professions in the guides, the
  README and the CurseForge description.
- Tests, guides, README and DEBUG.md updated.

## v1.60.1-0.8.2

- Lore: two different storylines are no longer joined by a chain, a quest line, shared
  terms or a quest QuestieDB names before another; only a correction joins them. Before,
  a QuestieDB link could put "The Defias Brotherhood" into the story "Testing the Wells".
- Guides, tests and DEBUG.md updated.

## v1.60.1-0.8.1

- Lore: the addon ships the **storylines of the Warcraft Wiki** for WoW Forever (as
  compiled by LoreForever, CC BY-SA 4.0). Quests of one storyline always form one story,
  also without recorded texts, named after the first of them you recorded, with chapters
  in story order and side quests last. Only quests you recorded appear.
- Lore and quests: with the optional addon **QuestieDB**, a quest follows the quest
  QuestieDB names before it, in the stories and under **Before** and **After**. Nothing of
  QuestieDB is shipped.
- Quests and lore: with QuestieDB, a recorded quest without a stored objective shows the
  objective QuestieDB has (marked **Objective (QuestieDB)**), and a quest without a title
  takes its name from QuestieDB. These texts are read while the game runs and never stored.
- Lore: a chapter without description and completion shows the quest's objective instead
  of "Quest text not recorded." when one is known.
- Lore: a story whose key changes to its storyline loses an earlier renaming.
- Development: scripts in `tools/storydata` generate the story data and can turn a local
  export of the client table QuestLineXQuest into quest-line data. That data is not
  shipped: WoW Forever 1.60.1 lists only three new quest lines there. All Python tests now
  run in CI.
- Help, guides, README, license notes, DEBUG.md and tests updated.

## v1.60.1-0.8.0

- Quests: the Fieldbook keeps the **texts of quests**: the description and objective of
  the offer, the progress text and the completion text, also for quests already in your
  log. The game shows them only while a quest window is open or the quest is in the log,
  so they are kept once for the account and stay after the quest is handed in. The
  detail view of a quest lists them under **Quest text**: the tooltip shows a part, a
  click opens it to read and copy. Your name is stored as a placeholder and shows the
  name of the character who reads. A quest that left the log shows its objective in its
  tooltip. New data set **Quest texts** on the Data page.
- Quests: the detail view names the **quest line** the game knows for a quest and links
  the recorded quests **before** and **after** it. Without a quest line, a quest follows
  the one before it when you accept it from the character who took that quest within two
  minutes of handing it in, or when that quest gave or handed over the item it starts
  from or needs.
- Quests: quests your character completed before they were recorded are added once after
  login, with their title and quest line but without a date, 20 per second and never in
  combat. They do not appear in the chronicle.
- Spoken: with the optional addon **Spoken**, **Read aloud** in the detail view of a
  quest or an instance plays its story, and a right click on a boss of an instance plays
  the boss's story, wherever a voice pack of Spoken has it. The library asks Spoken's
  public functions first and Spoken Readables as before for writings they do not find.
- New tab **Lore**: **stories** made of your quests. Quests of one quest line or chain
  always form one story; other quests join a story when their texts name the same rare
  persons, places, groups or items, or share a quest giver or objective. A story shows
  its quests as chapters on parchment with description and completion, its participants
  and, as background, the writings of your library that name the same terms. The
  bundling can be corrected: rename, merge, move a quest into another or a new story,
  take it out, or stop bundling by a term; corrections are kept for the account.
  **Read aloud** plays every chapter with Spoken. `/ff lore` opens the tab.
- Lore: the **register** lists every person, place, group and item that your quest
  texts and writings name, with its record, its stories, the quests a person gives and
  takes back, and the quests and writings that name it.
- Bestiary, library and quests: the detail views link back to the lore (**Named in**,
  **Stories**, **Story**). The search tab also finds stories.
- Lore: a quest in no story can be moved into one by hand: right-click it in the quests
  list, or right-click **In no story** in its detail view.
- Window: the smallest size is now 980 × 630, so all tabs fit.
- Help, guides, README, store description, DEBUG.md and tests updated.

## v1.60.1-0.7.3

- Loot: a loot window is now read as soon as it is ready. With fast auto loot the
  window could close before Forever Fieldbook read it, so finds, mob loot, merchant
  value and kills of that corpse were lost. Each window still counts once. Tests added.
- Library: tooltips of **readable items** that are not in your library yet show "Not
  read yet". The item is recognized by the "<Right Click to Read>" line of its
  tooltip; books and scrolls in the world carry no such line and stay unmarked until
  read. Tests updated.
- Bestiary: creatures with **gendered names** in some languages, such as "Schleicher" and
  "Schleicherin der Defias" in German, keep both forms instead of switching names with
  every sighting. The male form is shown; a creature only seen as female shows its female
  form. Searching the bestiary and looking up bosses by name find both forms. Tests added.
- DEBUG.md: notes that the debug addon's event handlers run after Forever Fieldbook's,
  so checks read values before a service call through the debug bridge.

## v1.60.1-0.7.2

- Bestiary: **pets of players**, such as a hunter's pet, no longer count as sightings.
  Their name, given by their owner, replaced the name of the creature, and the place of
  their owner became a place of the creature. Tests updated.
- Resources: a **resource card of the overview**, such as a tin vein, opens its gathering
  place showing only that resource, its locations and its map pins, instead of every
  vein, herb and creature of the place. Opening the tab or the place any other way, or
  picking it in the list, shows all of them. A click on a location in the detail view of a gathering place shows only the
  finds of that source on the map. Guides and tests updated.
- Places: places saved before 0.7.0 were still merged within the old radius of 2 %, so
  a creature or item could show several pins within 3 % of the map. They are now merged
  by the current rules once on login (the newer place wins, at most 30 per map), also
  the places of herbs, veins and skinned creatures at gathering places, and the places
  of imported backups are merged the same way. Tests updated.
- Items: the detail view of an item lists the **quests that handed it over** when you
  accepted them, such as a letter to deliver, and names their **quest giver** under
  "Received from", so such quest items no longer show "No known source". Items handed
  over by a quest accepted without a quest window, such as an automatically accepted
  one, are now recorded too. An item that opens a quest window now
  counts as **starting that quest**, also when the loot window did not say so. Guides
  and tests updated.
- Recipes: talking to a **profession trainer** records the recipes they list as seen,
  also those you cannot learn (yet), with the trainer as source. Recipes the trainer
  shows as already known count as learned. Before, only a recipe learned there was
  recorded. Guides and tests updated.
- Chat links: **Shift-click** on a list row with an item, spell or quest, or on the
  big icon of an item or a collection entry, puts its link into the chat like a
  shift-click in the bags, and opens the chat input when none is open. With the text
  of a note in focus, the link goes into the note. Items, spells or quests the client
  has not loaded yet are requested, and a second click links them. Rows of the
  collection now also show the tooltip of their item or mount spell. Help, guides and
  tests updated.
- Data mode: new characters start in **character mode** instead of account mode;
  characters that already have a mode keep it. The hint on the first login names the
  active mode. Guides and tests updated.
- Errands: items in the bags count for **tracked** errands first, then for shown ones
  and for hidden ones last. Before, a hidden errand earlier in the list could take the
  stock, so a tracked errand for the same item stayed at 0. Test added.
- Debugging: a small bridge hands the addon's internals to the optional debug addon
  **ForeverFieldbookDebug** at login, when it is loaded. Without it nothing changes,
  and no new globals are created.
- Bestiary: the merchant value of the loot per kill only counts the items you took, like
  the items tab. An item still rolled for adds nothing, and inside an instance an item
  adds its value to its creature once it reaches your bags. Before, both added their
  full value at once. Guides and tests updated.
- Encounters: members of your group met while encounters were not recorded or recording
  was paused were marked as counted and never counted in that group. Now nobody is
  marked then, and they count as soon as the recording is back on. Guides and tests
  updated.
- Recipes: a recipe you unlearn, for example by dropping its profession, stays recorded
  but no longer shows as learned: in the recipes and professions tabs, tooltips, quests,
  goals and errands. It counts as unlearned when the profession window lists it so or
  when a profession you had in this session is gone; learning it again or opening the
  window with it learned makes it learned again. Guides and tests updated.
- Guides: the pause stops the chronicle, recipes and newly acquired mounts and pets,
  while notes, goals, tracked collection items and errands stay editable during a
  pause; the recording page lists nine categories, including instances.
- Development: new `DEBUG.md` describes every expected behavior of the addon for AI
  agents that debug it: triggers, recording gates, written fields, delays, limits, chat
  output and known gaps between code and guides. `AGENTS.md` requires updating it with
  every change of behavior; it is not part of the package.

## v1.60.1-0.7.1

- Errands: **Track** in the right-click menu of an errand, a quest or a group, like the
  quest tracker. While errands are tracked, the window gives way to a small, narrow
  tracker without a scroll bar that shows only them with their reagents and is as high
  as its rows; its plus shows the whole list, whose big button
  goes back to the tracker. **Untrack** ends it, and with nothing tracked the list is
  back. Help, guides and tests updated.
- Small windows: the lock in the corner shows clearly whether the window is locked;
  an open padlock is grey and faint, a closed one in full colour.
- Overview: **Services** lists every NPC with a service at the place instead of
  only the 8 seen most often, so in a capital a trainer visited once, such as a
  First Aid trainer in Ironforge, is no longer left out. Tests updated.

## v1.60.1-0.7.0

- Places: creatures and items keep up to 30 places per zone instead of 20 in total,
  so a zone with many finds no longer pushes out the places of other zones. When a
  zone is full, a precise place replaces the oldest one of that zone. Places within
  3 % of the map (before 2 %) are merged, so pins on the world map no longer cover
  each other. Places recorded before stay as they are. Help, guides and tests
  updated; help and guides also explain which zone **Show on map** opens and that its
  pins appear only on the map of their zone.
- Bestiary: a trainer is named by its subtitle once its trainer window opens, e.g.
  "Hunter Trainer" instead of "Trainer", in the services of the detail view, the list
  and the overview, and in the chat notice. Trainers recorded before show the
  subtitle after their next visit. Tests updated.
- Items: the detail view shows the auction price of the price addon you already use,
  with the addon and the age of its price ("Auctionator, 3 d ago"). It asks
  Auctionator, TradeSkillMaster, AuctionMaster (also with AuctionMaster: Data),
  Auction House DataBase and Auctioneer in that order through their public APIs;
  DataStore_Auctions and ForeverForge Auction offer no price API. The Fieldbook does
  not scan the auction house and stores no prices; a source that raises errors is
  left out for the session. New option **Show auction prices** (on by default).
  Guides, help and tests updated.
- Professions: **Cost and profit** also shows the auction price of the result from
  the same price addons, and the profit uses the better of merchant and auction house
  ("Profit at the auction house", before its cut). In German the merchant line is
  now called „Händler-Verkaufswert des Ergebnisses“.
- Overview: the place menu lists the other places in one submenu per continent,
  places outside any continent last, so it stays short with many recorded places.
  The current place stays on top; with places on a single continent the list stays
  flat. Guides and tests updated.
- Library: grouped by continent and zone, the writings are indented one step past
  their zone, so they stand apart from the zone headers.
- Recipes: a recipe item met at a merchant, in loot or in the mail now lists its
  recipe as **seen** right away, without opening the profession window again, also
  for professions you cannot learn. If no profession window ever listed the recipe,
  it is listed by the item: named after it ("Plans: …"), under the profession of the
  item and with the item as source. Result and reagents come from the item's tooltip;
  a reagent whose item is not known yet is shown greyed out by its name and filled in
  once the client loads it. Its "Already known" line marks the recipe as learned
  for the character. Once a window lists the recipe, the full entry replaces it. Recipe items recorded before are listed at
  the next login. Guides and tests updated.
- Professions: the reagents of the calculator show the amount in your bags first and
  the amount needed second ("0 / 1"), like the professions window and the errands;
  before, "1 / 0" read as one of none.
- Bestiary: crowd control on you is noticed even while the client keeps its spell
  secret. A loss of control or a crowd control debuff marks its caster, or the only
  fighting enemy, with **Uses crowd control** (row, chat notice and the "Crowd
  control" fact of the target window). Known spells that the client flags as crowd
  control show it too when their text names no kind. In debug mode a notice tells
  once per session whether the client hides the aura instance ids. Guides and tests
  updated.
- Bestiary in dungeons, where the client hides the units themselves: creatures
  are now learned from other sources. The damage meter adds every enemy of a fight
  with its name and the map of the fight, so its abilities are recorded too; the end
  of a boss fight adds its bosses and marks them with the encounter ("Boss" fact in
  the detail pane); loot or a kill gives an unknown creature the current map. Meter
  data that the client still hides after combat stays queued and is read once the
  restriction ends, for example after leaving the dungeon (unless the meter was
  reset); updates with a secret session id read every session the meter keeps. In
  debug mode a notice counts the hidden fights and names each boss. Guides and tests
  updated. Mobs known only from kills, loot or the meter no longer show "Seen 0 times"
  in the list and the detail pane.
- New tab **Instances** (`/ff instances`): every dungeon, raid and scenario you visit
  gets a record. A visit is a run with date, difficulty, duration, boss kills, deaths,
  loot and money; going back in within 15 minutes (for example after a wipe) or a
  reload inside continues it, unless the instance was reset: from the portrait menu
  or reported by the client ("… has been reset"), but not when the reset failed. The
  last 30 runs are kept. Boss fights count kills, wipes and the fastest kill and open
  the boss in the bestiary, found by the creature the fight named, else by the first
  creature that died within five seconds of the end (encounters with a name of their
  own, such as "Magmatus (Infurnus)"; bosses recorded before are learned from the kill
  times of the bestiary) or by the boss's name; the creature also tells the boss's
  corpse. Loot is what reaches your bags or worn slots inside,
  including items won by a roll; items still rolled for or left in the corpse only
  count as seen, and purchases, trades, mail, the bank and quest rewards are no loot.
  Boss loot (from the boss's corpse, rolled for within five minutes of the kill, or
  arriving within a minute of it) is listed under its boss, the rest as other loot;
  items that dropped but went to others or stayed in the corpse follow as "seen
  only", in their quality colour with a grey icon.
  Only a loading screen ends a run; zone changes inside and instance data the client
  keeps secret do not. The instance lock is asked of the server at most once a minute,
  so an open tab no longer causes "You are doing that too fast". The detail pane shows visits, time inside, your level, looted money, the current instance lock where the
  client has one, the creatures, quests and documents of the instance, its entrance
  on the map and linked notes. The list filters by kind, zone and date, sorts and
  groups by kind or continent; the search, the overview's newest entries and the
  chronicle (first visit, first kill of a boss) include instances. New recording
  category **Instances** and data set of the same name. Help, guides and tests
  updated.
- Tabs are 2 pixels lower so that all of them still fit the smallest window.
- Bestiary: the loot of a creature is colored by item quality, like item rows elsewhere.
- Loot windows: an item that is still rolled for, or reserved for another player,
  only counts as seen in the items tab instead of as a find.

## v1.60.1-0.6.2

- New defaults for fresh settings: accepted quests add their errands and only quests
  tracked in the quest log show; TomTom is off; the errands window and the abilities
  of the target start open and opaque; the errands window is 494×560, keeps its size
  and hides and lets clicks through in combat; the book opens at 1184×790. Lists start
  with the bestiary by total value per kill, items newest first, active quests, all
  crafts and encounters grouped by guild. Existing settings stay as they are. The
  in-game help and the guides name the new defaults; the tests check them and keep
  their own neutral settings.
- Errands: a clearer window. Every item takes one compact line with its source on the
  same line; instead of the item's icon it shows a plain mark for crafting, buying,
  gathering, loot, a recipe to learn, an unknown item or source, or a tick once done.
  The tooltip tells the source in words. Quests and groups head their errands without
  an icon, in gold on a band with a short progress bar. Done amounts are green, and
  red marks only what blocks an errand (never seen, no known source) instead of every
  open amount. Hidden errands the filter shows gather in a foldable section **Hidden**
  at the end instead of greying rows between the others; one obtainable in the current
  zone stays in place, marked "Obtainable here". An item that drops names only the
  creature with the best drop chance and how many others drop it ("Boar (+7)") instead
  of listing up to five creature rows. List rows can now take their own height, icon
  size, a note on the line of the text, a plain icon, a band and a bar of their own
  width and colour. Items with reagents fold with a plus or a minus like the section
  headers instead of an arrow; the two buttons that fold all moved to the right end of
  the top line with the merchant prices, which saves a row. Help, guides and tests
  follow.
- Errands: the window now shows only quests for which you craft something or learn a
  recipe, with everything they need; the objective tracker already shows the others,
  and their errands do not count as hidden. The new option **Show quests without
  crafting** on the options page Errands (off by default) shows all quests as before.
  Help, guides and a new test cover it.
- Errands: hovering a quest shows its summary from the quest log and its objectives
  with their progress, like the tooltip of the quest tracker; finished objectives are
  grey. A quest no longer in the log says so. Covered by a new test.
- Errands: an item a quest names but that was never seen now also follows a recorded
  recipe of the same name, such as a recipe learned at a trainer: it is crafted once
  you know the recipe, or the recipe is learned first. Before, it stayed "Never seen"
  until the item itself was recorded. Covered by a new test.
- Library: the list groups by continent and zone by default, like Azeroth's Compendium
  of Spoken Readables. Each continent folds open into its zones with their writings,
  zones outside a continent and writings without a zone come last; **Group by** still
  offers zone alone or no grouping. A search opens every group of the library, so no
  hit stays hidden below a folded header. The reset button next to the filter returns
  the library to all writings, A-Z and continent and zone; unlike other lists it resets
  the sort order too. Lists can now count nested rows and keep a
  group open. Help, guides and a new test cover it.
- Guides in English and German describe the quest tooltip in the errands window and
  errands that follow a recipe of the same name.

## v1.60.1-0.6.1

- Errands: a done errand shows with the done errands even when it is hidden and hidden
  errands are filtered out. Done amounts such as 1/1 stay green, also on the grey rows
  of hidden errands. Covered by tests.
- Errands: a filter that brings errands to show below a folded quest, group or section
  unfolds that one, so switching on, for example, done errands never seems to do
  nothing; everything else stays folded. A folded quest or group tells in its line how
  many errands it keeps below. Help, guides and a new test cover it.
- Errands: hidden errands that the filter shows have a grey background and grey
  letters, together with their reagents and creatures, and a quest or group whose
  shown errands are all hidden is grey as well. Lists can grey any row this way.
  Covered by tests.
- Errands: a hidden errand shows again while you are in a zone where a recorded
  merchant sells, a gathering place yields or a creature drops something it still
  needs, the item itself or a reagent. It is marked "Hidden, obtainable here" and is
  not greyed. The new option **Show hidden errands where they can be obtained** on the
  options page **Errands** turns this off; it is on by default. Help, guides and a new
  test cover it.
- Data: **Reset all data** works like the reset of a single set. It clears every data
  set of the mode chosen on the data page, or of both modes with **Also in the other
  mode**, and keeps the options, font sizes, windows and filters. Before, it reset all
  options as well and ignored the mode chosen on the page. Covered by new tests.
- Help: a topic of its own for the errands explains how to add them, their window and
  its right-click menu; the professions topic points to it instead of a long paragraph.
  The commands list `/ff crafting` among the tabs and `/ff errands`.
- Documentation brought up to date in English and German: the minimap button, the
  window (size limits, opaque background, title and status line, 50 steps back), a new
  section on detail views and their buttons, list rows, **No zone**, the period dialog,
  map pins and what each tooltip shows. Notes are described as saved only with
  **Save**; collection, library (filter, scroll icon), bestiary and encounters name
  their buttons and filters. The data chapter describes **Reset all data** and the
  choice of the other mode for resets, and that errands are no data set; the
  SavedVariables table and schema version 5 are updated. The reference adds mouse and
  keyboard actions, troubleshooting for notes, errands and the abilities lock, and
  current development notes. The search prefix examples for `item:` and `mob:` were
  swapped and are fixed.
- CurseForge description: errands, library origin and copy and mark, tooltips, the
  minimap button, the professions category and `/ff errands` and `/ff target`; the
  overview is described as it is and the Retail interface reads `120107`.

## v1.60.1-0.6.0

- Library: the detail view shows where a writing comes from, above its pages. A writing
  read from an item keeps that item and the quest it starts; one read from an object in
  the world keeps its coordinates, and inside a dungeon the dungeon. Groups list who
  handed out, sold or dropped the item, the quests it starts, came with, is needed for
  or was rewarded by (for objects: the quests that start or end there), and to whom it
  has to be handed in. Entries open their tab, places show on the map, and **Show on
  map** below the list shows the places of finding and handing in together. Writings
  recorded earlier keep showing their zones.
- Library: single-page documents show a scroll icon instead of a book, in the list,
  in links from other tabs and in the chronicle; books with several pages keep the book.
- Quests: items a quest hands over when you accept it, such as a letter to deliver, are
  recorded and listed as **Items handed over** in the quest's detail view.
- Library: selecting a writing with more pages than the one shown before no longer
  raises a Lua error in the page view.
- Help and guides describe the origin of writings; covered by new tests.
- New **Professions** tab (`/ff crafting` or `/ff professions`): counts from now on
  what you craft, how often and how many items it made, including extra items from
  multicraft. A bar above the list shows each crafting profession with its skill bar, known
  recipes and crafts in its tooltip; a click lists only its recipes. Filters for crafted, **never
  crafted** or all known recipes, profession and date; sort by name, most crafted or
  newest. The detail view shows first and last craft, the skill at the last craft and
  the skill-ups the recipe gave, in account mode the crafts per character, and plans
  crafts: the reagents for any number of crafts with the amount in your bags and where
  to get them, and the cost at merchants against the sale value of the result.
  Crafts appear in the search, also by their result or a reagent, and count among the
  new records of the overview.
- Item tooltips show how many of the item you crafted.
- Errands: **To the errands** in the professions tab adds planned crafts to a list per
  character, and a bag button in the items and recipes tabs adds any item you can craft,
  buy, gather or loot with an amount (a learned recipe its result, an unlearned one the
  recipe itself). The errands are shown in a small window that can be moved and resized
  at its lower right corner, and locked against both, like the abilities window
  (`/ff errands` or **Show errands** on the options page **Errands** open and close it). Each
  errand is a tree of what it takes: the stock in bags and bank, the crafts left,
  reagents you craft yourself down to their own reagents, and for the rest the cheapest
  merchant with the price, a gathering place or the creatures that drop it, listed below
  the item with their drop chance and opening the bestiary on a click. Stock counts once
  for all errands; the window adds up merchant prices and updates with your bags. Items
  with reagents or creatures carry an arrow left of their icon: a click folds them in or
  out, Ctrl-click opens them in the Fieldbook (also when it is closed), two small
  buttons below the top line fold all; what is folded in stays so per character, also
  after a reload, and new errands start folded out. The big button in the title
  minimizes the window to its title like the quest tracker. A click on another entry
  opens it. Like the quest tracker, the window has the sections **Quests** and **Own
  errands**, which fold on a click. A right-click on an errand, a quest or a group opens
  a menu to hide or show it, to move an errand of no quest into a group of your own (or
  a new one you name, saying what it is for; equal items in a group add up), to rename
  or dissolve a group, and to remove it after a question, which the option **Ask before
  removing an errand** turns off. A gear in the title filters the window like the quest
  log: done and hidden errands, quests, own groups and errands without a group, and how
  an open errand is obtained; the top line counts what the filter hides.
- Errands options on their own page **Errands**: add the errands of accepted quests by
  themselves, show only quests the quest log tracks, ask before removing, hide the
  window in combat, or keep it shown but let clicks go through it in combat.
- The errands window fits its height to its content. After you resize it yourself it
  keeps fitting within your size, or with **Fit a size of your own to the content** off
  keeps your size; **Automatic size** on the options page lets the content decide again.
- The Fieldbook window has an opaque background: windows below it, such as the errands
  or the abilities window, the chat and nameplates no longer shine through its pages.
- The abilities window and the errands share one movable window type. A new options
  page **Windows** sets the background opacity and turns the border on or off, for each
  of the two windows on its own; covered by a new test.
- Quests: an objective that names a recorded recipe or the item it makes opens that
  recipe; a learned recipe wins over one only seen. A bag button adds what the quest
  needs to the errands: its needed items, the result of a known recipe it names, or
  an unknown recipe to learn, shown with where it is learned and its recipe item. An
  item never seen is added by its name and becomes a normal errand once it is
  recorded; quest objectives now remember whether they ask for an item. The errands
  of a quest are grouped below it, can be hidden or removed together, leave the list
  when the quest is turned in or abandoned, and adding the quest again asks first.
  Every recipe a profession window lists is remembered for the account, so a quest
  not handed in yet takes the unlearned recipe it names as objective, also when it is
  accepted later or the window was another character's.
- Recording: the new category **Professions** switches the counting of crafts on or
  off; crafts are part of the data sets for export, import, reset and thinning out.
- Tabs: resources, fishing, recipes and professions form the new group **Crafting**;
  **Finds** keeps items and the collection. Tabs and group titles are slightly lower,
  so all of them still fit the smallest window.
- Help, guides and README describe the professions tab and the errands; covered by new
  tests.

## v1.60.1-0.5.5

- New addon icon: a magnifying glass with a paw print over a catalogue page and a
  potion, drawn to stay readable at small sizes. It shows in the addon list, the
  addon compartment and on the minimap button; the Fieldbook window uses the same
  motif as its round portrait.
- Tooltips of books, pages and readable items show whether the writing is already
  in your library: "In your library" once it is fully recorded, "Read, partially
  recorded" while pages are missing. The line follows "Show records in tooltip".
- Library: **Copy and mark** in the detail view opens the text of a writing in a
  window to copy it whole or in parts with Ctrl+C. A highlighter marks the selected
  passage in red, green, blue or violet; marked passages show in their ink on the
  parchment and in the status line, **Marked passages** lists them to copy, and
  **Remove marking** takes marks off again. Marks follow their words when a page is
  recorded again. A **?** button in the window explains copying and marking.
  Covered by new tests; help and guides describe it.
- Encounters: right-clicking a player in the list opens the game's player menu, as
  for a name in chat (whisper, invite, add as friend, ignore, ...).
- Confirmations, the export and import window and the period picker open above the
  Fieldbook window instead of behind it.
- Export no longer fails with "integer overflow" when a record holds a whole number
  beyond 32 bits, such as the checksum of a book. Covered by a new test.
- Documentation: the screenshots are numbered PNG files now, and the README, the
  guides and the CurseForge description point to them. Pictures that no longer exist
  were taken out of the guides.

## v1.60.1-0.5.4

- Abilities window: `/ff target` (and the options button, now **Show target window**)
  keeps the window open without a target until it is closed again with a right-click
  or the same command. This state is saved and survives a reload or relog.
- Abilities window: a lock in the bottom right corner fixes its place, so it can no
  longer be dragged by accident; clicking it again frees it. The lock is saved.
- Encounters: buffs from players who only pass by now count. Their caster is read
  from the aura itself, so it no longer needs to be your target, mouseover, group
  member or nameplate.
- Bestiary detail: **Forget** no longer overlaps **Set goal**. It stays in the bottom
  row while the window is wide enough and moves to a row above the record buttons
  when it is not.

## v1.60.1-0.5.3

- Zone filters show every zone by default, so a list no longer looks empty on another
  character or in a zone without records. **Current zone** stays a choice in the
  zone filter, and the new option **Zone filters follow the current zone** (Display)
  brings back following the zone you are in.
- An empty list says why: it names the followed zone, or points to the reset button
  when filters hide every entry.
- The hint "The Fieldbook can be opened with /ff." under the settings buttons was
  removed to make room; the button's tooltip still names `/ff`.
- Overview tiles show new entries as a short "+N" beside the total, so it no longer
  overlaps the total or gets cut off. Hovering a tile names today's new entries; the
  goals tile's tooltip now also counts the reached goals.
- Character mode no longer reads any account data. Recipes get a store per character
  (`ForeverFieldbookCharRecipesDB`); on the first load it takes over only the recipes
  this character learned. Recipe items of other characters no longer add "seen"
  recipes, and finding a duel partner by name uses only the active mode's encounters.
  Resetting recipes in account mode keeps the character's learned state.
- Recipes name their source: **Trainer** for recipes learned at a trainer, otherwise the
  recipe item with its origin (merchant, loot, quest) or "Unknown source". The list
  shows it below the name; the detail view adds a **Source** group with the recipe item
  and the merchants, creatures and quests it comes from.
- Resetting, thinning out or replacing data by import now reads bags, equipment, an
  open bank and the quest log again right away, instead of only after the next bag
  or quest event or a `/reload`.
- Help, the interface and options documentation and the tests describe the new zone
  filter default; the data and tab documentation and the tests cover the recipe store
  per character and the recipe sources; the overview help names the tile tooltips.

## v1.60.1-0.5.2

- Notes are saved only with **Save**. Typing, setting or removing a place and unlinking
  a record no longer store anything in the background, and **New note**, **Add note**
  in a detail view and `/ff note` without a text open an unsaved note that is created
  only when it is saved. Leaving a note with unsaved changes (another note, a new
  note, another tab, **Back** or closing the window) asks whether to **Save**,
  **Discard** or **Cancel**; the editor marks unsaved changes, and **Save** is only
  active when there is something to save.
- **Save note in** works for every note, not only before it exists: saving a note in
  the other data mode moves it there, keeping its creation date, and the view follows.
  The selector and its label now sit centered on the row of the tags field, flush
  with the right edge of the title.
- The help texts of the notes tab describe the new saving.
- Unreleased changes are collected under `## Unreleased` without a version until the
  release; the release fails with a hint to rename that heading when it has no
  heading of its own tag.
- Added the CurseForge project description in English and German under `docs/`.

## v1.60.1-0.5.0 - v1.60.1-0.5.1

- A **?** button in the title bar, beside the close button, opens the in-game help. A
  topic list leads to a help page for every tab and for the window, lists and filters,
  search prefixes, detail views, the map, the abilities window, commands and the
  settings and data. Each page explains every action of its part: what a click,
  right-click, shift-click or button does. The help starts with the topic of the open
  tab and follows when you change tabs.
- Recording can be chosen per category: the new options page **Recording** turns the
  bestiary, items, quests, fishing, resources, encounters and library on or off on
  their own. A category that is off records nothing new and keeps its data. Without
  the bestiary no rare creatures are reported, without the library no pages are
  turned automatically, and without encounters nothing about other players (whispers,
  emotes, trades, duels, groups, buffs) is kept. **Pause recording** on the main
  options page, or `/ff pause`, stops every recording, also of the chronicle, recipes
  and collection, and a reminder appears at login while it is paused.
- Added goals: **Set goal** in the detail view of a creature, item, recipe, quest,
  fishing or gathering place marks the record with a star in its list. A new goals
  tile on the overview counts the open goals, names the newest one with its progress
  (such as "1 drop missing" or the best drop chance) and lists them in its tooltip;
  a click opens the new goals tab (`/ff goals`), which lists all goals, open ones
  first. The tabs are slightly lower so that all of them still fit the smallest window. Items are reached once
  they are in your bags or bank, creatures by a kill after the goal was set once no
  goal item they drop is missing, recipes when learned and quests when completed;
  fishing and gathering places stay as bookmarks. Rare creatures show when they are
  due again. Reaching a goal is announced in chat, and **Remove reached goals** clears
  them. Goals belong to the active data mode and are a data set of their own on the
  options page **Data**.
- Added a chronicle tab (`/ff chronicle`): a diary of what happened day by day, grouped
  by month. New creatures, rare creatures, items, recipes, writings, fishing and
  gathering places, players met, notes and accepted and completed quests come from the
  dates already recorded, so it also covers the time before this version. Level ups,
  deaths with the creature that hit you most, discovered areas, new flight paths and the
  binding of the hearthstone are recorded from this version on. Entries open their
  record or show their place on the map, and a filter chooses the kinds of events.
- New options page **Data**: every data set (notes, bestiary, library, items, quests,
  recipes, fishing, resources, encounters, chronicle, collection) can be exported as a
  compact text, reset on its own, or thinned out with "Delete older...", which deletes
  entries whose last activity lies more than a chosen number of days back and shows
  beforehand how many that are. The page chooses whether it works on the account or
  the character data, without changing the mode the Fieldbook shows, and resets and
  deletions can include the other mode on request. "Import..." reads an export back and asks which sets to
  take and whether to merge them (newer entries win, notes get new ids, duplicates are
  skipped) or replace the existing ones. Exports are compressed where the client
  offers `C_EncodingUtil`. The game cannot reach the clipboard or files, so exports
  appear as selected text for Ctrl+C and imports are pasted with Ctrl+V. The reset
  buttons for the bestiary, the library and all data left the main options page,
  which now has a **Manage data** button.
- The main options page is grouped into **Display**, **Recording**, **Map** and
  **Data**, with the buttons beside the options they belong to. Debug mode, timing and
  "Show IDs" moved to their own options page **Debug**.
- The language of the addon can be chosen in the options: the client language
  (default), English or German. Changing it asks to reload the interface. Names of
  creatures, items and zones keep coming from the client, and emotes and spell texts
  are recognized only in the client language: a German client no longer also checks
  them against the English texts.
- NPCs remember their services when their window opens: flight master, trainer, banker,
  stable master, auctioneer, merchants who repair, and innkeepers when you bind your
  hearthstone. The bestiary shows them, has a **Service** filter, and the overview lists
  the services of a place.
- Rare creatures keep their last five sightings. The bestiary tells how long ago one was
  seen and about how often it appears, can be sorted by the last sighting, and the
  overview lists the rare creatures of a place. Seeing a rare creature is reported in the
  chat with a warning sound; the option "Report rare creatures" turns this off.
- Notes: shift-clicking an item, quest or spell adds its link to the text, and the linked
  entries are listed below it. **Set place** keeps the player's position with a note,
  `/ff note <text>` writes a note at the current position, and notes with a place are
  shown as pins on the world map (option "Show notes on the world map"). Notes can be
  grouped by zone. A new note can be written into the account data or the character
  data with **Save note in** in the editor; the view follows the choice so the note is
  visible at once. Existing notes keep the mode they were created in.
- Lists have a **Date** filter: today, yesterday, the last 7 or 30 days, or a period
  typed into a dialog. It looks at the first record or, by choice, at the last activity,
  and is saved per list like the other filters.
- Every search box and the search tab understand the prefixes `item:`, `mob:`, `zone:`
  and `tag:` and find records by their connections, for example the items a creature
  drops or everything recorded in a zone. Values with spaces go in quotes.
- Zone filters of the bestiary, quests, writings, fishing and gathering follow the zone
  you are in, until you choose zones in their menu yourself.
- A button between the **Filter** and **Group by** dropdowns resets filters and grouping
  of a list at once, and the **Group by** dropdown has its own reset button. Resetting
  keeps the sort order and lets zone filters follow your zone again.
- Tabs with many entries are much faster: map names, item icons and classes,
  creature types, quest states, sorted lists, item rows and chronicle events are kept
  instead of being read again for every record on each rebuild. The date and zone
  filters no longer ask the client for the time or the zone per record, and the open
  tab waits a second after changing records before it rebuilds.
- Scrolling is smooth again: lists draw only the rows that show another entry, and
  creature portraits are drawn one per frame once a list rests, and loaded only for
  rows that are still shown. Hidden rows keep their portraits, so returning to the
  overview or the bestiary draws none of them again. With `/ff timing` or the
  option "Timing", opening a tab and drawing portraits report how long they took.
  Their display ids are saved, so later sessions load no models for them. The bestiary
  no longer loads the model of the shown creature again whenever records change, and
  the numbers of new entries beside the tabs are counted once per change of records.
- The notes list uses the filter bar of the other lists: filter by tags and date, and
  group from the same menu.
- The Fieldbook window is now at least 980 x 600 in size, so the new tab has room.
- Extended the tests to the chronicle, NPC services, rare creatures, the new note
  features, search prefixes, date filters and date input, and export, import and
  thinning out of the data, and documented them in the README.
- Removed the English translation table: keys are the English source strings, so English
  clients show them directly. The German table is grouped by area and sorted
  alphabetically, the last symbolic keys became English sentences, an unused string was
  dropped, and a test checks that every literal key in the sources has a translation.
- The client texts the addon recognizes (the emote of a fleeing creature, emotes that
  address you, the effects in spell descriptions) moved from the source code into the
  locale files; `Locales/enUS.lua` now holds only the English patterns. A new language
  needs a locale file and its entry in the language list of `Core/Localization.lua`.
- The full documentation moved from the README into `docs/`, in English and German, with
  pages for getting started, the interface, every tab, recording, options, data and a
  reference of commands and search prefixes. The README is now a short overview with
  screenshots. The addon is published under the BSD 3-Clause license.
- Releases are now published automatically: pushing a version tag runs the tests and
  builds the addon zip, which appears as a GitHub Release and on CurseForge, with the
  changelog section of that version as release notes. Alpha and beta tags become alpha
  and beta files. The tests and a formatting check also run on every push.
- Fixed the quests that reward an item, and the items a quest asks for, being listed in
  an order that could change between sessions and clients; they are now sorted by id,
  so a goal also always names the same quest.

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
