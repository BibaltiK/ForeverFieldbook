# Chapter 5: Options

**Chapter 5 of 7** · [← Previous: Chapter 4](recording.md) · [Table of contents](index.md) · [Next: Chapter 6 →](data.md)

The options are integrated into the Blizzard settings (`Settings` canvas category).
Open them with `/ff settings` or the **Open Forever Fieldbook** / options button.
Hovering an option shows an explanation as a tooltip. This is where you decide what is
shown and recorded.

![Main options page](../../Artwork/Screen/Settings.jpg)

## Main page

### Display

- **Show records in tooltip** — adds recorded kills, sightings and player encounters
  to the Blizzard unit tooltip.
- **Show abilities of the target** — shows the draggable abilities window for the
  targeted mob. **Show target window** keeps it open without a target, also after a
  reload, until you close it with a right-click or the button again; the same is done
  by `/ff target`. The lock in its bottom right corner fixes its place.
- **Report rare creatures** — reports a rare creature in chat with a warning sound
  and tells when it was last seen.
- **Zone filters follow the current zone** — lists with a zone filter first show only
  the zone you are in, until you choose zones yourself. Off by default: lists show
  every zone.

### Recording

- **Pause recording** — stops every recording, including chronicle, recipes and
  collection. The same is done by `/ff pause`.
- **Choose what is recorded** — opens the [Recording](recording.md#categories) page.
- **Track nameplates** — also records creatures shown above their heads.
- **Capture all pages when opening** — reads every page of an opened book; turning it
  off records only the pages you turn to.

### Map

- **Show notes on the world map** — shows notes with a stored place as pins.
- **Use the TomTom arrow** — sets Fieldbook waypoints in TomTom, whose arrow shows
  the way. Without TomTom, or when turned off, the game's own map pin is used. The
  option is disabled when TomTom is not installed.
- **Map pin size** — size of the Fieldbook pins on the world map, from 14 to 40
  pixels in steps of 2.

### Data

- **Character mode** — shows only what this character found, killed, saw or looted.
  Account data keeps being recorded in the background. Details are in
  [Getting started](getting-started.md#account-mode-and-character-mode).
- **Manage data** — opens the [Data](data.md) page for export, import, reset and
  thinning out.

### Language

Choose the **client language** (default), **English** or **German**. Missing
translations fall back to English. The language is read when the addon loads, so a
change asks to reload the interface. Item, creature and zone names always come from
the client; only the addon's own texts are translated.

### Buttons

**Open Forever Fieldbook** opens the journal, **Font sizes** its own page.

## Font sizes

![Font sizes](../../Artwork/Screen/Settings_Font_Size.jpg)

The **Font sizes** page adds points to the standard size, from -2 to +4. Books and
notes allow up to +8. Samples show the result immediately, and **Standard sizes**
resets all groups.

| Group | Applies to |
| --- | --- |
| Tabs | The tabs at the left edge of the Fieldbook. |
| Overview | All texts of the overview. |
| Lists | Entries of all lists, including those in detail views. |
| Detail views | Name, description and facts of the selected entry. |
| Books and notes | Pages of recorded writings and the text of your notes. |

## Recording

![Recording page](../../Artwork/Screen/Settings_Recording.jpg)

The **Recording** page lists the seven categories — bestiary, items, quests, fishing,
resources, encounters and library — with a check box and an explanation for each.
Turning a category off stops new records only; what was recorded stays. See
[Recording](recording.md#categories) for the details and consequences.

The **Debug** page is for developers; the console switches are listed under
[Slash commands](reference.md#slash-commands).

## Data

The **Data** page is described in [Data and backups](data.md). It lists all data sets
with counts and provides export, import, reset and "Delete older...". To back up or
clean up your records, continue with the next chapter.

---

[← Chapter 4: Recording](recording.md) · [Table of contents](index.md) ·
[Chapter 6: Data and backups →](data.md)
