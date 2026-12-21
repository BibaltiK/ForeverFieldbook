# Kapitel 7: Nachschlagewerk

**Kapitel 7 von 7** · [← Zurück: Kapitel 6](data.md) · [Inhaltsverzeichnis](index.md)

Die vorherigen Kapitel erklären die Arbeit im Feldbuch. Dieses letzte Kapitel sammelt
Befehle, Tastenkürzel, Fehlersuche und Hinweise zur Entwicklung.

## Chatbefehle

`/fieldbook` ist ein Alias von `/ff`. Befehle werden ohne Groß-/Kleinschreibung
verstanden.

| Befehl | Wirkung |
| --- | --- |
| `/ff` | Feldbuch ein- oder ausblenden. |
| `/ff dashboard` | Übersicht öffnen. |
| `/ff search` | Suche öffnen. |
| `/ff goals` | Tab „Ziele" öffnen. |
| `/ff notes` | Tab „Notizen" öffnen. |
| `/ff collection` | Tab „Sammlung" öffnen. |
| `/ff bestiary` | Tab „Bestiarium" öffnen. |
| `/ff books` | Tab „Bibliothek" öffnen. |
| `/ff lore` | Tab „Überlieferung" öffnen. |
| `/ff items` | Tab „Gegenstände" öffnen (`/ff compendium` funktioniert ebenfalls). |
| `/ff quests` | Tab „Quests" öffnen. |
| `/ff recipes` | Tab „Rezepte" öffnen. |
| `/ff crafting` | Tab „Berufe" öffnen (`/ff professions` funktioniert ebenfalls). |
| `/ff fishing` | Tab „Angeln" öffnen. |
| `/ff resources` | Tab „Rohstoffe" öffnen (`/ff gathering` funktioniert ebenfalls). |
| `/ff encounters` | Tab „Begegnungen" öffnen. |
| `/ff instances` | Tab „Instanzen" öffnen. |
| `/ff chronicle` | Chronik öffnen. |
| `/ff note <Text>` | Notiz an der aktuellen Position schreiben; ohne Text eine neue Notiz öffnen. |
| `/ff target` | Fähigkeitenfenster auch ohne Ziel offen halten oder wieder schließen. |
| `/ff errands` | Besorgungen öffnen oder schließen. |
| `/ff pause` | Gesamte Erfassung pausieren oder fortsetzen. |
| `/ff settings` | Optionen öffnen. |
| `/ff debug` | Debugmodus umschalten (Entwickler). |
| `/ff timing` | Zeitmessung umschalten (Entwickler). |

Das Feldbuch kann auch über die Minimap-Schaltfläche oder das Addon-Symbol geöffnet
werden.

## Maus und Tastatur

| Eingabe | Wirkung |
| --- | --- |
| **Linksklick** auf die Minimap-Schaltfläche | Feldbuch öffnen oder schließen. |
| **Rechtsklick** auf die Minimap-Schaltfläche | Optionen öffnen. |
| **Ziehen** der Minimap-Schaltfläche | Sie am Rand der Minimap verschieben. |
| **Escape** | Feldbuch schließen; in einem Suchfeld die Suche leeren. |
| **Strg+C** | Markierten Exporttext kopieren, oder den Text in **Kopieren & markieren** der Bibliothek. |
| **Strg+V** | Export im Importdialog einfügen. |
| **Enter** / **Escape** im Zeitraumdialog | Zeitraum des Datumsfilters übernehmen oder abbrechen. |
| **Shift-Klick** | Gegenstands-, Quest- oder Zauberlink in eine fokussierte Notiz einfügen. |
| **Shift-Klick** auf eine Listenzeile mit Gegenstand, Zauber oder Quest, oder auf das große Symbol eines Gegenstands oder Sammlungseintrags | Ihren Link in den Chat einfügen; öffnet die Chateingabe, falls keine offen ist. |
| **Rechtsklick** auf einen Ort oder eine Listenzeile mit Ort | Waypoint setzen. |
| **Klick** auf eine Feldbuch-Markierung der Weltkarte | Waypoint setzen. |
| **Rechtsklick** auf einen Spieler in den Begegnungen | Spielermenü des Spiels öffnen. |
| **- / +** | Alle Gruppen einer Liste ein- oder ausklappen. |
| **Zurück** | Zum zuvor geöffneten Eintrag zurückkehren. |
| **Strg-Klick** auf einen Gegenstand in den Besorgungen | Ihn im Feldbuch öffnen. |
| **Rechtsklick** auf eine Besorgung, Quest oder Gruppe in den Besorgungen | Ihr Menü öffnen: verfolgen, nicht mehr verfolgen, ausblenden, anzeigen, in Gruppe verschieben, umbenennen, auflösen, entfernen. |
| **Rechtsklick** auf das Fähigkeitenfenster | Es schließen, wenn `/ff target` es offen hält. |

## Fehlersuche

- **Es wird nichts erfasst.** Prüfe **Erfassung pausieren** und die neun Schalter auf
  der Seite [Erfassung](recording.md#kategorien). Bei pausierter Erfassung erscheint
  beim Login eine Erinnerung.
- **Kills fehlen.** Ein Kadaver zählt pro Sitzung einmal, und Kills mit vom Client
  verborgenen GUIDs werden übersprungen.
- **Fähigkeiten wirken unvollständig.** Der Client verbirgt Zauber und Auren im Kampf;
  schadende und heilende Zauber setzen den eigenen Schadensmesser voraus. Kurze
  Effekte ohne Schaden erscheinen nur in der Zauberanzahl. Siehe
  [Fähigkeiten](tabs.md#fähigkeiten).
- **Seltene Kreaturen werden nicht gemeldet.** Bestiarium-Kategorie und **Seltene
  Gegner melden** müssen aktiv sein; pro Kreatur wird höchstens alle zehn Minuten
  gemeldet.
- **Bibliotheksseiten blättern nicht automatisch um.** **Beim Öffnen alle Seiten
  erfassen** muss aktiv sein, und das Umblättern pausiert, solange das Buchfenster von
  DialogueUI offen ist.
- **Ein Eintrag ist nach einem Moduswechsel verschwunden.** Konto- und Charaktermodus
  zeigen verschiedene Ansichten; gelöscht wird nichts. Prüfe den Schalter auf der
  Hauptseite der Optionen.
- **Die Sprache hat sich nicht geändert.** Die Wahl erfordert ein Neuladen des
  Interface. Clienttexte wie Emotes und Zauberbeschreibungen werden nur in der
  Clientsprache erkannt.
- **Kein Waypoint-Pfeil.** **TomTom-Pfeil verwenden** ist nur bei installiertem TomTom
  verfügbar; sonst wird die normale Kartenmarkierung verwendet.
- **Keine Koordinaten im Dungeon.** Der Client gibt keine Dungeonpositionen heraus,
  daher werden dort keine Ortsmarkierungen gespeichert.
- **Auf Karte zeigen zeigt nur einen Teil der Orte.** Markierungen erscheinen nur auf
  der Karte ihrer Zone; wechsle die offene Weltkarte in eine andere Zone, um deren
  Orte zu sehen. Kontinent- und Weltkarte zeigen keine.
- **Text zu klein oder zu groß.** Nutze die Seite [Schriftgrößen](options.md#schriftgrößen);
  Bücher und Notizen erlauben einen größeren Versatz als andere Gruppen.
- **Eine Notiz hat ihre Änderungen verloren.** Notizen werden nur mit **Speichern**
  übernommen; beim Verlassen einer Notiz mit ungespeicherten Änderungen fragt das
  Feldbuch nach.
- **Das Besorgungsfenster ist weg.** `/ff errands` oder **Besorgungen zeigen** auf der
  Seite [Besorgungen](options.md#besorgungen) öffnet es wieder. Prüfe **Im Kampf
  ausblenden** und den Filter hinter dem Zahnrad im Titel, der erledigte, ausgeblendete
  oder bestimmte Arten von Besorgungen verbergen kann.
- **Das Fähigkeitenfenster lässt sich nicht verschieben.** Das Schloss unten rechts ist
  geschlossen; ein Klick darauf gibt das Fenster frei.

## Lokalisierung

Englische Quelltexte dienen als Schlüssel, daher benötigen englische Clients keine
Übersetzungstabelle. `Locales/deDE.lua` liefert Deutsch, nach Bereichen gruppiert und
alphabetisch sortiert; ein Test prüft, ob jeder literale Schlüssel `L["..."]` im Quellcode
übersetzt ist.

Die Addonsprache wird in den Optionen gewählt: Clientsprache (Voreinstellung),
Englisch oder Deutsch. Die Wahl liegt in `ForeverFieldbookDB.options.language` und wird
bei `ADDON_LOADED` gelesen, bevor ein Fenster gebaut wird; ein Wechsel verlangt daher
ein Neuladen. Modultitel sind englische Schlüssel und werden erst beim Anzeigen
übersetzt.

Clienttexte, die das Addon erkennen muss — das Flucht-Emote, dich ansprechende Emotes
und Zaubereffekte — sind Muster in `ns.LocalePatterns.<locale>` und stehen ebenfalls in
den Locale-Dateien. `Locales/enUS.lua` enthält nur die englischen Muster. Unabhängig
von der Anzeigesprache werden nur die Muster der Clientsprache zu `ns.Patterns`; Clients
ohne eigene Muster nutzen die englischen. Eine neue Sprache braucht eine Locale-Datei
und ihren Eintrag in `ns.languages` / `ns.languageNames` in `Core/Localization.lua`.
Gegenstands-, Kreatur- und Zonennamen kommen immer vom Client.

## Hinweise zur Entwicklung

- Zielclients sind WoW Forever `1.60.1` (Interface `16001`) und Retail `12.1.7`
  (Interface `120107`), beide mit Lua 5.1 und der Mainline-API.
- Clientunterschiede werden nur in `Core/Compat.lua` behandelt und über die jeweilige
  API erkannt, nicht über die Clientversion. Moderne `C_*`-Namespaces werden genutzt,
  geheime Werte vor der Verwendung in Bedingungen abgesichert und das eingeschränkte
  Kampflog nie abgefragt.
- `stylua .` formatiert die Quellen, `stylua --check .` prüft sie.
- `lua tests/run.lua` (Lua 5.1; `luajit` geht ebenso) führt die Unit-Tests mit einem
  WoW-API-Mock aus, der die vollständige TOC lädt und die UI-Pfade testet.
  `python -m unittest discover -s tests -p "release_notes_test.py"` testet das Skript
  für die Release Notes. Beide laufen zusammen mit `stylua --check .` bei jedem Push
  auf `master`.
- Ladereihenfolge: Bootstrap → Locales → Localization → Core → Shared → Services →
  UI-Grundlagen und Widgets → Modules → Hilfe, Feldbuchfenster, Tooltips und kleine
  Fenster → Options.

```
Core/      Bootstrap, Localization, Util, Compat, Events, Announce, Database
Shared/    Constants, Cache, Grouping, Codec
Services/  Search, Notes, Collection, Bestiary, Abilities, NpcServices, Books,
           BookOrigins, BookMarks, Items, Loot, Vendor, Mail, Inventory, Quests,
           QuestItems, Recipes, Crafting, Errands, Overview, Chronicle, Goals,
           DataSets, Backup, …
Modules/   Notes/, Collection/, Bestiary/, Books/, Compendium/, Recipes/, Crafting/,
           Quests/, Fishing/, Gathering/, Encounters/, Chronicle/, Dashboard, Goals,
           Search, Toolbar
UI/        Theme, Book, Help, HelpTopics, Minimap, MapPins, MapCrops, Portraits,
           TargetInfo, Errands, Unit/Item/Book/ObjectTooltip, Widgets/
Options/   Einstellungsfenster, Schriftgrößen, Fenster, Besorgungen, Erfassung,
           Daten, Debug
Locales/   enUS (nur Muster), deDE
tests/     Runner, Mocks, Specs, Test der Release Notes
```

Releases entstehen aus Tags über `.github/workflows/release.yml`; die Benennung der
Tags und die Regeln für das Changelog beschreibt `AGENTS.md`.

---

[← Kapitel 6: Daten und Sicherungen](data.md) · [Inhaltsverzeichnis](index.md)
