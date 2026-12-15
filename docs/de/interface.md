# Kapitel 2: Die Oberfläche

**Kapitel 2 von 7** · [← Zurück: Kapitel 1](getting-started.md) · [Inhaltsverzeichnis](index.md) · [Weiter: Kapitel 3 →](tabs.md)

Nach den ersten Schritten ist das Fenster vertraut. Dieses Kapitel beschreibt, was in
allen Tabs gleich ist: Navigation, Listen, Filter, Suchpräfixe und Kartenmarkierungen.

## Fenster und Navigation

Das Feldbuch öffnet sich auf der **Übersicht** und ist über `/ff`, das Addon-Symbol
oder die Schaltfläche in den Optionen erreichbar. Die Tabs links sind nach Themen
gruppiert: Übersicht, Sammlung, Bestiarium, Bibliothek, Notizen und Schriftstücke,
Gegenstände, Quests, Rezepte, Angeln, Rohstoffe, Begegnungen, Chronik, Ziele und Suche.

Eine grüne Zahl neben einem Tab zählt die Einträge, die seit dem letzten Öffnen in
dieser Sitzung hinzugekommen sind. Ein Klick auf eine Kachel der Übersicht öffnet den
Tab; gab es heute neue Einträge, stehen sie zuerst. Ein Klick auf einen Eintrag
öffnet die Detailansicht, **Zurück** führt zum zuvor geöffneten Eintrag zurück.

Das Fenster ist mindestens 980 × 600 Pixel groß, damit auch in einem kleinen
Spielfenster alle Tabs Platz haben. Position und Größe werden gespeichert.

Das **?** in der Titelleiste neben dem Schließen-Knopf öffnet die Hilfe im Spiel. Links
steht eine Themenliste mit einer Seite für jeden Tab und für Fenster, Listen und Filter,
Suchpräfixe, Detailansichten, Karte, Fähigkeitenfenster, Befehle sowie Einstellungen
und Daten. Jede Seite erklärt alle Aktionen ihres Bereichs. Die Hilfe beginnt mit dem
geöffneten Tab und folgt, wenn du den Tab wechselst.

![Übersicht](../../Artwork/Screen/Overview.jpg)

## Listen

Jede Liste hat dieselbe Steuerleiste im Stil der Client-Fenster:

- ein **Suchfeld**,
- ein Dropdown **Filter**,
- ein Dropdown **Gruppierung**,
- eine runde Schaltfläche dazwischen, die Filter und Gruppierung gemeinsam zurücksetzt,
- eigene Zurücksetzen-Schaltflächen an Filter und Gruppierung.

Gruppenköpfe lassen sich ein- und ausklappen. Die Schaltfläche **-** / **+** klappt
alle Gruppen einer Liste gleichzeitig ein oder aus. Filter und Gruppierung werden pro
Konto gespeichert.

Filter wie Zone, Kreaturtyp, Seltenheit, Qualität, Beruf oder Klasse erlauben mehrere
Auswahlen gleichzeitig. Auswahlen **innerhalb eines Filters erweitern** die Liste,
**verschiedene Filter schränken** sie ein. Zonenfilter zeigen alle Zonen;
**Aktuelle Zone** in ihrem Menü behält nur die Zone, in der du bist. Mit der Option
**Zonenfilter folgen der aktuellen Zone** folgen sie deiner Zone, bis du im Menü selbst
Zonen wählst. Blenden Filter alle Einträge aus, sagt die leere Liste das.

Beim Zurücksetzen bleibt die Sortierung erhalten; mit der Option oben folgen die
Zonenfilter wieder deiner Zone.

![Eine Liste mit Filtern](../../Artwork/Screen/Lists_DateFilter.jpg)

## Der Datumsfilter

Der Filter **Datum** behält Einträge von heute, gestern, aus den letzten 7 oder 30
Tagen oder aus einem Zeitraum, den du im Dialog **Zeitraum...** eingibst, zum Beispiel
`01.03.2026` bis `15.03.2026`. Ein leeres Enddatum bedeutet heute.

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
| `item:<Name>` | Einträge mit Verbindung zu einem Gegenstand. | `mob:wolf` listet im Gegenstände-Tab, was Wölfe droppen oder verkaufen. |
| `mob:<Name>` / `npc:<Name>` | Einträge mit Verbindung zu einer Kreatur. | `item:linen` zeigt im Bestiarium Kreaturen, die Leinen droppen. |
| `zone:<Name>` | Einträge aus einer Zone. | `zone:westfall` zeigt alles, was dort erfasst wurde. |
| `tag:<Name>` | Notizen mit einem Schlagwort. | `tag:quest` in den Notizen. |

Werte mit Leerzeichen kommen in Anführungszeichen, zum Beispiel
`zone:"Elwynn Forest"`. Mehrere Präfixe müssen alle zutreffen; der restliche Text
durchsucht weiterhin Namen. Ein Tab ohne passende Verbindung zeigt für das Präfix
nichts. In der Suche funktionieren Präfixe auch ohne weiteren Text.

![Suche](../../Artwork/Screen/Search.jpg)

## Orte und Weltkarte

Kreaturen und geerntete Gegenstände merken sich bis zu 20 Orte. Die Position des
Spielers wird verwendet, eine Sichtung ist daher ungefähr; Plündern, Handeln und
Questfenster machen einen Ort exakt. In Dungeons gibt es keine Koordinaten.

Ein Klick auf einen Ort oder **Auf Karte zeigen** öffnet die Weltkarte mit einer
Markierung für jeden Ort des Eintrags. Ein Rechtsklick setzt einen Waypoint.
Markierungen zeigen den gefundenen Gegenstand oder die Art des Eintrags, mit einem
Ring in der Farbe der Art. Die Größe wird in den Optionen eingestellt.

Notizen mit gespeicherter Position können ebenfalls als Markierungen erscheinen;
dafür sorgt **Notizen auf der Weltkarte zeigen**. Ist **TomTom** installiert und die
Option aktiv, werden Waypoints dort gesetzt und der Pfeil zeigt den Weg; sonst wird
die normale Kartenmarkierung des Spiels verwendet.

![Kartenmarkierungen](../../Artwork/Screen/MapPins.jpg)

## Tooltips und kleine Fenster

**Erfasste Werte im Tooltip anzeigen** ergänzt den Blizzard-Einheitentooltip um
Killzahlen und Sichtungen von Kreaturen sowie Begegnungen mit Spielern. Item- und
Objekt-Tooltips zeigen ebenfalls Feldbuch-Informationen, wo sie sinnvoll sind.

Das Fähigkeitenfenster für die anvisierte Kreatur ist ein separates, verschiebbares
Fenster. Es wird in [Tabs und ihre Einträge](tabs.md#fähigkeiten) beschrieben und kann
in den [Optionen](options.md) aktiviert und positioniert werden.

Mit diesen Werkzeugen kannst du die Tabs selbst lesen.

---

[← Kapitel 1: Erste Schritte](getting-started.md) · [Inhaltsverzeichnis](index.md) ·
[Kapitel 3: Tabs und ihre Einträge →](tabs.md)
