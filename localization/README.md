# Localization

Prototype 0.2 introduces data-driven UI string scaffolding.

- `strings.en.json` and `strings.es.json` — versioned English and Spanish catalogs (`schema_version`, `locale`, `strings`).
- `scripts/core/LocalizationRepository.gd` — loads `strings.<locale>.json`, falls back to `strings.<fallback_locale>.json`, and returns the key itself when no translation exists.
- `data/config/game_config.json` — `localization.locale` and `localization.fallback_locale`.

HUD labels, toolbar buttons, speed buttons, session buttons, panel titles, the controls hint, live resource counters, and simulation-speed status use the repository. Group-selection feedback also uses catalog entries. `translate_count(key, count, default)` selects `key.one` for 1 and `key.other` otherwise, then interpolates `{count}`; missing forms use the fallback catalog and then the supplied default (or the key). This is deliberately a simple one/other rule, not a CLDR plural engine. Gameplay/simulation strings, resource display names, full locale coverage, richer plural rules, and persistent locale preferences remain future work.

The Language selector in the scrollable construction panel switches between English and Spanish immediately, without rebuilding the HUD or modifying a saved game. The choice lasts for the running session; a fresh launch uses the configured default. Untranslated gameplay-generated messages, building/profession/resource names, task values, and notifications may still appear in English. Existing notification history is not retroactively translated. Fallback is per key.

Run `python3 tests/test_catalogs.py` to compare shipped catalog keys and interpolation placeholders. The simple one/other rule is not suitable for every language.
