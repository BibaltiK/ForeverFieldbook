# Chapter 4: Recording

**Chapter 4 of 7** · [← Previous: Chapter 3](tabs.md) · [Table of contents](index.md) · [Next: Chapter 5 →](options.md)

The Fieldbook records in the background. Its recordings are split into categories so
you can keep the journal you want without collecting things you do not need. This
chapter follows the tabs and explains where their records come from.

## Pause everything

**Pause recording** on the main [options](options.md) page, or `/ff pause`, stops all
recording until it is switched back on. This includes the chronicle, recipes and
collection, which have no category switch of their own. A reminder appears at login
while recording is paused. Turning recording back on does not remove anything that
was already saved.

## Categories

The **Recording** options page switches these categories on or off independently:

| Category | What it records |
| --- | --- |
| Bestiary | Creatures you see, kill and loot, their abilities, merchants and services. Without it, rare creatures are not reported either. |
| Items | Items you loot, receive by mail, buy, carry or see at merchants, and the quests that need them. |
| Quests | Accepted and completed quests, their givers, objectives, rewards, texts and quest lines. |
| Fishing | Your catches and the places where you fished. |
| Resources | Herbs, ores and other resources you gather, and where. |
| Professions | What you craft, how often and how many items it made. |
| Encounters | Players you group, trade, whisper, duel, emote or exchange buffs with. Turning it off keeps no record of other players. |
| Instances | Your runs through dungeons and raids: boss fights, deaths, loot and money. |
| Library | Books, letters and plaques you read. Without it, no pages are turned automatically. |

A category that is off records nothing new but keeps everything already recorded.
The chronicle, recipes and newly acquired mounts and pets have no switch of their own;
only the global pause stops them. Notes, goals, tracked collection items and errands
are your own entries, not recordings: you can write and change them during a pause
as well.

Two main-page options refine recording: **Track nameplates** also records creatures
shown above their heads (more sightings, more memory), and **Capture all pages when
opening** reads every page of an opened book automatically.

## What is written automatically

- Kills are counted from your own `PARTY_KILL` events, which also covers mobs that
  drop nothing. A corpse counts once per session. Kills whose GUIDs the client hides
  as secret values are skipped.
- Loot is read from loot windows; merchant stock, mail and the contents of your bags,
  worn slots, bank and opened guild bank tabs feed the items tab.
- Creature places, services, rare sightings, npc merchants and the abilities of a
  target are recorded as described in [Tabs and their records](tabs.md).
- Quests are recorded when accepted and when a turn-in is confirmed; the chosen reward
  option comes from the reward dialogue. Currency and reputation rewards are skipped.
  Their texts come from the quest windows and the log. Quests completed before they were
  recorded are added after login, 20 per second and never in combat, without a date.
- Encounters count groups and direct interactions with players, not merely seeing
  them. Whisper and emote texts are never stored, only the player names.
- Instances record a run from entering to leaving a dungeon, raid or scenario, with
  the boss fights from the start and end of each encounter, deaths, the loot that
  reaches your bags inside (also rolls you won) and the money from loot windows.
- The chronicle takes its historic entries from the dates already kept by the other
  tabs. Level ups, deaths, discovered areas, new flight paths and hearthstone binds
  are recorded from this version on.

Every observation is written to both the account data and the character data. The
[data mode](getting-started.md#account-mode-and-character-mode) only decides which of
the two you see.

## What the client prevents

The addon respects modern secret and restricted values:

- The restricted combat log is never queried.
- Creature casts and auras are hidden by the client during combat. Cast counts come
  from live observation without spell names, auras are read when the fight ends, and
  damaging or healing spells come from the client's own damage meter, which has to be
  enabled. In dungeons the client can keep the meter hidden after the fight; those
  fights are read once it shows them again, for example after leaving the dungeon,
  unless the meter was reset before. As dungeons also hide the units themselves,
  creatures there come from the meter (every enemy with its name), from the end of a
  boss fight (its bosses, marked with the encounter) and from loot. Effects that do no damage and end early are only counted as casts.
- Secret unit GUIDs are not used in comparisons. Unit identity and item reads go
  through `Core/Compat.lua`, which guards secret values.
- Control effects on you almost always keep their spell and kind secret; then only
  the fact that the mob uses crowd control is recorded.
- Auras and chat that the client hides, for example during combat in instances, are
  missing.
- Dungeons have no map coordinates, so places there are not stored as pins.

What is recorded can be adjusted. Next come the options.

---

[← Chapter 3: Tabs and their records](tabs.md) · [Table of contents](index.md) ·
[Chapter 5: Options →](options.md)
