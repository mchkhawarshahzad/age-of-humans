# Population System

## Individual state

`VillagerData` is a typed `Resource` with stable ID, name, age, home, workplace, profession, health, hunger, warmth, morale, position, activity, life stage, and current `VillagerTask`. `PopulationManager` owns the dictionary of villagers; `Villager` (`CharacterBody2D`) only presents and moves one villager. Names come from original, data-driven lists in `data/units/villager_names.json`.

## Professions

`data/professions/professions.json` defines ten professions (Farmer, Woodcutter, Stone miner, Iron miner, Builder, Baker, Blacksmith, Merchant, Hunter, Soldier). Prototype 0.1 enabled only Woodcutter and Builder; Prototype 0.2 enables seven: Woodcutter, Builder, Stone miner, Iron miner, Baker, Blacksmith, and Merchant. Commanding a gather or build task assigns the corresponding prototype profession; workplace assignment sets the linked profession. Farmer, Hunter, and Soldier definitions remain retained for extension without pretending their loops exist.

## Needs and lifecycle

Needs are updated on day boundaries in scheduled batches (`simulation.needs_update_batch`), not every render frame. Hunger, warmth, health, and morale use centralized config and seasonal `warmth_loss` / `health_recovery` modifiers. `get_life_stage()` provides a Child / Adult / Elder foundation; births, aging out, death, and family simulation are deferred.

## Tasks and movement

`VillagerTask` records task type, label, target cell, target building, destination, work accumulator, harvest cycle, and completion. `PopulationManager` commands move, gather, and build tasks; `NavigationService` supplies paths. If a path request is rate-limited or denied, a per-villager tick cooldown retries it instead of spamming AStar. Villagers counter-rotate with the camera so their art stays upright; logical positions never change.

## Selection

`SelectionController` supports single click, additive `Shift` selection, and screen-space drag rectangles transformed through `CameraCoordinates`. Group commands fan out destinations. The HUD reads `get_villager_info()` snapshots.

## Prototype 0.2 workplaces and housing

Seven professions are now `prototype_enabled`: woodcutter, builder, stone miner, iron miner, baker, blacksmith, and merchant. `PopulationManager.assign_workplace()` links a villager to a completed building and updates the profession; `clear_workplace()` removes the link. `WorkplaceSystem` owns only the per-building worker list and production progress. `HousingSystem` sums `housing_capacity` from completed buildings and applies a configurable daily morale bonus while beds are available, or a per-missing-bed penalty when overcrowded. The HUD shows `Population current / capacity`. `tests/Benchmark.tscn` measures 500 villagers over 100 scheduled population ticks and 10 day events; the last result was 48.974 ms total / 0.4897 ms per tick-equivalent (including day events).

## Status

- **Implemented:** five starting villagers, unique IDs/names, data-driven prototype professions, individual needs, scheduled updates, tasks, movement, multi-mover paths, single/group selection, workplace assignment, housing/morale effects, 500-villager benchmark, save/restore of full villager state.
- **Partially implemented:** lifecycle stage calculation; daily profession schedules and demographic simulation are absent.
- **Planned:** family trees, path smoothing, richer workplace staffing UI.
- **Deferred:** full lifecycle, complete food-chain needs, soldier behaviour.
