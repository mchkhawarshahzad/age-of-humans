# Economy System

## Ownership

`ResourceManager` is the sole owner of inventory quantities. No UI, villager, world, or construction script writes `inventory` directly. `ResourceTransaction` builds an atomic list of debits/credits; `ResourceManager.try_apply()` validates every line before applying any of them.

## Static data

`data/resources/resources.json` defines 13 stable resource IDs with display names, categories, and prototype flags. `ResourceDefinition` is a typed `Resource` loaded by `DefinitionRepository`. `data/config/game_config.json` holds starting inventory (Wood 100, Stone 50, Food 100) and subsistence balance values.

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

## Status

- **Implemented:** typed definitions, centralized inventory, atomic transactions, source-ID deduplication, nonnegative validation, woodcutting, daily subsistence, seasonal modifiers, HUD events.
- **Partially implemented:** resource categories for deferred food-chain items are data-only.
- **Planned:** storage capacity, hauling to storehouses, merchant pricing, production recipes per building.
- **Deferred:** complete food chains, iron/gold production, taxation, trade routes.
