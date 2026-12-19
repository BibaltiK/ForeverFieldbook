# Kapitel 1: Erste Schritte

**Kapitel 1 von 7** · [Inhaltsverzeichnis](index.md) · [Weiter: Kapitel 2 →](interface.md)

## Was das Feldbuch ist

Forever Fieldbook ist ein persönliches Journal im Spiel. Es speichert Notizen, verfolgt
deinen Besitz und erfasst Kreaturen, Gegenstände, Quests, Schriftstücke, Rezepte,
Angelplätze, Rohstoffvorkommen und Spieler, die dir begegnen. Du kannst Einträge als
Ziele markieren und in einer Chronik lesen, was passiert ist.

Dasselbe Paket läuft auf **WoW Forever** (Build `1.60.1`, Interface `16001`) und
**Retail** (Build `12.1.7`, Interface `120107`). Jeder Client speichert seine eigenen
Daten. Es gibt keine Bibliotheken zu installieren und keine externen Dienste.

## Installation

1. Kopiere den Ordner `ForeverFieldbook` nach `Interface\AddOns\` deiner
   WoW-Installation.
2. Starte den Client und aktiviere **Forever Fieldbook** in der Addon-Liste.
3. Öffne das Fenster mit `/ff` (oder `/fieldbook`), über die Schaltfläche an der
   Minimap, das Addon-Symbol oder die Schaltfläche **Forever Fieldbook öffnen** in den
   Optionen. Ein Rechtsklick auf die Minimap-Schaltfläche öffnet die Optionen, durch
   Ziehen verschiebst du sie am Rand der Minimap.

![Übersicht](../../Artwork/Screen/01_Overview.png)

## Erster Rundgang

Das Fenster öffnet sich auf der **Übersicht**. Sie zeigt, wie viele Kreaturen,
Gegenstände, Quests, Rezepte und Dokumente erfasst sind, wie viele davon heute neu
sind, die offenen Quests sowie Kreaturen, Rohstoffe, Angelplätze und Händler des
aktuellen Orts und die neuesten Einträge aller Tabs. Über ein Menü wechselst du zu
jedem anderen Ort mit Einträgen; liegen sie auf mehreren Kontinenten, zeigt es je
Kontinent ein Untermenü.

Ein Klick auf eine Kachel öffnet den zugehörigen Tab. Wurde heute etwas hinzugefügt,
öffnet er mit den neuesten Einträgen zuerst, bis du ihn auf andere Weise öffnest.
Fährst du mit der Maus über eine Kachel, nennt sie die heutigen neuen Einträge; die
Kachel der Ziele listet deine offenen Ziele. Ein Klick auf einen Eintrag öffnet seine Detailansicht; ein Rohstoff öffnet den Sammelort,
an dem du ihn am häufigsten gesammelt hast, und zeigt dort nur diesen Rohstoff; öffnest du den Tab
oder den Ort auf andere Weise, siehst du wieder alles. **Zurück** führt zu dem
Eintrag, der vorher offen war.

Die Tabs links sind nach Themen gruppiert. Eine grüne Zahl neben einem Tab zeigt, wie
viele Einträge seit dem letzten Öffnen in dieser Sitzung hinzugekommen sind.

## Account-Modus und Charakter-Modus

Der Datenmodus ist ein **Sichtbarkeitsschalter**, kein doppeltes Konto:

- Jede Beobachtung — Sichtung, Kill, Beute, Händlerbestand, Fund, Questbelohnung oder
  Bibliotheksseite — wird gleichzeitig in die Accountdaten und die Charakterdaten
  geschrieben.
- **Charakter-Modus** ist die Voreinstellung für jeden neuen Charakter. Er zeigt nur,
  was der aktuelle Charakter gefunden, getötet, gesehen oder geplündert hat.
- **Account-Modus** zeigt alles, was alle Charaktere des Kontos gefunden haben.
- Notizen und verfolgte Sammlungsgegenstände werden in den Modus geschrieben, der beim
  Erstellen aktiv ist. Beim Anlegen einer neuen Notiz kannst du im
  [Notizen-Editor](tabs.md#notizen) mit **Notiz speichern in** aber auch den
  Account-Modus oder den Charakter-Modus wählen; die Ansicht wechselt dann zu diesem
  Modus, damit die neue Notiz sofort sichtbar ist. Account-Notizen sehen alle
  Charaktere, Charakter-Notizen bleiben bei diesem Charakter.
- Ein Wechsel löscht oder verändert keine Daten. Wechselst du zurück, sind die
  Einträge wieder da.

Der Modus wird auf der Hauptseite der [Optionen](options.md) mit **Charakter-Modus**
eingestellt. Die Seite [Daten](data.md) hat einen eigenen Moduswähler für Exporte,
Zurücksetzen und Löschen; dieser verändert nicht, was das Feldbuch anzeigt.

## Nützliche Befehle für den Anfang

| Befehl | Wirkung |
| --- | --- |
| `/ff` | Feldbuch ein- oder ausblenden. |
| `/ff settings` | Optionen öffnen. |
| `/ff note <Text>` | Notiz an der aktuellen Position speichern. |
| `/ff goals` | Tab „Ziele" öffnen. |
| `/ff pause` | Gesamte Erfassung pausieren oder fortsetzen. |

Die vollständige Liste steht im [Nachschlagewerk](reference.md).

Die Grundlagen stehen. Als Nächstes kommen die Werkzeuge, die in jedem Tab gleich
funktionieren.

---

[Inhaltsverzeichnis](index.md) · [Kapitel 2: Die Oberfläche →](interface.md)
