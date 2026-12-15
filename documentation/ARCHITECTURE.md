# Architecture

## Autoloads (global services only)

| Autoload | Responsibility |
| --- | --- |
| `GameSettings` | Read-only access to `ConfigRepository` and versioned JSON config |
| `EventBus` | Stateless signal channel; simulation facts and UI commands |
| `SimulationManager` | Real-time microsecond accumulator, fixed 0.1 s ticks, pause/speed |
| `SaveManager` | Validated, atomic, versioned JSON persistence |
| `GameManager` | Application-level session lifecycle; owns no gameplay state |

Everything else lives in the game-world scene. `GameSession` (`scripts/core/GameSession.gd`) is the composition root: it constructs managers, wires signals, routes commands, and coordinates serialization. It does not own subsystem state.

## Directory map

```
assets/            original art placeholders (procedural at runtime in 0.1 and 0.2)
scenes/            Main.tscn, reusable scene stubs
scripts/
  core/           enums, config, IDs, autoloads, DefinitionRepository, GameSession
  calendar/       GameClock, CalendarManager, SeasonManager, SeasonalEffects
  camera/         CameraController, CameraCoordinates
  world/           GridManager, TerrainManager, WorldManager, MapGenerator, views
  population/     VillagerData, VillagerTask, Villager, PopulationManager, HousingSystem
  economy/        ResourceManager, ResourceTransaction, WoodcuttingSystem, Subsistence
  production/     WorkplaceDefinition, WorkplaceSystem
  buildings/      BuildingDefinition, BuildingInstance, BuildingManager
  construction/   PlacementManager, PlacementPreview, ConstructionManager
  pathfinding/     NavigationService interface, AStarNavigationService
  save_system/     SaveValidator, SaveSerializer, SaveManager
  input/           SelectionController, InputRouter
  ui/              HUD, Minimap, NotificationLog, ThemeFactory, DragSelectionOverlay
data/              versioned JSON definitions, game_config.json, workplace recipes
localization/      versioned English UI string catalog
tests/             custom lightweight test framework, unit + integration suites, 500-villager benchmark
tools/             headless class-cache generator and PCK packer
documentation/     this documentation set
```

## Static definitions vs runtime state

Static `Resource` definitions (`ResourceDefinition`, `ProfessionDefinition`, `BuildingDefinition`, `SeasonDefinition`, `TerrainDefinition`) are loaded from JSON by `DefinitionRepository`. Runtime state lives in `VillagerData`, `VillagerTask`, `BuildingInstance`, `ResourceNode`, `GridManager` occupancy, and manager-owned dictionaries. Definitions are never mutated by gameplay.

## Data flow

- `EventBus.command_*` signals carry UI intent to `GameSession`.
- `GameSession` calls manager methods; managers validate and mutate only their own state.
- Managers emit `EventBus.*_changed`, `*_gained`, `*_completed`, `notification`, etc.
- `HUD` reads snapshots and never writes simulation state.
- `SimulationManager.simulation_tick` drives `GameSession._on_simulation_tick`, which calls calendar, population, woodcutting, workplace production, and construction in a deterministic order.
- Rendering frame rate is not the simulation clock. Needs and housing morale are updated in scheduled daily batches; path requests are rate-limited and retried on a cooldown.
- `Minimap` publishes `command_center_world` UI intent; `GameSession` validates/clamps it and calls `CameraController.center_on()`.

## World and navigation

`GridManager` owns logical cells, occupancy, bounds, and coordinate conversion. `WorldManager` owns terrain and resource nodes. `WorldView`, `TerrainManager`, `ResourceNodeView`, `BuildingsView`, `WorldBoundaryView`, and `PlacementPreview` are presentation-only. `NavigationService` is an abstract contract; `AStarNavigationService` implements it with Godot 4.8 `AStarGrid2D`. Economy and profession systems never depend on the concrete pathfinder.

## Camera and HUD

`CameraController` sets `ignore_rotation = false` (required in Godot 4.8) and uses discrete quarter-turns. `CameraCoordinates` centralizes screen↔world and direction transforms. Villager nodes counter-rotate so character art stays upright. The HUD is a `CanvasLayer`; logical world coordinates never change with camera orientation.

## Persistence

`GameSession.serialize()` produces a schema-versioned dictionary. `SaveValidator` checks required fields before `SaveManager` writes a `.tmp` file, re-validates it, backs up the previous save, and atomically renames. A failed save or malformed load leaves the active session and any existing valid save untouched. Stable `IdGenerator` state is restored before entities are deserialized.

## Testing

`tests/TestAssertions.gd` is a dependency-free check framework. `tests/Tests.tscn` runs unit and integration suites, including a scripted real-time playthrough that exercises the same central simulation clock as the game. The PCK build is also validated by running that suite from the packed artifact.

## Prototype 0.2 additions

`GameSession` now also wires `WorkplaceSystem`, `HousingSystem`, `LocalizationRepository`, `NotificationLog`, and the interactive `Minimap`. New EventBus commands are `command_center_world`, `command_assign_workers`, `command_unassign_workers`, and `command_wall_toggled`. `WorkplaceSystem` owns only per-building production progress and worker lists; `PopulationManager` still owns villager identity and workplace links, `BuildingManager` still owns instances, and `ResourceManager` remains the sole owner of inventory quantities. `HousingSystem` is a `RefCounted` policy object driven by day events. `NotificationLog` and `LocalizationRepository` are UI-side/read-only helpers and are deliberately not autoloads. `SaveValidator` accepts an optional, validated `workplaces` section while keeping save schema version 1 for backward compatibility.

The self-contained export is produced by the tracked `export_presets.cfg` (`binary_format/embed_pck=true`, `include_filter="*.json"`). The custom `tools/pack_pck.gd` remains available for PCK-only builds and headless validation.

## Status

- **Implemented:** autoloads, composition root, pillar separation, static/runtime split, scheduled simulation, signals, navigation interface, atomic saves, fixed HUD, production/workplace ownership boundary, housing morale policy, UI-side notification/localization helpers, automated tests, PCK and self-contained executable builds.
- **Partially implemented:** richer UI view models, daily profession schedules, graphical verification.
- **Planned:** replayable command log, locale switching, alternative navigation backend.
- **Deferred:** distributed simulation, networking, 3D presentation.
