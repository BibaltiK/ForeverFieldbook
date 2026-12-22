"""Write the stored quest texts of the load-on-demand addons ForeverFieldbook_QuestTexts_*.

Usage: build_questtexts.py <QuestieDB foreverQuestDB.lua> [--output DIR] [--vmangos mangos.sqlite]
    [--azerothcore DIR] [--spoken ADDONS] [--untranslated FILE] [--untranslated-german FILE]

The quests are those QuestieDB (data/Forever/foreverQuestDB.lua, also in wow-forever-kb) lists for
WoW Forever; nothing else of QuestieDB is read. Each source is laid over the ones before it, part
by part, from the least to the most trusted:

1. --azerothcore: the db_world SQL dumps of AzerothCore (quest_template, quest_request_items,
   quest_offer_reward and their _locale tables).
2. --vmangos: the mangos.sqlite of vmangos (WoW 1.12) that wow-forever-kb downloads, with German
   from locales_quest.
3. --spoken (an AddOns folder with Spoken): Spoken's texts recorded in WoW Forever. English comes
   from Spoken_Quests and the parts only its English packs hold, German from the German packs.
   Spoken's "adventurer"/"Abenteurer" goes back to the game's tokens where that is certain, and the
   formal "Sie" is never taken. WoW Forever's own quests above QuestieDB's highest id are added.

Recorders' names standing for the player become $N. A part still missing in one language is
translated from the other: translations_deDE.json ({English: German}) and translations_enUS.json
({German: English}) next to this script; --untranslated and --untranslated-german write the texts
still without translation. Everything is read from local files, so the build needs no network.
"""

import argparse
import datetime
import json
import os
import re
import sqlite3
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DEFAULT_OUTPUT = os.path.join(ROOT, "Packages")
TRANSLATIONS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "translations_deDE.json")
TRANSLATIONS_ENGLISH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "translations_enUS.json")
TOKEN = re.compile(r"\$[A-Za-z]")
LOCALES = ("enUS", "deDE")
PARTS = ("d", "o", "p", "r")
EVENT = "ForeverFieldbook.QuestTextFallback"

# Tables of AzerothCore and the columns that hold each part, English and German.
TABLES = (
    ("quest_template", {"d": "QuestDescription", "o": "LogDescription"}, "quest_template_locale", {"d": "Details", "o": "Objectives"}),
    ("quest_request_items", {"p": "CompletionText"}, "quest_request_items_locale", {"p": "CompletionText"}),
    ("quest_offer_reward", {"r": "RewardText"}, "quest_offer_reward_locale", {"r": "RewardText"}),
)

# vmangos (https://github.com/vmangos/core, GPL-2.0), WoW 1.12, as the SQLite snapshot that
# wow-forever-kb (https://github.com/gBlaku/wow-forever-kb) downloads: one row per quest and patch,
# German in locales_quest (loc3).
VMANGOS_COLUMNS = {"d": "Details", "o": "Objectives", "p": "RequestItemsText", "r": "OfferRewardText"}

# The player's name, class and race in angle brackets or guillemets, English or German.
ANGLE_TOKEN = re.compile(r"[<‹](name|class|klasse|race|rasse)[>›]", re.IGNORECASE)
ANGLE_TOKENS = {"name": "$N", "class": "$C", "klasse": "$C", "race": "$R", "rasse": "$R"}

# Spoken's quest packs, English without a suffix and German with _deDE: the words each line was
# voiced from, by "<questID>-<moment>".
SPOKEN_PACKS = {
    "enUS": re.compile(r"^SpokenQuestsAudio[A-Za-z]+$"),
    "deDE": re.compile(r"^SpokenQuestsAudio[A-Za-z]+_deDE$"),
}
SPOKEN_FILES = ("text_table.lua", "line_text_table.lua")
SPOKEN_LINE = re.compile(
    r'^\s*\["(\d+)-(accept|progress|complete)(-[^"]*)?"\] = "((?:[^"\\]|\\.)*)",?$', re.MULTILINE
)
SPOKEN_PARTS = {"accept": "d", "progress": "p", "complete": "r"}
# Spoken's English quest texts (Spoken_Quests/Data/QuestText.lua): one block per quest.
SPOKEN_ENGLISH = os.path.join("Spoken_Quests", "Data", "QuestText.lua")
SPOKEN_QUEST = re.compile(r"^\t\[(\d+)\] = \{\n(.*?)^\t\},?$", re.MULTILINE | re.DOTALL)
SPOKEN_FIELD = re.compile(r'^\t\t(accept|progress|complete) = "((?:[^"\\]|\\.)*)",?$', re.MULTILINE)
# The characters whose quests Spoken recorded: their names stand where the game writes $N.
SPOKEN_RECORDERS = re.compile(
    r"\b(?:Abyssmal|Baekun|Busch|Eraina|Gort|Ingmmar|Naanariel|Orangequake|Raton|Rhett|Samelyn|Saixgone|Shamfor|Theinn|Ukko|Venator)\b"
)
# The same names without "Busch", a German word, and Gort, an NPC: for Spoken's German and for the
# databases, where some also slipped in (AzerothCore's German for quest 8470, vmangos' 8550, 8589).
GERMAN_RECORDERS = re.compile(
    r"\b(?:Abyssmal|Baekun|Eraina|Ingmmar|Naanariel|Orangequake|Raton|Rhett|Samelyn|Saixgone|Shamfor|Theinn|Ukko|Venator)\b"
)
# Spoken speaks "Abenteurer" (English packs: "adventurer") where the game writes the player's name,
# class or race.
SPOKEN_PLAYER = re.compile(r"\bAbenteurer(?:in)?\b")
ENGLISH_PLAYER = re.compile(r"\b[Aa]dventurer\b")
PLAYER_TOKEN = re.compile(r"\$[NnCcRr]")
# The formal address ("Sie", "Ihnen") inside a sentence; the quests say "Ihr" and "Euch".
FORMAL = re.compile(r"\bIhnen\b|[a-zäöüß,]\s+Sie\b")

# Gendered words written without their "G" ($Sire:Madame;) or without the closing ";".
GENDER_WITHOUT_G = re.compile(r"\$(?![GgNnCcRrBb])([A-ZÄÖÜ][a-zäöüß]+:[A-Za-zÄÖÜäöüß]+;)")
GENDER_WITHOUT_END = re.compile(r"(\$[Gg][^:;$\n]+:[A-Za-zÄÖÜäöüß]+)(?![A-Za-zÄÖÜäöüß;])")
# Gendered words with blanks around them ("$g sir : ma'am;").
GENDER_SPACED = re.compile(r"\$([Gg])[ \t]*([^:;$\n]+?)[ \t]*:[ \t]*([^:;$\n]+?)[ \t]*;")
# Text the game's own data holds back for later ("temp text 02 - description"), and the marks of
# quests not in use ("<UNUSED> Glyphic Rune", "...<NYI>"), and a bare "null".
PLACEHOLDER = re.compile(r"^temp text\b|^null$|\$tpunk;|\b(?:of|von) em\.$|<(?:nyi|txt|unused|unbenutzt|test)>", re.IGNORECASE)

# Words of four letters or more, to tell whether two texts of one language tell the same.
WORD = re.compile(r"[a-zäöüß']{4,}")
SAME_VERSION = 0.4

QUESTIE_QUEST = re.compile(r"^\[(\d+)\] = \{", re.MULTILINE)
COLUMN = re.compile(r"^\s*`([A-Za-z0-9_]+)`", re.MULTILINE)


# QuestieDB --------------------------------------------------------------------


def questie_quest_ids(text):
    """The quest ids of QuestieDB's quest table (one `[id] = {` per line)."""
    return {int(match) for match in QUESTIE_QUEST.findall(text)}


# AzerothCore ------------------------------------------------------------------

SQL_ESCAPES = {"n": "\n", "r": "\r", "t": "\t", "0": "\0", "Z": "\x1a"}


def sql_columns(text):
    """Column names of the first CREATE TABLE of a MySQL dump, in order."""
    start = text.index("CREATE TABLE")
    end = text.index("\n)", start)
    return COLUMN.findall(text[start:end])


def sql_rows(text):
    """The rows of every `INSERT ... VALUES (...),(...);` of a MySQL dump as lists."""
    position = 0
    length = len(text)
    while True:
        start = text.find("INSERT INTO", position)
        if start < 0:
            return
        position = text.index("VALUES", start) + len("VALUES")
        while position < length:
            char = text[position]
            if char == ";":
                position += 1
                break
            if char != "(":
                position += 1
                continue
            row, position = sql_row(text, position + 1)
            yield row


def sql_row(text, position):
    row = []
    while True:
        char = text[position]
        if char == ")":
            return row, position + 1
        if char in ", \n\t":
            position += 1
        elif char == "'":
            value, position = sql_string(text, position + 1)
            row.append(value)
        else:
            end = position
            while text[end] not in ",)":
                end += 1
            word = text[position:end].strip()
            if word.upper() == "NULL":
                row.append(None)
            else:
                row.append(float(word) if "." in word else int(word))
            position = end


def sql_string(text, position):
    out = []
    while True:
        char = text[position]
        if char == "\\":
            escaped = text[position + 1]
            out.append(SQL_ESCAPES.get(escaped, escaped))
            position += 2
        elif char == "'":
            if text[position + 1 : position + 2] == "'":
                out.append("'")
                position += 2
            else:
                return "".join(out), position + 1
        else:
            out.append(char)
            position += 1


def read_table(text, parts, locale=None):
    """{questID: {part: text}} of one dump; `parts` maps a part to its column. A _locale table
    keeps only the rows of `locale`."""
    columns = sql_columns(text)
    index = {part: columns.index(column) for part, column in parts.items()}
    locale_index = columns.index("locale") if locale else None
    result = {}
    for row in sql_rows(text):
        if locale and row[locale_index] != locale:
            continue
        entry = result.setdefault(row[0], {})
        for part, at in index.items():
            entry[part] = row[at]
    return result


def read_azerothcore(folder):
    """Every part by locale and quest id."""
    texts = {locale: {} for locale in LOCALES}

    def load(name):
        with open(os.path.join(folder, name + ".sql"), encoding="utf-8") as handle:
            return handle.read()

    for english, english_parts, german, german_parts in TABLES:
        for locale, rows in (
            ("enUS", read_table(load(english), english_parts)),
            ("deDE", read_table(load(german), german_parts, "deDE")),
        ):
            for quest_id, parts in rows.items():
                texts[locale].setdefault(quest_id, {}).update(parts)
    return texts


# Building ---------------------------------------------------------------------


def clean(text):
    """Text with plain line breaks and without trailing blanks, or None when nothing is left.
    Some texts write the player's name, class or race as <name>, ‹class›, <Rasse> ...; they become
    the game's tokens."""
    if not isinstance(text, str):
        return None
    text = text.replace("\r\n", "\n").replace("\r", "\n")
    text = ANGLE_TOKEN.sub(lambda match: ANGLE_TOKENS[match.group(1).lower()], text)
    text = "\n".join(line.rstrip() for line in text.split("\n"))
    text = re.sub(r"\n{3,}", "\n\n", text).strip()
    text = GENDER_WITHOUT_END.sub(r"\1;", GENDER_WITHOUT_G.sub(r"$G\1", text))
    text = GENDER_SPACED.sub(r"$\1\2:\3;", text)
    if PLACEHOLDER.search(text):
        return None
    return text or None


def lay_over(texts, other):
    """Puts the parts of `other` ({locale: {questID: parts}}) over those of `texts`, part by part."""
    for locale in LOCALES:
        for quest_id, parts in other[locale].items():
            texts[locale].setdefault(quest_id, {}).update(parts)
    return texts


def select(texts, quest_ids):
    """The cleaned parts of the quests of `quest_ids`, by locale; quests without text are left out."""
    result = {locale: {} for locale in LOCALES}
    for locale in LOCALES:
        for quest_id in quest_ids:
            raw = texts[locale].get(quest_id, {})
            parts = {part: clean(raw.get(part)) for part in PARTS}
            parts = {part: value and GERMAN_RECORDERS.sub("$N", value) for part, value in parts.items()}
            parts = {part: value for part, value in parts.items() if value}
            if parts:
                result[locale][quest_id] = parts
    return result


# vmangos -----------------------------------------------------------------------


def read_vmangos(path):
    """The quest texts of vmangos' SQLite database `path`, by locale: {questID: {part: text}}. A
    quest with rows for several patches keeps the latest."""
    texts = {locale: {} for locale in LOCALES}
    with sqlite3.connect(path) as database:
        english = ", ".join(VMANGOS_COLUMNS.values())
        for row in database.execute("SELECT entry, %s FROM quest_template ORDER BY patch" % english):
            texts["enUS"][row[0]] = {part: text for part, text in zip(VMANGOS_COLUMNS, row[1:]) if text}
        german = ", ".join(column + "_loc3" for column in VMANGOS_COLUMNS.values())
        for row in database.execute("SELECT entry, %s FROM locales_quest" % german):
            texts["deDE"][row[0]] = {part: text for part, text in zip(VMANGOS_COLUMNS, row[1:]) if text}
    return texts


# Spoken ------------------------------------------------------------------------


def spoken_unescape(text):
    return re.sub(r"\\(.)", lambda match: {"n": "\n", "t": "\t"}.get(match.group(1), match.group(1)), text)


def read_spoken(folder, locale="deDE"):
    """The words of Spoken's quest packs of `locale` in the AddOns folder `folder`:
    {(questID, part): text}. A line of one speaker ("<id>-<moment>-<race>-<sex>-<style>") counts
    where the quest has no line for all; the first pack in name order and the first speaker win.
    The names of the characters Spoken recorded with become $N."""
    recorders = GERMAN_RECORDERS if locale == "deDE" else SPOKEN_RECORDERS
    words, voiced = {}, {}
    for pack in sorted(os.listdir(folder)):
        if not SPOKEN_PACKS[locale].match(pack):
            continue
        for name in SPOKEN_FILES:
            path = os.path.join(folder, pack, "generated", name)
            if not os.path.exists(path):
                continue
            with open(path, encoding="utf-8") as handle:
                for quest_id, moment, speaker, text in SPOKEN_LINE.findall(handle.read()):
                    target = voiced if speaker else words
                    target.setdefault(
                        (int(quest_id), SPOKEN_PARTS[moment]), recorders.sub("$N", spoken_unescape(text))
                    )
    for key, text in voiced.items():
        words.setdefault(key, text)
    return words


def read_spoken_english(folder):
    """Spoken's English quest texts in the AddOns folder `folder`: {questID: {part: text}}, or {}
    without Spoken_Quests."""
    path = os.path.join(folder, SPOKEN_ENGLISH)
    if not os.path.exists(path):
        return {}
    with open(path, encoding="utf-8") as handle:
        text = handle.read()
    quests = {}
    for quest_id, body in SPOKEN_QUEST.findall(text):
        parts = {
            SPOKEN_PARTS[moment]: clean(SPOKEN_RECORDERS.sub("$N", spoken_unescape(value)))
            for moment, value in SPOKEN_FIELD.findall(body)
        }
        parts = {part: value for part, value in parts.items() if value}
        if parts:
            quests[int(quest_id)] = parts
    return quests


def from_spoken(english, spoken, keep=False, player=SPOKEN_PLAYER):
    """Spoken's German words as a quest text: its "Abenteurer" back to the English text's tokens, in
    order, and the spacing of the narration undone; without such tokens "Abenteurer" is the word
    itself. None where that is not certain (a $G token, an English "adventurer" beside the tokens,
    a different count) or where the words address the player formally. With `keep`, Spoken's
    words as they are, "Abenteurer" included, unless they address the player formally. `player`
    is Spoken's word for the player (ENGLISH_PLAYER for its English packs)."""
    if keep:
        return None if FORMAL.search(spoken) else narration_undone(spoken)
    if re.search(r"\$[Gg]", english) or FORMAL.search(spoken):
        return None
    player_tokens = PLAYER_TOKEN.findall(english)
    if PLAYER_TOKEN.search(spoken):
        # A recorded name became $N: certain only where it is the English text's only token.
        same = tokens(spoken) == tokens(english) and not player.search(spoken)
        return narration_undone(spoken) if same else None
    if player_tokens and (
        ENGLISH_PLAYER.search(english) or len(player.findall(spoken)) != len(player_tokens)
    ):
        return None
    text = spoken
    if player_tokens:
        queue = iter(player_tokens)
        text = player.sub(lambda match: next(queue), text)
    return narration_undone(text)


def narration_undone(text):
    """Spoken's words with the line breaks and ellipses of a quest text again."""
    text = re.sub(r"[ \t]*\n[ \t]*", "\n", text.replace("\r", ""))
    text = re.sub(r"\n{3,}", "\n\n", text.replace(". . .", "...")).strip()
    return text or None


def similar(one, other):
    """How many of their words two texts of one language share, from 0 to 1."""
    ours, theirs = set(WORD.findall(one.lower())), set(WORD.findall(other.lower()))
    return len(ours & theirs) / max(1, len(ours | theirs))


def add_voiced_english(english, voiced, core):
    """Adds to Spoken's English quest texts `english` the parts only its English packs `voiced`
    hold. The packs speak "adventurer" or "traveler" for the player's name, class and race, so where
    `core` (the English of the databases) tells the same part, that stays. Otherwise the
    "adventurer" of a part goes back to the tokens of `core`'s part where that is certain (see
    from_spoken), else it stays as Spoken says it."""
    for (quest_id, part), words in voiced.items():
        if part in english.get(quest_id, {}):
            continue
        reference = core.get(quest_id, {}).get(part, "")
        if reference and similar(reference, words) >= SAME_VERSION:
            continue
        text = from_spoken(reference, words, player=ENGLISH_PLAYER) or from_spoken("", words, keep=True)
        text = clean(text)
        if text:
            english.setdefault(quest_id, {})[part] = text
    return english


def prefer_spoken(texts, english, german, quest_ids, own_above=None):
    """Lays Spoken's texts, recorded in WoW Forever, over AzerothCore's, which hold a later version of
    some quests. The quests are those of `quest_ids` and WoW Forever's own that Spoken has in English
    above `own_above` (by default the highest of `quest_ids`). English: Spoken's part, else AzerothCore's (the objective always).
    German: Spoken's words where they suit the English part (see from_spoken); else AzerothCore's
    where it tells the same, with the game's tokens; else Spoken's as it words them, "Abenteurer"
    included; else AzerothCore's. Where Spoken's English tells another version than AzerothCore's
    while both German texts tell the same, Spoken's English is wrong and AzerothCore's stays. A part
    Spoken has only in German is kept as Spoken words it. Returns the number of WoW Forever's own
    quests added."""
    above = max(quest_ids) if own_above is None else own_above
    added = 0
    for quest_id in sorted(set(quest_ids) | {quest_id for quest_id in english if quest_id > above}):
        core_english = texts["enUS"].get(quest_id, {})
        core_german = texts["deDE"].get(quest_id, {})
        ours = dict(core_english)
        for part, text in english.get(quest_id, {}).items():
            words = german.get((quest_id, part))
            wrong = (
                part in core_english
                and part in core_german
                and words
                and similar(core_english[part], text) < SAME_VERSION
                and similar(core_german[part], words) >= SAME_VERSION
            )
            if not wrong:
                ours[part] = text
        if not ours:
            continue
        if quest_id > above and quest_id not in texts["enUS"] and quest_id not in quest_ids:
            added += 1
        theirs = dict(core_german)
        for part in SPOKEN_PARTS.values():
            words = german.get((quest_id, part))
            if not words:
                continue
            if part not in ours:
                text = from_spoken("", words, keep=True)
            else:
                text = from_spoken(ours[part], words)
                if not text and part in core_german and similar(core_german[part], words) >= SAME_VERSION:
                    text = core_german[part]
                text = text or from_spoken(ours[part], words, keep=True)
            if text:
                theirs[part] = text
        texts["enUS"][quest_id] = ours
        if theirs:
            texts["deDE"][quest_id] = theirs
    return added


def tokens(text):
    """The game's tokens of a text ($N, $C, $B ...), case and order ignored."""
    return sorted(token.upper() for token in TOKEN.findall(text))


def loose(text):
    """A text as translations are looked up: blanks and the case of tokens do not count."""
    return re.sub(r"\s+", " ", re.sub(r"\$[A-Za-z]", lambda match: match.group(0).upper(), text)).strip()


def translate(texts, translations, source="enUS", target="deDE"):
    """Fills the parts of `target` still missing with the translation of the part of `source`,
    looked up without regard to blanks (see loose). Returns the texts of `source` still
    untranslated. A translation that drops or adds a token is an error."""
    translations = dict(translations)
    translations.update({loose(original): translation for original, translation in translations.items()})
    missing = []
    for quest_id in sorted(texts[source]):
        ours = texts[target].get(quest_id, {})
        for part, original in texts[source][quest_id].items():
            if part in ours:
                continue
            translation = translations.get(original, translations.get(loose(original)))
            if translation is None:
                missing.append(original)
                continue
            if tokens(translation) != tokens(original):
                raise ValueError("tokens differ in the translation of quest %d %s" % (quest_id, part))
            ours[part] = translation
        if ours:
            texts[target][quest_id] = ours
    return missing


def lua_string(value):
    value = value.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
    return '"' + re.sub(r"[\x00-\x08\x0b-\x1f\x7f]", "", value) + '"'


# The sources a build names in the header of its files, in the order they win.
SOURCE_NOTES = {
    "spoken": "Spoken's texts recorded in WoW Forever (https://spoken.quest), and WoW Forever's own quests",
    "vmangos": "vmangos (https://github.com/vmangos/core, GPL-2.0), via wow-forever-kb",
    "azerothcore": "AzerothCore (https://github.com/azerothcore/azerothcore-wotlk, GPL-2.0)",
}


def render(locale, texts, date, sources=()):
    lines = [
        "-- Generated by tools/questtexts/build_questtexts.py - do not edit by hand.",
        "-- Quest texts (%s) of WoW Forever for quests whose window the player has not opened yet;" % locale,
        "-- built %s. The quest texts are (c) Blizzard Entertainment." % date,
    ]
    ordered = [name for name in SOURCE_NOTES if name in sources]
    lines += ["-- %s %s." % ("From" if index == 0 else "Then", SOURCE_NOTES[name]) for index, name in enumerate(ordered)]
    lines.append("-- Parts still missing are translated for the Fieldbook from the other language.")
    lines += ["-- [questID] = { d = description, o = objective, p = progress, r = completion }", "local texts = {}"]
    for quest_id in sorted(texts):
        parts = texts[quest_id]
        fields = ", ".join("%s = %s" % (part, lua_string(parts[part])) for part in PARTS if part in parts)
        lines.append("texts[%d] = { %s }" % (quest_id, fields))
    lines.append('EventRegistry:TriggerEvent("%s", "%s", texts)' % (EVENT, locale))
    return "\n".join(lines) + "\n"


def write(output, texts, date, sources=()):
    for locale in LOCALES:
        folder = os.path.join(output, "ForeverFieldbook_QuestTexts_" + locale)
        os.makedirs(folder, exist_ok=True)
        path = os.path.join(folder, "QuestTexts.lua")
        with open(path, "w", encoding="utf-8", newline="\n") as handle:
            handle.write(render(locale, texts[locale], date, sources))
        counts = {part: sum(1 for parts in texts[locale].values() if part in parts) for part in PARTS}
        print(
            "Wrote %d quests to %s (%s)"
            % (len(texts[locale]), path, ", ".join("%s %d" % (part, counts[part]) for part in PARTS))
        )


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__.strip().splitlines()[0])
    parser.add_argument("questie", help="QuestieDB's data/Forever/foreverQuestDB.lua")
    parser.add_argument("--output", default=DEFAULT_OUTPUT)
    parser.add_argument("--vmangos", help="vmangos' mangos.sqlite (wow-forever-kb: data/vmangos/mangos.sqlite)")
    parser.add_argument("--azerothcore", help="the db_world folder of AzerothCore's SQL dumps")
    parser.add_argument("--spoken", help="the AddOns folder with Spoken_Quests and Spoken's quest packs")
    parser.add_argument("--untranslated", help="write the English texts without German to this JSON file")
    parser.add_argument("--untranslated-german", help="write the German texts without English to this JSON file")
    args = parser.parse_args(argv[1:])
    with open(args.questie, encoding="utf-8") as handle:
        questie_ids = questie_quest_ids(handle.read())
    quest_ids = set(questie_ids)
    # The sources from the least to the most trusted, each laid over the ones before.
    texts = {locale: {} for locale in LOCALES}
    if args.azerothcore:
        lay_over(texts, select(read_azerothcore(args.azerothcore), quest_ids))
    if args.vmangos:
        lay_over(texts, select(read_vmangos(args.vmangos), quest_ids))
    print("%d quests from vmangos and AzerothCore" % len(texts["enUS"]))
    if args.spoken:
        english = add_voiced_english(read_spoken_english(args.spoken), read_spoken(args.spoken, "enUS"), texts["enUS"])
        added = prefer_spoken(texts, english, read_spoken(args.spoken), quest_ids, max(questie_ids))
        print("Spoken's texts laid over them, %d quests of WoW Forever's own added" % added)
    missing = {}
    for source, target, path in (("enUS", "deDE", TRANSLATIONS), ("deDE", "enUS", TRANSLATIONS_ENGLISH)):
        with open(path, encoding="utf-8") as handle:
            missing[source] = sorted(set(translate(texts, json.load(handle), source, target)))
    print(
        "%d quests of WoW Forever in QuestieDB, %d English texts without German, %d German texts without English"
        % (len(questie_ids), len(missing["enUS"]), len(missing["deDE"]))
    )
    for locale, path in (("enUS", args.untranslated), ("deDE", args.untranslated_german)):
        if path:
            with open(path, "w", encoding="utf-8") as handle:
                json.dump(missing[locale], handle, ensure_ascii=False, indent=1)
    sources = [name for name in ("vmangos", "azerothcore", "spoken") if getattr(args, name)]
    write(args.output, texts, datetime.date.today().isoformat(), sources)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
