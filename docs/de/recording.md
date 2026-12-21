# Kapitel 4: Erfassung

**Kapitel 4 von 7** · [← Zurück: Kapitel 3](tabs.md) · [Inhaltsverzeichnis](index.md) · [Weiter: Kapitel 5 →](options.md)

Das Feldbuch erfasst im Hintergrund. Die Aufzeichnungen sind in Kategorien geteilt,
damit du genau das Journal behältst, das du brauchst. Dieses Kapitel schließt an die
Tabs an und erklärt, woher ihre Einträge kommen.

## Alles pausieren

**Erfassung pausieren** auf der Hauptseite der [Optionen](options.md) oder `/ff pause`
stoppt die gesamte Erfassung, bis sie wieder eingeschaltet wird. Das betrifft auch
Chronik, Rezepte und Sammlung, die keine eigenen Kategorieschalter haben. Solange die
Erfassung pausiert ist, erscheint beim Login eine Erinnerung. Beim Wiedereinschalten
geht nichts bereits Gespeichertem verloren.

## Kategorien

Die Optionsseite **Erfassung** schaltet diese Kategorien unabhängig ein oder aus:

| Kategorie | Was erfasst wird |
| --- | --- |
| Bestiarium | Kreaturen, die du siehst, tötest und plünderst, ihre Fähigkeiten, Händler und Dienste. Ohne sie werden auch seltene Kreaturen nicht gemeldet. |
| Gegenstände | Gegenstände, die du plünderst, per Post erhältst, kaufst, trägst oder bei Händlern siehst, und die Quests, die sie benötigen. |
| Quests | Angenommene und abgeschlossene Quests, ihre Geber, Ziele, Belohnungen, Texte und Questreihen. |
| Angeln | Deine Fänge und die Orte, an denen du geangelt hast. |
| Rohstoffe | Kräuter, Erze und andere Rohstoffe, die du sammelst, und wo. |
| Berufe | Was du herstellst, wie oft und wie viele Gegenstände dabei entstanden sind. |
| Begegnungen | Spieler, mit denen du gruppierst, handelst, flüsterst, duellierst, Emotes austauschst oder Stärkungen teilst. Aus schaltet jede Aufzeichnung anderer Spieler ab. |
| Instanzen | Deine Durchläufe durch Dungeons und Schlachtzüge: Bosskämpfe, Tode, Beute und Gold. |
| Bibliothek | Bücher, Briefe und Tafeln, die du liest. Ohne sie werden keine Seiten automatisch umgeblättert. |

Eine ausgeschaltete Kategorie zeichnet nichts Neues auf, behält aber alles bereits
Erfasste. Chronik, Rezepte und neu erhaltene Reit- und Haustiere haben keinen eigenen
Schalter; nur die globale Pause hält sie an. Notizen, Ziele, verfolgte
Sammlungsgegenstände und Besorgungen sind deine eigenen Einträge, keine Erfassung: Du
kannst sie auch während einer Pause anlegen und ändern.

Zwei Optionen der Hauptseite verfeinern die Erfassung: **Namensplaketten erfassen**
bezieht auch Kreaturen oberhalb ihrer Köpfe ein (mehr Sichtungen, mehr Speicher), und
**Beim Öffnen alle Seiten erfassen** liest jedes Buch automatisch vollständig.

## Was automatisch gespeichert wird

- Kills werden aus deinen eigenen `PARTY_KILL`-Ereignissen gezählt, auch bei Mobs ohne
  Beute. Ein Kadaver zählt pro Sitzung einmal. Kills, deren GUIDs der Client als
  geheim verbirgt, werden übersprungen.
- Beute stammt aus Plünderfenstern; Händlerbestände, Post sowie der Inhalt von
  Taschen, getragenen Plätzen, Bank und geöffneten Gildenbankfächern speisen den
  Gegenstände-Tab.
- Orte von Kreaturen, Dienste, Sichtungen seltener Kreaturen, Händler und Fähigkeiten
  eines Ziels werden wie in [Tabs und ihre Einträge](tabs.md) beschrieben erfasst.
- Quests werden bei Annahme und bei bestätigter Abgabe gespeichert; die gewählte
  Belohnung stammt aus dem Belohnungsdialog. Währungs- und Rufbelohnungen werden
  übersprungen. Ihre Texte stammen aus den Questfenstern und dem Log. Quests, die vor der
  Erfassung abgeschlossen wurden, werden nach dem Login nachgetragen, 20 pro Sekunde und nie
  im Kampf, ohne Datum.
- Begegnungen zählen Gruppen und direkte Interaktionen mit Spielern, nicht bloßes
  Sehen. Flüster- und Emote-Texte werden nie gespeichert, nur die Spielernamen.
- Instanzen erfassen einen Durchlauf vom Betreten bis zum Verlassen eines Dungeons,
  Schlachtzugs oder Szenarios, mit den Bosskämpfen aus Beginn und Ende jedes
  Encounters, Toden, der Beute, die drinnen in deinen Taschen ankommt (auch gewonnene
  Würfe), und dem Gold aus Plünderfenstern.
- Die Chronik übernimmt historische Einträge aus den Daten der anderen Tabs.
  Stufenaufstiege, Tode, entdeckte Gebiete, neue Flugrouten und Ruhestein-Bindungen
  werden ab dieser Version erfasst.

Jede Beobachtung wird gleichzeitig in die Konto- und die Charakterdaten geschrieben.
Der [Datenmodus](getting-started.md#account-modus-und-charakter-modus) entscheidet nur,
welche von beiden du siehst.

## Was der Client verhindert

Das Addon beachtet moderne geheime und eingeschränkte Werte:

- Das eingeschränkte Kampflog wird nie abgefragt.
- Der Client verbirgt Zauber und Auren von Kreaturen im Kampf. Zauberzahlen stammen
  aus direkter Beobachtung ohne Namen, Auren werden nach Kampfende gelesen, und
  schadende oder heilende Zauber stammen aus dem eigenen Schadensmesser, der aktiv
  sein muss. In Dungeons kann der Client den Schadensmesser auch nach dem Kampf
  verbergen; solche Kämpfe werden gelesen, sobald er sie wieder zeigt, etwa nach dem
  Verlassen des Dungeons, sofern der Schadensmesser vorher nicht zurückgesetzt wurde.
  Da Dungeons auch die Einheiten selbst verbergen, kommen Kreaturen dort aus dem
  Schadensmesser (jeder Gegner mit Namen), vom Ende eines Bosskampfs (seine Bosse,
  mit dem Encounter markiert) und aus der Beute. Effekte ohne Schaden, die früh enden, zählen nur als Zauber.
- Geheime Einheits-GUIDs werden nicht in Vergleichen verwendet. Einheiten und
  Gegenstände laufen über `Core/Compat.lua`, das geheime Werte absichert.
- Bei Kontrolleffekten auf dich hält der Client Zauber und Art fast immer geheim;
  erfasst wird dann nur, dass der Gegner Kontrolleffekte wirkt.
- Auren und Chat, die der Client verbirgt, etwa im Kampf in Instanzen, fehlen.
- In Dungeons gibt es keine Kartenkoordinaten, daher werden dort keine Orte als
  Markierungen gespeichert.

Was erfasst wird, lässt sich einstellen. Weiter geht es mit den Optionen.

---

[← Kapitel 3: Tabs und ihre Einträge](tabs.md) · [Inhaltsverzeichnis](index.md) ·
[Kapitel 5: Optionen →](options.md)
