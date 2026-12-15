# Building System

## Definitions and instances

`BuildingDefinition` is a typed static `Resource` loaded from `data/buildings/buildings.json`: ID, name, category, footprint, costs, construction time, required workers, allowed terrain, visual scene, housing capacity, and buildable flag. `BuildingInstance` stores runtime ID, definition ID, origin, rotation, progress, health, state, assigned workers, cost-deducted flag, and completion-emitted flag. Definitions are never mutated by gameplay.

## Placement

`PlacementManager` owns build mode; `PlacementPreview` draws a world-space ghost with valid/invalid colours. `BuildingManager.validate_placement()` checks boundaries, terrain, resource nodes, and `GridManager` occupancy. `R` rotates the footprint through four quarter-turns. The logical grid is never modified by a preview.

## Atomic cost and construction

`ConstructionManager` creates one `ResourceTransaction` with a stable construction order ID, debits all costs once, then creates the building instance. If instance creation fails, the debit is refunded. `PopulationManager.assign_builders()` gives selected or nearby villagers `BUILD` tasks. `ConstructionManager.on_simulation_tick()` adds `step * builders * labour_multiplier * seasonal construction_speed / construction_time`; a completion guard and `BuildingInstance.completion_emitted` prevent duplicate completion. Completed footprints remain occupied and block navigation.

## Prototype buildings

- **Small Keep** — starting civic building, complete, not player-buildable.
- **Small House** — buildable; 2×2, Wood 25 / Stone 5, 12 s, 1 builder.
- **Woodcutter Camp** and **Storehouse** — buildable prototype shells with costs and footprints; their production/capacity effects are deferred.
- **Farm Plot** — data definition only; `buildable = false`.

## Status

- **Implemented:** typed definitions, instances, grid snapping, rotation, occupancy, terrain/cost validation, preview, one-time deduction, builder contribution, one-time completion, collision bodies, navigation blocking, save/restore.
- **Partially implemented:** Woodcutter Camp / Storehouse are placeable but have no active production or storage simulation; housing capacity is data-only.
- **Planned:** building-linked workplaces, housing/morale effects, repair, upgrade chains, wall-segment placement interface.
- **Deferred:** advanced flexible-castle construction, full castle simulation.
