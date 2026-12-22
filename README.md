# Forever Fieldbook

[English](#english) · [Deutsch](#deutsch)

## English

A dependency-free field journal for **WoW Forever** (Interface `16001`) and **Retail**
(Interface `120107`). Install it from [CurseForge](https://www.curseforge.com/projects/1877066)
or download the zip from the [GitHub Releases](https://github.com/BibaltiK/ForeverFieldbook/releases)
and copy the `ForeverFieldbook` folder into `Interface\AddOns\`. Enable it in the addon list
and open it with `/ff` or from the addon compartment.

### Highlights

- **Everything in one window** – an overview plus tabs for notes, collection, bestiary,
  items, quests, library, lore, recipes, professions, fishing, resources, encounters, goals,
  chronicle and search. A green number shows what is new since you last opened a tab.
- **Lists that work the way you think** – search prefixes such as `item:`, `mob:`,
  `zone:` and `tag:`, multi-choice filters, date filters, grouping and sorting, all
  remembered per tab.
- **A living world** – creatures with kills, loot, abilities and last sightings, rare
  creatures with a chat warning, NPC services, merchants, items with drop chances and
  sources, quests, recipes and writings.
- **The stories behind your quests** – quest texts kept after the log, quest lines,
  stories bundled from quests that name the same rare persons, places and groups, a
  register of names, and read-aloud with the optional Spoken addon.
- **Your own places** – notes with item links, stored positions and a choice of account
  or character scope, map pins, waypoints, fishing spots and gathering finds.
- **Goals and a chronicle** – star any record as a goal, follow its progress, and read a
  day-by-day diary of the things that happened.
- **You decide what is kept** – account or character view, per-category recording,
  global pause, and export/import/reset of every data set.

| ![Overview](Artwork/Screen/01_Overview.png) | ![Bestiary](Artwork/Screen/04_Bestiary.png) |
| --- | --- |
| ![Goals](Artwork/Screen/02_Goals.png) | ![Chronicle](Artwork/Screen/14_Chronicle.png) |
| ![Lore](Artwork/Screen/17_Lore.png) | ![Instances](Artwork/Screen/15_Instance.png) |
| ![Professions](Artwork/Screen/16_Professions.png) | ![Quests](Artwork/Screen/05_Quests.png) |

**Full documentation:** [English](docs/en/index.md) · [Deutsch](docs/de/index.md)

## Deutsch

Ein abhängigkeitsfreies Feldbuch für **WoW Forever** (Interface `16001`) und **Retail**
(Interface `120107`). Über [CurseForge](https://www.curseforge.com/projects/1877066)
installieren oder das Zip aus den [GitHub Releases](https://github.com/BibaltiK/ForeverFieldbook/releases)
laden und den Ordner `ForeverFieldbook` nach `Interface\AddOns\` kopieren. In der
Addon-Liste aktivieren und mit `/ff` oder über das Addon-Symbol öffnen.

### Highlights

- **Alles in einem Fenster** – eine Übersicht sowie Tabs für Notizen, Sammlung,
  Bestiarium, Gegenstände, Quests, Bibliothek, Überlieferung, Rezepte, Berufe, Angeln, Rohstoffe,
  Begegnungen, Instanzen, Ziele, Chronik und Suche. Eine grüne Zahl zeigt, was seit dem letzten
  Öffnen eines Tabs neu ist.
- **Listen, die mitdenken** – Suchpräfixe wie `item:`, `mob:`, `zone:` und `tag:`,
  Mehrfachfilter, Datumsfilter, Gruppierung und Sortierung, alles pro Tab gemerkt.
- **Eine lebendige Welt** – Kreaturen mit Kills, Beute, Fähigkeiten und letzter
  Sichtung, seltene Gegner mit Chat-Warnung, NPC-Dienste, Händler, Gegenstände mit
  Dropchancen und Quellen, Quests, Rezepte und Schriftstücke.
- **Die Geschichten hinter deinen Quests** – Questtexte, die über das Log hinaus bleiben,
  Questreihen, Handlungsstränge aus Quests, die dieselben seltenen Personen, Orte und
  Gruppen nennen, ein Namensregister und Vorlesen mit dem optionalen Addon Spoken.
- **Deine eigenen Orte** – Notizen mit Gegenstandslinks, gespeicherter Position und
  wählbarer Account- oder Charakterzuordnung, Kartenmarkierungen, Waypoints, Angelplätze
  und Funde.
- **Ziele und Chronik** – Einträge mit einem Stern als Ziel markieren, den Fortschritt
  verfolgen und ein Tagebuch der Ereignisse lesen.
- **Du entscheidest, was gespeichert wird** – Account- oder Charakteransicht,
  Erfassung pro Kategorie, globale Pause sowie Export/Import/Zurücksetzen jedes
  Datensatzes.

| ![Übersicht](Artwork/Screen/01_Overview.png) | ![Bestiarium](Artwork/Screen/04_Bestiary.png) |
| --- | --- |
| ![Ziele](Artwork/Screen/02_Goals.png) | ![Chronik](Artwork/Screen/14_Chronicle.png) |
| ![Überlieferung](Artwork/Screen/17_Lore.png) | ![Instanzen](Artwork/Screen/15_Instance.png) |
| ![Berufe](Artwork/Screen/16_Professions.png) | ![Quests](Artwork/Screen/05_Quests.png) |

**Vollständige Dokumentation:** [English](docs/en/index.md) · [Deutsch](docs/de/index.md)

## Third-party data · Daten Dritter

`Data/Storylines.lua` lists the storylines of the
[Warcraft Wiki](https://warcraft.wiki.gg/wiki/Category:Zone_storylines) as compiled by
[LoreForever](https://github.com/mliudev/LoreForever): quest ids, English names and
factions. It is licensed under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/);
the rest of the addon stays under the BSD 3-Clause License. With the optional addon
QuestieDB installed, the quests before a quest, missing titles and missing objectives are
read from it while the game runs; nothing of it is shipped or stored.

The load-on-demand addons `ForeverFieldbook_QuestTexts_enUS` and `ForeverFieldbook_QuestTexts_deDE`
hold quest texts shown until the game gives a quest's own text. They come first from
[Spoken](https://spoken.quest), recorded in WoW Forever in English and German, including
WoW Forever's own quests; then from [vmangos](https://github.com/vmangos/core) (GPL-2.0), as
[wow-forever-kb](https://github.com/gBlaku/wow-forever-kb) provides it; and last from
[AzerothCore](https://github.com/azerothcore/azerothcore-wotlk) (GPL-2.0). Parts still missing
in one language were translated for the Fieldbook from the other. The quest texts
themselves are © Blizzard Entertainment.

`Data/Storylines.lua` enthält die Handlungsstränge des
[Warcraft Wiki](https://warcraft.wiki.gg/wiki/Category:Zone_storylines), wie
[LoreForever](https://github.com/mliudev/LoreForever) sie zusammengestellt hat: Quest-IDs,
englische Namen und Fraktionen. Sie steht unter
[CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/); der Rest des Addons bleibt
unter der BSD-3-Clause-Lizenz. Ist das optionale Addon QuestieDB installiert, liest das
Feldbuch die vorherigen Quests einer Quest, fehlende Titel und fehlende Ziele während des
Spiels daraus; nichts davon wird mitgeliefert oder gespeichert.

Die bei Bedarf geladenen Addons `ForeverFieldbook_QuestTexts_enUS` und
`ForeverFieldbook_QuestTexts_deDE` enthalten Questtexte, die angezeigt werden, bis das Spiel den
eigenen Text einer Quest liefert. Sie stammen zuerst aus [Spoken](https://spoken.quest),
aufgezeichnet in WoW Forever auf Englisch und Deutsch, einschließlich der eigenen Quests von
WoW Forever; dann aus [vmangos](https://github.com/vmangos/core) (GPL-2.0), wie
[wow-forever-kb](https://github.com/gBlaku/wow-forever-kb) es bereitstellt; zuletzt aus
[AzerothCore](https://github.com/azerothcore/azerothcore-wotlk) (GPL-2.0). Teile, die in einer
Sprache noch fehlten, wurden für das Feldbuch aus der anderen übersetzt.
Die Questtexte selbst sind © Blizzard Entertainment.
