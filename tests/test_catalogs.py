#!/usr/bin/env python3
"""Validate shipped UI catalogs and their interpolation placeholders."""
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "localization"


def placeholders(text):
    # Escaped percent signs are literals, not arguments.
    percents = re.findall(r"%(?:%|[sdf])", text)
    return sorted(re.findall(r"\{[a-z_]+\}", text)), [p for p in percents if p != "%%"]


class CatalogTests(unittest.TestCase):
    def test_gameplay_definition_names_are_covered(self):
        project = ROOT.parent
        definitions = [
            ("buildings/buildings.json", "buildings", "building"),
            ("resources/resources.json", "resources", "resource"),
            ("professions/professions.json", "professions", "profession"),
            ("production/workplaces.json", "workplaces", "workplace"),
        ]
        for locale in ("en", "es"):
            entries = json.loads((ROOT / f"strings.{locale}.json").read_text(encoding="utf-8"))["strings"]
            for path, collection, prefix in definitions:
                document = json.loads((project / "data" / path).read_text(encoding="utf-8"))
                data = document[collection] if isinstance(document, dict) else document
                for item in data:
                    with self.subTest(locale=locale, definition=item["id"]):
                        key = f"{prefix}.{item['id']}"
                        self.assertTrue(entries.get(key), f"missing {key}")
                        if locale == "en":
                            self.assertEqual(entries[key], item["display_name"])

    def test_building_descriptions_are_translated(self):
        document = json.loads((ROOT.parent / "data/buildings/buildings.json").read_text(encoding="utf-8"))
        data = document["buildings"] if isinstance(document, dict) else document
        for locale in ("en", "es"):
            entries = json.loads((ROOT / f"strings.{locale}.json").read_text(encoding="utf-8"))["strings"]
            for item in data:
                with self.subTest(locale=locale, building=item["id"]):
                    text = entries.get(f"building.{item['id']}.desc")
                    self.assertTrue(text)
                    if locale == "en":
                        self.assertEqual(text, item["description"])
                    else:
                        self.assertNotEqual(text, item["description"])

    def test_placement_reason_and_terrain_coverage(self):
        terrains = json.loads((ROOT.parent / "data/world/terrains.json").read_text(encoding="utf-8"))
        reasons = ("unknown_building", "unbuildable", "outside_map", "occupied", "terrain", "resource_node", "insufficient_resources", "choose_location")
        for locale in ("en", "es"):
            entries = json.loads((ROOT / f"strings.{locale}.json").read_text(encoding="utf-8"))["strings"]
            for key in [*(f"terrain.{item['id']}" for item in terrains), *(f"placement.reason.{reason}" for reason in reasons)]:
                with self.subTest(locale=locale, key=key):
                    self.assertTrue(entries.get(key), f"missing {key}")

    def test_spanish_keys_and_placeholders_match_english(self):
        english = json.loads((ROOT / "strings.en.json").read_text(encoding="utf-8"))
        spanish = json.loads((ROOT / "strings.es.json").read_text(encoding="utf-8"))
        self.assertEqual(english["schema_version"], 1)
        self.assertEqual(spanish["locale"], "es")
        self.assertEqual(english["strings"].keys(), spanish["strings"].keys())
        for key, value in english["strings"].items():
            with self.subTest(key=key):
                self.assertIsInstance(spanish["strings"][key], str)
                self.assertEqual(placeholders(value), placeholders(spanish["strings"][key]))

    def test_every_inline_translated_message_is_in_both_catalogs(self):
        """`Tx.t("English text")` looks up the key `t:English text`; none may be missing."""
        scripts = ROOT.parent / "scripts"
        literal = re.compile(r'Tx\.t\("((?:[^"\\\n]|\\.)*)"\)')
        used = set()
        for path in scripts.rglob("*.gd"):
            for match in literal.finditer(path.read_text(encoding="utf-8")):
                used.add(match.group(1).replace('\\"', '"').replace("\\n", "\n"))
        for match in re.finditer(r'"text": "(Milestone[^"]+)"', (scripts / "kingdom/AchievementSystem.gd").read_text(encoding="utf-8")):
            used.add(match.group(1))
        for match in re.finditer(r'"label": "([^"]+)"', (scripts / "input/KeyBindings.gd").read_text(encoding="utf-8")):
            used.add(match.group(1))
        used |= {"None", "Half", "Normal", "Double", "Low", "High", "Extreme"}
        used |= {"war", "ceasefire", "peace", "alliance", "eager", "open", "reluctant"}
        for locale in ("en", "es"):
            entries = json.loads((ROOT / f"strings.{locale}.json").read_text(encoding="utf-8"))["strings"]
            for text in sorted(used):
                with self.subTest(locale=locale, text=text):
                    self.assertIn("t:" + text, entries)
        spanish = json.loads((ROOT / "strings.es.json").read_text(encoding="utf-8"))["strings"]
        untranslated = [t for t in used if spanish["t:" + t] == t and len(t) > 12]
        self.assertEqual(untranslated, [])


if __name__ == "__main__":
    unittest.main()
