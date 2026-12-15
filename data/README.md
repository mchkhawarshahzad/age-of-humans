# Data

Versioned JSON definitions and balance configuration. Static definitions are loaded by `DefinitionRepository` into typed `Resource` objects; they are never mutated at runtime.

- `config/game_config.json` — map size, calendar, speeds, starting inventory, housing morale, localization locale, balance values.
- `resources/resources.json` — 14 stable resource IDs, including the 0.2 `tools` chain resource.
- `professions/professions.json` — 10 professions; 7 are prototype-enabled in 0.2.
- `buildings/buildings.json` — 11 building definitions, including quarry, iron mine, bakery, blacksmith, market, and 1×1 wall segment.
- `production/workplaces.json` — 5 versioned building-linked production chains with inputs, outputs, yields, cycle times, worker caps, and configurable shift hours (default 06:00–18:00).
- `seasons/seasons.json` — 4 seasons with centralized modifiers, including 0.2 `production_speed`.
- `world/terrains.json`, `units/villager_names.json` — terrain and original name data.

All JSON data is included in the self-contained export via `include_filter="*.json"` in `export_presets.cfg`.
