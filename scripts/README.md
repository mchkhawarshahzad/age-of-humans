# Scripts

Statically typed GDScript organized by subsystem. See `documentation/ARCHITECTURE.md` for ownership rules.

- `core/` — autoloads, enums, config, definitions, ID generator, composition root.
- `calendar/`, `camera/`, `world/`, `population/`, `economy/`, `buildings/`, `construction/`, `pathfinding/`, `save_system/`, `input/`, `ui/` — independent systems.
- `military/`, `ai/`, `kingdom/`, `technology/` — reserved extension directories for deferred systems.

All files are normalized with `gdformat` 4.8.0.
