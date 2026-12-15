# Economy System

## Ownership

`ResourceManager` is the sole owner of inventory quantities. No UI, villager, world, or construction script writes `inventory` directly. `ResourceTransaction` builds an atomic list of debits/credits; `ResourceManager.try_apply()` validates every line before applying any of them.

## Static data

`data/resources/resources.json` defines 14 stable resource IDs with display names, categories, and prototype flags; Prototype 0.2 adds `tools` for the blacksmith/market chain. `ResourceDefinition` is a typed `Resource` loaded by `DefinitionRepository`. `data/config/game_config.json` holds the 0.1 starting baseline (Wood 100, Stone 50, Food 100), small deterministic 0.2 chain stock (Flour 12, Iron 8), and subsistence/housing balance values.

## Transactions

- Every transaction has a stable `source_id`.
- Duplicate `source_id` credits/debits are rejected, preventing duplicate rewards after save/load or repeated simulation ticks.
- Unknown resource IDs, negative quantities, and overdrafts are rejected.
- Failed transactions leave the inventory unchanged and emit `resource_transaction_rejected`.
- Successful changes emit `resource_inventory_changed`; gains also emit `resource_gained` for HUD notifications.

## Woodcutting

`WoodcuttingSystem` reads active `GATHER` tasks whose villagers have reached their work destination. It accumulates scheduled simulation time, applies the centralized seasonal `wood_yield` modifier, harvests from `WorldManager`, and credits Wood through `ResourceManager.credit()` with a unique `gather:x,y:cycle` source ID. If the credit is rejected, the tree amount is refunded. Multiple villagers may gather the same tree; each completed load is distinct.

## Subsistence

`SubsistenceSystem` consumes Food daily through an atomic debit. If Food is insufficient, it applies a configurable health loss through `PopulationManager.apply_food_shortage()` and emits a notification. Seasonal `food_consumption` modifiers are read from `SeasonalEffects`, not hardcoded in the economy loop.

## Prototype 0.2 production chains

`data/resources/resources.json` now defines 14 resources, adding `tools` for the blacksmith/market chain. `data/production/workplaces.json` defines five versioned recipes: quarry and iron mine consume one unit from a stone world node and credit stone/iron; bakery consumes flour + wood and credits bread; blacksmith consumes iron + wood and credits tools; market consumes bread + tools and credits gold. `WorkplaceSystem` links each recipe to a completed building, assigns villagers with the matching profession, applies the centralized seasonal `production_speed` modifier, and commits every inventory recipe through one atomic `ResourceTransaction`. World-node harvests use stable source IDs and are refunded if the output credit is rejected. Production progress, cycle counters, worker lists, and totals are serialized in the optional `workplaces` save section.

## Workplace shift hours

Workplace recipes specify daily shift start and end hours. The default five recipes run from 06:00 to 18:00, with partial overlap calculated for ticks crossing a shift boundary. Only assigned idle workers contribute; production progress is retained while off shift. Manual gathering and construction are not scheduled, and worker travel and hauling remain deferred. See `POPULATION.md` for timekeeping and save behavior.

## Status

- **Implemented:** typed definitions, centralized inventory, atomic transactions, source-ID deduplication, nonnegative validation, woodcutting, daily subsistence, seasonal modifiers, building-linked production chains, HUD events, save/restore of workplace state.
- **Partially implemented:** storage capacity, hauling, personal profession routines, merchant pricing.
- **Planned:** repair/upgrade material chains, configurable recipe UI.
- **Deferred:** complete food chains, taxation, trade routes, full economic simulation.
