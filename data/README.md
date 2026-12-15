# Data

Versioned JSON definitions and balance configuration. Static definitions are loaded by `DefinitionRepository` into typed `Resource` objects; they are never mutated at runtime.

- `config/game_config.json` — map size, calendar, speeds, starting inventory, balance values.
- `resources/`, `professions/`, `buildings/`, `seasons/`, `world/`, `units/` — static prototype definitions.
