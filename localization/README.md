# Localization

Prototype 0.2 introduces data-driven UI string scaffolding.

- `strings.en.json` and `strings.es.json` — versioned English and Spanish catalogs (`schema_version`, `locale`, `strings`).
- `scripts/core/LocalizationRepository.gd` — loads `strings.<locale>.json`, falls back to `strings.<fallback_locale>.json`, and returns the key itself when no translation exists.
- `data/config/game_config.json` — `localization.locale` and `localization.fallback_locale`.

HUD controls, calendar, counters, selection labels and values, build-menu names and costs, building and workplace details, placement status, and new resource-gain notifications use the catalogs. Building, resource, profession and workplace names are keyed by stable definition IDs; unknown entries fall back to their data display name or ID. `translate_count(key, count, default)` selects `key.one` for 1 and `key.other` otherwise, then interpolates `{count}`; missing forms use the fallback catalog and then the supplied default (or the key). This is a simple one/other rule, not a CLDR plural engine.

The Language selector in the scrollable construction panel switches English and Spanish immediately. The choice is stored separately from settlement saves in `user://preferences.json` and restored on the next launch. Missing, malformed or unsupported values use the configured default; failed writes leave the active HUD choice in effect for the session and display a warning. Writes use a temporary file and rename. Other preference fields are preserved. Placement status includes localized validation reasons and terrain names; placement-failure notifications and many other gameplay-generated messages may still appear in English; existing notification history is not retroactively translated. Spanish wording and layout still need human and graphical review. Fallback is per key.

Run `python3 tests/test_catalogs.py` to compare shipped keys and interpolation placeholders and ensure definition IDs have entries in both catalogs. Full coverage and richer plural rules remain future work.
