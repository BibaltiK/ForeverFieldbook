# Kapitel 5: Optionen

**Kapitel 5 von 7** · [← Zurück: Kapitel 4](recording.md) · [Inhaltsverzeichnis](index.md) · [Weiter: Kapitel 6 →](data.md)

Die Optionen sind in die Blizzard-Einstellungen eingebunden (`Settings`-Kategorie).
Öffne sie mit `/ff settings` oder über **Forever Fieldbook öffnen** bzw. die
Optionsschaltfläche. Beim Verweilen auf einer Option erscheint eine Erklärung als
Tooltip. Hier stellst du ein, was angezeigt und erfasst wird.

![Hauptseite der Optionen](../../Artwork/Screen/Settings.jpg)

## Hauptseite

### Anzeige

- **Erfasste Werte im Tooltip anzeigen** — ergänzt den Blizzard-Einheitentooltip um
  Kills, Sichtungen und Begegnungen mit Spielern.
- **Fähigkeiten des Ziels anzeigen** — zeigt das verschiebbare Fähigkeitenfenster für
  die anvisierte Kreatur. **Zielfenster zeigen** hält es auch ohne Ziel offen, auch nach
  einem Neuladen, bis du es per Rechtsklick oder erneut mit der Schaltfläche schließt;
  dasselbe bewirkt `/ff target`. Das Schloss unten rechts fixiert seinen Platz.
- **Seltene Gegner melden** — meldet eine seltene Kreatur im Chat mit Warnton und sagt,
  wann sie zuletzt gesehen wurde.
- **Zonenfilter folgen der aktuellen Zone** — Listen mit Zonenfilter zeigen zuerst nur
  die Zone, in der du bist, bis du selbst Zonen wählst. Standardmäßig aus: Die Listen
  zeigen alle Zonen.

### Erfassung

- **Erfassung pausieren** — stoppt jede Erfassung, auch Chronik, Rezepte und Sammlung.
  Dasselbe bewirkt `/ff pause`.
- **Erfassung auswählen** — öffnet die Seite [Erfassung](recording.md#kategorien).
- **Namensplaketten erfassen** — bezieht auch Kreaturen oberhalb ihrer Köpfe ein.
- **Beim Öffnen alle Seiten erfassen** — liest jedes geöffnete Buch vollständig; ohne
  die Option werden nur die umgeblätterten Seiten gespeichert.

### Karte

- **Notizen auf der Weltkarte zeigen** — zeigt Notizen mit gespeicherter Position als
  Markierungen.
- **TomTom-Pfeil verwenden** — setzt Feldbuch-Waypoints in TomTom, dessen Pfeil den Weg
  zeigt. Ohne TomTom oder bei ausgeschalteter Option wird die normale Kartenmarkierung
  verwendet. Die Option ist deaktiviert, wenn TomTom nicht installiert ist.
- **Größe der Kartenmarkierungen** — Größe der Feldbuch-Markierungen auf der Weltkarte,
  von 14 bis 40 Pixel in Schritten von 2.

### Daten

- **Charakter-Modus** — zeigt nur, was dieser Charakter gefunden, getötet, gesehen oder
  geplündert hat. Accountdaten werden weiterhin im Hintergrund erfasst. Details in
  [Erste Schritte](getting-started.md#account-modus-und-charakter-modus).
- **Daten verwalten** — öffnet die Seite [Daten](data.md) für Export, Import,
  Zurücksetzen und Ausdünnen.

### Sprache

Wähle die **Clientsprache** (Voreinstellung), **Englisch** oder **Deutsch**. Fehlende
Übersetzungen fallen auf Englisch zurück. Die Sprache wird beim Laden des Addons
gelesen, daher fragt eine Änderung nach einem Neuladen des Interface. Gegenstands-,
Kreatur- und Zonennamen kommen immer vom Client; übersetzt werden nur die Texte des
Addons.

### Schaltflächen

**Forever Fieldbook öffnen** öffnet das Journal, **Schriftgrößen** die gleichnamige
Seite.

## Schriftgrößen

![Schriftgrößen](../../Artwork/Screen/Settings_Font_Size.jpg)

Die Seite **Schriftgrößen** addiert Punkte zur Standardgröße, von -2 bis +4. Bücher
und Notizen erlauben bis +8. Beispieltexte zeigen das Ergebnis sofort, **Standardgrößen**
setzt alle Gruppen zurück.

| Gruppe | Gilt für |
| --- | --- |
| Tabs | Die Tabs am linken Rand des Feldbuchs. |
| Übersicht | Alle Texte der Übersicht. |
| Listen | Einträge aller Listen, auch in Detailansichten. |
| Detailansichten | Name, Beschreibung und Angaben des ausgewählten Eintrags. |
| Bücher und Notizen | Seiten erfasster Schriftstücke und Text deiner Notizen. |

## Erfassung

![Erfassungsseite](../../Artwork/Screen/Settings_Recording.jpg)

Die Seite **Erfassung** listet die sieben Kategorien — Bestiarium, Gegenstände, Quests,
Angeln, Rohstoffe, Begegnungen und Bibliothek — mit je einem Schalter und einer
Erklärung. Ausgeschaltet wird nur neue Erfassung gestoppt; bereits Erfasstes bleibt.
Einzelheiten und Folgen stehen unter [Erfassung](recording.md#kategorien).

Die Seite **Debug** ist für Entwickler; die Konsolenschalter stehen unter
[Chatbefehle](reference.md#chatbefehle).

## Daten

Die Seite **Daten** wird unter [Daten und Sicherungen](data.md) beschrieben. Sie listet
alle Datensätze mit Zahlen und bietet Export, Import, Zurücksetzen und
**Ältere löschen …**. Wer seine Daten sichern oder aufräumen will, liest im nächsten
Kapitel weiter.

---

[← Kapitel 4: Erfassung](recording.md) · [Inhaltsverzeichnis](index.md) ·
[Kapitel 6: Daten und Sicherungen →](data.md)
