# Kapitel 6: Daten und Sicherungen

**Kapitel 6 von 7** · [← Zurück: Kapitel 5](options.md) · [Inhaltsverzeichnis](index.md) · [Weiter: Kapitel 7 →](reference.md)

Das Feldbuch speichert alle Aufzeichnungen in SavedVariables. Da das Spiel weder auf
Dateien noch auf die Zwischenablage zugreifen kann, nutzen Export und Import einen
Textdialog. Hier erfährst du, wie du die Daten sicherst, zusammenführst und
aufräumst.

## Datensätze

Die Optionsseite **Daten** listet jeden Datensatz mit seiner aktuellen Zahl:

Notizen, Bestiarium, Bibliothek, Gegenstände, Quests, Rezepte, Angeln, Rohstoffe,
Begegnungen, Chronik, Ziele und Sammlung.

Oben auf der Seite wählst du, ob sich Operationen auf die **Accountdaten** oder die
**Charakterdaten** beziehen. Das ist unabhängig vom
[Datenmodus](getting-started.md#account-modus-und-charakter-modus), den das Feldbuch
anzeigt. Zurücksetzen und Löschen können auf Wunsch auch den anderen Modus umfassen.

![Datenoptionen](../../Artwork/Screen/Settings_Data.jpg)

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

![Importdialog](../../Artwork/Screen/Data_Import.jpg)

## Ältere löschen …

**Ältere löschen …** fragt nach einer Anzahl von Tagen und zeigt vorher, wie viele
Einträge gelöscht würden. Es entfernt Einträge, deren letzte Aktivität länger als die
gewählte Zahl von Tagen zurückliegt. Einträge ohne Datum bleiben. Die Aktion kann auf
Wunsch auch den anderen Datenmodus umfassen.

## Zurücksetzen

Jede Zeile hat eine Schaltfläche **Zurücksetzen**, und **Alle Daten zurücksetzen**
löscht nach einer Bestätigung alle Notizen, Schriftstücke, Bestiariumeinträge,
Begegnungen und erfassten Gegenstände. Das Zurücksetzen verändert weder die Optionen
noch den gewählten Datenmodus.

## SavedVariables und Migration

Das Addon verwendet diese SavedVariables:

| Variable | Geltung | Inhalt |
| --- | --- | --- |
| `ForeverFieldbookDB` | Konto | Fensterposition und -größe, Filter und Optionen. |
| `ForeverFieldbookItemsDB` | Konto | Gegenstandseinträge mit Namen, Qualität, Fundzahl, Questverknüpfungen und Fundorten. |
| `ForeverFieldbookSharedDB` | Konto | Account-Notizen, Quests, Rohstoffe, Begegnungen und Chronik (`bundle`) sowie Konto-Bestiarium (`bestiary`). |
| `ForeverFieldbookRecipesDB` | Konto | Konto-Rezepte, im Account-Modus verwendet. |
| `ForeverFieldbookCharDB` | Charakter | Notizen, verfolgte Gegenstände, gelesene Schriftstücke, Chronikereignisse, Quests, Rohstoffe, Begegnungen. |
| `ForeverFieldbookBestiaryDB` | Charakter | Mob- und NPC-Einträge, Beute, Geld, Fähigkeiten, Dienste, Sichtungen und Orte. |
| `ForeverFieldbookCharItemsDB` | Charakter | Charakterbezogene Gegenstandsdaten. |
| `ForeverFieldbookCharRecipesDB` | Charakter | Charakter-Rezepte, im Charaktermodus verwendet. |

Alle Datenbanken haben ein Schema-`version`. Migrationen liegen ausschließlich in
`Core/Database.lua`: Version 2 verschob das frühere Charakter-Bestiarium nach
`ForeverFieldbookBestiaryDB.npcs`, Version 4 fügte die Bibliothek hinzu.

## Datenschutz

Gespeichert wird nur, was das Feldbuch braucht. Begegnungen enthalten Spielernamen,
Klassen, Rassen, Stufen, Gilden und Zahlen, aber nie Flüster- oder Emote-Texte.
Importe werden als Daten gelesen, nie als Code ausgeführt.

Damit endet der Rundgang durch die Bedienung. Das letzte Kapitel sammelt Befehle,
Fehlersuche und technische Hinweise.

---

[← Kapitel 5: Optionen](options.md) · [Inhaltsverzeichnis](index.md) ·
[Kapitel 7: Nachschlagewerk →](reference.md)
