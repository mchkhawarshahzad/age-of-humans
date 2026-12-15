# Population System

## Individual state

`VillagerData` is a typed `Resource` with stable ID, name, age, home, workplace, profession, health, hunger, warmth, morale, position, activity, life stage, and current `VillagerTask`. `PopulationManager` owns the dictionary of villagers; `Villager` (`CharacterBody2D`) only presents and moves one villager. Names come from original, data-driven lists in `data/units/villager_names.json`.

## Professions

`data/professions/professions.json` defines ten professions (Farmer, Woodcutter, Stone miner, Iron miner, Builder, Baker, Blacksmith, Merchant, Hunter, Soldier). Only Woodcutter and Builder are `prototype_enabled` in 0.1. Commanding a gather or build task assigns the corresponding prototype profession. Other definitions are retained for extension without pretending their production loops exist.

## Needs and lifecycle

Needs are updated on day boundaries in scheduled batches (`simulation.needs_update_batch`), not every render frame. Hunger, warmth, health, and morale use centralized config and seasonal `warmth_loss` / `health_recovery` modifiers. `get_life_stage()` provides a Child / Adult / Elder foundation; births, aging out, death, and family simulation are deferred.

## Tasks and movement

`VillagerTask` records task type, label, target cell, target building, destination, work accumulator, harvest cycle, and completion. `PopulationManager` commands move, gather, and build tasks; `NavigationService` supplies paths. If a path request is rate-limited or denied, a per-villager tick cooldown retries it instead of spamming AStar. Villagers counter-rotate with the camera so their art stays upright; logical positions never change.

## Selection

`SelectionController` supports single click, additive `Shift` selection, and screen-space drag rectangles transformed through `CameraCoordinates`. Group commands fan out destinations. The HUD reads `get_villager_info()` snapshots.

## Status

- **Implemented:** five starting villagers, unique IDs/names, data-driven prototype professions, individual needs, scheduled updates, tasks, movement, multi-mover paths, single/group selection, save/restore of full villager state.
- **Partially implemented:** lifecycle stage calculation and home/workplace fields; no demographic simulation.
- **Planned:** profession schedules, workplace assignment effects, housing capacity, family trees, path smoothing.
- **Deferred:** full lifecycle, complete food-chain needs, soldier behaviour, 500+ benchmark.
