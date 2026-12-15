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
assets/            original art placeholders (procedural at runtime in 0.1)
scenes/            Main.tscn, reusable scene stubs
scripts/
  core/           enums, config, IDs, autoloads, DefinitionRepository, GameSession
  calendar/       GameClock, CalendarManager, SeasonManager, SeasonalEffects
  camera/         CameraController, CameraCoordinates
  world/           GridManager, TerrainManager, WorldManager, MapGenerator, views
  population/     VillagerData, VillagerTask, Villager, PopulationManager
  economy/        ResourceManager, ResourceTransaction, WoodcuttingSystem, Subsistence
  buildings/      BuildingDefinition, BuildingInstance, BuildingManager
  construction/   PlacementManager, PlacementPreview, ConstructionManager
  pathfinding/     NavigationService interface, AStarNavigationService
  save_system/     SaveValidator, SaveSerializer, SaveManager
  input/           SelectionController, InputRouter
  ui/              HUD, Minimap, ThemeFactory, DragSelectionOverlay
data/              versioned JSON definitions and game_config.json
tests/             custom lightweight test framework, unit + integration tests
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
- `SimulationManager.simulation_tick` drives `GameSession._on_simulation_tick`, which calls calendar, population, woodcutting, and construction in a deterministic order.
- Rendering frame rate is not the simulation clock. Needs are updated in scheduled daily batches; path requests are rate-limited and retried on a cooldown.

## World and navigation

`GridManager` owns logical cells, occupancy, bounds, and coordinate conversion. `WorldManager` owns terrain and resource nodes. `WorldView`, `TerrainManager`, `ResourceNodeView`, `BuildingsView`, `WorldBoundaryView`, and `PlacementPreview` are presentation-only. `NavigationService` is an abstract contract; `AStarNavigationService` implements it with Godot 4.8 `AStarGrid2D`. Economy and profession systems never depend on the concrete pathfinder.

## Camera and HUD

`CameraController` sets `ignore_rotation = false` (required in Godot 4.8) and uses discrete quarter-turns. `CameraCoordinates` centralizes screen↔world and direction transforms. Villager nodes counter-rotate so character art stays upright. The HUD is a `CanvasLayer`; logical world coordinates never change with camera orientation.

## Persistence

`GameSession.serialize()` produces a schema-versioned dictionary. `SaveValidator` checks required fields before `SaveManager` writes a `.tmp` file, re-validates it, backs up the previous save, and atomically renames. A failed save or malformed load leaves the active session and any existing valid save untouched. Stable `IdGenerator` state is restored before entities are deserialized.

## Testing

`tests/TestAssertions.gd` is a dependency-free check framework. `tests/Tests.tscn` runs unit and integration suites, including a scripted real-time playthrough that exercises the same central simulation clock as the game. The PCK build is also validated by running that suite from the packed artifact.

## Status

- **Implemented:** autoloads, composition root, pillar separation, static/runtime split, scheduled simulation, signals, navigation interface, atomic saves, fixed HUD, automated tests.
- **Partially implemented:** minimap (read-only placeholder), data-only definitions for deferred systems.
- **Planned:** replaceable alternative navigation backend, richer UI view models, replayable command log.
- **Deferred:** distributed simulation, networking, 3D presentation.
