# Kapitel 2: Die Oberfläche

**Kapitel 2 von 7** · [← Zurück: Kapitel 1](getting-started.md) · [Inhaltsverzeichnis](index.md) · [Weiter: Kapitel 3 →](tabs.md)

Nach den ersten Schritten ist das Fenster vertraut. Dieses Kapitel beschreibt, was in
allen Tabs gleich ist: Navigation, Listen, Filter, Suchpräfixe, Detailansichten,
Kartenmarkierungen und Tooltips.

## Fenster und Navigation

Das Feldbuch öffnet sich auf der **Übersicht** und ist über `/ff`, die
Minimap-Schaltfläche, das Addon-Symbol oder die Schaltfläche in den Optionen
erreichbar. Ein Linksklick auf die Minimap-Schaltfläche öffnet oder schließt das
Fenster, ein Rechtsklick öffnet die Optionen, und durch Ziehen wandert die Schaltfläche
am Rand der Minimap entlang; ihr Platz wird gespeichert. **Escape** schließt das
Fenster.

Die Tabs links beginnen mit
Übersicht, Zielen und Suche, danach folgen vier Gruppen: **Welt** (Bestiarium, Quests,
Begegnungen), **Funde** (Gegenstände, Sammlung), **Handwerk** (Rohstoffe, Angeln, Rezepte,
Berufe) und **Aufzeichnungen** (Bibliothek, Überlieferung, Notizen, Chronik).

Eine grüne Zahl neben einem Tab zählt die Einträge, die seit dem letzten Öffnen in
dieser Sitzung hinzugekommen sind. Ein Klick auf eine Kachel der Übersicht öffnet den
Tab; gab es heute neue Einträge, stehen sie zuerst. Ein Klick auf einen Eintrag
öffnet die Detailansicht, **Zurück** führt zum zuvor geöffneten Tab und Eintrag
zurück. Bis zu 50 Schritte werden gemerkt; beim erneuten Öffnen des Fensters beginnt
die Liste von vorn.

Du verschiebst das Fenster durch Ziehen und änderst seine Größe an der unteren rechten
Ecke, von 980 × 630 bis 1400 × 900 Pixel, damit auch in einem kleinen Spielfenster alle
Tabs Platz haben. Position und Größe werden gespeichert. Das Fenster hat einen
deckenden Hintergrund, sodass andere Fenster, der Chat und Namensplaketten nicht durch
seine Seiten scheinen. Die Zeile unter dem Titel zeigt die Addon-Version und ob der
Account- oder Charakter-Modus aktiv ist; die Zeile unten zählt Notizen, Dokumente,
Mobs, NPCs, Gegenstände, Rezepte und abgeschlossene Quests. Die Schaltfläche unten
rechts öffnet die Optionen.

Das **?** in der Titelleiste neben dem Schließen-Knopf öffnet die Hilfe im Spiel. Links
steht eine Themenliste mit einer Seite für jeden Tab und für Fenster, Listen und Filter,
Suchpräfixe, Detailansichten, Karte, Fähigkeitenfenster, Besorgungen, Befehle sowie Einstellungen
und Daten. Jede Seite erklärt alle Aktionen ihres Bereichs. Die Hilfe beginnt mit dem
geöffneten Tab und folgt, wenn du den Tab wechselst.

![Übersicht](../../Artwork/Screen/01_Overview.png)

## Listen

Jede Liste hat dieselbe Steuerleiste im Stil der Client-Fenster:

- ein **Suchfeld**; sein grauer Hinweis sagt, was es durchsucht, **X** oder
  **Escape** leeren es,
- ein Dropdown **Filter** mit den Filtern und der Sortierung des Tabs,
- ein Dropdown **Gruppieren nach**,
- eine runde Schaltfläche dazwischen, die Filter und Gruppierung gemeinsam zurücksetzt,
- eigene Zurücksetzen-Schaltflächen an Filter und Gruppierung.

Manche Tabs haben über der Liste zusätzlich Schaltflächen, die sie in Arten aufteilen,
etwa Mobs, NPCs und Händler im Bestiarium.

Gruppenköpfe lassen sich ein- und ausklappen. Die Schaltfläche **-** / **+** klappt
alle Gruppen einer Liste gleichzeitig ein oder aus. Filter, Sortierung und Gruppierung
werden pro Konto gespeichert.

Ein Klick auf eine Zeile öffnet ihre Details rechts; beim Überfahren erscheint der
Tooltip ihres Gegenstands oder Zaubers, und ein Rechtsklick auf eine Zeile mit Ort
setzt einen Wegpunkt. Ein Stern am Symbol markiert ein [Ziel](tabs.md#ziele); eine
Markierung am Gegenstandssymbol zeigt einen Questgegenstand, einen Gegenstand, der eine
Quest startet, oder einen, den eine Quest benötigt.

Filter wie Zone, Kreaturtyp, Seltenheit, Qualität, Beruf oder Klasse erlauben mehrere
Auswahlen gleichzeitig. Auswahlen **innerhalb eines Filters erweitern** die Liste,
**verschiedene Filter schränken** sie ein. Zonenfilter zeigen alle Zonen;
**Aktuelle Zone** in ihrem Menü behält nur die Zone, in der du bist, **Ohne Zone** die
Einträge ohne Zone. Mit der Option
**Zonenfilter folgen der aktuellen Zone** folgen sie deiner Zone, bis du im Menü selbst
Zonen wählst. Blenden Filter alle Einträge aus, sagt die leere Liste das.

Beim Zurücksetzen bleibt die Sortierung erhalten; mit der Option oben folgen die
Zonenfilter wieder deiner Zone.

## Der Datumsfilter

Der Filter **Datum** behält Einträge von heute, gestern, aus den letzten 7 oder 30
Tagen oder aus einem Zeitraum, den du im Dialog **Zeitraum ...** eingibst, zum Beispiel
`01.03.2026` bis `15.03.2026`. Die Daten schreibst du wie im Beispiel des Dialogs, das
dem Datumsformat des Clients folgt. Ein leeres Enddatum bedeutet heute; **Enter**
übernimmt, **Escape** bricht ab.

**Datum bezieht sich auf** legt fest, was verglichen wird:

- **Erster Eintrag** — wann der Eintrag erstmals gesehen, gefangen, gelernt oder
  geschrieben wurde;
- **Letzte Aktivität** — die letzte Sichtung, Beute, Ernte oder Änderung.

Der Filter arbeitet mit den gespeicherten Zeitstempeln und fragt den Client nicht für
jede Zeile nach Uhrzeit oder Zone.

## Suchpräfixe

Jedes Suchfeld, auch der Tab **Suche**, versteht Präfixe, die Einträge über ihre
Verbindungen finden:

| Präfix | Bedeutung | Beispiel |
| --- | --- | --- |
| `item:<Name>` | Einträge mit Verbindung zu einem Gegenstand. | `item:leinen` zeigt im Bestiarium Kreaturen, die Leinenstoff droppen. |
| `mob:<Name>` / `npc:<Name>` | Einträge mit Verbindung zu einer Kreatur. | `mob:wolf` listet im Gegenstände-Tab, was Wölfe droppen oder verkaufen. |
| `zone:<Name>` | Einträge aus einer Zone. | `zone:westfall` zeigt alles, was dort erfasst wurde. |
| `tag:<Name>` | Notizen mit einem Schlagwort. | `tag:quest` in den Notizen. |

Werte mit Leerzeichen kommen in Anführungszeichen, zum Beispiel
`zone:"Elwynn Forest"`. Mehrere Präfixe müssen alle zutreffen; der restliche Text
durchsucht weiterhin Namen. Ein Tab ohne passende Verbindung zeigt für das Präfix
nichts. In der Suche funktionieren Präfixe auch ohne weiteren Text.

![Suche](../../Artwork/Screen/03_Search.png)

## Detailansichten

Die Detailansicht rechts zeigt den gewählten Eintrag. Ihre Teile sind gruppiert; ein
Klick auf eine Gruppenüberschrift klappt sie ein oder aus. Ein Klick auf einen
verlinkten Eintrag, etwa die Kreatur, die einen Gegenstand fallen lässt, öffnet dessen
eigenen Datensatz, **Zurück** kehrt zurück. Beim Überfahren eines Gegenstands oder
Zaubers erscheint sein Tooltip aus dem Spiel. Dropchancen sind nach ihrer
Verlässlichkeit gefärbt: rot unter 15 Drops, gelb ab 15 und grün ab 60.

Die meisten Detailansichten teilen sich die Schaltflächen unten:

- **Als Ziel setzen** markiert den Eintrag als [Ziel](tabs.md#ziele); **Ziel gesetzt**
  hebt es wieder auf.
- **Auf Karte zeigen** öffnet die Weltkarte mit einer Markierung für jeden erfassten Ort.
- **Notiz anlegen** öffnet eine neue, mit dem Eintrag verknüpfte Notiz. Sie wird
  gespeichert, wenn du sie speicherst; der Eintrag listet seine Notizen, und die Notiz
  öffnet den Eintrag wieder.
- **Vergessen** löscht im Bestiarium, in der Bibliothek und bei den Begegnungen den
  Eintrag. Im Bestiarium geschieht das sofort, Bibliothek und Begegnungen fragen vorher.

## Orte und Weltkarte

Kreaturen und geerntete Gegenstände merken sich je Zone bis zu 30 Orte. Orte, die
weniger als 3 % der Karte auseinanderliegen, gelten als ein Ort. Die Position des
Spielers wird verwendet, eine Sichtung ist daher ungefähr; Plündern, Handeln und
Questfenster machen einen Ort exakt und ersetzen die Orte um ihn herum. Ist eine Zone
voll, ersetzt ein exakter Ort den ältesten Ort dieser Zone, und eine Sichtung wird
nicht aufgenommen; die Orte anderer Zonen bleiben. In Dungeons gibt es keine
Koordinaten.

Ein Klick auf einen Ort öffnet die Weltkarte in seiner Zone und hebt ihn hervor.
**Auf Karte zeigen** zeigt alle Orte des Eintrags: Es öffnet deine aktuelle Zone, wenn
der Eintrag dort einen Ort hat, sonst die Zone seines ersten Orts. Markierungen
erscheinen nur auf der Zonenkarte, nicht auf der Kontinent- oder Weltkarte; wechsle
die offene Karte in eine andere Zone, um die Orte dort zu sehen. Gegenstände zeigen
auch die Orte der Kreaturen, die sie fallen lassen oder verkaufen. Ein Rechtsklick auf
einen Ort setzt einen Waypoint.
Markierungen zeigen den gefundenen Gegenstand oder die Art des Eintrags, mit einem
Ring in der Farbe der Art; beim Überfahren nennt eine Markierung ihren Namen, ein Klick
auf sie setzt einen Waypoint. Die Größe wird in den Optionen eingestellt. Im Kampf
lässt sich die Karte nicht öffnen.

Notizen mit gespeicherter Position können ebenfalls als Markierungen erscheinen;
dafür sorgt **Notizen auf der Weltkarte zeigen**. Ist **TomTom** installiert und die
Option aktiv, werden Waypoints dort gesetzt und der Pfeil zeigt den Weg; sonst wird
die normale Kartenmarkierung des Spiels verwendet.

## Tooltips und kleine Fenster

**Erfasste Werte im Tooltip anzeigen** ergänzt die Tooltips des Spiels um einen
Abschnitt **Fieldbook**:

- **Kreaturen:** die erfassten Kills und Sichtungen.
- **Spieler:** deine letzte Begegnung mit ihnen.
- **Gegenstände:** wie oft du den Gegenstand hergestellt hast (im Account-Modus mit der
  Zahl der Charaktere) und bis zu acht Rezepte, die ihn benötigen, jeweils mit Menge,
  Beruf und ob es gelernt oder nur gesehen ist.
- **Bücher, Seiten und lesbare Gegenstände:** „In deiner Bibliothek“, sobald das
  Schriftstück vollständig erfasst ist, „Gelesen, teilweise erfasst“, solange Seiten
  fehlen.

Zwei kleine Fenster bleiben außerhalb des Feldbuchs auf dem Bildschirm: das
Fähigkeitenfenster für die anvisierte Kreatur, beschrieben unter
[Fähigkeiten](tabs.md#fähigkeiten), und das Fenster der
[Besorgungen](tabs.md#besorgungen). Beide sind von Anfang an offen und lassen sich
verschieben, sperren und auf der Optionsseite [Fenster](options.md#fenster) einstellen.

Mit diesen Werkzeugen kannst du die Tabs selbst lesen.

---

[← Kapitel 1: Erste Schritte](getting-started.md) · [Inhaltsverzeichnis](index.md) ·
[Kapitel 3: Tabs und ihre Einträge →](tabs.md)
