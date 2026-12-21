import importlib.util
import os
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def load(name):
    spec = importlib.util.spec_from_file_location(name, os.path.join(ROOT, "tools", "storydata", name + ".py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


storylines = load("build_storylines")
questlines = load("build_questlines")

INDEX = """-- Generated
local _, ns = ...
ns.DB = { version = "x", zones = {elwynn={n="Elwynn Forest",t="zone"}},
  storylines = {[1]={k="quest:7",n="A \\"Threat\\" Within",z="elwynn",f="A",c={783,7},s={33}},[2]={k="quest:9",n="Empty",z="x",c={}},[3]={n="Both",z="y",c={5,6}}},
  index = { story = {[7]={1,2}} } }
"""


class BuildStorylinesTest(unittest.TestCase):
    def test_reads_main_path_side_quests_and_faction(self):
        result = storylines.read_storylines(INDEX)
        self.assertEqual(sorted(result), [1, 3], "a storyline without quests is left out")
        self.assertEqual(result[1], {"n": 'A "Threat" Within', "f": "A", "c": [783, 7], "s": [33]})
        self.assertEqual(result[3]["f"], None)
        self.assertEqual(result[3]["s"], [])

    def test_renders_a_lua_table_with_its_license(self):
        text = storylines.render(storylines.read_storylines(INDEX), "commit abc")
        self.assertIn("CC BY-SA 4.0", text)
        self.assertIn("commit abc", text)
        self.assertIn('[1] = { n = "A \\"Threat\\" Within", f = "A", c = { 783, 7 }, s = { 33 } },', text)
        self.assertIn('[3] = { n = "Both", c = { 5, 6 } },', text)

    def test_main_writes_the_file(self):
        with tempfile.TemporaryDirectory() as directory:
            data = os.path.join(directory, "addon", "LoreForever", "Data")
            os.makedirs(data)
            with open(os.path.join(data, "Index.lua"), "w", encoding="utf-8") as handle:
                handle.write(INDEX)
            output = os.path.join(directory, "Storylines.lua")
            self.assertEqual(storylines.main(["x", directory, output]), 0)
            with open(output, encoding="utf-8") as handle:
                self.assertIn("ns.StoryData.storylines = {", handle.read())


class BuildQuestLinesTest(unittest.TestCase):
    ROWS = [
        {"ID": "1", "QuestLineID": "5", "QuestID": "41", "OrderIndex": "1"},
        {"ID": "2", "QuestLineID": "5", "QuestID": "40", "OrderIndex": "0"},
        {"ID": "3", "QuestLineID": "2", "QuestID": "9", "OrderIndex": "0"},
    ]

    def test_orders_quests_per_line(self):
        self.assertEqual(questlines.read_quest_lines(self.ROWS), {5: [40, 41], 2: [9]})

    def test_renders_lines_with_their_build(self):
        text = questlines.render(questlines.read_quest_lines(self.ROWS), "1.60.1.71037")
        self.assertIn("build 1.60.1.71037", text)
        self.assertLess(text.index("[2] = { 9 },"), text.index("[5] = { 40, 41 },"))


if __name__ == "__main__":
    unittest.main()
