# Roadmap

## Phase status

| Phase | Goal | Status |
| --- | --- | --- |
| 1 | Foundation: repo, engine inspection, config, autoloads, enums, save schema | **Implemented** |
| 2 | World: 128×128 grid, deterministic generation, terrain, resources, occupancy | **Implemented** |
| 3 | Camera: four orientations, zoom, pan, fixed HUD, coordinate conversion | **Implemented** |
| 4 | Units: individual villagers, selection, movement, pathfinding interface | **Implemented** |
| 5 | Economy: definitions, atomic transactions, woodcutting, subsistence | **Implemented** |
| 6 | Construction: definitions, placement, costs, builders, completion | **Implemented** |
| 7 | Seasons: calendar, modifiers, pause/speed | **Implemented** |
| 8 | Save/load, tests, Linux export | **Implemented** (PCK export; self-contained executable export **Partially implemented**) |

## Completed in Prototype 0.1

- Deterministic grassland world with 128×128 logical cells and a seeded map generator.
- `TileMapLayer` terrain rendering with a runtime-generated `TileSet` texture.
- Four-orientation `Camera2D` with correct `ignore_rotation = false`, zoom, limits, fixed HUD, and orientation-independent selection/placement.
- Five individually simulated villagers with unique IDs, names, professions, needs, tasks, and `CharacterBody2D` movement.
- Central `ResourceManager` with stable source IDs, nonnegative validation, atomic debit/credit, and duplicate-reward protection.
- `AStarGrid2D` navigation behind a replaceable `NavigationService` interface with rate limiting and retry cooldown.
- House / Woodcutter Camp / Storehouse definitions, grid snapping, preview, occupancy, builder assignment, one-time completion.
- Spring→Summer→Autumn→Winter→next-year calendar with centralized `SeasonalEffects` and 0×/1×/2×/4× speeds.
- Versioned JSON save/load with validation, temporary-file verification, backup, atomic rename, and graceful invalid-file rejection.
- Classic-RTS HUD: top bar, selection panel, toolbar, construction panel, notifications, minimap placeholder.
- 201 automated checks and a scripted real-time playthrough.

## Next milestone — Prototype 0.2

1. Official self-contained Linux executable export using Godot 4.8 export templates; verify a windowed graphical launch.
2. Stone/iron production, baker/blacksmith/merchant profession schedules, and building-linked workplaces.
3. Interactive minimap pan, improved selection feedback, and resource notification history.
4. Housing capacity, morale effects, and measurable 500-villager performance benchmark.
5. Wall-segment / flexible-castle placement interface; still no combat.
6. Localization scaffolding and original sprite/audio pass.

## Status labels

- **Implemented:** phases 1–7 and the PCK/test portion of phase 8.
- **Partially implemented:** self-contained executable export, minimap interaction, lifecycle depth, deferred data definitions.
- **Planned:** Prototype 0.2 items above.
- **Deferred:** full military combat, enemy AI, multiplayer, advanced diplomacy, complete tech tree, advanced castle construction, full lifecycle, complete food chains, campaign, procedural historical scenarios.
