# Kapitel 6: Daten und Sicherungen

**Kapitel 6 von 7** · [← Zurück: Kapitel 5](options.md) · [Inhaltsverzeichnis](index.md) · [Weiter: Kapitel 7 →](reference.md)

Das Feldbuch speichert alle Aufzeichnungen in SavedVariables. Da das Spiel weder auf
Dateien noch auf die Zwischenablage zugreifen kann, nutzen Export und Import einen
Textdialog. Hier erfährst du, wie du die Daten sicherst, zusammenführst und
aufräumst.

## Datensätze

Die Optionsseite **Daten** listet jeden Datensatz mit seiner aktuellen Zahl:

Notizen, Bestiarium, Bibliothek, Gegenstände, Quests, Questtexte, Rezepte, Angeln,
Rohstoffe, Berufe, Begegnungen, Instanzen, Chronik, Ziele und Sammlung.

Questtexte gibt es nur einmal für den Account; beide Modi zeigen und leeren daher dieselben
Questtexte.

Die Handlungsstränge der Überlieferung sind kein Datensatz: Sie werden aus diesen
Einträgen immer neu berechnet. Nur deine Korrekturen werden gespeichert, zusammen mit den
Optionen; **Korrigieren …** in einem Strang nimmt sie zurück.

Oben auf der Seite wählst du, ob sich Operationen auf die **Accountdaten** oder die
**Charakterdaten** beziehen. Das ist unabhängig vom
[Datenmodus](getting-started.md#account-modus-und-charakter-modus), den das Feldbuch
anzeigt. Zurücksetzen und Löschen können auf Wunsch auch den anderen Modus umfassen.

## Export

Jede Zeile hat eine Schaltfläche **Exportieren**, **Alles exportieren** exportiert
alle Datensätze. Der Export erscheint als markierter Text in einem Dialog, den du mit
**Strg+C** kopieren kannst.

Eine Exportzeichenkette beginnt mit `FFB1:`, darauf folgt `Z:`, wenn sie mit
`C_EncodingUtil` komprimiert wurde, oder `B:` für Klartext, und dann Base64. Der
Inhalt wird von `Shared/Codec.lua` in einem Format mit Längenangaben geschrieben und
ohne Codeausführung gelesen: `{ v, addon, at, mode, sets }`, mit den Tabellen jedes
Datensatzes aus `Services/DataSets.lua`.

## Import

**Importieren …** öffnet einen Dialog, in den du den Export mit **Strg+V** einfügen und
prüfen kannst. Er zeigt, wann und mit welcher Addonversion der Export entstand. Danach
wählst du die Datensätze und wie sie zusammengeführt werden:

- **Zusammenführen** — neue Einträge werden ergänzt, neuere Einträge gewinnen, Notizen
  erhalten neue IDs, Duplikate werden übersprungen.
- **Ersetzen** — die gewählten Datensätze werden ersetzt; das fragt vorher nach einer
  Bestätigung.

## Ältere löschen …

**Ältere löschen …** fragt nach einer Anzahl von Tagen und zeigt vorher, wie viele
Einträge gelöscht würden. Es entfernt Einträge, deren letzte Aktivität länger als die
gewählte Zahl von Tagen zurückliegt. Einträge ohne Datum bleiben. Die Aktion kann auf
Wunsch auch den anderen Datenmodus umfassen.

## Zurücksetzen

Jede Zeile hat eine Schaltfläche **Zurücksetzen**, die diesen Datensatz nach einer
Bestätigung leert. Sie wirkt auf die oben auf der Seite gewählten Daten, mit **Auch im
anderen Modus** auf beide, und verändert die Optionen nicht.

**Alle Daten zurücksetzen** leert nach einer Bestätigung auf dieselbe Weise alle
Datensätze: die oben auf der Seite gewählten Daten, mit **Auch im anderen Modus**
beide. Optionen, Schriftgrößen, Fensterpositionen, Filter und der Datenmodus bleiben
erhalten. Exportiere vorher, was du behalten willst.

Danach liest das Feldbuch Taschen, Ausrüstung, eine offene Bank und das Questlog sofort
neu ein, sodass dein Besitz gleich wieder erscheint.

Die Besorgungen sind kein Datensatz: Sie gehören zum Charakter, werden nicht exportiert
und bleiben bei jedem Zurücksetzen erhalten. Entferne sie in ihrem Fenster.

## SavedVariables und Migration

Das Addon verwendet diese SavedVariables:

| Variable | Geltung | Inhalt |
| --- | --- | --- |
| `ForeverFieldbookDB` | Konto | Optionen, Filter, Schriftgrößen, deine Korrekturen der Handlungsstränge, der Datenmodus pro Charakter sowie Platz und Größe des Feldbuchs, des Fähigkeitenfensters, des Besorgungsfensters und der Minimap-Schaltfläche. |
| `ForeverFieldbookItemsDB` | Konto | Gegenstandseinträge mit Namen, Qualität, Fundzahl, Questverknüpfungen und Fundorten. |
| `ForeverFieldbookSharedDB` | Konto | Die Kontodaten (`bundle`): Notizen, verfolgte Gegenstände, Schriftstücke mit Herkunft und Markierungen, Quests, Angeln, Rohstoffe, Herstellungen, Begegnungen, Instanzen, Chronik und Ziele; das Konto-Bestiarium (`bestiary`); der Katalog aller Rezepte, die ein Berufefenster aufgelistet hat (`recipeCatalog`); die Texte der Quests (`questTexts`) und die Questreihen des Spiels (`questLines`). |
| `ForeverFieldbookRecipesDB` | Konto | Konto-Rezepte, im Account-Modus verwendet. |
| `ForeverFieldbookCharDB` | Charakter | Dieselben Einträge wie das `bundle` des Kontos, nur für diesen Charakter, dazu die eigenen Daten des Charakters: bekannte und gelernte Rezepte, die Besorgungen mit ihren Gruppen und eingeklappten Zeilen, der Zustand der aktuellen Gruppe, der laufende Instanz-Durchlauf und die abgeschlossenen Quests ohne Titel. |
| `ForeverFieldbookBestiaryDB` | Charakter | Mob- und NPC-Einträge, Beute, Geld, Fähigkeiten, Dienste, Sichtungen und Orte. |
| `ForeverFieldbookCharItemsDB` | Charakter | Charakterbezogene Gegenstandsdaten. |
| `ForeverFieldbookCharRecipesDB` | Charakter | Charakter-Rezepte, im Charaktermodus verwendet. |

Alle Datenbanken haben ein Schema-`version`. Migrationen liegen ausschließlich in
`Core/Database.lua`: Version 2 verschob das frühere Charakter-Bestiarium nach
`ForeverFieldbookBestiaryDB.npcs`, Version 4 fügte die Bibliothek hinzu, Version 5
behält nur die Rezepte, die ein Charakter kennt, weil ältere Versionen jedes Rezept
eines geöffneten Berufefensters gespeichert haben. Ein Charakter, der zum ersten Mal
einen eigenen Rezeptspeicher (`ForeverFieldbookCharRecipesDB`) bekommt, übernimmt die
Rezepte, die er gelernt hat.

## Datenschutz

Gespeichert wird nur, was das Feldbuch braucht. Begegnungen enthalten Spielernamen,
Klassen, Rassen, Stufen, Gilden und Zahlen, aber nie Flüster- oder Emote-Texte.
Importe werden als Daten gelesen, nie als Code ausgeführt.

## Mitgelieferte Daten zu Geschichten

Das Addon liefert eine eigene Datendatei mit: `Data/Storylines.lua`, die Handlungsstränge
des [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Category:Zone_storylines), wie
[LoreForever](https://github.com/mliudev/LoreForever) sie zusammengestellt hat, unter
[CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). Sie enthält Quest-IDs in
der Reihenfolge der Geschichte, Nebenquests, einen englischen Namen und die Fraktion; die
Überlieferung bündelt und ordnet damit die Quests, die du erfasst hast, und zeigt nie
Quests, die du nicht getroffen hast. Mit dem optionalen Addon **QuestieDB** werden die
vorherigen Quests einer Quest, fehlende Titel und fehlende Ziele während des Spiels daraus
gelesen und nie gespeichert. Beides ist kein
Datensatz: Es wird weder exportiert noch zurückgesetzt.

Damit endet der Rundgang durch die Bedienung. Das letzte Kapitel sammelt Befehle,
Fehlersuche und technische Hinweise.

---

[← Kapitel 5: Optionen](options.md) · [Inhaltsverzeichnis](index.md) ·
[Kapitel 7: Nachschlagewerk →](reference.md)
