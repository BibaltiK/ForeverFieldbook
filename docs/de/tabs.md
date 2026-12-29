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

Der Tab **Suche** findet Notizen, Kreaturen, Gegenstände, Quests, Rezepte, Herstellungen,
Angel- und Rohstoffstellen, Spieler, Schriftstücke, Handlungsstränge und Sammlungseinträge in einer Liste, nach
Tab gruppiert. Die [Suchpräfixe](interface.md#suchpräfixe) wie `mob:` oder `zone:`
funktionieren auch ohne weiteren Text.

![Suche](../../Artwork/Screen/03_Search.png)

## Notizen

Notizen sind Freitext und gehören zum aktiven Datenmodus; im Charakter-Modus sind sie
pro Charakter. Sie haben einen Titel, Schlagwörter (durch Kommas getrennt) und einen
Text und können erstellt, bearbeitet und durchsucht werden. Die Notizliste nutzt
dieselbe Filterleiste wie die anderen Listen: nach Schlagwort und Datum filtern, nach
erstem Schlagwort oder der Zone des Orts gruppieren und wie jede andere Liste
sortieren.

Änderungen bleiben nur erhalten, wenn du **Speichern** drückst. Verlässt du eine Notiz
mit ungespeicherten Änderungen, fragt das Feldbuch, ob du sie speichern, verwerfen oder
bei der Notiz bleiben willst. **Löschen** löscht die Notiz nach einer Rückfrage.

Mit **Neue Notiz** wählst du über **Notiz speichern in**, ob die neue Notiz in den
Account-Modus (für alle Charaktere) oder in den Charakter-Modus (nur für diesen
Charakter) gehört. Die Ansicht wechselt zu der gewählten Zuordnung, damit die Notiz
sofort erscheint. Bei einer vorhandenen Notiz ist die Auswahl festgelegt und nicht mehr
änderbar. Notizen, die über **Notiz anlegen** in der Detailansicht einer Kreatur,
eines Gegenstands, einer Quest, eines Rezepts, einer Angel- oder Rohstoffstelle oder
eines Spielers entstehen, gehören zum jeweils aktiven Modus. Der Eintrag listet seine
Notizen, und die Notiz öffnet den Eintrag wieder; **Lösen** entfernt diese Verknüpfung.

Shift-Klick auf einen Gegenstand, eine Quest oder einen Zauber fügt dessen Link in
den Notiztext ein, solange dieser den Fokus hat. Die verlinkten Einträge stehen unter
**Erwähnt** und öffnen ihre eigenen Datensätze.

**Ort setzen** speichert die aktuelle Position mit der Notiz. Ein Klick auf den Ort
zeigt ihn auf der Weltkarte, ein Rechtsklick setzt einen Waypoint, und **Entfernen**
nimmt den Ort wieder von der Notiz. `/ff note <Text>` schreibt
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

Die Schaltflächen über der Liste wechseln zwischen allen Einträgen, Reittieren,
Haustieren und verfolgten Gegenständen; der Filter zeigt gesammelte oder fehlende
Einträge. Um einen Gegenstand oder ein Spielzeug zu verfolgen, gib seine Item-ID oder
seinen Link ein und drücke **Enter** oder **Gegenstand verfolgen**. **Nicht mehr
verfolgen** in der Detailansicht beendet das Verfolgen.

![Sammlung](../../Artwork/Screen/11_Collection.png)

## Bestiarium

Das Bestiarium gehört zum aktiven Datenmodus; im Charakter-Modus zeigt es nur die
Kreaturen dieses Charakters. Es erfasst Ziele, Mouseover-Kreaturen und, wenn
aktiviert, Kreaturen mit Namensplakette. Angreifbare Kreaturen erscheinen als **Mobs** mit
Killzahl, letztem Kill, Beute, geplündertem Geld und Zonen. Sortierbar sind sie nach
Name, durchschnittlichem Geld oder Gesamtwert pro Kill (Geld plus Händlerwert der
Beute, die du genommen hast: ein Gegenstand, um den noch gewürfelt wird, zählt erst,
wenn er dir gehört, und in einer Instanz, sobald er in deinen Taschen ist). Freundliche Kreaturen stehen als **NPCs** mit Sichtungen. In der Detailansicht
wird ein 3D-Modell angezeigt. **Vergessen** löscht eine Kreatur sofort, ohne
Rückfrage.

Händler-NPCs speichern ihren Händlertyp — die vorherrschende Gegenstandsklasse ihres
Sortiments — sowie ihr Sortiment mit Verkaufspreisen. Begrenzte Gegenstände werden mit
der verbleibenden Menge hervorgehoben, der Filter **Händler** gruppiert Händler nach
Typ.

Nennen Questtexte oder Schriften eine Kreatur, listet ihre Detailansicht das unter
**Erwähnt in**: ihren Eintrag im Register der [Überlieferung](#überlieferung) und die
Handlungsstränge, deren Quests sie nennen.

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
einem Neuladen; so ist es von Anfang an offen. Die Option **Fähigkeiten des Ziels
anzeigen** schaltet es ab.

Der Client verschließt das Kampflog für Addons und verbirgt Zauber und Auren von
Kreaturen während des Kampfes. Daher gibt es mehrere Quellen:

- Zauber des Ziels werden live gezählt, meist ohne Zaubernamen;
- noch aktive Auren werden nach Ende des Kampfes gelesen;
- Zauber, die Schaden verursacht oder geheilt haben, stammen aus dem eigenen
  Schadensmesser des Clients, der dafür eingeschaltet sein muss;
- nach deinem Tod ergänzt die Todeszusammenfassung die Zauber, die dich trafen.

Ein Effekt, der keinen Schaden verursacht und vor dem Kampfende endet, zählt daher nur
in der Zauberanzahl. Bei Kontrolleffekten auf dich (Betäubung, Furcht, Entwaffnen, ...)
hält der Client Zauber und Art fast immer geheim. Das Feldbuch merkt aber, dass einer
begonnen hat, und kennzeichnet den Gegner mit **Wirkt Kontrolleffekte**: Der Effekt zählt für
seinen Verursacher oder, falls unbekannt, für den einzigen Gegner mit Namensplakette,
der kämpft. Ist der Zauber selbst aus einer anderen Quelle bekannt, nennen sein Text
oder der Client die Art, etwa Betäubung oder Furcht. Angreifer, die in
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

Die Detailansicht zeigt den günstigsten Händlerpreis und, wenn **Auktionspreise
anzeigen** an ist, den Auktionspreis des Preis-Addons, das du nutzt: Auctionator,
TradeSkillMaster, AuctionMaster, Auction House DataBase oder Auctioneer, in dieser
Reihenfolge gefragt. In Klammern folgen das Addon und das Alter seines Preises, etwa
„Auctionator, vor 3 T“. Das Fieldbook durchsucht das Auktionshaus nicht und speichert
keine Auktionspreise.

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
Gegenstände-Tab liegen. Ein Startgegenstand wird am Lootfenster oder am Questfenster
erkannt, das er öffnet. Die Detailansicht eines Gegenstands nennt die Quest, die er
startet, und listet die Quests, für die er benötigt wird, die ihn beim Annehmen
übergeben haben und die ihn als Belohnung gaben. Unter **Erhalten von** steht der
Questgeber, der ihn beim Annehmen übergeben hat, auch bei automatisch angenommenen
Quests.

Questbelohnungen werden bei der bestätigten Abgabe (`QUEST_TURNED_IN`) gezählt. Die
gewählte Option stammt aus dem Belohnungsdialog, feste Belohnungen zählen immer.
Währungs- und Rufbelohnungen werden nicht erfasst.

![Gegenstände](../../Artwork/Screen/07_Items.png)

## Quests

Quests des aktiven Datenmodus werden mit Status, Stufe, Startgeber, Abgeber, Zielen,
beim Annehmen übergebenen Gegenständen, benötigten Gegenständen, erhaltenen Belohnungen und Orten erfasst. Quests, die bereits
im Log stehen, werden ohne Startgeber hinzugefügt. Benötigte Gegenstände werden aus
dem Questlog nach Namen und aus dem Abgabefenster erkannt, sobald sie im
Gegenstände-Tab liegen. Ein Ziel, das ein erfasstes Rezept oder dessen Gegenstand nennt,
öffnet dieses Rezept; ein gelerntes Rezept hat Vorrang vor einem nur gesehenen. Der
Taschenknopf oben rechts nimmt auf, was die Quest braucht: ihre benötigten Gegenstände,
bei einem Ziel mit Rezept das Ergebnis eines gelernten Rezepts oder, solange du es nicht
kennst, das Rezept zum Lernen. Einen Gegenstand, den du noch nie gesehen hast, nimmt er
mit seinem Namen auf, weil Quests keine Gegenstands-ID nennen; sobald er im
Gegenstände-Tab liegt oder ein Rezept dieses Namens erfasst ist, wird daraus eine normale
Besorgung mit Bestand und Quellen: hergestellt, sobald du das Rezept kennst, sonst erst
gelernt. Die
Besorgungen einer Quest stehen gruppiert unter ihrem Namen, der zeigt, wie viele davon
erledigt sind, und die Quest öffnet. Das Fenster zeigt nur Quests, für die du etwas
herstellst oder ein Rezept lernst, mit allem, was sie brauchen, denn die anderen zeigt
die Zielverfolgung; die Option **Auch Quests ohne Herstellung zeigen** zeigt alle. Ihr
Rechtsklickmenü blendet alle aus oder entfernt
sie. Steht die Quest schon auf der Liste, fragt das Feldbuch vor dem erneuten Hinzufügen
nach, da sich die Mengen addieren. Mit der Option **Besorgungen angenommener Quests
hinzufügen** (standardmäßig an) kommt der Bedarf beim Annehmen von selbst dazu; Abgeben oder Abbrechen
einer Quest entfernt ihre Besorgungen immer.

### Questtexte und Questreihen

Das Feldbuch behält, was die Fenster einer Quest sagen: ihre **Beschreibung** und ihr
**Ziel** beim Anbieten, den Text des **Fortschritts**- und den des **Abschluss**fensters.
Für Quests, die schon im Log stehen, kommen Beschreibung und Ziel aus dem Log. Das Spiel
zeigt diese Texte nur, solange das Fenster offen ist oder die Quest im Log steht; deshalb
werden sie für den ganzen Account gespeichert, und eine Quest zeigt sie, sobald sie im
aktiven Datenmodus erfasst ist. Der Name deines Charakters wird als Platzhalter
gespeichert und zeigt den Namen des Charakters, der liest. Die Detailansicht listet die
Teile unter **Questtext**: Der Tooltip zeigt einen Teil, ein Klick öffnet ihn in einem
Fenster zum Lesen und Kopieren. Eine Quest, die das Log verlassen hat, zeigt ihr
gespeichertes Ziel im Tooltip. Ist das optionale Addon **QuestieDB** installiert, zeigt eine
erfasste Quest ohne gespeichertes Ziel das Ziel aus QuestieDB, als **Ziel (QuestieDB)**; es
wird nicht gespeichert, und ein Text aus dem Questfenster hat Vorrang. Beschreibung und
Abschluss liefert QuestieDB nicht.

Ein Teil, den das Questfenster noch nicht geliefert hat, zeigt einen **hinterlegten Text**
des Fieldbooks, markiert etwa als **Beschreibung (hinterlegt)**: von Spoken in WoW Forever
aufgezeichnete Texte, ergänzt aus vmangos und AzerothCore (die eigenen Quests von WoW Forever ohne Ziel), auf Deutsch für deutsche Clients und
auf Englisch für alle anderen. Sie stecken in den bei Bedarf geladenen Addons
`ForeverFieldbook_QuestTexts_deDE` und `ForeverFieldbook_QuestTexts_enUS`, die erst laden,
wenn ein Questtext, ein Strang oder eine Suche der Überlieferung sie braucht, nie im Kampf.
Hinterlegter Fortschritt und Abschluss erscheinen erst, wenn du die Quest abgegeben hast, damit
sie nicht verraten, wie eine Quest endet. Hinterlegte Texte werden nie gespeichert: Sobald das Questfenster einen Teil liefert,
ersetzt der Text des Spiels ihn.

Wo das Spiel eine **Questreihe** nennt, zeigt die Detailansicht sie und verlinkt die
erfassten Quests **davor** und **danach**; Quests der Reihe, die du nie getroffen hast,
erscheinen nicht. Ohne Questreihe folgt eine Quest auf die vorige, wenn du sie innerhalb
von zwei Minuten nach deren Abgabe bei demjenigen annimmst, der sie entgegengenommen hat,
wenn sie von einem Gegenstand startet, den jene Quest als Belohnung gab oder übergab, oder
wenn jene Quest einen Gegenstand übergab, den sie benötigt.

Quests, die dein Charakter abgeschlossen hat, bevor sie erfasst wurden, werden nach dem
Login einmal nachgetragen, mit Titel und Questreihe, aber ohne Datum; in der Chronik
erscheinen sie daher nicht. Ihre Texte lassen sich nicht nachholen.

Mit dem optionalen Addon **Spoken** und seinen Questsprachpaketen spielt **Vorlesen**
unten links in der Detailansicht die Quest so ab wie Spokens Kompendium; **Stopp** beendet
es.

Die Gruppe **Handlungsstrang** verlinkt den Strang der [Überlieferung](#überlieferung), zu
dem die Quest gehört. Eine Quest in keinem Strang zeigt dort **In keinem Strang**; ein
Rechtsklick auf diese Zeile oder auf die Quest in der Liste verschiebt sie in einen Strang
oder einen neuen.

![Quests](../../Artwork/Screen/05_Quests.png)

## Bibliothek

Jedes Buch und Schriftstück, das du im Client öffnest, wird erfasst. Alle Seiten
werden automatisch aufgenommen, solange du das nicht abschaltest; vollständige
Schriftstücke werden bei späteren Besuchen nicht erneut durchgeblättert. Du kannst sie
listen, den Seitentext durchsuchen und alle Seiten eines Schriftstücks auf einem
Pergamentblatt lesen; jede Seite zeigt ihre Nummer.

**Anzeigen** im Filtermenü listet alle Schriftstücke, nur Bücher, nur einseitige
Schriftstücke oder die nur teilweise erfassten. Die Liste sortiert A–Z oder nach dem
zuletzt Gelesenen. Standardmäßig gruppiert sie nach Kontinent und Zone, wie das
„Kompendium von Azeroth“ von Spoken Readables: Jeder Kontinent klappt zu seinen Zonen
auf, Schriftstücke ohne Zone stehen am Ende. **Gruppieren nach** bietet auch nur Zone oder
keine Gruppierung. Eine Suche klappt alle Gruppen auf, damit kein Treffer unter einer
eingeklappten Überschrift verborgen bleibt. Der Zurücksetzen-Knopf neben **Filter** stellt
alle Schriftstücke, A–Z und Kontinent und Zone wieder her. Einseitige Schriftstücke tragen ein
Schriftrollen-Symbol, Bücher mit mehreren Seiten ein Buch, auch in Links aus anderen
Tabs und in der Chronik. **Vergessen** löscht ein Schriftstück nach einer Rückfrage.

Post und Briefe werden ignoriert, und das automatische Umblättern pausiert, solange
das Buchfenster von DialogueUI offen ist. Ist das optionale Addon **Spoken Readables**
installiert, startet eine Schaltfläche **Vorlesen** die Erzählung ab der Seite, zu der
du gescrollt hast.

Über den Seiten zeigt die Detailansicht, woher ein Schriftstück stammt:

- **Herkunft:** der Gegenstand, aus dem es gelesen wurde, oder der Ort mit Koordinaten,
  an dem es in der Welt gefunden wurde, und der Dungeon, wenn es dort gelesen wurde.
  Schriftstücke, die vorher erfasst wurden, nennen nur ihre Zonen.
- **Erhalten von:** bei einem Gegenstand der Questgeber, der ihn beim Annehmen der
  Quest übergeben hat, die Quest, die ihn als Belohnung gab, Händler, Kreaturen, die
  ihn fallen ließen, oder das Objekt, an dem er gesammelt wurde.
- **Quests:** die Quests, die der Gegenstand startet, mit denen er kam, für die er
  benötigt wird oder die ihn belohnten; bei einem Objekt die Quests, die dort beginnen
  oder abgegeben werden.
- **Abgabe bei:** an wen der Gegenstand zurückgeht, sobald das Ende seiner Quest
  bekannt ist.
- **Handlungsstränge:** die Stränge der [Überlieferung](#überlieferung), die das
  Schriftstück als Hintergrund zeigen, weil es ihre seltenen Personen, Orte, Gruppen oder
  Gegenstände nennt.

Ein Klick öffnet den Eintrag in seinem Tab oder zeigt den Ort auf der Karte; ein
Rechtsklick auf einen Ort setzt einen Wegpunkt. **Auf Karte zeigen** unter der Liste
zeigt die Fundorte des Schriftstücks zusammen mit den Kreaturen, bei denen es
abgegeben wird, soweit ihre Orte bekannt sind.

**Kopieren & markieren** öffnet den Text des Schriftstücks in einem Fenster. Das Spiel
hat keinen Zugriff auf die Zwischenablage, deshalb erscheint der ganze Text markiert:
Strg+C kopiert ihn. Wähle mit der Maus eine Stelle aus, um nur diese zu kopieren. Der
Textmarker färbt die ausgewählte Stelle rot, grün, blau oder violett; **Markierung
entfernen** hebt Markierungen in der Auswahl wieder auf. Markierte Stellen erscheinen in
ihrer Tinte auf dem Pergament, und **Markierte Stellen** listet alle zum Kopieren auf.
Eine Markierung merkt sich ihre Worte und bleibt deshalb auch dann auf ihnen, wenn die
Seite neu erfasst wird.

![Bibliothek](../../Artwork/Screen/12_Library.png)

## Überlieferung

Der Tab „Überlieferung“ erzählt die Geschichten hinter deinen Quests. Alles darin stammt
aus deinen eigenen Aufzeichnungen: Questtexte, Questreihen, die Kreaturen des
Bestiariums, die Zonen und Gegenstände, die du kennst, und die Schriften deiner
Bibliothek. Nichts davon liefert das Addon mit, und Teile einer Geschichte, die du noch
nicht erlebt hast, erscheinen nicht.

**Handlungsstränge** bündeln Quests, die zusammengehören:

- Quests eines Handlungsstrangs des Warcraft Wiki, der mit dem Addon geliefert wird (siehe
  [mitgelieferte Daten](data.md#mitgelieferte-daten-zu-geschichten)), bilden immer einen
  Strang. Er heißt wie die erste Quest daraus, die du erfasst hast, und seine Kapitel folgen
  der Reihenfolge der Geschichte, Nebenquests zuletzt. Es erscheinen nur Quests, die du
  erfasst hast. Zwei verschiedene Handlungsstränge verbinden Ketten, Questreihen oder
  gemeinsame Begriffe nie; das kannst nur du mit einer Korrektur.
- Quests einer Questreihe oder einer Kette, die du nacheinander angenommen hast, bilden
  immer einen Strang, benannt nach der Questreihe. Mit dem optionalen Addon QuestieDB folgt
  eine Quest auch der Quest, die QuestieDB als vorherige nennt.
- Andere Quests kommen in einen Strang, wenn ihre Texte dieselben **seltenen** Personen,
  Orte, Gruppen oder Gegenstände nennen. Ein Begriff zählt, wenn mindestens zwei und
  höchstens ein Zehntel deiner Questtexte (oder sechs) ihn nennen; Namen wie eine
  Hauptstadt bündeln deshalb nichts. Derselbe Questgeber oder Abgabeort und dasselbe
  Ziel erhöhen die Punktzahl.
- Gruppen sind Namensteile, die mehrere Kreaturen teilen, etwa „Defias“.

Die Liste zeigt jeden Strang mit seiner Hauptzone und der Zahl seiner Quests, gruppiert
nach Kontinent oder Zone, sortiert nach A-Z, Größe oder zuletzt erlebt, und gefiltert
nach Datum. Die Suche findet auch Titel und Texte der Quests. Auf dem Pergament ist jede
Quest ein Kapitel mit Beschreibung und Abschluss (fehlen beide, mit ihrem Ziel), mit dem
hinterlegten Text, wo du das Questfenster noch nicht geöffnet hast; ein solches Kapitel
weist darauf hin: zuerst
die Handlungsstränge in der Reihenfolge der Geschichte, Nebenquests zuletzt, dann die
Questreihen in ihrer Reihenfolge, dann die übrigen Quests in der Reihenfolge, in der du
sie erlebt hast. Unter
den Fakten listet die Detailansicht die **Kapitel**, die **Beteiligten** (die seltenen
Begriffe des Strangs, die das Register öffnen) und den **Hintergrund**: Schriften deiner
Bibliothek, die dieselben seltenen Begriffe nennen.

Die Bündelung geschieht automatisch und lässt sich korrigieren; deine Korrekturen haben
immer Vorrang und gelten für den ganzen Account:

- Ein Rechtsklick auf ein Kapitel verschiebt es in einen anderen oder neuen Strang, nimmt
  es aus allen Strängen, gibt es der automatischen Bündelung zurück oder liest es vor.
- Eine Quest in keinem Strang kommt von Hand in einen: Rechtsklick auf sie in der Liste des
  Tabs Quests oder auf **In keinem Strang** in ihrer Detailansicht, dann **In Strang
  verschieben**.
- **Korrigieren …** benennt den Strang um, legt ihn mit einem anderen zusammen oder nimmt
  alle Korrekturen zurück.
- Ein Rechtsklick auf einen Beteiligten hört auf, nach diesem Begriff zu bündeln, oder
  erlaubt es wieder.

Das **Register** listet jede Person, jeden Ort, jede Gruppe und jeden Gegenstand, die
deine Questtexte und Schriften nennen, gefiltert nach Art unter **Register zeigt**. Ein
Begriff öffnet seinen Eintrag im Bestiarium oder bei den Gegenständen, die Stränge, in
denen er vorkommt, die Quests, die eine Person vergibt und annimmt, und die Quests und
Schriften, die ihn nennen. Die Detailansichten von Bestiarium, Bibliothek und Quests
verweisen zurück: **Erwähnt in** bei einer Kreatur, **Handlungsstränge** bei einer Schrift
und **Handlungsstrang** bei einer Quest; eine Quest, die aus allen Strängen genommen
wurde, gibt ein Klick dort der Bündelung zurück.

Mit dem optionalen Addon **Spoken** und seinen Questsprachpaketen spielt **Vorlesen** alle
Kapitel eines Strangs der Reihe nach ab; **Stopp** beendet es.

![Überlieferung](../../Artwork/Screen/17_Lore.png)

## Rezepte

Rezepte werden erfasst, wenn du ein Rezept lernst oder ein Berufefenster öffnest: das
Ergebnis, die Zutaten mit ihren Mengen und ob das Rezept gelernt ist. Es werden nur
gelernte Rezepte, solche, deren Rezeptgegenstand im Gegenstände-Tab liegt, und solche,
die eine noch nicht abgegebene Quest als Ziel nennt, aufgelistet, nicht alles, was ein
Beruf lehren kann. Dafür merkt sich das Feldbuch für den Account jedes Rezept, das ein
Berufefenster aufgelistet hat; eine später angenommene Quest oder ein später gesehener
Rezeptgegenstand (etwa beim Händler oder in der Beute) findet sein Rezept so, ohne dass
du das Fenster erneut öffnest, auch wenn es das Fenster eines anderen Charakters war.
Rezeptgegenstände eines Berufs, dessen Fenster noch nie offen war (auch eines, den du
nicht lernen kannst), listen ihr Rezept trotzdem als gesehen: mit dem Namen aus dem
Gegenstand („Pläne: …“), dem Beruf des Gegenstands und dem Gegenstand als Quelle.
Ergebnis und Zutaten stammen aus dem Tooltip des Gegenstands; eine Zutat, deren
Gegenstand noch unbekannt ist, steht ausgegraut mit ihrem Namen da, bis der Client sie
kennt. Zeigt der Tooltip „Bereits bekannt“, gilt das Rezept für diesen Charakter als
gelernt. Listet später ein Berufefenster das Rezept, ersetzt der
vollständige Eintrag diesen. Wie alle Einträge folgen Rezepte
dem Datenmodus: Der Charaktermodus listet nur, was dieser Charakter erfasst hat. Der
Lernzustand ist pro Charakter. Ein Rezept, das du verlernst, etwa weil du seinen Beruf
ablegst, bleibt erfasst, zählt aber nicht mehr als gelernt.

Sprichst du mit einem Berufslehrer, listet er seine Rezepte ebenfalls als gesehen, auch
die, die du (noch) nicht lernen kannst, etwa eines anderen Berufs oder über deiner
Fertigkeit. Rezepte, die der Lehrer als bereits bekannt zeigt, gelten als gelernt.
Erfasst wird nur, was der Filter des Lehrers anzeigt.

Jedes Rezept nennt seine Quelle: **Lehrer**, wenn ein Lehrer es beibringt, oder den
Rezeptgegenstand mit seiner Herkunft (Händler, Beute, Quest). Die Detailansicht verlinkt
den Rezeptgegenstand und die Händler, Kreaturen und Quests, von denen er stammt.
„Unbekannte Quelle“ steht bei Rezepten, die vor der Erfassung gelernt wurden. Der
Gegenstände-Tab zeigt, welche Rezepte einen Gegenstand benötigen.

![Rezepte](../../Artwork/Screen/10_Recipes.png)

## Berufe

Der Tab **Berufe** zählt ab der Installation, was du herstellst: jedes Rezept mit der
Zahl der Herstellungen und der dabei entstandenen Gegenstände, einschließlich der
zusätzlichen Gegenstände durch Multicraft. Verzauberungen zählen als Herstellung ohne
Gegenstände. Wie alle Einträge folgen Herstellungen dem Datenmodus; im Account-Modus
listet die Detailansicht zusätzlich die Herstellungen je Charakter.

Eine Leiste über der Liste zeigt jeden Herstellungsberuf dieses Charakters mit seiner
Fertigkeit; ihr Tooltip nennt die bekannten Rezepte und die bisherigen Herstellungen.
Ein Klick auf einen Beruf listet nur dessen Rezepte, ein zweiter Klick wieder alle. Die
Liste selbst enthält nur Rezepte. Der Statusfilter zeigt hergestellte Rezepte, bekannte
Rezepte, die **nie hergestellt** wurden, oder beides. Der Wert einer Zeile ist wie die
Schwierigkeit des Rezepts bei der letzten Herstellung eingefärbt.

Die Detailansicht zeigt die erste und letzte Herstellung, deine Fertigkeit bei der
letzten Herstellung und wie viele Fertigkeitspunkte das Rezept gebracht hat. Unter
**Geplante Herstellungen** gibst du eine Anzahl ein: Die Reagenzien stehen dann mit
benötigter und mitgeführter Menge da, unter jedem Reagenz die Händler, Sammelorte und
Kreaturen, von denen es stammt. **Kosten und Gewinn** vergleicht den Händlerpreis der
Reagenzien mit dem, was das Ergebnis beim Händler bringt, und, wenn **Auktionspreise
anzeigen** an ist und ein Preis-Addon es kennt, im Auktionshaus (vor dessen Gebühr). Der
Gewinn nimmt den besseren der beiden Werte und nennt ihn; Reagenzien ohne bekannten
Händlerpreis werden gesondert gezählt. Der Gegenstands-Tooltip zeigt, wie viele du von einem
Gegenstand hergestellt hast.

![Berufe](../../Artwork/Screen/16_Professions.png)

### Besorgungen

**Zu den Besorgungen** neben der Anzahl der Herstellungen nimmt die geplanten
Gegenstände in die Besorgungen dieses Charakters auf. Der Taschenknopf oben rechts in den
Reitern Gegenstände und Rezepte macht dasselbe für jeden Gegenstand, den du herstellen,
kaufen, sammeln oder erbeuten kannst: Er fragt nach der Menge und fügt sie mit
**Hinzufügen** oder Enter hinzu. Bei einem erlernten Rezept plant er das Ergebnis, bei
einem noch nicht erlernten das Rezept selbst. Der Quests-Tab nimmt auf, was eine Quest
braucht.

Ein Rezept zum Lernen ist eine eigene Besorgung: Sie zeigt, wo das Rezept gelernt wird,
und darunter, wenn das Rezeptitem erfasst ist, dieses mit Händler oder der Kreatur, die
es am ehesten fallen lässt. Sie gilt als erledigt, sobald du das Rezept gelernt hast.

Die Besorgungen öffnen sich in einem kleinen Fenster, dessen Höhe sich nach dem Inhalt
richtet und das sich wie das
Fähigkeitenfenster verschieben und festsetzen lässt und, solange es nicht gesperrt ist,
mit dem Griff in der unteren rechten Ecke seine Größe ändert; `/ff errands` oder
**Besorgungen zeigen** in den Optionen öffnen und schließen es, ein Rechtsklick hinein
schließt es. Jede Besorgung ist ein Baum:

- der Gegenstand mit der Menge in Taschen und Bank gegen die gewünschte Menge und den
  noch nötigen Herstellungen,
- darunter seine Reagenzien und unter einem Reagenz, das du selbst herstellen kannst,
  dessen eigene Reagenzien,
- für alles andere die Bezugsquelle: der günstigste Händler mit dem Preis der fehlenden
  Menge, ein Sammelort oder die Kreatur mit der besten Dropchance und wie viele andere es
  fallen lassen („Felsenhauer (+7)“); die Seite des Gegenstands nennt alle.

Jeder Gegenstand steht in einer Zeile. Statt seines eigenen Symbols zeigt er ein
schlichtes Zeichen für die Beschaffung: einen Hammer für Herstellen, eine Münze für
Kaufen, eine Spitzhacke für Sammeln, einen Schädel für Beute, ein Buch für ein Rezept
zum Lernen, ein Fragezeichen für einen nie gesehenen Gegenstand oder einen ohne bekannte
Quelle und einen Haken, sobald er erledigt ist. Danach folgen Name, Quelle und Menge. Der
Tooltip eines Gegenstands nennt die Quelle in Worten. Quests und Gruppen stehen ohne
Symbol in Gold auf einem Band über ihren Besorgungen, mit einem kurzen Balken, wie viele
erledigt sind. Eine erledigte Menge ist grün; Rot markiert nur, was eine Besorgung
blockiert: einen nie gesehenen Gegenstand oder einen ohne bekannte Quelle.

Der Bestand zählt für alle Besorgungen nur einmal, was eine Besorgung verbraucht, steht
einer anderen nicht mehr zur Verfügung. Hergestellte Reagenzien rechnen mit der Menge,
die eine Herstellung sicher ergibt, ohne Zusatzgegenstände durch Multicraft. Die oberste
Zeile summiert die Händlerpreise.

Ein Gegenstand mit Reagenzien darunter hat links neben seinem Zeichen ein Plus
oder Minus; ein Klick darauf klappt sie ein oder aus, Strg+Klick öffnet ihn im Feldbuch, und
die beiden kleinen Knöpfe am rechten Ende der obersten Zeile klappen alle. Was du
einklappst, bleibt pro Charakter eingeklappt, auch nach einem Reload; neue Besorgungen
starten ausgeklappt. Der große Knopf im Titel minimiert das Fenster
wie die Zielverfolgung auf seinen Titel; so bleibt es, bis du den Knopf erneut klickst.
Solange Besorgungen verfolgt werden (siehe Menü unten), weicht das Fenster einem kleinen
Tracker ohne Scrollleiste, der nur diese samt Reagenzien zeigt und so hoch ist wie seine Zeilen; sein Plus zeigt wieder die ganze Liste, und
deren großer Knopf führt dann zurück zum Tracker. Ein Klick auf einen anderen Eintrag öffnet ihn. Die Besorgungen aktualisieren sich, wenn sich deine Taschen ändern.

Wie die Zielverfolgung hat das Fenster Abschnitte, **Quests** und **Eigene
Besorgungen** mit deinen Gruppen und den Besorgungen ohne Gruppe. Ausgeblendete
Besorgungen, die der Filter zeigt, folgen grau im Abschnitt **Ausgeblendet** am Ende;
eine Quest mit gezeigten und ausgeblendeten Besorgungen steht in beiden. Fährst du mit der Maus
über eine Quest, zeigt der Tooltip ihre Zusammenfassung aus dem Questlog und ihre Ziele
mit Fortschritt. Ein Klick auf eine Abschnittsüberschrift klappt sie ein, und sie bleibt auch nach einem Reload eingeklappt.
Eine eingeklappte Quest oder Gruppe nennt in ihrer Zeile, wie viele Besorgungen darunter
stecken („2 eingeklappt“). Bringt ein Filter hinter dem Zahnrad Besorgungen unter einem
eingeklappten Abschnitt, einer Quest oder Gruppe zum Vorschein, klappt genau diese auf,
damit der Filter nie scheinbar nichts tut; alles andere bleibt eingeklappt.

Ein Rechtsklick auf eine Besorgung, eine Quest oder eine eigene Gruppe öffnet ein Menü:

- **Verfolgen** verfolgt sie wie die Zielverfolgung; eine Quest oder Gruppe verfolgt alle
  ihre Besorgungen. Das Verfolgen bringt den Tracker anstelle der Liste; **Nicht mehr
  verfolgen** beendet es, und ist nichts mehr verfolgt, ist die Liste wieder da.
- **Ausblenden** nimmt sie aus dem Fenster, **Anzeigen** holt sie zurück. Mit der
  Option **Ausgeblendete Besorgungen am Bezugsort zeigen** (standardmäßig an) kommt
  eine ausgeblendete Besorgung zurück, solange du in einer Zone bist, in der ein
  erfasster Händler, ein Sammelort oder eine Kreatur etwas liefert, das ihr noch fehlt:
  den Gegenstand selbst oder eines seiner Reagenzien. Sie steht dann zwischen den
  anderen mit dem Hinweis „Hier erhältlich“ und verschwindet in einer anderen Zone wieder.
  Eine ausgeblendete Besorgung, die erledigt ist, erscheint mit den erledigten, auch
  wenn ausgeblendete Besorgungen weggefiltert sind.
- **In Gruppe verschieben** legt eine Besorgung ohne Quest in eine eigene Gruppe, die
  sagt, wofür sie gedacht ist, oder in eine **Neue Gruppe …** mit selbst gewähltem
  Namen. Derselbe Gegenstand in derselben Gruppe wird zusammengezählt. Eine Gruppe zeigt,
  wie viele ihrer Besorgungen erledigt sind; ihr Menü benennt sie um oder löst sie auf,
  die Besorgungen einer aufgelösten Gruppe bleiben auf der Liste.
- **Entfernen** entfernt sie nach einer Abfrage, die die Option **Vor dem Entfernen
  einer Besorgung fragen** abschaltet; eine Quest oder Gruppe geht mit allen ihren
  Besorgungen.

Das Zahnrad im Titel filtert das Fenster wie im Questlog: erledigte und ausgeblendete
Besorgungen; Quests, eigene Gruppen und Besorgungen ohne Gruppe; und wie eine offene
Besorgung beschafft wird (Herstellen, Händler, Sammeln, Beute, Rezepte zum Erlernen, nie
gesehene Gegenstände oder unbekannte Quellen). **Filter zurücksetzen** zeigt wieder alles
außer ausgeblendeten Besorgungen. Ausgeblendete Besorgungen, die der Filter zeigt,
stehen im Abschnitt **Ausgeblendet** mit grauem Hintergrund und grauer Schrift, ebenso
die Zeilen darunter. Fertige Mengen wie 1/1 bleiben darauf grün. Die oberste Zeile
nennt, wie viele Besorgungen der Filter ausblendet; Besorgungen von Quests, die das
Fenster der Zielverfolgung überlässt, zählen nicht mit. Die Optionsseite
**Besorgungen** beschränkt Quests auf die im Questlog verfolgten (standardmäßig an),
kann auch Quests ohne Herstellung zeigen, zeigt ausgeblendete Besorgungen am Bezugsort
und blendet das Fenster im Kampf aus und lässt Klicks hindurch (beides standardmäßig
an).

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
den Positionen der Funde (bis zu 30 pro Quelle und Ort; nah beieinander liegende Funde
werden zusammengefasst). Jeder Rohstoff eines Ortes steht nur einmal da, darunter seine
Quellen. Die Liste lässt sich nach Beruf filtern und nach Zone, Rohstoff oder Beruf
gruppieren; nach Rohstoff gruppiert zeigt sie alle Orte eines Gegenstands zusammen. Ein Klick auf einen
Fundort zeigt auf der Karte nur die Funde derselben Quelle, etwa nur die Zinnvorkommen.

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
  Spieler, die ein solches Addon in deine eigene Gruppe einlädt. Mitglieder, die du
  triffst, während Begegnungen nicht erfasst werden, zählen, sobald die Erfassung
  wieder läuft.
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

Die Liste filtert nach Klasse, Art der Interaktion und Datum, sortiert nach der
letzten Begegnung, A–Z oder den meisten Begegnungen und gruppiert nach Klasse oder
Gilde; das Suchfeld findet auch Gilden. **Vergessen** löscht nach einer Rückfrage alle
Begegnungen mit einem Spieler.

Ein Rechtsklick auf einen Spieler in der Liste öffnet das Spielermenü des Spiels wie
bei einem Namen im Chat: Anflüstern, Einladen, als Freund hinzufügen, Ignorieren und
so weiter.

![Begegnungen](../../Artwork/Screen/06_Encounters.png)

## Instanzen

Dungeons, Schlachtzüge und Szenarien, die du besucht hast, ein Eintrag pro Instanz.
Schlachtfelder und Arenen werden nicht erfasst.

- Jeder Besuch ist ein **Durchlauf** mit Datum, Schwierigkeitsgrad, Dauer, besiegten
  Bossen, Toden, Beute und Gold. Gehst du innerhalb von 15 Minuten wieder hinein, etwa
  als Geist nach einem Wipe, läuft der Durchlauf weiter; auch ein Reload in der Instanz
  behält ihn. Ein Zurücksetzen der Instanz über das Porträtmenü oder laut Meldung
  „… wurde zurückgesetzt“ macht den nächsten Besuch zu einem neuen Durchlauf; ein
  fehlgeschlagenes Zurücksetzen nicht. Die letzten 30 Durchläufe bleiben
  gespeichert.
- **Bosskämpfe** stammen aus Beginn und Ende eines Encounters: Kills, Wipes und der
  schnellste Kill. Ein Klick auf den Boss öffnet ihn im Bestiarium: die Kreatur, die
  das Ende des Kampfes genannt hat, sonst die erste Kreatur, die innerhalb von fünf
  Sekunden nach dem Ende stirbt, sonst die Kreatur des Bestiariums mit dem Namen des
  Bosses. Hat der Encounter einen eigenen Namen, zeigt der Boss beide, etwa
  „Magmatus (Infurnus)“. Über die Kreatur wird auch die Leiche des Bosses erkannt.
- **Beute** ist, was drinnen in deinen Taschen oder angelegt ankommt, auch erwürfelte
  Gegenstände. Was noch verwürfelt wird oder in der Leiche bleibt, gilt nur als
  gesehen (für die Dropchance der Kreatur); Käufe, Handel, Post, Bank und
  Questbelohnungen sind keine Beute. **Gold** ist, was aus Plünderfenstern ankommt, mit
  deinem Anteil in der Gruppe.
- **Bossbeute** steht unter ihrem Boss: Gegenstände aus der Leiche des Bosses, solche,
  um die innerhalb von fünf Minuten nach dem Kill gewürfelt wurde, und solche, die
  innerhalb einer Minute nach dem Kill ohne Plünderfenster ankommen (persönliche
  Beute). Alles andere steht unter weiterer Beute. Gegenstände, die gedroppt sind, aber
  an andere gingen oder in der Leiche blieben, folgen als **nur gesehen**, in der Farbe ihrer Qualität mit grauem Symbol.
- **Tode** in der Instanz zählen für den Durchlauf und die Instanz.
- Der **Eingang** ist der Ort, an dem der Ladebildschirm begann. Teleports des
  Dungeonbrowsers lassen ihn aus.

Die Detailansicht zeigt außerdem dein Level bei den Besuchen, die Zeit in der Instanz
und, wo der Client Instanzsperren kennt, die aktuelle Sperre mit Zurücksetzung und
besiegten Bossen. Darunter folgen die Kreaturen, Quests und Schriftstücke von den
Karten der Instanz, ihre Eingänge und die verknüpften Notizen.

Mit dem optionalen Addon **Spoken** und seinen Sprachpaketen für Orte und Bosse spielt
**Vorlesen** unten links die Geschichte der Instanz ab, und ein Rechtsklick auf einen Boss
die Geschichte des Bosses. Welche Geschichten es gibt, entscheidet Spoken: die seiner
Sprachpakete, bei eingeschaltetem Modul und freigeschalteter Geschichte.

Die Liste filtert nach Art, Zone des Eingangs und Datum, sortiert nach letztem Besuch,
A–Z oder den meisten Besuchen und gruppiert nach Art oder Kontinent; das Suchfeld
findet auch Bosse und Beute. Die Chronik zeigt den ersten Besuch und den ersten Kill
jedes Bosses.

![Instanzen](../../Artwork/Screen/15_Instance.png)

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
