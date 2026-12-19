# Kapitel 5: Optionen

**Kapitel 5 von 7** · [← Zurück: Kapitel 4](recording.md) · [Inhaltsverzeichnis](index.md) · [Weiter: Kapitel 6 →](data.md)

Die Optionen sind in die Blizzard-Einstellungen eingebunden (`Settings`-Kategorie).
Öffne sie mit `/ff settings` oder über **Forever Fieldbook öffnen** bzw. die
Optionsschaltfläche. Beim Verweilen auf einer Option erscheint eine Erklärung als
Tooltip. Hier stellst du ein, was angezeigt und erfasst wird.

![Hauptseite der Optionen](../../Artwork/Screen/15_Settings.png)

## Hauptseite

### Anzeige

- **Erfasste Werte im Tooltip anzeigen** — ergänzt den Blizzard-Einheitentooltip um
  Kills, Sichtungen und Begegnungen mit Spielern.
- **Fähigkeiten des Ziels anzeigen** — zeigt das verschiebbare Fähigkeitenfenster für
  die anvisierte Kreatur. **Zielfenster zeigen** hält es auch ohne Ziel offen, auch nach
  einem Neuladen, bis du es per Rechtsklick oder erneut mit der Schaltfläche schließt;
  dasselbe bewirkt `/ff target`. Das Schloss unten rechts fixiert seinen Platz.
- **Auktionspreise anzeigen** — zeigt in den Details der Tabs Gegenstände und Berufe
  Auktionspreise aus Auctionator, TradeSkillMaster, AuctionMaster, Auction House DataBase
  oder Auctioneer, je nachdem, was installiert ist. Standardmäßig an.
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
  Standardmäßig aus.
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

**Forever Fieldbook öffnen** öffnet das Journal, **Schriftgrößen** und **Debug**
öffnen ihre Seiten. **Fenster**, **Besorgungen**, **Erfassung** und **Daten** sind
weitere Seiten unter dem Feldbuch in den Einstellungen. Auch ein Rechtsklick auf die
Minimap-Schaltfläche öffnet die Optionen.

## Schriftgrößen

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

## Fenster

Die Seite **Fenster** legt das Aussehen der kleinen Fenster auf dem Bildschirm fest,
getrennt für die Besorgungen und die Fähigkeiten des Ziels. **Deckkraft des
Hintergrunds** bestimmt, wie stark der Hintergrund verdeckt, was dahinter liegt, von 0
bis 100 Prozent (Standard 100); **Rahmen anzeigen** zieht eine Linie um das Fenster.
Offene Fenster übernehmen die Änderung sofort.

## Besorgungen

Die Seite **Besorgungen** legt fest, was die Besorgungen von selbst tun und wie sich ihr
Fenster verhält. Ihr Aussehen steht auf der Seite **Fenster**.

- **Besorgungen angenommener Quests hinzufügen** — beim Annehmen einer Quest kommt ihr
  Bedarf auf die Liste, gruppiert unter der Quest, ohne das Fenster zu öffnen.
  Standardmäßig an.
- **Nur im Questlog verfolgte Quests** — die Besorgungen einer Quest erscheinen nur,
  solange das Questlog die Quest verfolgt, wie die Zielverfolgung. Standardmäßig an.
- **Auch Quests ohne Herstellung zeigen** — zeigt auch Quests, für die du nichts
  herstellst, etwa nur mit Beute oder Gekauftem. Ausgeschaltet erscheinen nur Quests, für
  die du etwas herstellst oder ein Rezept lernst, mit allem, was sie brauchen, denn die
  anderen zeigt die Zielverfolgung. Standardmäßig aus.
- **Ausgeblendete Besorgungen am Bezugsort zeigen** — eine ausgeblendete Besorgung
  erscheint wieder, solange du in einer Zone bist, in der ein erfasster Händler,
  Sammelort oder eine Kreatur etwas hat, das ihr noch fehlt. Standardmäßig an.
- **Vor dem Entfernen einer Besorgung fragen** — das Entfernen einer Besorgung, Quest
  oder Gruppe über das Rechtsklickmenü fragt erst nach; ausgeschaltet wird sofort
  entfernt.
- **Eigene Größe an den Inhalt anpassen** — das Fenster passt seine Höhe bis zu einer
  Grenze an die Besorgungen an. Hast du es an der unteren rechten Ecke selbst in der
  Größe geändert, passt es sich weiter an, wird aber nicht größer als deine Größe;
  ausgeschaltet behält es deine Größe. Standardmäßig aus. **Automatische Größe** vergisst
  deine Größe, sodass wieder allein der Inhalt die Höhe bestimmt.
- **Im Kampf ausblenden** — blendet das Fenster während eines Kampfes aus und danach
  wieder ein. Standardmäßig an.
- **Im Kampf nicht klickbar** — während eines Kampfes gehen Klicks durch das Fenster
  hindurch in die Welt dahinter. Standardmäßig an.

**Besorgungen zeigen** öffnet und schließt das Fenster, wie `/ff errands`. Die
Besorgungen einer Quest verlassen die Liste immer, sobald du die Quest abgibst oder
abbrichst.

## Erfassung

Die Seite **Erfassung** listet die neun Kategorien — Bestiarium, Gegenstände, Quests,
Angeln, Rohstoffe, Berufe, Begegnungen, Instanzen und Bibliothek — mit je einem Schalter
und einer Erklärung. Ausgeschaltet wird nur neue Erfassung gestoppt; bereits Erfasstes bleibt.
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
