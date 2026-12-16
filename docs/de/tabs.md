# Kapitel 3: Tabs und ihre Einträge

**Kapitel 3 von 7** · [← Zurück: Kapitel 2](interface.md) · [Inhaltsverzeichnis](index.md) · [Weiter: Kapitel 4 →](recording.md)

Nach den gemeinsamen Werkzeugen der Oberfläche kommen die Tabs selbst. Jeder Tab hat
eine Liste und für die meisten Einträge eine Detailansicht. Derselbe Eintrag ist oft
aus mehreren Tabs erreichbar; ein Klick auf einen verlinkten Eintrag öffnet dessen
eigenen Datensatz. Dieses Kapitel geht die Tabs der Reihe nach durch.

## Ziele

**Ziel setzen** in der Detailansicht einer Kreatur, eines Gegenstands, Rezepts, einer
Quest, einer Angelstelle oder einer Rohstoffstelle markiert den Eintrag mit einem
Stern, auch in seiner Liste. Eine Kachel auf der Übersicht zählt die offenen Ziele,
nennt das neueste mit seinem Fortschritt (zum Beispiel „1 Drop fehlt" oder die beste
Dropchance) und listet alle Ziele im Tooltip. Ein Klick öffnet den Ziel-Tab
(`/ff goals`), der alle Ziele mit offenen zuerst zeigt.

Der Fortschritt hängt von der Art ab:

- **Gegenstände** zeigen die beste erfasste Dropchance oder eine andere Quelle, bis
  der Gegenstand in den Taschen oder der Bank liegt.
- **Kreaturen** zeigen, wie viele Zielgegenstände sie noch schulden, wann sie zuletzt
  gesehen wurden und bei seltenen Kreaturen, wann sie wieder fällig sind. Ein Kill
  nach dem Setzen des Ziels erledigt es, sobald kein Zielgegenstand mehr fehlt.
- **Rezepte** sind erreicht, wenn sie gelernt sind, **Quests**, wenn sie abgeschlossen
  sind.
- **Angel- und Rohstoffstellen** bleiben Lesezeichen.

Ein erreichtes Ziel wird im Chat gemeldet. **Erreichte Ziele entfernen** löscht sie.
Ziele gehören zum aktiven [Datenmodus](getting-started.md#account-modus-und-charakter-modus)
und erscheinen als eigener Datensatz auf der Seite [Daten](data.md).

![Ziele](../../Artwork/Screen/02_Goals.png)

## Suche

Der Tab **Suche** findet Notizen, Kreaturen, Gegenstände, Quests, Rezepte, Angel- und
Rohstoffstellen, Spieler, Schriftstücke und Sammlungseinträge in einer Liste, nach
Tab gruppiert. Die [Suchpräfixe](interface.md#suchpräfixe) wie `mob:` oder `zone:`
funktionieren auch ohne weiteren Text.

![Suche](../../Artwork/Screen/03_Search.png)

## Notizen

Notizen sind Freitext und gehören zum aktiven Datenmodus; im Charakter-Modus sind sie
pro Charakter. Sie werden während der Eingabe automatisch gespeichert und können
erstellt, bearbeitet, mit Schlagwörtern
versehen und durchsucht werden. Die Notizliste nutzt dieselbe Filterleiste wie die
anderen Listen: nach Schlagwort und Datum filtern, nach erstem Schlagwort oder der
Zone des Orts gruppieren und wie jede andere Liste sortieren.

Mit **Neue Notiz** wählst du über **Notiz speichern in**, ob die neue Notiz in den
Account-Modus (für alle Charaktere) oder in den Charakter-Modus (nur für diesen
Charakter) gehört. Die Ansicht wechselt zu der gewählten Zuordnung, damit die Notiz
sofort erscheint. Bei einer vorhandenen Notiz ist die Auswahl festgelegt und nicht mehr
änderbar. Notizen, die über **Notiz hinzufügen** in der Detailansicht einer Kreatur,
eines Gegenstands, einer Quest, eines Rezepts, einer Angel- oder Rohstoffstelle oder
eines Spielers entstehen, gehören zum jeweils aktiven Modus. Der Eintrag listet seine
Notizen, und die Notiz öffnet den Eintrag wieder.

Shift-Klick auf einen Gegenstand, eine Quest oder einen Zauber fügt dessen Link in
den Notiztext ein, solange dieser den Fokus hat. Die verlinkten Einträge stehen unter
dem Text und öffnen ihre eigenen Datensätze.

**Ort setzen** speichert die aktuelle Position mit der Notiz. `/ff note <Text>` schreibt
eine Notiz mit diesem Text an der aktuellen Position, `/ff note` allein öffnet eine
neue Notiz. Notizen mit Ort erscheinen als [Kartenmarkierungen](interface.md#orte-und-weltkarte),
wenn diese Option aktiv ist.

![Notizen](../../Artwork/Screen/13_Notes.png)

## Sammlung

Reittiere und Kampfhaustiere werden aus den Journal-Fenstern des Clients gelesen.
Gegenstände und Spielzeuge können über ID oder Item-Link verfolgt werden. Der Besitz
wird bei Bedarf neu berechnet statt in SavedVariables gespeichert, entspricht also
immer dem aktuellen Clientzustand. Verfolgte Gegenstände werden in den
[Datenmodus](getting-started.md#account-modus-und-charakter-modus) geschrieben, der beim
Hinzufügen aktiv ist.

![Sammlung](../../Artwork/Screen/11_Collection.png)

## Bestiarium

Das Bestiarium gehört zum aktiven Datenmodus; im Charakter-Modus zeigt es nur die
Kreaturen dieses Charakters. Es erfasst Ziele, Mouseover-Kreaturen und, wenn
aktiviert, Kreaturen mit Namensplakette. Angreifbare Kreaturen erscheinen als **Mobs** mit
Killzahl, letztem Kill, Beute, geplündertem Geld und Zonen. Sortierbar sind sie nach
Name, durchschnittlichem Geld oder Gesamtwert pro Kill (Geld plus Händlerwert der
Beute). Freundliche Kreaturen stehen als **NPCs** mit Sichtungen. In der Detailansicht
wird ein 3D-Modell angezeigt.

Händler-NPCs speichern ihren Händlertyp — die vorherrschende Gegenstandsklasse ihres
Sortiments — sowie ihr Sortiment mit Verkaufspreisen. Begrenzte Gegenstände werden mit
der verbleibenden Menge hervorgehoben, der Filter **Händler** gruppiert Händler nach
Typ.

![Bestiarium](../../Artwork/Screen/04_Bestiary.png)

### Dienste und seltene Kreaturen

Wer das Fenster eines Flugmeisters, Trainers, Bankiers, Stallmeisters oder
Auktionators öffnet, einen Händler mit Reparatur nutzt oder eine Herberge als Heimat
bestätigt, speichert diesen Dienst mit dem exakten Ort auf dem NPC. Gastwirte werden
nur erkannt, wenn du dort den Ruhestein bindest. Der Filter **Dienst** listet NPCs nach
Dienst, und die Übersicht zeigt die Dienste des aktuellen Orts.

Seltene Kreaturen behalten die Zeiten ihrer letzten fünf Sichtungen. Die Detailansicht
sagt, wie lange eine Begegnung her ist und schätzt aus mindestens zwei Sichtungen im
Abstand von fünf Minuten, wie oft sie auftaucht. Das Bestiarium kann nach letzter
Sichtung sortiert werden, und die Übersicht listet die seltenen Kreaturen eines Orts.
Eine Sichtung wird im Chat mit Warnton gemeldet, höchstens einmal alle zehn Minuten
pro Kreatur. **Seltene Gegner melden** schaltet das ab.

### Fähigkeiten

Mobs speichern auch ihre Zauber, Schwächungen und Stärkungen mit ihren Effekten
(Kontrolle, Kampf) und Bannart. Das Fähigkeitenfenster zeigt sie für die anvisierte
Kreatur. Es lässt sich verschieben, solange das Schloss unten rechts offen ist.
`/ff target` hält es auch ohne Ziel offen, bis es wieder geschlossen wird, auch nach
einem Neuladen, und die Option **Fähigkeiten des Ziels anzeigen** schaltet es ab.

Der Client verschließt das Kampflog für Addons und verbirgt Zauber und Auren von
Kreaturen während des Kampfes. Daher gibt es mehrere Quellen:

- Zauber des Ziels werden live gezählt, meist ohne Zaubernamen;
- noch aktive Auren werden nach Ende des Kampfes gelesen;
- Zauber, die Schaden verursacht oder geheilt haben, stammen aus dem eigenen
  Schadensmesser des Clients, der dafür eingeschaltet sein muss;
- nach deinem Tod ergänzt die Todeszusammenfassung die Zauber, die dich trafen.

Ein Effekt, der keinen Schaden verursacht und vor dem Kampfende endet, zählt daher nur
in der Zauberanzahl. Kontrolleffekte auf dich (Betäubung, Furcht, Stille, ...) werden
beim Beginn gelesen, sind aber laut Client Dokumentation verborgen. Sie zählen für
ihren Verursacher oder, falls unbekannt, für den einzigen Gegner mit Namensplakette,
der kämpft. Angreifer, die in
demselben Kampf denselben Namen wie eine andere Kreatur tragen, werden übersprungen.

Eine Kreatur gilt als fliehend, sobald ihr Emote („... versucht zu fliehen!") in einem
Kampf erscheint. Effekte werden aus dem Zaubertext gelesen. Es werden nur die Muster
der **Clientsprache** verwendet, ein deutscher Client prüft also nicht zusätzlich die
englischen Texte.

## Gegenstände

Der Tab **Gegenstände** ist eine kontoweite Liste jedes Gegenstands, der gedroppt, als
Questbelohnung vergeben, von einem Händler verkauft, dir zugeschickt, getragen oder in
deinen Taschen, deiner Bank oder einem geöffneten Gildenbankfach gefunden wurde. Im
Charakter-Modus zeigt er nur die Gegenstandsbeobachtungen dieses Charakters.
Gegenstände im Auktionshaus werden nicht erfasst; ein Kauf wird gespeichert, sobald
der Gegenstand im Postfach liegt. Zugeschickte, gekaufte, getragene und gelagerte
Gegenstände zählen nicht als Funde. Gegenstände gegen Nachnahme werden nach der
Bezahlung erfasst.

Die Detailansicht listet in einklappbaren Gruppen:

- die Händler, die den Gegenstand verkaufen, nach Zone, mit ihren Preisen;
- die Mobs, die ihn droppen, nach Zone, mit der höchsten Dropchance zuerst;
- die Quests, die ihn benötigen oder belohnen;
- die Rezepte, die ihn benötigen.

Die Farbe einer Dropchance zeigt ihre Aussagekraft: rot unter 15 Drops, gelb ab 15
(etwa innerhalb von 50 %) und grün ab 60 (etwa innerhalb von 25 %). Einträge in den
Detailansichten von Gegenständen, Bestiarium und Rezepten öffnen jeweils ihren
eigenen Datensatz.

Questgegenstände, Gegenstände, die eine Quest starten, und gewöhnliche
Questgegenstände werden auf dem Symbol markiert. Benötigte Gegenstände werden anhand
des Namens aus dem Questlog und aus dem Abgabefenster erkannt, sobald sie im
Gegenstände-Tab liegen.

Questbelohnungen werden bei der bestätigten Abgabe (`QUEST_TURNED_IN`) gezählt. Die
gewählte Option stammt aus dem Belohnungsdialog, feste Belohnungen zählen immer.
Währungs- und Rufbelohnungen werden nicht erfasst.

![Gegenstände](../../Artwork/Screen/07_Items.png)

## Quests

Quests des aktiven Datenmodus werden mit Status, Stufe, Startgeber, Abgeber, Zielen,
benötigten Gegenständen, erhaltenen Belohnungen und Orten erfasst. Quests, die bereits
im Log stehen, werden ohne Startgeber hinzugefügt. Benötigte Gegenstände werden aus
dem Questlog nach Namen und aus dem Abgabefenster erkannt, sobald sie im
Gegenstände-Tab liegen.

![Quests](../../Artwork/Screen/05_Quests.png)

## Bibliothek

Jedes Buch und Schriftstück, das du im Client öffnest, wird erfasst. Alle Seiten
werden automatisch aufgenommen, solange du das nicht abschaltest; vollständige
Schriftstücke werden bei späteren Besuchen nicht erneut durchgeblättert. Du kannst sie
listen, den Seitentext durchsuchen und alle Seiten eines Schriftstücks auf einem
Pergamentblatt lesen.

Post und Briefe werden ignoriert, und das automatische Umblättern pausiert, solange
das Buchfenster von DialogueUI offen ist. Ist das optionale Addon **Spoken Readables**
installiert, startet eine Schaltfläche **Vorlesen** die Erzählung ab der Seite, zu der
du gescrollt hast.

**Kopieren & markieren** öffnet den Text des Schriftstücks in einem Fenster. Das Spiel
hat keinen Zugriff auf die Zwischenablage, deshalb erscheint der ganze Text markiert:
Strg+C kopiert ihn. Wähle mit der Maus eine Stelle aus, um nur diese zu kopieren. Der
Textmarker färbt die ausgewählte Stelle rot, grün, blau oder violett; **Markierung
entfernen** hebt Markierungen in der Auswahl wieder auf. Markierte Stellen erscheinen in
ihrer Tinte auf dem Pergament, und **Markierte Stellen** listet alle zum Kopieren auf.
Eine Markierung merkt sich ihre Worte und bleibt deshalb auch dann auf ihnen, wenn die
Seite neu erfasst wird.

![Bibliothek](../../Artwork/Screen/12_Library.png)

## Rezepte

Rezepte werden erfasst, wenn du ein Rezept lernst oder ein Berufefenster öffnest: das
Ergebnis, die Zutaten mit ihren Mengen und ob das Rezept gelernt ist. Es werden nur
gelernte Rezepte und solche, deren Rezeptgegenstand im Gegenstände-Tab liegt,
aufgelistet, nicht alles, was ein Beruf lehren kann. Wie alle Einträge folgen Rezepte
dem Datenmodus: Der Charaktermodus listet nur, was dieser Charakter erfasst hat. Der
Lernzustand ist pro Charakter.

Jedes Rezept nennt seine Quelle: **Lehrer**, wenn es beim Lehrer gelernt wurde, oder den
Rezeptgegenstand mit seiner Herkunft (Händler, Beute, Quest). Die Detailansicht verlinkt
den Rezeptgegenstand und die Händler, Kreaturen und Quests, von denen er stammt.
„Unbekannte Quelle“ steht bei Rezepten, die vor der Erfassung gelernt wurden. Der
Gegenstände-Tab zeigt, welche Rezepte einen Gegenstand benötigen.

![Rezepte](../../Artwork/Screen/10_Recipes.png)

## Angeln

Angeln erfasst jeden Ort, an dem du etwas gefangen hast, nach Zone und Unterzone: die
Zahl der Fänge, die Chance jedes Gegenstands mit denselben Farben wie bei Dropchancen,
deine Angelfertigkeit bei den Fängen und die Stellen auf der Karte. Die Suche findet
einen Ort nach seinem Fisch, und der Gegenstände-Tab listet, wo ein Gegenstand
gefangen wurde.

Nur Plünderfenster zählen als Fang, Würfe ohne Fang werden nicht erfasst. Fischschwärme
werden nicht von offenen Gewässern unterschieden.

![Angeln](../../Artwork/Screen/09_Fishing.png)

## Rohstoffe

Rohstoffe erfassen jeden Ort, an dem du Kräuter geerntet, Erz abgebaut oder Tiere
gehäutet hast, nach Zone und Unterzone: jedes Kraut, jeden Ader und jede Kreatur mit
der Zahl der Ernten, den Chancen ihrer Gegenstände, deiner Fertigkeit beim Sammeln und
den Positionen der Funde (bis zu 20 pro Quelle und Ort; nah beieinander liegende Funde
werden zusammengefasst). Die Liste lässt sich nach Beruf filtern.

Eine Ernte zählt, wenn ihr Zauber ein Plünderfenster öffnet, also jede einzelne
Erschütterung einer Ader. Truhen und gewöhnliche Beute erscheinen nicht.

![Rohstoffe](../../Artwork/Screen/08_Resources.png)

## Begegnungen

Begegnungen sind Spieler, mit denen du interagiert hast; jemanden nur zu sehen zählt
nicht.

- Eine Gruppe zählt jedes Mitglied einmal, bis du sie verlässt, außer in
  Schlachtfeldern und Arenen. Es zählen nur Gruppen, in denen du die Einladung
  angenommen oder selbst jemanden eingeladen hast. Gruppen, die von Layer-Addons wie
  ForeverLayerSwapCombined beigetreten oder gebildet wurden, zählen nie, ebenso wenig
  Spieler, die ein solches Addon in deine eigene Gruppe einlädt.
- Geöffnete Handelsfenster, Flüstern in beide Richtungen, Duellanfragen, gerichtete
  Emotes und Stärkungen zählen jeweils.
- Stärkungen sind hilfreiche Auren von mindestens 60 Sekunden, die du gegeben oder
  erhalten hast. Derselbe Zauber zwischen denselben Spielern zählt einmal in zehn
  Minuten, und das Auffrischen einer laufenden Stärkung zählt nicht. Stärkungen von
  Spielern, die nur vorbeilaufen, zählen auch, selbst wenn du sie nie im Ziel hattest.
- Auren und Chat, die der Client verbirgt, etwa im Kampf in Instanzen, fehlen.

Gespeichert werden nur die Namen in deinen SavedVariables; Flüster- und Emote-Texte
werden gar nicht gespeichert. Der Einheitentooltip eines bekannten Spielers zeigt die
Begegnungen.

Ein Rechtsklick auf einen Spieler in der Liste öffnet das Spielermenü des Spiels wie
bei einem Namen im Chat: Anflüstern, Einladen, als Freund hinzufügen, Ignorieren und
so weiter.

![Begegnungen](../../Artwork/Screen/06_Encounters.png)

## Chronik

Die Chronik ist ein Tagebuch des aktiven Datenmodus, Tag für Tag und nach Monaten
gruppiert. Neue Kreaturen, seltene Kreaturen, Gegenstände, Rezepte, Schriftstücke,
Angel- und Rohstoffstellen, getroffene Spieler, geschriebene Notizen sowie angenommene
und abgeschlossene Quests stammen aus Daten, die die anderen Tabs bereits führen.
Deshalb umfasst die Chronik auch die Zeit vor ihrer Einführung.

Stufenaufstiege, Tode (mit der Kreatur, die dich in der Todeszusammenfassung am
häufigsten traf), entdeckte Gebiete, neue Flugrouten und das Binden des Ruhesteins
werden ab dieser Version erfasst, jeweils mit dem Ort des Geschehens.

Einträge öffnen ihren Datensatz oder zeigen seinen Ort auf der Karte, und ein Filter
wählt die Arten der Ereignisse.

![Chronik](../../Artwork/Screen/14_Chronicle.png)

Alles, was hier erscheint, stammt aus der Aufzeichnung im Hintergrund. Wie sie läuft,
beschreibt das nächste Kapitel.

---

[← Kapitel 2: Die Oberfläche](interface.md) · [Inhaltsverzeichnis](index.md) ·
[Kapitel 4: Erfassung →](recording.md)
