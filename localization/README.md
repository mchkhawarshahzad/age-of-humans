# Localization

Prototype 0.2 introduces data-driven UI string scaffolding.

- `strings.en.json` — versioned English catalog (`schema_version`, `locale`, `strings`).
- `scripts/core/LocalizationRepository.gd` — loads `strings.<locale>.json`, falls back to `strings.<fallback_locale>.json`, and returns the key itself when no translation exists.
- `data/config/game_config.json` — `localization.locale` and `localization.fallback_locale`.

HUD labels, toolbar buttons, speed buttons, session buttons, panel titles, and the controls hint use the repository. Gameplay/simulation strings and resource display names remain data-driven elsewhere; full locale coverage and pluralization are future work.
