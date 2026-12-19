# Chapter 1: Getting started

**Chapter 1 of 7** · [Table of contents](index.md) · [Next: Chapter 2 →](interface.md)

## What the Fieldbook is

Forever Fieldbook is a personal journal inside the game. It keeps notes, tracks what
you own, and records the creatures, items, quests, writings, recipes, fishing spots,
gathering places and players you come across. It also lets you mark records as goals
and shows a chronicle of the things you did.

The same package runs on **WoW Forever** (build `1.60.1`, Interface `16001`) and
**Retail** (build `12.1.7`, Interface `120107`). Each client keeps its own records.
There are no libraries to install and no external services involved.

## Installation

1. Copy the `ForeverFieldbook` folder into `Interface\AddOns\` of your WoW installation.
2. Start the client and enable **Forever Fieldbook** in the addon list.
3. Open the window with `/ff` (or `/fieldbook`), the button at the minimap, the addon
   compartment icon, or the **Open Forever Fieldbook** button in the options. A
   right-click on the minimap button opens the options, and dragging it moves it
   around the minimap.

![Overview](../../Artwork/Screen/01_Overview.png)

## First tour

The window opens on the **Overview**. It shows how many creatures, items, quests,
recipes and documents are recorded, how many of them are new today, the open quests,
creatures, resources, fishing places and merchants of your current place, and the
latest entries of all tabs. A menu lets you switch to any other place with records;
once they lie on more than one continent, it lists them in one submenu per continent.

Clicking a tile opens its tab. If something was added today, the tab opens with the
newest entries first until you open the tab in some other way. Hovering a tile names
today's new entries; the goals tile lists your open goals. Clicking any other entry
opens its detail view; a resource opens the gathering place where you gathered it most,
showing only that resource; opening the tab or the place any other way shows everything. **Back** returns to the entry that was open before.

The tabs on the left are grouped by topic. A green number beside a tab tells you how
many entries were added since you last opened it in this session.

## Account mode and character mode

The data mode is a **visibility switch**, not two separate accounts:

- Every observation — a sighting, kill, loot, vendor stock, gathering find, quest
  reward or library page — is written to the account data and the character data at
  the same time.
- **Character mode** is the default for every new character. It shows only what the
  current character found, killed, saw or looted.
- **Account** shows everything all characters of the account have found.
- Notes and tracked collection items are written to whichever mode is active when you
  create them. When you create a note in the [notes editor](tabs.md#notes), **Save note
  in** lets you choose account mode or character mode instead; the view then switches to
  that mode so the new note is visible at once. Account notes are shared with all
  characters, character notes stay with this one.
- Switching modes never deletes or changes data. Switching back shows the same
  records again.

The mode is set with **Character mode** on the main [options](options.md) page. The
[Data](data.md) page has its own mode selector for exports, resets and deletions; that
selector does not change what the Fieldbook shows.

## Useful first commands

| Command | Action |
| --- | --- |
| `/ff` | Toggle the Fieldbook. |
| `/ff settings` | Open the options. |
| `/ff note <text>` | Save a note at your current position. |
| `/ff goals` | Open the goals tab. |
| `/ff pause` | Pause or resume all recording. |

The complete list is in the [reference](reference.md).

The basics are in place. Next come the tools that work the same way in every tab.

---

[Table of contents](index.md) · [Chapter 2: The interface →](interface.md)
