# Building System

## Definitions and instances

`BuildingDefinition` is a typed static `Resource` loaded from `data/buildings/buildings.json`: ID, name, category, footprint, costs, construction time, required workers, allowed terrain, visual scene, housing capacity, and buildable flag. `BuildingInstance` stores runtime ID, definition ID, origin, rotation, progress, health, state, assigned workers, cost-deducted flag, and completion-emitted flag. Definitions are never mutated by gameplay.

## Placement

`PlacementManager` owns build mode; `PlacementPreview` draws a world-space ghost with valid/invalid colours. `BuildingManager.validate_placement()` checks boundaries, terrain, resource nodes, and `GridManager` occupancy. `R` rotates the footprint through four quarter-turns. The logical grid is never modified by a preview.

## Atomic cost and construction

`ConstructionManager` creates one `ResourceTransaction` with a stable construction order ID, debits all costs once, then creates the building instance. If instance creation fails, the debit is refunded. `PopulationManager.assign_builders()` gives selected or nearby villagers `BUILD` tasks. `ConstructionManager.on_simulation_tick()` adds `step * builders * labour_multiplier * seasonal construction_speed / construction_time`; a completion guard and `BuildingInstance.completion_emitted` prevent duplicate completion. Completed footprints remain occupied and block navigation.

## Prototype 0.1 buildings

- **Small Keep** — starting civic building, complete, not player-buildable.
- **Small House** — buildable; 2×2, Wood 25 / Stone 5, 12 s, 1 builder.
- **Woodcutter Camp** and **Storehouse** — buildable prototype shells with costs and footprints; their production/capacity effects are deferred.
- **Farm Plot** — data definition only; `buildable = false`.

Prototype 0.2 adds six buildable definitions: Stone Quarry, Iron Mine, Bakery, Blacksmith, Market Stall, and Wall Segment. See the 0.2 section below.

## Prototype 0.2 buildings and workplaces

`data/buildings/buildings.json` now defines 11 buildings. Five new completed buildings register workplaces through `WorkplaceSystem`: Stone Quarry, Iron Mine, Bakery, Blacksmith, and Market Stall. Their recipes live in `data/production/workplaces.json`; worker assignment updates villager profession and `workplace_id`. A 1×1 **Wall Segment** definition and `PlacementManager.repeat_mode` allow continuous placement: after a successful wall placement, build mode stays active until the toggle is released or placement is cancelled. `HousingSystem` sums `housing_capacity` from completed buildings. `BuildingManager.get_total_housing_capacity()` exposes the derived value to the HUD and tests.

## Prototype 0.3: wall connectivity

Completed wall segments are rendered as stone piers joined to completed cardinal neighbors. `BuildingsView` derives a four-direction mask from the current building snapshot, rebuilding its presentation-only index when buildings are refreshed, completed, cleared, or restored. Diagonals, other building types, and unfinished segments do not connect. This changes presentation only: placement, occupancy, costs, saves, and collision behavior are unchanged. There are no gates, combat mechanics, or connected-wall editing tools yet. The drawing is procedural and has not been visually inspected in a graphical window.

## Status

- **Implemented:** typed definitions, instances, grid snapping, rotation, occupancy, terrain/cost validation, preview, one-time deduction, builder contribution, one-time completion, collision bodies, navigation blocking, save/restore, building-linked workplaces, housing capacity effects, wall repeat placement and cardinal connectivity visuals.
- **Partially implemented:** Woodcutter Camp / Storehouse remain placeable prototype shells; wall visuals require graphical verification and repair/upgrade chains are absent.
- **Planned:** daily workplace schedules, storage capacity, repair/upgrade UI, flexible-castle layout tools.
- **Deferred:** advanced flexible-castle construction, full castle simulation.
