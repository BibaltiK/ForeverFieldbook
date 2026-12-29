# DEBUG.md — Erwartetes Verhalten von Forever Fieldbook

Referenz für KI-Agenten, die Forever Fieldbook debuggen, Fehlerberichte einordnen oder
Prüfungen für das Debug-Addon **ForeverFieldbookDebug** schreiben. Die Datei beschreibt,
was das Addon bei welchem Ereignis tun **soll**: welche Daten es schreibt, unter welchen
Bedingungen, mit welcher Verzögerung, mit welchen Grenzen und welche Chat-Ausgabe dabei
entsteht. Weicht das Spiel davon ab, ist das ein Fund – oder diese Datei ist veraltet.

Stand: Release `v1.60.1-0.8.5`.

> **Pflege:** Diese Datei wird bei jeder Verhaltensänderung im selben Commit mitgeändert
> (Regel in `AGENTS.md`, Abschnitt *DEBUG.md*). Die Quelle der Wahrheit bleibt der Code;
> Dateiverweise stehen bei jedem Abschnitt.

---

## 1. Grundprinzipien

### 1.1 Zwei Scopes, ein Schreibvorgang

- Jede Beobachtung wird **in beide Scopes** geschrieben: `ns.recordScopes = { accountScope,
  characterScope }` (`Core/Database.lua`). Schleifen `for _, scope in ipairs(ns.recordScopes)`
  sind das Kennzeichen jeder Aufnahme.
- Der **Datenmodus** (`account` / `character`) entscheidet nur, welchen Scope Ansichten lesen:
  `ns.ApplyDataMode` biegt `ns.charDB`, `ns.bestiaryDB`, `ns.itemsDB`, `ns.recipesDB` um.
  Umschalten löscht oder verändert nie Daten.
- Neue Charaktere starten im **Charaktermodus**; der Modus steht in
  `ForeverFieldbookDB.modes[<PlayerGUID>]`. Beim ersten Login erscheint einmalig ein Hinweis
  (`meta.modeHint`).
- **Ausnahmen, die nur im aktiven Modus landen:** Notizen (`Notes.Create`), Ziele
  (`Goals.Toggle`), verfolgte Sammlungsgegenstände (`Collection.Track`). Besorgungen liegen
  immer im Charakter (`ForeverFieldbookCharDB.meta.errands`).
- **Chat- und Debug-Ausgaben** folgen dem Charakter-Scope: „Neu“ heißt *neu für diesen
  Charakter*, auch wenn der Account den Eintrag schon kennt.

| Referenz | Account-Scope | Charakter-Scope |
| --- | --- | --- |
| `bundle` | `ForeverFieldbookSharedDB.bundle` | `ForeverFieldbookCharDB` |
| `bestiary` | `ForeverFieldbookSharedDB.bestiary` | `ForeverFieldbookBestiaryDB` |
| `items` | `ForeverFieldbookItemsDB` | `ForeverFieldbookCharItemsDB` |
| `recipes` | `ForeverFieldbookRecipesDB` | `ForeverFieldbookCharRecipesDB` |

### 1.2 Aufnahme-Gates (`ns.IsRecording(category)`)

`IsRecording` gibt `false` zurück, solange `ns.recordScopes` fehlt (vor `ADDON_LOADED`), bei
`options.recording.paused == true` oder wenn die Kategorie `false` ist. Ohne Kategorie
entscheidet nur die Pause.

| Gate | Was davon abhängt |
| --- | --- |
| `bestiary` | Sichtungen, Kills, Mob-Loot/Geld/Wert, Fähigkeiten, Händler-Eintrag (`SetVendor`), NPC-Dienste, `Locations.MarkCreature`, `Bestiary.Learn/SetBoss` |
| `items` | `Items.Record`, `Items.SetSource`, Inventar, Post, Quest-Markierungen der Gegenstände (`QuestItems.MarkLoot/CaptureProgress/ScanLog`), `Locations.MarkItem` |
| `items` **oder** `bestiary` | `Vendor.Capture` läuft (schreibt dann je nach Gate Gegenstände bzw. Händler) |
| `quests` | Quest-Einträge, Belohnungen, übergebene Gegenstände (`p`) |
| `fishing` | `Fishing.RecordCatch` |
| `gathering` | `Gathering.RecordGather` |
| `crafting` | Herstellungen, Ergebnisse, Skill-Ups |
| `encounters` | Alle Spielerbegegnungen |
| `instances` | Start eines Laufs, Laufbeute, Boss-Kämpfe, Tode, Geld im Lauf |
| `books` | Bibliothek inkl. automatischem Umblättern |
| nur Pause | `Loot.Capture` (Lootfenster überhaupt auswerten), Chronik (`Chronicle.Add`), Rezepte (`Recipes.*`), erworbene Reittiere/Haustiere (`acquired`) |
| **kein Gate** | Notizen, Ziele (setzen und „erreicht“ markieren), `Collection.Track`, Besorgungen (inkl. automatischem Hinzufügen bei Quest-Annahme) |

Eine ausgeschaltete Kategorie zeichnet nichts Neues auf, löscht aber nichts.

### 1.3 Geheime Werte (Secret/Restricted)

- Jeder Wert, der geheim sein kann, läuft durch `Compat.IsSecret` **bevor** er in einer
  Bedingung, einem Vergleich oder als Tabellenschlüssel benutzt wird. Geheim → Wert gilt als
  `nil`, die Beobachtung wird übersprungen.
- `Compat.UnitIdentity(unit)` liefert `nil`, wenn `C_Secrets.ShouldUnitIdentityBeSecret` greift
  oder Name/GUID geheim sind. Dann gibt es keine Sichtung, keine Begegnung usw.
- Das eingeschränkte Kampflog wird **nie** abgefragt.
- Erwartet und **kein Fehler**: fehlende Kills bei geheimen GUIDs, fehlende Zauber während des
  Kampfes, „Uses crowd control“ ohne Zaubernamen, Lücken in Instanzen.

### 1.4 Änderungsbenachrichtigung

- `ns.DataChanged()` leert zuerst alle gecachten Sortierungen (`Util.ForgetSorts`) und ruft
  dann alle `ns.OnDataChanged`-Callbacks (abgeleitete Indizes von Items, Fishing, Gathering,
  Crafting, Recipes, Quest-Status werden verworfen; Ziele prüfen nach 1 s).
- Das offene Fieldbook baut sich **1 s** nach der letzten Änderung neu auf (`book-refresh`).
- `ns.DataCleared()` (Reset, Purge, ersetzender Import) lässt Inventar, Quest-Log und
  Instanzlauf neu einlesen.
- `ns.Debounce(key, delay, fn)` ist nachlaufend: jeder Aufruf startet den Timer neu, es läuft
  die zuletzt übergebene Funktion.

---

## 2. Debug-Werkzeuge

### 2.1 Optionen und Befehle

| Option (`ForeverFieldbookDB.options`) | Befehl | Wirkung |
| --- | --- | --- |
| `debug` | `/ff debug` | Gibt jede aufgezeichnete Aktion im Chat aus (`ns.Debug`). |
| `timing` | `/ff timing` | Gibt Dauer von Tab-Öffnen, Portrait-Zeichnen und Neuberechnung der Überlieferung (`lore: … ms (… terms, … stories)`) aus (`ns.Timing`). |
| `showIDs` | – | Zeigt interne IDs (Kreatur, Gegenstand, Karte) in Detailansichten. |

Die Seite **Debug** in den Optionen (`Options/Debug.lua`) zeigt dieselben drei Schalter und
liest sie bei `OnShow` neu.

### 2.2 Chat-Format

- Format: `FFB: [<Aktion>]: <Details>`; Aktion in der Farbe aus `ns.ChatColors`
  (`Core/Announce.lua`).
- Alle Meldungen eines Schubs werden gesammelt und **0,2 s** nach der letzten gedruckt
  (Debounce `announce`). Reihenfolge = Reihenfolge des Einreihens.
- `ns.Announce` druckt immer, `ns.Debug` nur bei `options.debug`, Standardfarbe `muted`.
- Direkte `print`-Ausgaben ohne Klammer-Aktion: Pause an/aus, Debug an/aus, Timing an/aus,
  Modus-Hinweis beim ersten Login, Pausen-Erinnerung bei jedem Login, Usage-Text bei
  unbekanntem `/ff`-Befehl.

Farben: `item` 1eff00, `creature` 4fc3f7, `kill` ff5555, `loot` ff9d00, `merchant` ffd100,
`quest` c79cff, `rare` a6ccf2, `chronicle` e6c47a, `goal` ffd700, `muted` 9d9d9d.

### 2.3 Debug-Bridge (`Core/DebugBridge.lua`)

- Bei `PLAYER_LOGIN`, wenn `C_AddOns.IsAddOnLoaded("ForeverFieldbookDebug")` und
  `EventRegistry` existieren: `EventRegistry:TriggerEvent("ForeverFieldbook.DebugAttach", ns)`.
- Ohne das Debug-Addon passiert nichts; es entstehen keine neuen Globals.
- **Reihenfolge beachten:** Der Handler ist vor dem `PLAYER_LOGIN`-Handler von
  `Core/Database.lua` registriert. Zum Zeitpunkt des Attach existieren `ns.db` und alle Scopes
  (aus `ADDON_LOADED`), aber `ns.ResolveDataMode()` und `ns.FillAuthors()` für diesen Login
  laufen **danach**. Wer den Datenmodus prüft, liest ihn erst nach dem Login-Frame.
- **Handler-Reihenfolge:** ForeverFieldbookDebug hängt von Forever Fieldbook ab und registriert
  seine Events später. Beim selben Event (z. B. `LOOT_READY`) hat Forever Fieldbook also schon
  geschrieben, wenn der Handler des Debug-Addons läuft. Vorher-Werte liest ein Check daher über die
  Brücke direkt vor der Service-Funktion (z. B. vor `Loot.Capture`), nicht im eigenen Event-Handler.

### 2.4 Debug-Meldungen (`ns.Debug`) nach Quelle

| Aktion | Details | Quelle |
| --- | --- | --- |
| Sighting | `<Name> [<letzte 8 GUID-Zeichen>]`, ggf. `(already counted)` | `Bestiary.Record` |
| Boss | `<Name> [<creatureID>]` | `ENCOUNTER_END` in Bestiary |
| Party kill | `attacker=<guid\|secret> target=<guid\|secret>` (vor jeder Prüfung) | `Loot.OnPartyKill` |
| Loot window | `<n> slots` | `Loot.Capture` |
| Loot | `<Name> xN (creature\|object)` bzw. Geldbetrag | `Loot` |
| Duplicate | `Item #<id>` | gleicher Leichnam/Gegenstand erneut |
| Items | `<Name> xN` (nur bei Menge > 0) | `Items.Record` |
| Merchant | `<n> items` | `Vendor.Capture` |
| Quest offer / Quest choice / Quest turn-in / Ignored | Auswahl, Option, Quest-ID | `Quests` |
| Recipes | `<n> recipes` | `Recipes.Capture` |
| Trainer | `<n> recipes` (neu oder geändert) | `Recipes.CaptureTrainer` |
| Professions | `<Rezept> xN` | `Crafting` |
| Fishing | `<Ort> (<Fänge>)` | `Fishing` |
| Spell cast | `<spellID> <kind\|-> <Ziel\|->` | `Gathering` (`UNIT_SPELLCAST_SENT`) |
| Resources | `<Quelle> (<kind:sourceID>)` | `Gathering` |
| Encounters | `<Name> (<Zähler>)` | `Encounters.Record` |
| Instance / Boss defeated / Wipe / Instance reset / Instance not reset | Titel | `Instances` |
| Crowd control aura / Loss of control / Damage meter | Ursache bzw. versteckte Sitzungen | `Abilities` |
| Quest texts | `<Addon> loaded: <n> quests` / `<Addon> not loaded: <Grund>` | `QuestTextFallback.Ensure` |

### 2.5 Immer sichtbare Meldungen (`ns.Announce`)

New creature, Rare creature (+ Sound `RAID_WARNING`), First kill, New loot, New ability, New
merchant, Dienst-Titel (z. B. „Flight master“ oder Trainer-Untertitel), New item, New items
(`<n> items`), Quest reward, Quest (Wahl/Belohnung nicht lesbar), Goal reached, Note saved,
Waypoint.

---

## 3. Laden und Login

1. `ADDON_LOADED` (eigenes Addon): alle acht SavedVariables laden, fehlende Schlüssel per
   `applyDefaults` ergänzen (vorhandene Werte werden nie ersetzt), `version = 8` setzen,
   Sprache anwenden, Migrationen (Legacy-Bestiarium, Rezepte < v5, Rezept-Seed für neuen
   Charakter-Rezeptspeicher, sonst bei `CharRecipesDB` < v8 `DropForeignQuestRecipes`:
   entfernt Charakter-Rezepte mit positiver ID ohne `recipesKnown`-Eintrag, ohne `t`/`i`,
   ohne Rezeptgegenstand in den Charakter-Gegenständen und ohne eigene Quest – offen oder
   abgegeben –, deren Ziel das Rezept oder sein Ergebnis nennt), Scopes bauen, Orte < v7 bereinigen (`Locations.NormalizeScope`
   je Scope, sobald eine seiner Tabellen – Account: `SharedDB`/`ItemsDB`, Charakter:
   `CharDB`/`BestiaryDB`/`CharItemsDB` – vorher Version < 7 hatte; v6 ließ die Orte der
   Sammelquellen aus), `ApplyDataMode("account")`, dann
   `ResolveDataMode()` (klappt nur, wenn die Spieler-GUID schon lesbar ist).
2. `PLAYER_LOGIN` in Registrierungsreihenfolge, u. a.: Debug-Bridge → Datenbank
   (`ResolveDataMode`, `FillAuthors`, Pausen-Erinnerung) → Quest-Hook `GetQuestReward` →
   `BookOrigins` (Item-Benutzung hooken) → Instanzen (`learnBossCreatures`) → Rezepte
   (`AdoptRecordedItems`) → Tooltips, Minimap, Kartenpins, Fähigkeitenfenster, Besorgungen.
3. Das erste `BAG_UPDATE_DELAYED` nach dem Login liest Taschen und Ausrüstung ein
   (`Inventory`), ohne dass ein Fenster offen sein muss.

Migrationen gibt es ausschließlich in `Core/Database.lua`.

---

## 4. Erwartetes Verhalten nach Bereich

### 4.1 Sichtungen (`Services/Bestiary.lua`)

**Auslöser:** `PLAYER_TARGET_CHANGED` (`target`), `UPDATE_MOUSEOVER_UNIT` (`mouseover`),
`NAME_PLATE_UNIT_ADDED` (nur mit `options.trackNameplates`), Dienstfenster (`npc`),
Questfenster einer Kreatur (`questnpc`).

**Übersprungen, wenn:** `bestiary` aus; Einheit ist Spieler oder `UnitIsPlayer` geheim;
Identität geheim; GUID beginnt mit `Pet-` (Begleiter eines Spielers: Name vom Besitzer
vergeben, Ort = Ort des Besitzers); keine Kreatur-ID.

**Wirkung je Scope:**

- Angreifbar → Eintrag in `bestiary.mobs` (ein vorhandener NPC wird dorthin **befördert**),
  sonst `bestiary.npcs`. Ein Mob wird nie zurückgestuft. Eine Kreatur-ID steht nur in einer
  der beiden Tabellen.
- Immer: `lastSeen`, `lastSeenBy`, Name (siehe unten), `maps[mapID] = true`,
  `levelMin/levelMax`, `classification`, `creatureType`.
- **Name nach Geschlecht** (`applyName`, Geschlecht per `Compat.UnitIsFemale` = `UnitSex`:
  3 → weiblich, 2 → männlich, 1/geheim → unbekannt). In Sprachen mit Genusformen tragen
  Exemplare einer Kreatur-ID verschiedene Namen („Schleicher“ / „Schleicherin der Defias“).
  - Weicht `nameLocale` von `GetLocale()` ab (auch `nil`), werden `name` und `nameFemale`
    verworfen und `nameLocale` gesetzt.
  - Männlich oder unbekannt: `name` = Einheitenname, außer er ist gleich `nameFemale`.
  - Weiblich: ist `name` leer oder gleich dem Einheitennamen → `name` = Einheitenname,
    `nameFemale = nil`; sonst `nameFemale` = Einheitenname.
  - Prüfregel nach einer Sichtung: weiblich → `(nameFemale or name)` = Einheitenname, sonst
    `name` = Einheitenname. Eine nur weiblich gesehene Kreatur zeigt die weibliche Form als
    `name`, bis ein männliches Exemplar gesichtet wird.
  - `Bestiary.Learn` (Schadensmesser, Bosse) setzt den Namen wie „unbekannt“.
  - `Bestiary.FindMob` und die Bestiariumssuche (auch `mob:`) finden beide Formen.
- Nur bei **neuer GUID in dieser Sitzung** (`countSighting`, max. 5000 GUIDs, dann geleert):
  `sightings + 1` (beim ersten Mal auch `firstSeenBy`), bei seltenen Kreaturen Zeitstempel in
  `seen` (max. 5, Komma-Liste), ungefährer Ort per `Locations.MarkCreature(id, false)`.
- `DataChanged` gebündelt nach 1 s (`bestiary-changed`).

**Chat:** „New creature“, wenn `sightings` vorher 0 war (also auch für einen Mob, der bisher
nur aus Kill/Loot bekannt war). Debug „Sighting“ bei jeder Sichtung.

**Seltene Kreaturen** (`classification` `rare` oder `rareelite`), nur bei gezählter Sichtung:
neue Kreatur → Chronik-Eintrag `rare`; Meldung „Rare creature“ mit Sound, wenn
`options.announceRares` an ist und dieselbe Kreatur in dieser Sitzung nicht innerhalb von
600 s gemeldet wurde; bei bekannter Kreatur mit „last seen … ago“. Sichtungen < 300 s
auseinander zählen bei der Intervallschätzung (`SightingGap`) als dieselbe Erscheinung.

### 4.2 Kills (`Services/Loot.lua`, `Bestiary.RecordKill`)

- **`PARTY_KILL`:** nur mit `bestiary`; nur wenn `attackerGUID == UnitGUID("player")` (beide
  nicht geheim) und das Ziel eine lesbare `Creature-`GUID ist. Kills von Gruppenmitgliedern
  zählen hier **nicht**.
- **Lootfenster:** Jede Item- oder Geldquelle mit `Creature-`GUID zählt ebenfalls als Kill
  dieses Leichnams. Wer eine Leiche lootet, die ein anderer getötet hat, bekommt den Kill.
- Ein Leichnam zählt **einmal pro Sitzung**, gemeinsam für beide Wege (`seenCorpses`; mit
  `seenDrops` zusammen max. 2000 Einträge, dann beide geleert).
- Wirkung je Scope: Mob anlegen/befördern, Karte merken, falls noch keine bekannt; `kills`,
  `moneyKills`, `valueKills` je + 1; `lastKill`, `lastKillBy`. „First kill“, wenn `kills`
  vorher `nil` war. `DataChanged` sofort.

### 4.3 Lootfenster (`Loot.Capture` bei `LOOT_READY`, sonst `LOOT_OPENED`)

Einmal pro Fenster: bei `LOOT_READY`, weil schnelles Autoloot das Fenster leeren und
schließen kann, bevor `LOOT_OPENED` kommt. Das folgende `LOOT_OPENED` desselben Fensters
wird dann übersprungen; ohne vorheriges `LOOT_READY` (seit dem letzten `LOOT_OPENED` bzw.
`LOOT_CLOSED`) liest `LOOT_OPENED` das Fenster. Läuft, solange nicht pausiert. Je Slot mit Gegenstand und je Quelle (`GetLootSourceInfo`):

- Geheime GUID → übersprungen. Schlüssel `guid:itemID` nur einmal pro Sitzung (beim Angeln
  nur bis `LOOT_CLOSED`); Wiederholung → Debug „Duplicate“.
- `Items.Record(itemID, name, quality, menge)` mit Menge **0**, wenn der Slot gesperrt ist
  (z. B. Würfeln) oder ein Instanzlauf aktiv ist (dort zählt erst, was in den Taschen landet,
  siehe 4.13).
- **Kreatur-Quelle:** Kill (4.2), `Bestiary.AddDrop` (+1 pro Leichnam, nicht pro Stapel –
  zählt auch für gesperrte Slots und in Instanzen, weil die Dropchance gemeint ist),
  präziser Ort. Händlerwert per `Bestiary.AddItemValue`: `Verkaufspreis × Menge` auf
  `lootValue`, **mit derselben Menge wie der Fund** – also nichts bei gesperrten Slots und
  in Instanzen (dort beim Eintreffen in den Taschen, siehe 4.13). Preis unbekannt →
  einmaliger Neuversuch nach 1 s. „New loot“, wenn der Gegenstand für diesen Mob neu ist.
  Auch Kürschnerei-Loot hat die Leiche als Quelle und zählt so als Beute des Mobs.
- **Objekt-Quelle** (`GameObject-`): Quellname aus dem zuletzt gehoverten Objekt-Tooltip
  (≤ 15 s alt) als `items[id].o`, außer beim Angeln; präziser Ort am Gegenstand.
- Quest-Markierungen des Slots (4.9).
- **Geld-Slot:** Kills der Quell-Leichname zählen; Geld wird erst gebucht, wenn
  `PLAYER_MONEY` den Zuwachs zeigt (nur der eigene Anteil in Gruppen), aufgeteilt nach den
  Anteilen der Leichname → `mob.money`; zusätzlich `Instances.AddMoney`. Kommt das Geld nicht
  binnen 2 s nach `LOOT_CLOSED`, wird es verworfen (spätere Geldänderungen stammen von etwas
  anderem).
- Angeln (`IsFishingLoot`) → `Fishing.RecordCatch` mit den neuen Gegenständen. Sonst, wenn ein
  Sammelzauber ≤ 15 s zuvor gewirkt wurde → `Gathering.RecordGather`.

### 4.4 Gegenstände (`Services/Items.lua`, `Inventory.lua`, `Mail.lua`, `Vendor.lua`)

`Items.Record(itemID, name, quality, quantity, silent)` je Scope: neuer Eintrag
`{ f = 0, s = jetzt, sb = wer }`; `f += quantity`; bei `quantity > 0` auch `l`, `lb`; Name und
Qualität aktualisieren. „New item“ für den Charakter-Scope, außer `silent`. Umbenennung →
Quest-Scan nach 1 s. Neuer oder umbenannter Gegenstand der Klasse *Rezept* →
`Recipes.AdoptForItem`.

| Quelle | Menge (`f`) | Besonderheiten |
| --- | --- | --- |
| Lootfenster außerhalb von Instanzen | Stapelgröße | gesperrte Slots 0 |
| Lootfenster in Instanzen | 0 | Menge kommt aus dem Taschenvergleich |
| Taschenvergleich im Instanzlauf | Zuwachs | nur mit `instances` |
| Questbelohnung | Belohnungsmenge | siehe 4.8 |
| Händlerangebot | 0 | |
| Post (inkl. AH-Käufe) | 0 | Nachnahme erst nach Bezahlung (`MAIL_SUCCESS`); Währungen nie |
| Taschen, Ausrüstung, Bank, Gildenbank | 0 | nur Gegenstände, die noch nicht in **allen** Scopes stehen |

- **Inventar:** `BAG_UPDATE_DELAYED` (Taschen Keyring…ReagentBag, Ausrüstung, Bank wenn offen),
  `PLAYER_EQUIPMENT_CHANGED`, `BANKFRAME_OPENED`, `GUILDBANKBAGSLOTS_CHANGED` (0,2 s, nur der
  angesehene Tab, 98 Slots). Unbekannte Itemdaten → warten auf `GET_ITEM_INFO_RECEIVED`.
  Meldung gebündelt nach 0,5 s: mehr als 3 neue → „New items: <n> items“, sonst einzeln.
- **Post:** `MAIL_INBOX_UPDATE`; Nachnahme-Mails (Preis > 0) werden übersprungen; fehlende
  Namen → Anfrage und Neuversuch 0,2 s nach `GET_ITEM_INFO_RECEIVED`. Das Auktionshaus selbst
  wird **nie** gelesen.
- **Händler:** `MERCHANT_SHOW` startet; Neuversuche bei `MERCHANT_UPDATE` /
  `GET_ITEM_INFO_RECEIVED` (0,2 s), bis alle Angebote gelesen sind; danach keine Änderung mehr
  in diesem Besuch. Bestand `"itemID:verfügbar:preis,…"` (−1 = unbegrenzt). Händlertyp =
  Gegenstandsklasse mit ≥ 50 % der Angebote, sonst keiner. `SetVendor` ersetzt den Bestand nur,
  wenn die Lesung vollständig ist **oder** mehr Einträge hat als die gespeicherte; „New
  merchant“ beim ersten Bestand; präziser Ort.

### 4.5 NPC-Dienste (`Services/NpcServices.lua`)

| Ereignis | Dienst |
| --- | --- |
| `TAXIMAP_OPENED` | flight |
| `CONFIRM_BINDER` | innkeeper (nur beim Binden des Ruhesteins) |
| `TRAINER_SHOW` | trainer (+ Untertitel in `entry.trainer`, z. B. „Hunter Trainer“) |
| `BANKFRAME_OPENED` | bank |
| `PET_STABLE_SHOW` | stable |
| `AUCTION_HOUSE_SHOW` | auctioneer |
| `MERCHANT_SHOW` mit `CanMerchantRepair()` | repair |

Nur mit `bestiary` und einer Kreatur hinter dem Fenster. Ablauf: Sichtung `npc`, Dienst an
`services` (Komma-Liste) anhängen, Meldung beim ersten Mal je Charakter, präziser Ort,
`DataChanged`.

### 4.6 Fähigkeiten (`Services/Abilities.lua`, `SpellEffects.lua`)

Fähigkeiten werden **nur an vorhandenen Mobs** gespeichert (`mobs[id].abilities[spellID]`
mit `cast/damage/heal/debuff/buff = true`, `dispel`, `control`). Ignoriert werden die
Allerweltszauber 6603, 88163, 75, 1604 und Zauber ohne lesbare Info. „New ability“ beim
ersten Zauber je Mob und Charakter.

| Quelle | Bedingung | Ergebnis |
| --- | --- | --- |
| Zauber des Ziels (`UNIT_SPELLCAST_START/CHANNEL_START/SUCCEEDED`, nur `target`) | Ziel angreifbar, im Kampf, `Creature-` | `casts.cast/channel/instant + 1`; „instant“ nur bei Erfolg ohne vorherigen Start; lesbare ID zusätzlich als `cast` |
| `UNIT_AURA` (hinzugefügte Auren) | `bestiary` an | Debuffs auf Spielern bzw. Buffs auf Kreaturen, Zauberer ist Kreatur |
| Zielwechsel / Ende der Einschränkung (`ADDON_RESTRICTION_STATE_CHANGED`) | – | Gruppen-Debuffs und Ziel-Buffs neu lesen |
| Schadensmesser (`DAMAGE_METER_COMBAT_SESSION_UPDATED`) | gelesen 1 s nach Kampfende | **jeder Gegner wird per `Bestiary.Learn` als Mob angelegt**; Schaden an der Gruppe → `damage` (nur bei eindeutigem Angreifernamen); Heilung der Gegner → `heal`. Versteckte Sitzungen bleiben offen und werden nach Ende einer Einschränkung erneut versucht; `DAMAGE_METER_RESET` verwirft sie |
| `LOSS_OF_CONTROL_ADDED` (player) | Zauber lesbar | Debuff (bzw. `cast` bei Lockout) mit Kontrolltyp am Verursacher |
| dito, geheim | genau **ein** kämpfender angreifbarer Namensplakettengegner | `mob.controls = true` („Uses crowd control“) |
| Geheime Debuff-Aura am Spieler | `Compat.IsCrowdControlAura` wahr | `controls` am Zauberer oder am einzigen Kämpfer |
| `CHAT_MSG_MONSTER_EMOTE` mit Flucht-Text der **Client-Sprache** | GUID oder kämpfende Einheit gleichen Namens | `mob.flees = true` |
| `PLAYER_DEAD` + 1,5 s | Todesrückblick | `damage` der Kreatur-Angreifer |

Erwartet: Ohne aktivierten Schadensmesser fehlen Schaden/Heilung; kurze Effekte ohne Schaden
erscheinen nur in der Zauberzählung.

### 4.7 Orte (`Services/Locations.lua`)

- Format `spots = "mapID:x:y,…"`, Koordinaten in Zehntelprozent (0–1000).
- Radius 30 (= 3 % der Karte): Ein **ungefährer** Ort in der Nähe eines bekannten wird
  verworfen; ein **präziser** ersetzt alle Orte in der Nähe.
- Max. 30 Orte **pro Karte**. Voll: präziser Ort ersetzt den ältesten dieser Karte,
  ungefährer wird verworfen. Andere Karten bleiben unberührt.
- `Locations.Here()` ist `nil`, wo der Client keine Position liefert (Dungeons) → kein Ort.
- Vor 0.7.0 galten Radius 20 und 20 Orte insgesamt; 0.7.0–0.7.1 (DB-Version 5) übernahmen
  solche Orte unverändert. `Locations.Normalize(record)` bringt alte Orte auf die aktuellen
  Regeln: von neu nach alt bleibt ein Ort nur, wenn er gültig ist (mapID > 0, x/y ≤ 1000),
  seine Karte noch < 30 Orte hat und kein neuerer im Radius 30 liegt; die Reihenfolge bleibt
  alt → neu, ohne gültigen Ort wird `spots` gelöscht. Sammelorte (`gathering`) speichern ihre
  Orte nicht am Ort selbst, sondern je Quelle in `sources[key].spots`; `Normalize` bereinigt
  beide Ebenen. Läuft einmalig beim Laden (Abschnitt 3) und für
  jeden importierten Eintrag (Abschnitt 4.19).
- Präzise: Loot (Kreatur/Objekt), Händler, Dienste, Questgeber, Angel- und Sammelorte,
  Instanzeingang, Buchfundort. Ungefähr: gezählte Sichtungen, Begegnungen in der Nähe.

### 4.8 Quests (`Services/Quests.lua`)

Schlüssel: `n` Titel, `l` Stufe, `m` Karte, `s` erstmals gesehen, `t` angenommen, `d`
abgegeben, `turnins`, `items` Belohnungen, `o` Ziele `{ text, count, item }`, `g/gn`
Startkreatur/-objekt, `i` Startgegenstand, `e/en` Abgabe, `spots`, `p` übergebene Gegenstände,
`ql` Questreihe, `pv` vorherige Quest, `h` nachgetragen (siehe 4.8.2).

| Ereignis | Wirkung (nur mit `quests`) |
| --- | --- |
| `QUEST_DETAIL` | `n`, `m`; `i` bei Startgegenstand, sonst `g` (Kreatur: Sichtung + präziser Ort) oder `gn` + Ort am Quest |
| `QUEST_ACCEPTED` | `t = jetzt` |
| `QUEST_PROGRESS`, `QUEST_COMPLETE` | `e` / `en` |
| `QUEST_COMPLETE` | Angebot merken: Auswahl, feste Belohnungen, Taschenstände der Auswahl |
| Hook `GetQuestReward(i)` | gewählte Option |
| `QUEST_TURNED_IN` | nur wenn ein Angebot dieser Quest existiert und ≤ 600 s alt ist; sonst Debug „Ignored“ |
| `QUEST_LOG_UPDATE` → 1 s | `ScanLog`: Titel, Stufe, Ziele aller Log-Quests (ohne Starter) |

Abschluss 0,2 s nach der Abgabe, sobald die Wahl bekannt ist (oder ≤ 1 Option); sonst aus dem
Taschenzuwachs bei `BAG_UPDATE_DELAYED`; spätestens nach 5 s erzwungen. Dann je Scope
`turnins + 1`, `d`, Belohnungen in `items`; jede Belohnung `Items.Record` mit Menge und
„Quest reward: <Name> xN“. Fehlermeldungen: „Choice not recorded“, „Choice not readable“,
„Reward not readable“. Währungen und Ruf werden nie aufgezeichnet.

Status (abgeleitet, nicht gespeichert): `active` (im Log), `done` (`turnins > 0` oder vom
Client als abgeschlossen markiert), sonst `open`.

#### 4.8.1 Questtexte (`Services/QuestTexts.lua`)

- Speicher: **einmal für den Account** in `sharedDB.questTexts[questID] = { d, o, p, r, l, s, t }`
  (Beschreibung, Ziel, Fortschritt, Abschluss, Locale, erstmals, zuletzt geändert). Nicht in
  den Scopes; die Ansichten zeigen einen Text nur, wenn die Quest im aktiven Modus erfasst ist
  (`QuestTexts.Get` prüft `Quests.Get`).
- Gate `quests` (`QuestTexts.Store`). Quest-ID aus `Quests.OpenQuestID()` (`GetQuestID`).

| Ereignis | Teil |
| --- | --- |
| `QUEST_DETAIL` | `d` = `GetQuestText()`, `o` = `GetObjectiveText()` |
| `QUEST_PROGRESS` | `p` = `GetProgressText()` |
| `QUEST_COMPLETE` | `r` = `GetRewardText()` |
| `ScanLog` (Abschnitt 4.8) | `d`, `o` aus `GetQuestLogQuestText(logIndex)`, nur solange kein `d` in dieser Locale steht |

- Leere oder geheime Teile überschreiben nie. Ein Text einer anderen Locale ersetzt den ganzen
  Eintrag (`s` bleibt). `DataChanged` nur bei Änderung.
- Der Spielername wird als ganzes Wort zu `$N` (Wortgrenze: kein Buchstabe, keine Ziffer, kein
  UTF-8-Byte davor/danach); Anzeige setzt den Namen des lesenden Charakters ein, `$B`/`|n` werden
  Zeilenumbrüche. **Rasse und Klasse werden beim Speichern nicht ersetzt** (dt. „Krieger“ ist
  Ein- und Mehrzahl). Die Anzeige (`QuestTexts.Display`) setzt zusätzlich `$C` (Klasse, `UnitClass`),
  `$R` (Volk, `UnitRace`) und `$Gmännlich:weiblich;` (nach `UnitSex("player") == 3`) ein, wenn ein
  Text sie enthält (gemeinsam mit der Bibliothek über `Util.FillPlayerTokens`) – das kommt nur in hinterlegten Texten vor. Liefert der Client keinen lesbaren
  Wert (nil, leer, geheim), bleibt das Token stehen.
- Quest-Detail: Gruppe „Questtext“ mit einer Zeile je Teil (Tooltip = Text, Klick = Textfenster
  zum Kopieren); Fakt „Questreihe“; Gruppe „Questreihe“ mit „Davor“/„Danach“
  (`QuestLines.Neighbours`). Quest-Tooltip einer Quest außerhalb des Logs zeigt das gespeicherte
  `o` über „Nicht in deinem Questlog“.
- **Vorrang in `QuestTexts.Part(questID, part)`** (nur für erfasste Quests, `Quests.Get`):
  1. gespeicherter Teil, wenn `entry.l == GetLocale()`;
  2. hinterlegter Text (`QuestTextFallback.Text`, zweiter Rückgabewert `"fallback"`); `p` und `r`
     nur, wenn `Quests.Status(questID) == "done"` (abgegeben oder vom Client als abgeschlossen
     markiert), damit Fortschritt und Abschluss einer offenen oder laufenden Quest nicht vorgreifen;
  3. gespeicherter Teil einer anderen Locale;
  4. nur für `o`: Zielsatz aus QuestieDB (`StoryData.Objective`, zweiter Wert `"questie"`).
  Hinterlegung und QuestieDB werden **nie gespeichert**; der Text aus dem Questfenster ersetzt
  sie pro Teil, sobald `QUEST_DETAIL`/`QUEST_PROGRESS`/`QUEST_COMPLETE` oder `ScanLog` ihn
  liefert. Wirkt überall, wo `Part` gelesen wird: Questdetail (Zeilen „Ziel (QuestieDB)“,
  „Beschreibung (hinterlegt)“, „Ziel (hinterlegt)“, „Fortschritt (hinterlegt)“, „Abschluss
  (hinterlegt)“), Quest-Tooltip, Suche der Überlieferung, Pergament. Für Begriffe und Bündelung
  der Überlieferung zählen beide nicht (`Lore` liest `QuestTexts.Get`).
- Pergament der Überlieferung: ein Kapitel ohne `d` und `r` zeigt „Ziel:“ mit `o` (gespeichert,
  hinterlegt oder aus QuestieDB), sonst „Questtext nicht erfasst.“. Stammt einer der gezeigten
  Teile (`d`/`r`, bzw. `o` ohne beide) aus der Hinterlegung, endet das Kapitel mit der blassen
  Zeile „Hinterlegter Text, der Text des Spiels ersetzt ihn, sobald du der Quest begegnest.“.

#### 4.8.1a Hinterlegte Questtexte (`Services/QuestTextFallback.lua`)

- Daten in zwei LoadOnDemand-Addons, im Repo unter `Packages/` (der Packager verschiebt sie per
  `move-folders` in `.pkgmeta` neben `ForeverFieldbook`): `ForeverFieldbook_QuestTexts_deDE`
  für deDE-Clients, `ForeverFieldbook_QuestTexts_enUS` für **alle anderen** Locales.
  `## Dependencies: ForeverFieldbook`, keine `## Version:`.
- Inhalt `QuestTexts.lua`, erzeugt von `tools/questtexts/build_questtexts.py`:
  `texts[questID] = { d, o, p, r }` (fehlende Teile fehlen). Quests: die IDs, die QuestieDB in
  `data/Forever/foreverQuestDB.lua` für Forever führt (von QuestieDB wird nichts mitgeliefert),
  und mit `--spoken` die **eigenen Forever-Quests** (IDs
  über der höchsten QuestieDB-ID, heute 9665), die Spoken hat.
- **Quellen, vom schwächsten zum stärksten**; jede legt sich Teil für Teil über die vorigen
  (`lay_over`):
  1. `--azerothcore` (AzerothCore-SQL, GPL-2.0): `quest_template` → `d` QuestDescription,
     `o` LogDescription; `quest_request_items` → `p`; `quest_offer_reward` → `r`; deDE aus den
     `_locale`-Tabellen.
  2. `--vmangos` (`mangos.sqlite` aus wow-forever-kb, WoW 1.12, GPL-2.0): `quest_template`
     `Details`/`Objectives`/`RequestItemsText`/`OfferRewardText`, bei mehreren Patches der
     neueste; deDE aus `locales_quest` (`*_loc3`).
  3. `--spoken`, **Spoken zuerst** (in WoW Forever aufgezeichnet):
     - Englisch aus `Spoken_Quests/Data/QuestText.lua` (`accept`/`progress`/`complete` →
       `d`/`p`/`r`, **ohne Ziel**). Teile, die nur Spokens englische Questpakete
       (`SpokenQuestsAudio*` ohne Suffix) haben, kommen dazu (`add_voiced_english`): Die Pakete
       sprechen „adventurer“/„traveler“ statt Name, Klasse und Volk; ähnelt der Teil der
       Datenbanken dem Paket (≥ 0.4), bleibt der Teil der Datenbanken, sonst wird „adventurer“
       wo eindeutig wieder zum Platzhalter, sonst bleibt Spokens Wortlaut. Weicht Spokens
       Englisch stark von dem der Datenbanken ab (Wort-Jaccard < 0.4), während beide deutschen
       Texte zusammenpassen (≥ 0.4), gilt Spokens Englisch als falsche Quest (etwa 172), und das
       der Datenbanken bleibt.
     - Deutsch je Teil aus Spokens Questpaketen
       (`SpokenQuestsAudio*_deDE/generated/{text,line_text}_table.lua`, Schlüssel
       `<questID>-accept|progress|complete`; fehlt er, zählt die erste Sprechervariante
       `<questID>-<Teil>-<Volk>-<Geschlecht>-<Stil>`): „Abenteurer“ wird der Reihe nach wieder
       zu `$N`/`$C`/`$R` des englischen Texts, Erzählabstände (`"\n \n "`, `". . ."`) werden
       zurückgebaut. Geht das nicht eindeutig (`$G`, englisches „adventurer“ neben
       Platzhaltern, andere Anzahl) oder siezt der Text („Ihnen“, „Sie“ im Satz), gilt das
       Deutsch der Datenbanken, wenn es Spokens Text ähnelt (≥ 0.4); sonst Spokens Text wie er
       ist (mit „Abenteurer“, nie mit Sie-Form).
- **Namen der Aufzeichnenden:** In Spoken und vereinzelt in den Datenbanken (vmangos 8550
  „Abyssmal“, 8589 „Baekun“, AzerothCore deDE 8470 „Venator“) stehen Spielernamen statt `$N`.
  `select` ersetzt sie in allen Datenbankquellen und Locales mit `GERMAN_RECORDERS`, Spokens
  Englisch mit `SPOKEN_RECORDERS` (zusätzlich „Busch“ und „Gort“, die im Deutschen ein Wort bzw.
  ein NPC sind).
- **Übersetzung in beide Richtungen:** Fehlt danach ein deutscher Teil, kommt er aus
  `tools/questtexts/translations_deDE.json` (`{Englisch: Deutsch}`), fehlt ein englischer, aus
  `translations_enUS.json` (`{Deutsch: Englisch}`; Teile, die es nur auf Deutsch gibt, etwa
  Spokens Angebot von 95213 oder Teile von „Gestohlenes Sprengpulver“). Eigene Übersetzungen in
  der Namensgebung von Forever, Anrede Ihr/Euch; der Vergleich ignoriert Leerraum und die
  Groß-/Kleinschreibung der Platzhalter. Eine Übersetzung mit anderen `$`-Platzhaltern bricht
  den Build ab; sonst bleibt der Teil in der anderen Sprache.
- Bereinigung (`clean`) für alle Quellen: Zeilenenden, `<name>`/`‹class›`/`<Rasse>` usw. →
  `$N`/`$C`/`$R`, `$G`-Reparaturen (`Lord:Lady;` ohne `$G`, fehlendes `;`, `$g sir : ma'am;`
  mit Leerraum); Texte „temp text…“, „null“, vmangos' Testtext („$Tpunk;!  Kill Kobold Vermin, 2 of em.“)
  oder mit Unbenutzt-Markierung werden verworfen; dann gilt die nächste Quelle.
- Spokens Texte sind teils maschinell übersetzt (z. B. englische NPC-Namen im deutschen Text);
  die Datenbanken nutzen teils spätere Namen (etwa „Eschental“). Platzhalter
  `$N`/`$C`/`$R`/`$B`/`$G m:w;` ersetzt `QuestTexts.Display`.
- **Quellenangabe nur in Code und Doku:** Im Spiel heißt es nur „hinterlegt“ (Labels im
  Questdetail, Hinweiszeile im Pergament), ohne Quellen. Die Quellen nennen der Kopf jeder
  `QuestTexts.lua` (in der Reihenfolge, in der sie gewinnen), das Build-Skript, README und die
  Anleitungen.
- Übergabe ohne Global: die Datei endet mit
  `EventRegistry:TriggerEvent("ForeverFieldbook.QuestTextFallback", locale, texts)`;
  `QuestTextFallback.Ensure` registriert den Callback (Owner = Dienst-Tabelle) direkt vor
  `C_AddOns.LoadAddOn(name)` und meldet ihn danach ab.
- **Laden nur bei Bedarf** über `QuestTextFallback.Ensure()`: beim Rendern einer Geschichte
  (`LoreDetail` → `chapterTexts`), beim Rendern der Questtext-Zeilen im Questdetail
  (`textRows`) und bei einer nicht leeren Suche der Überlieferung (`storyMatches`, nur wenn der
  Name nicht schon passt). Quest-Tooltip (`ScrollList`) und `Part` laden nie, nutzen die Texte
  aber, sobald sie geladen sind.
- Höchstens ein Ladeversuch pro Sitzung. **Im Kampf** (`InCombatLockdown()`) wird nicht geladen,
  und der Versuch zählt nicht; die nächste Ansicht nach dem Kampf lädt. Schlägt das Laden fehl
  (Addon fehlt, deaktiviert oder übergibt nichts), bleibt die Hinterlegung bis `/reload` aus.
- Debug (`ns.Debug`, Aktion „Questtexte“): `<Addon> geladen: <n> Quests` bzw.
  `<Addon> nicht geladen: <Grund>` (`MISSING`, `DISABLED` … von `LoadAddOn`, `EMPTY`, wenn das
  Addon lud, aber nichts übergab).
- Entwicklung: Damit der Client die Datenaddons findet, `Packages/ForeverFieldbook_QuestTexts_*`
  als Symlink nach `Interface/AddOns/` legen. Daten neu bauen:
  `python3 tools/questtexts/build_questtexts.py <wow-forever-kb>/data/questie/foreverQuestDB.lua
  --vmangos <wow-forever-kb>/data/vmangos/mangos.sqlite
  [--azerothcore <AzerothCore>/data/sql/base/db_world] --spoken <WoW>/_forever_/Interface/AddOns`
  (ohne Netz; `--output DIR`; `--untranslated FILE` bzw. `--untranslated-german FILE` schreiben
  die noch unübersetzten Texte als JSON). Stand 2026-12-22: 5924 Quests in beiden Locales (je
  d 5150, o 3586, p 4524, r 5839): 4242 der 4244 QuestieDB-Quests (8289 und 8296 haben in keiner
  Quelle Text) und 1682 Forever-Quests aus Spoken; 0 unübersetzt in beide Richtungen. Jeder Teil,
  den vmangos zu einer QuestieDB-Quest hat, ist vorhanden. Es fehlen Ziele: 71 Quests, deren Ziel
  nur QuestieDB hat (zur Laufzeit als „Ziel (QuestieDB)“, wenn QuestieDB installiert ist), und
  alle 1682 Forever-Quests aus Spoken (Spoken hat keine Ziele; das Spiel liefert sie bei
  Annahme). 649 QuestieDB-Quests haben in keiner Quelle eine Beschreibung (Folge- und
  Abgabequests).

#### 4.8.2 Questreihen, Ketten, Nachtrag (`Services/QuestLines.lua`)

- **Questreihe:** `C_QuestLine.GetQuestLineInfo(questID)` (ohne Karte, sonst mit aktueller
  Karte) bei `QUEST_DETAIL`, `QUEST_ACCEPTED`, `ScanLog` und Nachtrag; je Quest höchstens
  **einmal pro Sitzung** gefragt. Katalog `sharedDB.questLines[lineID] = { n, q, c }`; `q` aus
  `GetQuestLineQuests` (neu gelesen, wenn die Quest fehlt). Quest bekommt `ql` in allen Scopes.
  Gate `quests`. Liefert der Client nichts, bleibt `ql` leer (Forever: im Spiel prüfen).
- **Kette `pv`** bei `QUEST_ACCEPTED`, aus `characterDB.quests`, nur wenn noch kein `pv`:
  (a) letzte `QUEST_TURNED_IN` ≤ 120 s her, andere Quest, deren `e` = `g` der neuen;
  (b) eine Quest, deren Belohnungen (`items`) den Startgegenstand `i` enthalten;
  (c) eine Quest, deren übergebene Gegenstände (`p`) `i` oder einen benötigten Gegenstand
  (`Items.NeededFor`) enthalten. Bei mehreren Treffern die kleinste ID. In allen Scopes.
- **Nachbarn** (`Neighbours`): erfasste Quest davor/danach in `q` der Reihe, sonst `pv` bzw. die
  Quest mit `pv` = diese (kleinste ID). Nie erfasste IDs der Reihe werden übersprungen.
- **Nachtrag erledigter Quests:** 15 s nach `PLAYER_LOGIN` → `ImportCompleted`: alle IDs aus
  `C_QuestLog.GetAllCompletedQuestIDs()` außer Account-Quests (`C_QuestLog.IsAccountQuest`,
  Retail-Kriegsmeute; über `Compat.CompletedQuestIDs`), die weder in `characterDB.quests` noch
  in `meta.questsUntitled` stehen. Vorher löscht `ImportCompleted` in allen Scopes Einträge mit
  `h` ohne `s`/`t`/`d`, die Account-Quests sind oder `n = "Tracking Quest"` haben (Altimporte),
  dann sofort `DataChanged`. Je Sekunde 20 IDs; im Kampf 10 s Pause. Titel aus
  `GetTitleForQuestID`, sonst `RequestLoadQuestByID` und Warten auf `QUEST_DATA_LOAD_RESULT`
  (ohne Titel, Titel `"Tracking Quest"` oder `success = false` → `meta.questsUntitled[id] = true`,
  nie wieder gefragt).
  Anlage je Scope nur, wenn dort noch kein Eintrag steht: `{ turnins = 0, n, h = true }`
  **ohne `s`/`t`/`d`**, danach Questreihe. `DataChanged` 2 s entprellt. Gate `quests` bei jedem
  Schritt; Pause bricht die Warteschlange ab (nächster Login macht weiter).

### 4.9 Quest-Gegenstände (`Services/QuestItems.lua`)

- `u = "questID:anzahl,…"`: aus dem Abgabefenster (`QUEST_PROGRESS`, exakte IDs) und aus
  Log-Zielen per **Namensgleichheit** mit erfassten Gegenständen. Gate `items`.
- `b = questID`: Lootslot nennt eine Quest, die nicht aktiv ist (Gegenstand startet sie),
  oder `QUEST_DETAIL` mit `questStartItemID > 0` (Questfenster vom Gegenstand geöffnet).
  Gate `items`; nur bereits erfasste Gegenstände, in allen Scopes; `DataChanged` bei Änderung.
- `w = 1`: Lootslot als Questgegenstand markiert ohne Startquest, keine Klasse *Questitem*.
- `p` am Quest: Taschenstände bei `QUEST_DETAIL`, Differenz 1 s nach `QUEST_ACCEPTED`. Ohne
  passendes Angebotsfenster (z. B. automatisch angenommen) gelten die Taschenstände bei
  `QUEST_ACCEPTED` als Ausgangsstand. Gate `quests`.
- Art für Icons: `item` (Klasse Questitem) > `starts` (`b`) > `needed` (`u` oder `w`).
- Detailansicht Gegenstand: Zeile „Startet die Quest“ aus `b`; Gruppe „Erhalten von“ mit dem
  Questgeber (`g`, sonst Objektname `gn`) jeder Quest, die ihn übergab (Wert: Questtitel;
  unbekannte Geber fehlen); Gruppen „Benötigt für
  Quests“ (`u`), „Questbelohnungen“ (`items` der Quests, `Items.Quests`) und „Übergeben von
  Quests“ (`p` der Quests, `Items.HandedOverBy`). Beide Quest-Indizes lesen nur
  `charDB.quests` und werden bei `DataChanged` verworfen.

### 4.10 Rezepte (`Services/Recipes.lua`)

- `TRADE_SKILL_SHOW` → `Capture` (nur Pause-Gate; verknüpfte und Gilden-Berufe werden
  übersprungen; max. 2000 Rezepte je Fenster).
  - Jedes Rezept kommt **einmal** in den Account-Katalog `sharedDB.recipeCatalog[id] =
    { n, p, o, r }` (`false` ohne Ergebnis).
  - Ein Scope speichert ein Rezept nur, wenn es gelernt ist, schon im Scope steht oder sein
    Rezeptgegenstand in den Gegenständen dieses Scopes steht.
  - Gelernt → `characterDB.meta.recipesKnown[id] = true`.
  - Debug „Recipes: <n> recipes“, wenn etwas gespeichert oder übernommen wurde.
- `NEW_RECIPE_LEARNED`: `recipesKnown`, `recipesLearned[id] = jetzt`, Eintrag in allen Scopes;
  `t = true`, wenn gerade ein Lehrerfenster offen ist.
- `TRAINER_SHOW` / `TRAINER_UPDATE` (nur bei offenem Lehrer) → 0,2 s entprellt →
  `CaptureTrainer` (nur Pause-Gate, nur `IsTradeskillTrainer()`; max. 2000 Einträge).
  - Rezept-ID = `id` aus `C_TooltipInfo.GetTrainerService(index)`; Überschriften und
    Einträge ohne Tooltip-ID werden übersprungen, ebenso solche, deren Schema kein Ergebnis
    liefert oder deren Ergebnis nicht zum Gegenstand aus `GetTrainerServiceItemLink` passt.
  - Jedes Rezept (auch „unavailable“) kommt in den Katalog (ersetzt `false`) und in
    **alle** Scopes mit `t = true`; `p` notfalls aus `GetTrainerServiceSkillLine`.
  - Typ „used“ → `recipesKnown[id] = true` (ohne `recipesLearned`). Andere Typen ändern
    den Lernzustand nicht.
  - Debug „Trainer: <n> recipes“ und `DataChanged` nur, wenn ein Rezept neu im Katalog oder
    einem Scope ist, `t` neu bekam oder bekannt wurde.
  - Gelesen wird nur die gefilterte Liste des Lehrers; der Filter wird nicht verändert.
- Offene Quests (`turnins` 0), deren Ziel ein Katalogrezept oder dessen Ergebnis
  (`Items.Name`) nennt, übernehmen das Rezept (`AdoptForQuests`, nach `Capture` und nach
  `Quests.ScanLog` mit Änderung). **Je Scope** zählen nur dessen eigene Quests: der
  Account-Scope sieht die Quests aller Charaktere, der Charakter-Scope nur die eigenen.
- **Rezeptgegenstand ohne Katalogeintrag:** Eintrag unter der **negativen** Item-ID mit
  `n` (aus „Art: Name“), `p` (Beruf des Gegenstands), `i` (Gegenstand); Ergebnis und Reagenzien
  aus dem Tooltip, unbekannte Reagenziennamen in `u`. „Already known“ im Tooltip →
  `recipesKnown[-itemID] = true`. Listet später ein Fenster das Rezept, ersetzt der echte
  Eintrag den negativen.
- `PLAYER_LOGIN`: bereits erfasste Rezeptgegenstände übernehmen. `GET_ITEM_INFO_RECEIVED`
  → 0,3 s: unvollständige Item-Einträge ergänzen und **immer** `DataChanged` (siehe 8).
- **Verlernen:** `recipesKnown[id]` ist `true` (gelernt) oder `false` (verlernt; der
  Eintrag und das Rezept bleiben gespeichert, gelten aber überall als nicht gelernt). Auf
  `false` gesetzt wird ein Rezept, wenn
  - das Berufsfenster ein bisher bekanntes Rezept als nicht gelernt listet,
  - ein Beruf, der in dieser Sitzung schon gelesen wurde, bei `SKILL_LINES_CHANGED` fehlt
    (abgelegt): alle bekannten Rezepte des Charakter-Scopes mit diesem `p`. Liefert
    `Compat.ProfessionNames()` einen unlesbaren Namen, passiert nichts; ein Beruf, der nur
    fehlend gesehen wurde (z. B. während des Logins), zählt nie als abgelegt,
  - der Tooltip eines Rezeptgegenstands kein „Already known“ mehr zeigt, nachdem er es
    zeigte (negative IDs).
  Wieder `true` durch `NEW_RECIPE_LEARNED` oder ein Fenster, das es als gelernt listet.

### 4.11 Berufe / Herstellung (`Services/Crafting.lua`)

- `UNIT_SPELLCAST_SUCCEEDED` (player), Zauber-ID in `recipesKnown`, Gate `crafting`:
  `c + 1`, `by[<Charakter>] + 1`, `sk` (Skill), `d` (Schwierigkeit).
- `TRADE_SKILL_ITEM_CRAFTED_RESULT` (keine Verzauberung): `q += Menge`, `o = itemID`.
  Kein Ergebnis binnen 2 s → `quantityMin` des Schemas wird gutgeschrieben.
- `SKILL_LINES_CHANGED` ≤ 5 s nach der Herstellung mit höherem Skill: `ups + 1`, `upAt`.
- `DataChanged` gebündelt 0,5 s. Voraussetzung: Das Rezept ist als bekannt erfasst (Beruf
  einmal geöffnet oder seit der Installation gelernt).

### 4.12 Angeln und Sammeln (`Services/Fishing.lua`, `Gathering.lua`)

- **Angeln:** nur Lootfenster mit `IsFishingLoot` und mindestens einem neuen Gegenstand. Ort
  `"mapID:Subzone"` (mapID 0, wenn unbekannt); `catches + 1` je Fenster, `loot` je Gegenstand
  + 1, `skillMin/Max`, präziser Ort, `firstSeen/lastSeen(+By)`. Würfe ohne Fang zählen nicht;
  Schwärme werden nicht von offenem Wasser unterschieden.
- **Sammeln:** `UNIT_SPELLCAST_SENT` (player) mit Kräuterkunde/Bergbau/Kürschnerei (Vergleich
  per Zaubername mit 2366/2575/8613) merkt `{ kind, Ziel, castGUID }`; Fehlschlag oder
  Unterbrechung derselben castGUID verwirft es. Ein Lootfenster ≤ 15 s danach (kein Angeln)
  bucht **einen** Sammelvorgang: Ort `gathers + 1`, Quelle `"kind:sourceID"` mit `count + 1`,
  `loot` je Gegenstand + 1, Skill, präziser Ort (max. 30 je Karte und Quelle). Jedes Anschlagen
  einer Ader zählt.

### 4.13 Instanzen (`Services/Instances.lua`)

- **Lauf beginnt** bei `PLAYER_ENTERING_WORLD` / `ZONE_CHANGED_NEW_AREA` in Dungeon, Schlachtzug
  oder Szenario (Schlachtfelder/Arenen nie), Gate `instances`: `visits + 1`, neuer Eintrag in
  `runs` (max. 30), Stufe, Karte, Eingang. `meta.instanceRun = { id, entered }` überlebt Reloads.
- Eingang = Position bei `PLAYER_LEAVING_WORLD` außerhalb von Instanzen und nicht im
  Dungeonfinder.
- `ZONE_CHANGED_NEW_AREA` während eines aktiven Laufs wird ignoriert; geheime Instanzdaten
  ebenso. Nur ein Ladebildschirm in eine andere Umgebung beendet den Lauf (`time`, `finish`).
- **Wiedereintritt** ≤ 900 s ohne Reset setzt den Lauf fort. Reset per `ResetInstances` oder
  Systemmeldung „… has been reset“ → nächster Besuch ist ein neuer Lauf; „reset failed“ nimmt
  das zurück.
- **Beute** = Zuwachs in Taschen + Ausrüstung bei `BAG_UPDATE_DELAYED`, nicht während Händler,
  Handel, Post oder Bank offen sind bzw. 3 s nach Schließen oder nach einer Questabgabe. Nach
  Login/Reload nimmt der erste Scan nur den Bestand auf.
- **Boss-Zuordnung:** Gegenstand aus der Bossleiche oder gewürfelt ≤ 300 s nach dem Kill, sonst
  Ankunft ≤ 60 s nach einem Kill ohne Lootfenster. Lootfenster-Gegenstände gelten als `seen`
  (Instanz und ggf. Boss, je einmal).
- **Bosskämpfe** (`ENCOUNTER_START/END`): `kills`/`wipes`, `best` (schnellster Kill),
  `firstKill/lastKill`, `creatures`; `run.kills + 1`. Nennt das Ende keine Kreatur, ist die
  erste Kreatur, die ≤ 5 s danach stirbt, der Boss. Login ergänzt fehlende Boss-Kreaturen.
- `PLAYER_DEAD` → `deaths + 1` (Instanz und Lauf); Geld aus Lootfenstern → `money`.
- **Händlerwert:** Ein Lootfenster merkt sich je Gegenstand den Leichnam (auch bei gesperrten
  Slots). Kommt der Gegenstand ≤ 300 s später in den Taschen an, bucht
  `Bestiary.AddItemValue` dessen Wert mit der angekommenen Menge auf diesen Mob. Mehrere
  Leichname mit demselben Gegenstand: der zuletzt gesehene gilt.

### 4.14 Begegnungen (`Services/Encounters.lua`)

Schlüssel: Spieler-GUID; `counts[<zähler>]`, `lastKind`, `firstSeen/lastSeen`, Name, Klasse,
Volk, Stufe, Gilde; `buffsIn/buffsOut` (LootCodec der Zauber). Texte von Flüstern/Emotes werden
nie gespeichert. Jede Aufnahme → `DataChanged` sofort.

| Zähler | Auslöser und Bedingungen |
| --- | --- |
| `group` | Kader-Scan 1 s nach `GROUP_ROSTER_UPDATE`, `PLAYER_ENTERING_WORLD`, `UNIT_NAME_UPDATE`; nicht in PvP-Instanzen; jedes Mitglied einmal bis zum Verlassen der Gruppe (`meta.group`, überlebt Reload); nur wenn `meta.groupChosen` (Einladung angenommen oder selbst eingeladen) und nicht von einem Layer-Addon ausgelöst (`debugstack` enthält `AddOns/<…>Layer`). Ist `encounters` aus oder pausiert, wird **niemand** in `meta.group` vermerkt; das nächste `DataChanged` mit wieder aktiver Aufnahme startet den Scan, dann zählen die Mitglieder. Mitglieder ungewählter Gruppen und Layer-Gäste werden vermerkt, ohne zu zählen |
| `trade` | `TRADE_SHOW` |
| `whisperIn` / `whisperOut` | `CHAT_MSG_WHISPER` / `_INFORM` |
| `duel` | `DUEL_REQUESTED` (Name → Einheit oder bekannter Spieler, sonst wartend bis Ziel/Mouseover) oder Hook `StartDuel` |
| `emote` | eigenes Emote → Ziel-Spieler; fremdes Emote, wenn dessen Ziel man selbst ist oder (ohne lesbares Ziel) der Text einen anspricht (`ns.Patterns.address`) |
| `buffIn` / `buffOut` | hinzugefügte hilfreiche Aura ≥ 60 s; derselbe Zauber zwischen denselben Spielern höchstens alle 600 s (Sitzung) |

Ungefährer Ort bei trade, duel, emote, buff.

### 4.15 Bibliothek (`Services/Books.lua`, `BookOrigins.lua`, `BookMarks.lua`)

- `ITEM_TEXT_BEGIN` startet eine Sitzung, `ITEM_TEXT_READY` liest die Seite,
  `ITEM_TEXT_CLOSED` speichert. Post (sichtbares `MailFrame`, Text mit Verfasser oder
  SpokenReadables meldet Post) wird ignoriert.
- Schlüssel `"<normalisierter Titel>|<djb2 der ersten Seite>"`; max. 255 Seiten.
- Mit `captureAllPages`: automatisch weiterblättern (0,1 s Takt, 3 s Timeout, ein
  Neuversuch); am Ende bei Lücken einmal zurück auf Seite 1. Pausiert, solange das
  DialogueUI-Buchfenster sichtbar ist. Vollständige Schriften (in **allen** Scopes) werden nicht
  erneut durchgeblättert.
- Speichern je Scope: `reads + 1`, `firstRead(+By)` beim Anlegen, `lastRead(+By)`, Seiten,
  `finished` bei erreichtem Ende, `partial` = nicht (fertig und lückenlos), `maps`.
- Vorlesen (`Services/BooksSpoken.lua`): zuerst Spokens öffentliche Buchfunktionen
  (`FindBook(title, erste Seite)`, `ReadBookFrom(page, book)`, `IsReadingBook`, `StopBook`;
  nicht, wenn `IsPartOn("readables")` false ist). Findet `FindBook` nichts, die internen
  Funktionen von `SpokenReadables` wie bisher (Seiten-ID per Prüfsumme, `HasAudio`).
- Herkunft: Gegenstand, der ≤ 3 s vorher benutzt wurde und dessen Name zum Titel passt (`itemID`,
  `startsQuest`), sonst präziser Fundort und Instanzname.
- Anzeige (`Books.PageText`, `Books.Title`): HTML-Seiten auf Zeilenumbrüche reduziert, `$B`/`|n`
  werden Zeilenumbrüche; `Util.FillPlayerTokens` setzt `$N`, `$C`, `$R` und `$G` des lesenden
  Charakters ein. `$G` gilt in beiden Schreibweisen: `$Gmännlich:weiblich;` (Quests) und
  `$gmännlich;weiblich;` (Briefe und Bücher). Gespeichert wird der Rohtext; ohne lesbaren Wert
  bleibt das Token stehen.
- Markierungen (`marks[page]`) behalten Bytebereich und Text; Farben red/green/blue/violet.
- Tooltip (`UI/BookTooltip.lua`, nur bei `showKillTooltip`, nur im `GameTooltip`, höchstens
  einmal pro Neuaufbau): Objekt- und Item-Tooltips werden über den Namen der ersten Zeile mit
  `Books.TitleStatus` abgeglichen → „In deiner Bibliothek“ (vollständig) bzw. „Gelesen,
  teilweise erfasst“. Ohne Eintrag zeigt nur ein Tooltip mit einer Zeile gleich
  `ITEM_READABLE` oder `ITEM_CAN_BE_READ` (ab Zeile 2, `Compat.TooltipMarksReadable`)
  „Noch nicht gelesen“; Objekte ohne Eintrag bleiben unverändert.

### 4.16 Chronik (`Services/Chronicle.lua`)

- Gespeicherte Ereignisse `{ t, k, n, id, s, by }` (max. 2000 je Scope, älteste fallen raus),
  nur Pause-Gate:

| Art | Auslöser |
| --- | --- |
| `level` | `PLAYER_LEVEL_UP` |
| `death` | `PLAYER_DEAD` + 1,6 s, `id` = Killer aus dem Todesrückblick |
| `discovery` | `UI_INFO_MESSAGE` passend zu `ERR_ZONE_EXPLORED(_XP)` |
| `flight` | `UI_INFO_MESSAGE == ERR_NEWTAXIPATH` + 0,5 s, Name des Flugpunkts oder Subzone/Karte |
| `bind` | `HEARTHSTONE_BOUND` |
| `rare` | erste gezählte Sichtung einer seltenen Kreatur |

- Alle anderen Einträge (neue Kreatur, Gegenstand, Rezept, Schrift, Angel-/Sammelort,
  Begegnung, erste Instanz, erster Bosskill, Quest angenommen/erledigt, Notiz) werden aus den
  Datumsfeldern der übrigen Datensätze **abgeleitet** und nicht gespeichert.

### 4.17 Sammlung (`Services/Collection.lua`)

- Reittiere und Haustiere werden bei Bedarf aus den Journalen gelesen; Besitz wird nie
  gespeichert.
- `NEW_MOUNT_ADDED` / `NEW_PET_ADDED` → `bundle.acquired["mount:<id>" | "pet:<speciesID>"] =
  jetzt` (Pause-Gate), Journale neu laden.
- Verfolgte Gegenstände: `bundle.tracked` im aktiven Modus.

### 4.18 Notizen, Ziele, Besorgungen

- **Notizen:** `charDB.notes[id] = { title, body, tags, link, spot, created, updated }`;
  `nextNoteID` wird beim Moduswechsel repariert. Speichern ohne Änderung lässt `updated`
  unverändert. Links `"<moduleID>:<ziel>"` (Text-IDs bei collection, books, fishing,
  gathering, encounters). `/ff note <text>` legt sofort an („Note saved“), `/ff note` öffnet
  den Editor.
- **Ziele:** `charDB.goals["<moduleID>:<ziel>"] = { added, reached }` für bestiary,
  compendium, recipes, quests, fishing, gathering. Prüfung 1 s nach `DataChanged`,
  `BAG_UPDATE_DELAYED`, `QUEST_TURNED_IN`, `NEW_RECIPE_LEARNED` (nur wenn Ziele existieren).
  Erreicht: Gegenstand in Taschen/Bank; Kreatur getötet nach `added` und kein Zielgegenstand
  mehr offen, den sie droppt; Rezept gelernt; Quest `done`. Orte bleiben Lesezeichen. Meldung
  „Goal reached“, `reached = Zeit`.
- **Besorgungen:** `meta.errands` mit `{ i, n, r, q, g, h, w }`, `{ l }` (Rezept lernen) oder
  `{ t, n }` (unbekannter Gegenstand per Name). Gleiches Ding im selben Quest bzw. ohne
  Quest/Gruppe wird addiert. `QUEST_ACCEPTED` + 1,5 s fügt mit `autoQuestErrands` die
  Bedürfnisse hinzu (nur aktive Quest, noch nicht vorhanden, Bedarf > 0); `QUEST_REMOVED`
  entfernt sie immer. Bestand wird einmal für alle verteilt, **verfolgte zuerst, dann
  sichtbare, versteckte zuletzt**. Fenster aktualisiert sich 0,3 s nach Taschenänderung,
  0,5 s nach Zonenwechsel und bei `QUEST_WATCH_LIST_CHANGED`.

### 4.19 Daten: Export, Import, Reset (`Services/Backup.lua`, `DataSets.lua`)

- Datensätze: notes, bestiary, books, compendium, quests, questTexts, recipes, fishing,
  gathering, crafting, encounters, instances, chronicle, goals, collection. `questTexts` liest
  in beiden Modi dieselben Account-Tabellen `sharedDB.questTexts` und `sharedDB.questLines`
  (nicht gezählt); ein Reset im Charaktermodus leert sie daher für alle Charaktere. Notizen und Ziele gelten nur
  für den gewählten Modus.
- Export `FFB1:` + `Z:` (deflate per `C_EncodingUtil`) oder `B:` + Base64; Inhalt
  `{ v, addon, at, mode, sets }`, ohne Codeausführung geparst (`Shared/Codec.lua`).
- Import **merge**: fehlende IDs neu, neueres Datum gewinnt, Einträge ohne Datum ersetzen nie;
  Notizen neue IDs, Duplikate (gleiche Erstellzeit + Titel) übersprungen; Chronik nach Inhalt
  dedupliziert und sortiert. **replace**: Sätze vorher leeren, danach `DataCleared`.
- Jeder importierte Eintrag läuft durch `Locations.Normalize` (Abschnitt 4.7), damit Backups
  von vor 0.7.0 keine Orte im Radius 30 oder > 30 Orte je Karte zurückbringen.
- Reset/„Reset all“ leeren die Sätze im gewählten Modus (optional beide); Optionen, Fenster,
  Filter, Datenmodus und Besorgungen bleiben. „Delete older…“ löscht nach letzter Aktivität,
  Einträge ohne Datum bleiben.

### 4.20 Vorlesen mit Spoken (`Services/SpokenStories.lua`, `UI/Widgets/SpeakButton.lua`)

- Nur öffentliche Funktionen von `_G.Spoken`, wenn `Spoken:IsCompatible(1)`; jeder Aufruf per
  `pcall`. Ohne Spoken: keine Knöpfe, keine Fehler.
- `HasStory(kind, id)` entscheidet, ob ein Knopf erscheint (false ohne Sprachpaket, mit
  abgeschaltetem Modul oder gesperrter Geschichte). Arten: `quest` (questID), `boss`
  (encounterID), `instance` (instanceID = 8. Wert von `GetInstanceInfo`).
- Knopf „Vorlesen“/„Stopp“ unten links in Quest- und Instanz-Detail; Bosszeilen einer Instanz:
  **Rechtsklick** (Tooltip „Rechtsklick: Geschichte vorlesen“). Der Knopf prüft jede Sekunde
  (`OnUpdate`, nur sichtbar), ob noch vorgelesen wird.
- Mehrere Geschichten (`SpokenStories.Play(kind, ids)`): nur die mit `HasStory`. Spricht nichts
  (`GetNowPlaying() == nil`), startet die erste, die übrigen werden **rückwärts** eingereiht,
  sonst alle rückwärts – Spoken stellt jede Geschichte direkt hinter die sprechende Zeile.
  Reihenfolge im Spiel nicht verifiziert (Abschnitt 9).
- Quest-Geschichte = erster vertonter Teil (Angebot, Fortschritt, nach Abgabe Abschluss),
  wie Spokens Kompendium.
- Überlieferung: Knopf unten links spielt alle Kapitel eines Strangs (`Play("quest", quests)`);
  das Rechtsklickmenü eines Kapitels hat „Vorlesen“/„Stopp“, wenn `HasStory` wahr ist.

### 4.21 Überlieferung (`Services/Lore.lua`, `Modules/Lore/*`)

- **Speichert nichts außer Korrekturen.** Alles wird aus den Daten des aktiven Modus
  berechnet: lazy beim ersten Aufruf nach `DataChanged` (Dirty-Flag), dann gecacht.
  Erwähnungen pro Quest/Buch werden mit Stempel (`t` des Texts bzw. `lastRead` + Seitenzahl,
  plus Größe des Wörterbuchs) gecacht; ein neuer Begriff im Wörterbuch tokenisiert alle Texte
  neu. Aufrufer: Tab Überlieferung, Detail von Quest (Gruppe „Handlungsstrang“), Kreatur
  („Erwähnt in“) und Buch („Handlungsstränge“), globale Suche.
- **Wörterbuch:** Personen = Namen aller NPCs/Mobs (`Bestiary.All`), bei gleichem Namen
  gewinnt der NPC vor dem Mob, dann die kleinste ID; Orte = `Compat.MapName` aller `quest.m` und Karten des Bestiariums,
  Subzonen von Angel-/Sammelorten; Gegenstände = `itemsDB.items[].n`; Gruppen = Namensteile
  (getrennt an Leerzeichen/Bindestrich, ≥ 4 Zeichen), die ≥ 2 Kreaturennamen teilen. Schlüssel
  = normalisierte Wörter (`Util.Normalize`, `%w+`), mind. 3 Zeichen; Treffer: längster zuerst.
- **Gewicht** eines Begriffs = `log(N/df)` mit N = Quests mit Text; nur bei
  `2 ≤ df ≤ max(6, floor(0,1·N))` und nicht ignoriert.
- **Mitgelieferte Daten (`Services/StoryData.lua`):**
  - `Data/Storylines.lua` (`ns.StoryData.storylines[id] = { n, f, c, s }`, aus LoreForever
    erzeugt, CC BY-SA 4.0): Quests desselben Storyline-Eintrags werden immer verbunden und
    sind auch ohne Text Knoten. Gehört eine Quest zu mehreren, gewinnt die kleinste ID mit der
    Quest im Hauptpfad `c`, sonst die kleinste mit ihr in `s` (Position 0 = Nebenquest).
  - `ns.StoryData.questLines[lineID] = {questIDs}` (Client-Tabelle QuestLineXQuest):
    `QuestLines.Learn` übernimmt daraus `ql` und die Reihenfolge, wenn `C_QuestLine` nichts
    liefert (Name dann leer). Wird derzeit **nicht** mitgeliefert (`Data/QuestLines.lua`
    fehlt, die Tabelle bleibt `nil`): Der Export aus Build 1.60.1.71542 enthält nur 3 Reihen
    mit 22 Quests (5963, 6026, 6293; Quest-IDs ab 91564), keine klassischen Zonen.
  - QuestieDB: `GetLibQuestieDB(6, "ForeverFieldbook", onWarning)` einmal pro Sitzung, per
    `pcall`; `Quest.Get(id, "preQuestSingle")` und `"preQuestGroup"` je Quest gecacht. Die erste
    erfasste ID gilt als Vorgänger, wenn `pv` fehlt oder nicht erfasst ist (Lore-Kanten und
    `QuestLines.Neighbours`). `"name"` und `"objectivesText"` (Zeilen ohne leere, mit `\n`
    verbunden) je Quest gecacht: `StoryData.QuestName` ist in `Quests.Title` der letzte Ausweg
    vor „Quest #ID“ (nach `quest.n` und `C_QuestLog.GetTitleForQuestID`), `StoryData.Objective`
    siehe 4.8.1. Die Übersetzung kommt aus QuestieDB; was es nicht übersetzt hat, bleibt
    englisch. Warnungen von QuestieDB gehen an `ns.Debug("QuestieDB", …)`.
  - Erzeugt mit `tools/storydata/build_storylines.py` / `build_questlines.py` (nicht im Paket).
- **Paarpunkte:** Summe gemeinsamer Gewichte + 1,0 bei gemeinsamem `g`/`e` (nur Kreaturen-ID)
  + 0,5 je gemeinsamem normalisierten Zieltext. Kante ab **2,5** (`LINK_THRESHOLD`). Immer
  verbunden: gleiche `ql`, `pv`-Kette (Vorgänger wird Knoten, auch ohne Text). Knoten sind nur
  Quests mit Text, `ql`, `pv`/QuestieDB-Vorgänger oder Storyline-Eintrag.
- **Storylines bleiben getrennt:** Die Union-Find-Gruppe merkt sich ihren Storyline-Eintrag;
  zwei Gruppen mit **verschiedenen** Einträgen werden nie verbunden – weder über `ql`, Paarpunkte
  noch `pv`/QuestieDB. Nur Korrekturen (`merged`, `pins`) führen sie zusammen. Reihenfolge der
  Verbindungen: Storylines, `ql`, Paare nach Punkten absteigend (dann Schlüssel), Ketten nach
  questID; eine Quest ohne Eintrag zwischen zwei Storylines landet so deterministisch in einer.
- **Schlüssel:** `sl:<id>` (häufigster Storyline-Eintrag) > `ql:<id>` (häufigste Questreihe) >
  `t:<stärkster Begriff mit count ≥ 2>` > `q:<kleinste questID>`; eigene Stränge `u:<n>`.
  Name: `lore.names[key]` > für `sl` Titel der ersten erfassten Quest des Eintrags (Hauptpfad,
  dann Nebenquests), sonst englischer Name `n` > Questreihenname > Begriffsname > Questtitel >
  Titel des ersten Kapitels > „Unbenannter Strang“. Ein Strang braucht ≥ 2 Quests oder eine
  angeheftete.
- **Kapitelfolge:** zuerst Storyline-Gruppen (Hauptpfad nach Position, Nebenquests danach
  nach `t`/`s`/`d`), dann Questreihen in ihrer Reihenfolge – Gruppen jeweils nach erster
  Begegnung –, dann lose Quests nach `t`/`s`/`d`. `first`/`last` aus denselben Feldern (0 = ohne Datum, nachgetragen).
- **Korrekturen** in `ForeverFieldbookDB.lore` (Account, kein Datensatz, kein Export):
  `names[key]`, `pins[questID]=key`, `out[questID]=true`, `merged[key]=key` (Ketten aufgelöst,
  Schleifenschutz; keine Zusammenlegung in sich selbst), `ignore[termKey]=true`, `nextStory`.
  Vorrang vor den Regeln. „Alle Korrekturen zurücknehmen“ leert alles außer `nextStory`.
  Nach jeder Korrektur `DataChanged` und `Book:Refresh()`.
- **Kapitelmenü** (`LoreDetail.OpenChapterMenu`): Rechtsklick auf ein Kapitel, auf eine Zeile
  der Questliste (Tab Quests) und auf die Zeile der Gruppe „Handlungsstrang“ im Quest-Detail.
  Diese Gruppe gibt es immer: Strang (`story:<key>`), sonst „In keinem Strang“ (`lore:none`)
  oder „Aus allen Strängen genommen“ (`lore:out`, Klick = `Lore.Restore`).
- **Hintergrund (Bücher):** Erwähnungen in den Seitentexten (`Books.PageText`) der Bibliothek
  des aktiven Modus; Punktzahl = Summe der Gewichte der Strang-Begriffe, die das Buch nennt.
  Ab **2,5** (`BOOK_THRESHOLD`), höchstens 5 pro Strang, stärkste zuerst.
- **Register:** jeder Begriff, den ≥ 1 Questtext oder Buch nennt (auch ohne Gewicht), mit
  Quests, Büchern, `count` = beide zusammen; „Bündelt Stränge“ = Ja (Gewicht), Ignoriert oder
  „Nein, zu selten oder zu häufig“. Personen zeigen ihre vergebenen/angenommenen Quests.
- **Tab:** `lore`, Abschnitt Records, Reihenfolge 115. Filter `lore` (stories/register),
  `loreKind`, `loreSort` (name/size/recent; im Register size/recent = nach `count`),
  `loreGroup` (continent/zone/none, nur Stränge), `loreDate` (Basis `first`, „zuletzt“ =
  `last`). Ziel von `Book:Select("lore", target)`: Strangschlüssel oder `term:<key>`. Keine
  Neu-Zahl am Tab. Suche: Strangname, Questtitel, alle Questtextteile; Präfixe `zone:`
  (Karten der Quests), `mob:` (Personen-Begriffe, `g`/`e`), `item:` (Gegenstands-Begriffe).

---

## 5. Oberfläche und Befehle

- `/ff` und `/fieldbook`, ohne Groß-/Kleinschreibung: ohne Argument Fenster umschalten;
  `settings`, `target`, `errands`, `debug`, `timing`, `pause`, `note [text]`; jede Modul-ID
  öffnet ihren Tab (Aliasse `items`→`compendium`, `resources`→`gathering`,
  `professions`→`crafting`). Unbekannt → Usage-Text.
- Einzige Globals außer SavedVariables: `SLASH_FOREVERFIELDBOOK1/2`,
  `SlashCmdList.FOREVERFIELDBOOK`, `ForeverFieldbook_OnAddonCompartmentClick`.
- Fenster 980×630 bis 1400×900 (Mindesthöhe 630 seit dem Tab Überlieferung, damit alle Tabs
  passen), Position/Größe gespeichert; Verlauf „Zurück“ max. 50 Schritte,
  neu beim Öffnen.
- Fähigkeitenfenster: zeigt das Ziel, wenn es ein bekannter **Mob** des aktiven Modus ist
  (NPCs nie) und `showTargetInfo` an ist; bei `targetInfo.shown` (Standard `true`) bleibt es
  auch ohne Ziel offen und zeigt das Ziel dann unabhängig von `showTargetInfo`. Max. 6 Zeilen;
  Rechtsklick schließt das offen gehaltene Fenster (`shown = false`).
- Beide schwebenden Fenster: Kopfleiste mit rundem Symbol und goldenem Titel
  (`window:CreateHeader`, 30 px); im Fähigkeitenfenster das Porträt des Ziels, ohne Ziel das
  Zielsymbol und „Wähle eine erfasste Kreatur als Ziel.“. Zeilen sind Karten (`card` = Farbton):
  Besorgungen nach Bezugsart (Herstellen gold, Händler grau, Sammeln und erledigt grün, Beute
  rot, Rezept blau, unbekannt braun, Quest gelb, Gruppe orange), der Balken (`share`) = vorhanden /
  benötigt; Fähigkeiten nach Wirkung (Schaden, Heilung, Schwächung, Stärkung, Zauber).
- Besorgungsfenster, leer: „n offen“ neben dem Titel zählt alle unerledigten Besorgungen, auch
  nicht gelistete und eingeklappt. Drei Fälle: 0 ausgeblendet → nur Quests ohne Herstellung,
  Knopf „Alle Quests zeigen“ schaltet die Option `errandsAllQuests` an; Filter blendet aus →
  „Alle Besorgungen zeigen“ schaltet alle Filter an, auch `hidden`; nur Quests, die das Questlog
  nicht verfolgt → Hinweis ohne Knopf. Scrollleiste nur, wenn es etwas zu scrollen gibt.
- Besorgungsfenster: Standard sichtbar; im Kampf ausgeblendet (`hideInCombat`) bzw.
  durchklickbar (`clickThroughInCombat`).
- Unit-Tooltip: Abschnitt „Fieldbook“ nur bei `showKillTooltip`, nur im `GameTooltip`,
  höchstens einmal pro Neuaufbau. Item-Tooltip: max. 8 Rezepte.
- Klick auf eine Fundort-Zeile zeigt alle Orte der Gruppe und hebt den geklickten hervor;
  im Sammel-Tab (`LinkRows.Locations(spots, true)`) nur die Orte mit derselben Beschriftung
  (Quelle). „Auf Karte zeigen“ zeigt alle Quellen der Detailansicht.
- Übersicht, Ortsbereich (`Widgets.CreateCardDeck`): jeder Eintrag ist eine Karte im Farbton
  seiner Art (`edgeColor` = Pin-Farbe). Hauptspalte links: Kreaturen, Rohstoffe, Angeln, Dienste;
  Seitenspalte rechts (`side`, 31 %, 240–350 px): Quests, Seltene, Händler. Hat nur
  eine Spalte Gruppen, nimmt sie die ganze Breite. Karten je Zeile: Breite / (215 + 14 je
  Punkt größerer Schrift). Der Balken unten (`share`) = Wert / höchster Wert der Gruppe, nur
  bei Kreaturen (Kills), Rohstoffen (Funde) und Angelorten (Fänge). Kacheln unter 150 px
  haben ein kleineres Icon, „Zuletzt erfasst“ unter 170 px eine kleinere Schrift; Kacheln
  mit 0 sind ausgegraut.
- Alle Listen (`CreateScrollList`, `CreateLinkList`) und die Verknüpfungszeilen im
  Notizeditor: jede Zeile außer Gruppenköpfen ist eine Karte. Farbton
  (`Widgets.CardColor`), erste zutreffende Regel: `dimmed` grau, `card`, `unknown` Rahmenfarbe,
  `borderColor` (Seltenheit), `color` (Qualität/Klasse), Tab der Zeile
  (`Constants.kindColors[moduleID or kind]`), Orte in der Farbe der Dienste, sonst Rahmenfarbe.
  Zeilenhöhe 32 px, in den Tab-Listen 44 px, Gruppenköpfe 26 px (goldene Leiste mit
  Linie). Gewählte Karte: goldener Rand. Porträts sind rund, andere Icons eckig.
- Kopf aller Detailansichten (`Widgets.CreateDetailHead`): Name golden (Gegenstände in der Farbe
  der Qualität, Spieler in der Klassenfarbe) und bis zu drei Gruppen; leere Gruppen fehlen.
  Gruppe 1 und 2 nebeneinander, solange jede Spalte mindestens 170 px (+14 je Punkt größerer
  Schrift) hat, Gruppe 3 darunter; sonst alle untereinander. Lange Werte brechen um, der Kopf
  wächst mit. IDs nur bei `showIDs`.
  - Zone (`Widgets.ZoneFact`: Bestiarium, Angeln, Sammeln, Quests, Überlieferung) ist golden und
    klickbar: öffnet die Übersicht mit diesem Ort im Ortsmenü (`Book:Select("dashboard", name)`,
    `Reveal`), bei mehreren Zonen erst ein Menü. Ohne Aufzeichnungen dort zeigt die Übersicht den
    aktuellen Ort. „Zurück“ führt zum Eintrag zurück.
  - Bestiarium: Kreatur (Kills nur bei Mobs, Sichtungen nach `Bestiary.ShowsSightings`), Ertrag
    („Zusammen“ nur mit Geld und Beute), Verlauf (Daten, Zonen).
  - Kompendium: Gegenstand („Quelle: Unbekannt“ ohne Sammelquelle und ohne Liste mit
    Herkunft), Preise (billigster Händler; Auktionshaus nur bei `showAuctionPrices`), Verlauf.
  - Quests: Quest, Verlauf. Instanzen: Instanz, Besuche, Verlauf (mit Sperren).
  - Angeln und Sammeln: Ort, Fertigkeit, Verlauf. Begegnungen: Spieler, Begegnungen, Verlauf.
  - Rezepte: Rezept. Herstellung: Rezept, Fertigkeit, Verlauf. Sammlung: Gegenstand.
  - Bücher: Schriftstück, Verlauf. Überlieferung: Handlungsstrang bzw. Begriff, Verlauf (nur
    Stränge). Chronik: Ereignisse.
- Kopf von Detailansichten, Zielen, Hilfe, Textfenster und Dialogen: goldene Leiste mit Linie
  (`Theme.AddTitleBar`). Berufeleiste: Karten mit 24 px. „Zuletzt erfasst“ ist nach Art getönt.
  Die Optionsseiten im Einstellungsfenster des Spiels haben keine Karten.
- Flächen (`Theme.CreatePanel`) haben oben ein Licht (`sheen`, `edgeLights`); bei schwebenden
  Fenstern folgt es Deckkraft und Rahmen (`Theme.SetPanelLight`).
- Sammel-Tab, Detailansicht: Gruppe „Rohstoffe: n“ mit einer Zeile je Gegenstand (Funde aller
  Quellen, meiste zuerst), darunter eingerückt die Quellen mit Fertigkeit und Chance;
  gehäutete, bekannte Kreaturen öffnen das Bestiarium. Quellen ohne Gegenstand stehen am Ende.
  Liste: zweite Zeile = Zone (nicht bei Gruppierung nach Zone) und Gegenstände. Gruppierung
  „Rohstoff“ (`gatheringGroup = "resource"`, Standard bleibt `zone`): ein Ort steht unter jedem
  seiner Gegenstände mit dessen Funden; trifft die Suche Gegenstände, nur unter diesen.
- Rohstoff-Karten der Übersicht: eine je Gegenstand (häufigster Fund der Quelle, je Beruf), Name
  = Gegenstand, zweite Zeile „n Funde · Quelle“ bzw. „n Funde · m Quellen“ (Namen im
  Tooltip). Ohne bekannten Gegenstandsnamen steht die Quelle als Name.
- Rohstoff-Karte der Übersicht mit genau einer Quelle (bei mehreren: Ort der ergiebigsten
  Quelle, ungefiltert): Ziel `Gathering.SourceTarget(placeKey, sourceKey)` =
  `"<placeKey>#<sourceKey>"` (Ort mit den meisten Funden dieser Quelle in der Zone). Der
  Sammel-Tab zerlegt es per `Gathering.ParseTarget` und zeigt nur Gruppe, Fundorte und
  Kartenpins dieser Quelle (Fakten bleiben die des Ortes). Unbekannte Quelle → ungefiltert.
  Der Filter gilt nur für diesen Aufruf: Jedes Öffnen des Reiters (`Book` ruft `view:Opened()`
  vor dem Refresh; Tab-Klick, `/ff resources`, Ziel ohne Quelle, **Zurück**) und ein Klick auf
  den Ort in der Liste heben ihn auf. Datenänderungen und `Book:Resume` behalten ihn.
- Kartenpins nur auf der Zonenkarte; Karte im Kampf nicht zu öffnen. Wegpunkte über TomTom,
  wenn `useTomTom` an und TomTom geladen ist, sonst Client-Pin (sofern die Karte ihn erlaubt).
- Shift-Klick auf Listenzeilen mit Gegenstand/Zauber/Quest oder großes Icon → Link in den Chat
  (öffnet die Eingabe); bei fokussierter Notiz in die Notiz. Noch nicht geladene Daten werden
  angefordert, der zweite Klick verlinkt.
- Gegenstandszeilen (`LinkRows.Item`, `LinkRows.Collection` für Items/Spielzeug, Kompendium-
  und Sammlungsliste): Name in der Farbe der Seltenheit; nie erhaltene Items nehmen die
  Seltenheit vom Client (`C_Item.GetItemInfo`), bis sie geladen ist bleibt der Name grau.
  Eine eigene Farbe geht vor dem Grau von `unknown`; Icon bleibt bei `unknown`/`fadedIcon`
  grau. Kann der Charakter das Item nicht nutzen, wird das Icon rot getönt
  (`SetVertexColor(1, 0.1, 0.1)`): `Compat.ItemUnusable` sucht in
  `C_TooltipInfo.GetItemByID` ab Zeile 2 einen linken oder rechten Text in Rot
  (`r > 0.99`, `g`/`b < 0.2`, also auch zu niedrige Stufe). Gelesen erst beim Anzeigen der
  Zeile; `Items.IsUnusable` merkt sich das Ergebnis bis `PLAYER_LEVEL_UP` oder
  `SKILL_LINES_CHANGED`, ungeladene Items (Ergebnis nil) nicht. Ohne `C_TooltipInfo` kein Rot.
- Sprache wird nur bei `ADDON_LOADED` gelesen; Änderung erfordert `/reload`. Erkannte
  Client-Texte (Flucht-Emote, Anrede, Zaubereffekte) nur in der Client-Sprache.

---

## 6. Zeiten (Verzögerungen und Debounces)

| Wert | Zweck | Datei |
| --- | --- | --- |
| 0,2 s | Chat-Bündelung `announce` | `Core/Announce.lua` |
| 1 s | `bestiary-changed` → `DataChanged` | `Services/Bestiary.lua` |
| 1 s | offenes Fieldbook neu aufbauen | `UI/Book.lua` |
| 1 s | Ziele prüfen | `Services/Goals.lua` |
| 1 s | Quest-Log-Scan `quest-items` | `Services/QuestItems.lua` |
| 1 s | übergebene Questgegenstände nach Annahme | `Services/QuestItems.lua` |
| 0,2 s / 5 s | Questabschluss / erzwungen | `Services/Quests.lua` |
| 600 s | max. Alter eines Questangebots | `Services/Quests.lua` |
| 1,5 s | Besorgungen nach Quest-Annahme | `Services/Errands.lua` |
| 1 s | Verkaufspreis-Neuversuch | `Services/Loot.lua` |
| 2 s | Geld nach `LOOT_CLOSED` noch zuordnen | `Services/Loot.lua` |
| 15 s | Objektname aus Tooltip / Sammelzauber gültig | `Loot.lua`, `Gathering.lua` |
| 0,2 s | Händler-Neuversuch, Post-Neuversuch, Gildenbank-Scan | `Vendor.lua`, `Mail.lua`, `Inventory.lua` |
| 0,5 s | Inventar-Meldung | `Services/Inventory.lua` |
| 2 s / 5 s | Herstellung ohne Ergebnis / Skill-Up-Fenster | `Services/Crafting.lua` |
| 0,5 s | Herstellung → `DataChanged` | `Services/Crafting.lua` |
| 0,3 s | Rezept-Itemdaten → `DataChanged` | `Services/Recipes.lua` |
| 0,2 s | Lehrerliste lesen | `Services/Recipes.lua` |
| 1 s | Schadensmesser lesen (außerhalb des Kampfes) | `Services/Abilities.lua` |
| 1,5 s / 1,6 s | Todesrückblick Fähigkeiten / Chronik | `Abilities.lua`, `Chronicle.lua` |
| 0,5 s | neuer Flugpunkt | `Services/Chronicle.lua` |
| 1 s | Gruppen-Scan | `Services/Encounters.lua` |
| 600 s | Buff-Sperre je Richtung/Spieler/Zauber | `Services/Encounters.lua` |
| 900 s | Wiedereintritt in Instanzlauf | `Services/Instances.lua` |
| 120 s | Abgabe → Annahme gilt als Kette (`pv`) | `Services/QuestLines.lua` |
| 15 s / 1 s / 10 s / 2 s | Nachtrag erledigter Quests: Start nach Login / Takt / Kampfpause / `DataChanged` | `Services/QuestLines.lua` |
| 1 s | Vorlesen-Knopf prüft den Zustand | `UI/Widgets/SpeakButton.lua` |
| 300 s / 60 s / 5 s / 3 s | Boss-Würfeln / Boss-Persönliche Beute / Boss-Tod / Ruhezeit nach Fenstern | `Services/Instances.lua` |
| 60 s | Instanz-Sperren höchstens so oft anfragen | `Services/Instances.lua` |
| 3 s | Gegenstand benutzt → Text geöffnet | `Services/BookOrigins.lua` |
| 0,1 s / 3 s | Umblättern Takt / Timeout | `Services/Books.lua` |
| 600 s / 300 s | Seltene Kreatur erneut melden / gleiche Erscheinung | `Services/Bestiary.lua` |

## 7. Grenzen

| Grenze | Wert |
| --- | --- |
| Gezählte Sichtungs-GUIDs pro Sitzung | 5000, dann geleert |
| Gemerkte Leichname + Leichnam/Gegenstand-Paare pro Sitzung | 2000, dann beide geleert |
| Sichtungszeiten seltener Kreaturen | 5 |
| Orte pro Karte und Datensatz | 30, Zusammenfassungsradius 3 % |
| Instanzläufe pro Instanz | 30 |
| Chronik-Ereignisse pro Scope | 2000 |
| Rezepte pro Berufsfenster / Lehrerliste | 2000 |
| Buchseiten | 255 |
| Nachtrag erledigter Quests je Takt | 20 |
| Zurück-Verlauf | 50 |
| Rezepte im Item-Tooltip | 8 |
| Zeilen im Fähigkeitenfenster | 6 |
| Übersicht | Quests 6, Kreaturen 12, Händler 6, Ressourcen 9, Angelorte 6, Seltene 6, Dienste unbegrenzt |
| Rekursionstiefe Besorgungsbaum | 6 |
| Beteiligte eines Strangs / Hintergrundbücher | 12 / 5 |
| Detail-Linkliste der Überlieferung über dem Pergament | 170 px |

---

## 8. Erwartet – kein Fehler

- Kills ohne `PARTY_KILL` (fremde Kills) zählen erst, wenn man die Leiche lootet.
- Eine Leiche zählt nach einem Reload erneut, wenn sie wieder gelootet wird (Sitzungsgedächtnis).
- In Instanzen steigt `f` eines Gegenstands erst, wenn er in Taschen oder Ausrüstung ankommt –
  und nur mit Kategorie `instances`.
- Händler-, Post-, Inventar- und Bankgegenstände haben `f = 0` und kein `l`.
- Abgaben ohne Belohnungsfenster erhöhen `turnins` nicht (Debug „Ignored“); der Status ist
  trotzdem `done`, wenn der Client die Quest als erledigt markiert.
- „New creature“ erscheint auch für einen Mob, der bisher nur aus Kill oder Loot bekannt war,
  bei seiner ersten Sichtung.
- Mobs aus Schadensmesser oder Bossende haben `sightings = 0`; ihre Sichtungen werden nicht
  angezeigt.
- Keine Orte in Dungeons; keine Pins auf Kontinent- und Weltkarte.
- Kontrolleffekte ohne Zaubernamen; fehlender Schaden ohne aktivierten Schadensmesser.
- Gruppen über Layer-Addons zählen nie.
- Kürschnern zählt als Beute des Mobs (`loot`, Dropchance) und kann den Kill der Leiche
  zählen, falls sie noch nicht gezählt war – zusätzlich zum Sammelvorgang. **Gewollt.**
- `GET_ITEM_INFO_RECEIVED` löst in `Recipes` nach 0,3 s immer `DataChanged` aus, auch ohne
  ergänzten Eintrag. Grund: Rezeptansichten und der Namensindex (`Recipes.ForName` nutzt
  über `Items.Name` auch Client-Namen) zeigen bzw. enthalten Namen erst, wenn der Client die
  Gegenstände geladen hat; außerdem werden Rezepte, die nur über ihren Rezeptgegenstand oder
  ein Questziel bekannt sind, dabei vervollständigt.
- Begleiter von Spielern (`Pet-`-GUID) erscheinen nicht im Bestiarium und ändern keinen
  Eintrag; ein früher unter dem Pet-Namen gespeicherter `name` bleibt, bis die echte
  Kreatur gesichtet wird.
- Verlernte Rezepte bleiben mit `recipesKnown[id] = false` gespeichert und werden nicht als
  gelernt angezeigt.
- Nachgetragene erledigte Quests (`h = true`) haben kein Datum: keine Chronik-Einträge, kein
  Datumsfilter-Treffer, keine Neu-Zahl. Nach einem Reset der Quests trägt der nächste Login sie
  erneut nach.
- Questtexte nennen die Rasse und Klasse des Charakters, der sie erfasst hat (nur der Name
  wird ersetzt).
- Eine Quest ohne Questreihe und ohne Kette zeigt keine Gruppe „Questreihe“.
- Nachgetragene Quests ohne Text bündeln nur über `ql`/`pv`; lose bleiben sie außerhalb aller
  Stränge, bis man sie per Rechtsklick verschiebt.
- Ein Strangschlüssel `t:…` kann wechseln, wenn ein anderer Begriff stärker wird; ein
  ausgewählter Strang verschwindet dann aus der Auswahl. Umbenennungen hängen am Schlüssel.
- Mit wenigen Questtexten (N klein) haben Begriffe, die alle Texte nennen, Gewicht 0 und
  bündeln nichts.

## 9. Auffälligkeiten im Code (Absicht ungeklärt – bei Funden zuerst hier prüfen)

- **Reihenfolge beim Vorlesen mehrerer Geschichten** (`SpokenStories.Play`): Die
  Rückwärts-Einreihung nimmt an, dass Spoken jede Geschichte direkt hinter die sprechende Zeile
  stellt (`PlayStory` → `source:PlayNow`). Im Spiel noch nicht bestätigt; kommt die Reihenfolge
  verkehrt heraus, ist diese Annahme falsch.
- **Laufzeit der Überlieferung:** Neuberechnung nach jedem `DataChanged`, sobald ein
  Quest-, Kreaturen- oder Buch-Detail oder der Tab sie braucht. Bei großen Datenbeständen
  ungemessen; `/ff timing` zeigt die Dauer. Bei spürbaren Rucklern Aufbau aufteilen.
- **Questreihen auf WoW Forever:** Ob `C_QuestLine.GetQuestLineInfo` für alte Inhalte Daten
  liefert, ist ungeprüft. Ohne Daten tragen die mitgelieferten Storylines, abgeleitete Ketten
  (`pv`) und – falls installiert – QuestieDB. Die Client-Tabelle QuestLineXQuest von Build
  1.60.1.71542 kennt nur 3 neue Reihen (22 Quests); `Data/QuestLines.lua` wird deshalb nicht
  mitgeliefert. Bei einem neuen Build erneut exportieren und prüfen.
- **Umbenennungen nach dem Update:** Stränge, deren Schlüssel durch die Storylines von `ql:`/`t:`
  zu `sl:` wechselt, verlieren eine frühere Umbenennung (`lore.names` hängt am Schlüssel).

## 10. Bekannte Abweichungen Doku ↔ Code

Derzeit keine.

---

## 11. Vorgehen bei einer Abweichung

1. Gate prüfen (Pause, Kategorie, Option) – Abschnitt 1.2.
2. Geheime Werte ausschließen – Debug-Meldungen zeigen `secret` bzw. fehlen.
3. Verzögerung abwarten (Abschnitt 6), bevor die Daten geprüft werden.
4. Den richtigen Scope lesen: Account- und Charakter-Scope müssen beide geschrieben sein;
   die Ansicht zeigt nur den aktiven.
5. Sitzungsgedächtnis bedenken (Leichname, GUIDs, Buff-Sperren, Rare-Meldungen gelten pro
   Sitzung).
6. Abschnitte 8–10 prüfen. Erst danach als Fehler melden.
