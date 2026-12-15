# Scripts

Statically typed GDScript organized by subsystem. See `documentation/ARCHITECTURE.md` for ownership rules.

- `core/` — autoloads, enums, config, definitions, localization repository, ID generator, composition root.
- `calendar/`, `camera/`, `world/`, `population/`, `economy/`, `buildings/`, `construction/`, `pathfinding/`, `save_system/`, `input/`, `ui/` — independent systems.
- `production/` — `WorkplaceDefinition` and `WorkplaceSystem` for 0.2 building-linked production chains.
- `ui/NotificationLog.gd`, `ui/Minimap.gd` — bounded notification history and interactive minimap pan.
- `population/HousingSystem.gd` — derived housing capacity and day-boundary morale.
- `military/`, `ai/`, `kingdom/`, `technology/` — reserved extension directories for deferred systems.

All 80 GDScript files under `scripts/`, `tests/`, and `tools/` are normalized with `gdformat` 4.8.0.
