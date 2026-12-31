#!/usr/bin/env python3
"""Adds inline-translated texts (Tx.t("English")) to both catalogs: python3 tools/add_strings.py file.json
where file.json is {"English text": "Texto en español", ...}."""
import json, sys, re
pairs = json.load(open(sys.argv[1]))
for locale in ("en", "es"):
    path = f"localization/strings.{locale}.json"
    text = open(path, encoding="utf-8").read()
    data = json.loads(text)
    for english, spanish in pairs.items():
        data["strings"]["t:" + english] = english if locale == "en" else spanish
    open(path, "w", encoding="utf-8").write(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
