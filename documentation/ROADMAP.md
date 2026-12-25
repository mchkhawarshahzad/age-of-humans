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
| 8 | Save/load, tests, Linux PCK build | **Implemented** |
| 9 | Self-contained Linux executable export | **Partially implemented** (embedded PCK validated headlessly; graphical build unverified) |
| 10 | Production chains, workplaces, housing, minimap, notification history, walls, localization, benchmark | **Implemented** (schedules and art/audio pass remain **Partially implemented / Deferred**) |
| 11 | 3D view, terrain variety (rivers, lakes, mountains), weather, realistic rendering | **Implemented** (art is procedural low-poly plus optional authored models) |
| 12 | Food chain and livestock: farms, mill, bakery, sheep, cattle, orchard, fishing, hunting; rations and taxes; popularity | **Implemented** (balance untested) |
| 13 | Defence and combat: raid waves, wolves, walls/gates/towers with upgrades, archers, arrows, corpses, health bars, villager self-defence | **Implemented** (balance untested) |
| 14 | Game flow: objectives, victory/defeat, save slots and autosave, in-game help | **Implemented** |
| 15 | Kingdom and polish: research tree, market trading, taverns and chapels, synthesised sound and music, raider archers, animated characters, nature-pack scenery, 3D performance work (LODs, chunked culling) | **Implemented** (balance untested) |
| 16 | Next | Balance pass from play-testing, first-run tutorial, hand-painted art, campaign |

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

## Completed in Prototype 0.2

- Linux x86_64 embedded-PCK export preset, tested with a source-built 4.8 editor and headless-only template; the 318-check suite also passes in that headless executable. A graphical executable has not been verified.
- Five building-linked production chains (quarry, iron mine, bakery, blacksmith, market) with atomic recipes, worker assignment, seasonal `production_speed`, and save/restore of workplace state.
- Housing capacity from completed buildings, configurable morale bonus/overcrowding penalty, and HUD population capacity display.
- Interactive click/drag minimap camera control and a bounded, toggleable notification history.
- 1×1 wall-segment definition with repeat-placement interface; still no combat.
- English localization catalog with active/fallback locale repository and deterministic key fallback.
- Standalone 500-villager benchmark: 100 scheduled ticks + 10 day events, 48.974 ms total / 0.4897 ms per tick-equivalent (including day events).
- Expanded suite: 318 checks, 0 failures; `gdformat` 78 files unchanged; 70 global classes in the headless cache.

See `PROTOTYPE_02.md` for the full milestone report and exact validation commands.

## Next milestone — Prototype 0.3

1. Graphical windowed verification on an X11/Wayland host with an OpenGL-enabled Godot 4.8 build; capture screenshots and verify HUD/minimap/production visuals.
2. Further sprite and audio work while preserving procedural fallbacks (an initial AI-generated keep, house, woodcutter camp, storehouse and oak sprite pass is in progress).
3. Workplace production shifts (implemented for the five linked recipes), personal profession routines, hauling to storehouses, and storage capacity. Group selection now reports idle/active counts and average health and morale.
4. A persistent English/Spanish selector updates localized HUD controls, calendar, selection, construction and workplace values. Placement-status reasons now update and localize while paused; remaining gameplay messages (including invalid-placement notifications), graphical and translation review, and full plural rules remain future work.
5. Workplace lookups use a runtime index and rate-limited path retries rotate fairly across villagers. Partial paths retain their reachable endpoints and group-selection updates are coalesced. Villager physics movement respects pause and simulation-speed controls. A synthetic 600-villager benchmark exercises assignment, selection and retries; end-to-end scalability and full pathfinding improvements remain future work.
6. Wall connectivity visuals (implemented procedurally for completed cardinal neighbors; graphical verification pending), repair/upgrade chains, and flexible-castle layout tools; combat remains deferred.

## Status labels

- **Implemented:** phases 1–8 and the completed portions of phases 9–10.
- **Partially implemented:** graphical export and visual verification, personal profession schedules, selection feedback richness, locale coverage.
- **Deferred:** full military combat, enemy AI, multiplayer, advanced diplomacy, complete tech tree, full lifecycle, complete food chains, campaign, procedural historical scenarios, final sprite/audio production.
