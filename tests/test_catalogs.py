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


if __name__ == "__main__":
    unittest.main()
