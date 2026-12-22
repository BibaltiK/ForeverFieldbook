import importlib.util
import os
import sqlite3
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

spec = importlib.util.spec_from_file_location(
    "build_questtexts", os.path.join(ROOT, "tools", "questtexts", "build_questtexts.py")
)
build = importlib.util.module_from_spec(spec)
spec.loader.exec_module(build)


def dump(name, columns, rows):
    """A MySQL dump of `name` as AzerothCore ships it."""
    lines = ["CREATE TABLE `%s` (" % name]
    lines += ["  `%s` text," % column for column in columns]
    lines += ["  PRIMARY KEY (`ID`)", ") ENGINE=InnoDB;", "INSERT INTO `%s` VALUES" % name]
    return "\n".join(lines) + "\n" + ",\n".join(rows) + ";\n"


TEMPLATE_COLUMNS = ["ID", "QuestLevel", "LogTitle", "LogDescription", "QuestDescription", "VerifiedBuild"]
TEMPLATE_LOCALE_COLUMNS = ["ID", "locale", "Title", "Details", "Objectives", "VerifiedBuild"]
REQUEST_COLUMNS = ["ID", "EmoteOnComplete", "EmoteOnIncomplete", "CompletionText", "VerifiedBuild"]
OFFER_COLUMNS = ["ID", "Emote1", "RewardText", "VerifiedBuild"]
LOCALE_COLUMNS = {
    "quest_request_items_locale": ["ID", "locale", "CompletionText", "VerifiedBuild"],
    "quest_offer_reward_locale": ["ID", "locale", "RewardText", "VerifiedBuild"],
}

FILES = {
    "quest_template": dump(
        "quest_template",
        TEMPLATE_COLUMNS,
        [
            "(2,30,'Claw','Bring the claw.','The hippogryph is slain, $N.$B$BGo.',1)",
            "(3,5,'Not Forever','Nope.','Not in Forever.',1)",
            "(4,5,'Empty','','',1)",
        ],
    ),
    "quest_template_locale": dump(
        "quest_template_locale",
        TEMPLATE_LOCALE_COLUMNS,
        ["(2,'deDE','Klaue','Der Hippogryph ist tot, $N.','Bringt die Klaue.',1)", "(2,'frFR','Griffe','Fr.','Fr.',1)"],
    ),
    "quest_request_items": dump("quest_request_items", REQUEST_COLUMNS, ["(2,0,0,'Yes, mighty $C? It\\'s \\\"you\\\".',1)"]),
    "quest_request_items_locale": dump(
        "quest_request_items_locale", LOCALE_COLUMNS["quest_request_items_locale"], ["(2,'deDE','Ja, $C?',1)"]
    ),
    "quest_offer_reward": dump("quest_offer_reward", OFFER_COLUMNS, ["(2,0,'Well done.\\r\\n',1)", "(4,0,NULL,1)"]),
    "quest_offer_reward_locale": dump(
        "quest_offer_reward_locale", LOCALE_COLUMNS["quest_offer_reward_locale"], ["(2,'deDE','It''s gut.',1)"]
    ),
}

QUESTIE = """QuestieDB.questData = [[return {
[2] = {"Sharptalon's Claw",{nil,nil,{16305}},{{12696}},20,30},
[4] = {"Empty",nil},
[5] = {"Only in QuestieDB",nil},
}]]
"""


class QuestieTest(unittest.TestCase):
    def test_reads_the_quest_ids(self):
        self.assertEqual(build.questie_quest_ids(QUESTIE), {2, 4, 5})


class SqlTest(unittest.TestCase):
    def test_columns_of_the_create_table(self):
        self.assertEqual(build.sql_columns(FILES["quest_template"]), TEMPLATE_COLUMNS)

    def test_rows_with_escapes_and_null(self):
        rows = list(build.sql_rows("INSERT INTO `x` VALUES\n(2,'It\\'s \\\"x\\\"\\nnow',NULL,-1),(3,'It''s',1.5,0);"))
        self.assertEqual(rows, [[2, 'It\'s "x"\nnow', None, -1], [3, "It's", 1.5, 0]])

    def test_a_locale_table_keeps_one_language(self):
        table = build.read_table(FILES["quest_template_locale"], {"d": "Details"}, "deDE")
        self.assertEqual(table, {2: {"d": "Der Hippogryph ist tot, $N."}})


class BuildTest(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        for name, text in FILES.items():
            with open(os.path.join(self.folder.name, name + ".sql"), "w", encoding="utf-8") as handle:
                handle.write(text)

    def tearDown(self):
        self.folder.cleanup()

    def test_reads_every_part_by_locale(self):
        texts = build.read_azerothcore(self.folder.name)
        self.assertEqual(
            texts["enUS"][2],
            {
                "d": "The hippogryph is slain, $N.$B$BGo.",
                "o": "Bring the claw.",
                "p": 'Yes, mighty $C? It\'s "you".',
                "r": "Well done.\r\n",
            },
        )
        self.assertEqual(
            texts["deDE"][2],
            {"d": "Der Hippogryph ist tot, $N.", "o": "Bringt die Klaue.", "p": "Ja, $C?", "r": "It's gut."},
        )

    def test_keeps_only_quests_of_questie_with_text(self):
        texts = build.select(build.read_azerothcore(self.folder.name), build.questie_quest_ids(QUESTIE))
        self.assertEqual(sorted(texts["enUS"]), [2], "not in QuestieDB, empty or unknown to AzerothCore")
        self.assertEqual(texts["enUS"][2]["r"], "Well done.", "cleaned")
        self.assertEqual(sorted(texts["deDE"]), [2])


class CleanTest(unittest.TestCase):
    def test_whitespace_and_empty_text(self):
        self.assertEqual(build.clean("a  \r\n\r\n\r\n\r\nb  \n"), "a\n\nb")
        self.assertIsNone(build.clean("  \n "))
        self.assertIsNone(build.clean(None))

    def test_a_recorders_name_in_german_becomes_the_token(self):
        texts = {
            "enUS": {7: {"r": "Well done, $N."}},
            "deDE": {7: {"r": "Gut gemacht, Venator. Hinter dem Busch wartet Hauptmann Gort."}},
        }
        german = build.select(texts, [7])["deDE"][7]["r"]
        self.assertEqual(german, "Gut gemacht, $N. Hinter dem Busch wartet Hauptmann Gort.")

    def test_angle_bracket_words_become_tokens(self):
        self.assertEqual(build.clean("Hail, <name> the ‹class›! A <Rasse>?"), "Hail, $N the $C! A $R?")

    def test_placeholder_texts_are_dropped(self):
        self.assertIsNone(build.clean("null"))
        self.assertIsNone(build.clean("<NYI> Test"))
        self.assertIsNone(build.clean("temp text"))
        self.assertIsNone(build.clean("$Tpunk;!  Kill Kobold Vermin, 2 of em."))

    def test_a_recorders_name_in_english_becomes_the_token(self):
        texts = {"enUS": {7: {"r": "Well done, Abyssmal."}}, "deDE": {}}
        self.assertEqual(build.select(texts, [7])["enUS"][7]["r"], "Well done, $N.")


class LayOverTest(unittest.TestCase):
    def test_the_later_source_wins_part_by_part(self):
        texts = {"enUS": {1: {"d": "old", "o": "kept"}}, "deDE": {}}
        build.lay_over(texts, {"enUS": {1: {"d": "new"}, 2: {"r": "added"}}, "deDE": {1: {"d": "neu"}}})
        self.assertEqual(texts, {"enUS": {1: {"d": "new", "o": "kept"}, 2: {"r": "added"}}, "deDE": {1: {"d": "neu"}}})


class VmangosTest(unittest.TestCase):
    def test_reads_the_latest_patch_and_german(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        path = os.path.join(folder.name, "mangos.sqlite")
        with sqlite3.connect(path) as database:
            database.execute(
                "CREATE TABLE quest_template (entry, patch, Details, Objectives, RequestItemsText, OfferRewardText)"
            )
            database.execute(
                "CREATE TABLE locales_quest (entry, Details_loc3, Objectives_loc3, RequestItemsText_loc3, OfferRewardText_loc3)"
            )
            database.executemany(
                "INSERT INTO quest_template VALUES (?, ?, ?, ?, ?, ?)",
                [(5, 1, "New", "Go.", "", "Done."), (5, 0, "Old", "Go.", "Well?", "Done.")],
            )
            database.execute("INSERT INTO locales_quest VALUES (5, 'Neu', 'Geht.', NULL, 'Fertig.')")
        database.close()
        texts = build.read_vmangos(path)
        self.assertEqual(texts["enUS"], {5: {"d": "New", "o": "Go.", "r": "Done."}})
        self.assertEqual(texts["deDE"], {5: {"d": "Neu", "o": "Geht.", "r": "Fertig."}})


class TranslateTest(unittest.TestCase):
    def test_fills_only_missing_german_parts(self):
        texts = {
            "enUS": {2: {"d": "Hello, $N.", "r": "Thanks, $c."}, 4: {"p": "Well?"}},
            "deDE": {2: {"d": "Hallo, $N."}},
        }
        missing = build.translate(texts, {"Thanks, $c.": "Danke, $C.", "Hello, $N.": "unused"})
        self.assertEqual(texts["deDE"], {2: {"d": "Hallo, $N.", "r": "Danke, $C."}})
        self.assertEqual(missing, ["Well?"])

    def test_fills_missing_english_from_german(self):
        texts = {"enUS": {}, "deDE": {9: {"d": "Hallo, $N."}}}
        missing = build.translate(texts, {"Hallo, $N.": "Hello, $N."}, "deDE", "enUS")
        self.assertEqual(texts["enUS"], {9: {"d": "Hello, $N."}})
        self.assertEqual(missing, [])

    def test_a_dropped_token_is_an_error(self):
        texts = {"enUS": {2: {"r": "Thanks, $N."}}, "deDE": {}}
        with self.assertRaises(ValueError):
            build.translate(texts, {"Thanks, $N.": "Danke."})


class SpokenTest(unittest.TestCase):
    def test_reads_the_german_packs_only(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        lines = {
            "SpokenQuestsAudioShared_deDE": '\t["2-accept"] = "Hallo \\"Held\\"\\nhier",\n\t["2-accept-orc-male"] = "x",\n\t["3-complete-orc-male"] = "Danke",\n',
            "SpokenQuestsAudioShared_frFR": '\t["2-progress"] = "Bonjour",\n',
        }
        for pack, body in lines.items():
            os.makedirs(os.path.join(folder.name, pack, "generated"))
            with open(os.path.join(folder.name, pack, "generated", "text_table.lua"), "w", encoding="utf-8") as handle:
                handle.write("X.TextByFileName = {\n" + body + "}\n")
        self.assertEqual(build.read_spoken(folder.name), {(2, "d"): 'Hallo "Held"\nhier', (3, "r"): "Danke"})

    def test_puts_the_tokens_back_and_undoes_the_narration(self):
        self.assertEqual(
            build.from_spoken("Hi, $N the $c.$B$BWell...", "Hallo, Abenteurer, Abenteurer. \n \n Nun. . ."),
            "Hallo, $N, $c.\n\nNun...",
        )

    def test_refuses_what_it_cannot_put_back(self):
        self.assertIsNone(build.from_spoken("Hi, $N.", "Hallo."))
        self.assertIsNone(build.from_spoken("Hi, $Gsir:madam;.", "Hallo."))
        self.assertIsNone(build.from_spoken("Hi, adventurer $N.", "Hallo, Abenteurer Abenteurer."))
        self.assertIsNone(build.from_spoken("Report back.", "Melden Sie sich, wenn Sie fertig sind."))
        self.assertIsNone(build.from_spoken("Thanks.", "Ich danke Ihnen."))
        self.assertEqual(build.from_spoken("They came.", "Sie kamen."), "Sie kamen.")
        self.assertEqual(build.from_spoken("Hello, adventurer.", "Hallo, Abenteurer."), "Hallo, Abenteurer.")


class VoicedEnglishTest(unittest.TestCase):
    def test_adds_only_parts_the_core_text_does_not_tell(self):
        english = {1: {"d": "Kept, $N."}}
        voiced = {
            (1, "d"): "Other, adventurer.",
            (1, "r"): "Thanks for the wolf pelts, adventurer.",
            (2, "p"): "Have you found the key, adventurer?",
        }
        core = {1: {"r": "Thanks for the wolf pelts, $N."}, 2: {"p": "Did you speak to the guard?"}}
        build.add_voiced_english(english, voiced, core)
        self.assertEqual(english[1], {"d": "Kept, $N."})
        self.assertEqual(english[2], {"p": "Have you found the key, adventurer?"})


class PreferSpokenTest(unittest.TestCase):
    def test_spoken_comes_first_and_adds_forevers_own_quests(self):
        texts = {
            "enUS": {2: {"d": "Old words.", "o": "Kill 5.", "p": "Well, $N?"}},
            "deDE": {2: {"d": "Alte Worte.", "o": "Tötet 5.", "p": "Und, $N?"}},
        }
        english = {2: {"d": "New words, $N."}, 95000: {"p": "Well, $N?", "r": "Thanks, $c."}}
        german = {
            (2, "d"): "Neue Worte, Abenteurer.",
            (95000, "p"): "Nun, Abenteurer?",
            (95000, "d"): "Das Fass, Abenteurer.",
            (95000, "r"): "Bitte, Sie danken mir.",
        }
        added = build.prefer_spoken(texts, english, german, {2, 3})
        self.assertEqual(added, 1)
        self.assertEqual(
            texts["enUS"],
            {2: {"d": "New words, $N.", "o": "Kill 5.", "p": "Well, $N?"}, 95000: {"p": "Well, $N?", "r": "Thanks, $c."}},
        )
        self.assertEqual(
            texts["deDE"],
            {
                2: {"d": "Neue Worte, $N.", "o": "Tötet 5.", "p": "Und, $N?"},
                95000: {"p": "Nun, $N?", "d": "Das Fass, Abenteurer."},
            },
        )


class VersionTest(unittest.TestCase):
    def test_keeps_azerothcores_english_where_spokens_is_another_quest(self):
        texts = {
            "enUS": {2: {"d": "Help the orphans during children's week, $N."}},
            "deDE": {2: {"d": "Helft den Waisen während der Kinderwoche, $N."}},
        }
        english = {2: {"d": "Lord Ebonlocke sent me to Stormwind about Darkshire."}}
        german = {(2, "d"): "Helft den Waisen während der Kinderwoche, Abenteurer, Abenteurer."}
        build.prefer_spoken(texts, english, german, {2})
        self.assertEqual(texts["enUS"][2]["d"], "Help the orphans during children's week, $N.")
        self.assertEqual(texts["deDE"][2]["d"], "Helft den Waisen während der Kinderwoche, $N.")


class RenderTest(unittest.TestCase):
    def test_writes_escaped_lua_in_id_order(self):
        texts = {10: {"r": 'Say "hi"\\\nnow'}, 2: {"d": "Grüße", "o": "x\x01y"}}
        body = build.render("deDE", texts, "2026-12-22").splitlines()
        self.assertTrue(body[0].startswith("-- Generated by tools/questtexts/build_questtexts.py"))
        first = 'texts[2] = { d = "Grüße", o = "xy" }'
        second = 'texts[10] = { r = "Say \\"hi\\"\\\\\\nnow" }'
        self.assertIn(first, body)
        self.assertIn(second, body)
        self.assertLess(body.index(first), body.index(second))
        self.assertEqual(body[-1], 'EventRegistry:TriggerEvent("ForeverFieldbook.QuestTextFallback", "deDE", texts)')

    def test_names_the_sources_in_the_order_they_win(self):
        body = build.render("enUS", {}, "2026-12-22", ["azerothcore", "vmangos", "spoken"])
        lines = [line for line in body.splitlines() if line.startswith(("-- From", "-- Then"))]
        self.assertEqual([line.split()[2] for line in lines], ["Spoken's", "vmangos", "AzerothCore"])


if __name__ == "__main__":
    unittest.main()
