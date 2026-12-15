# Game Design Document — Age of Humans

## Vision

A long-term, original medieval civilization and kingdom-building RTS for Linux. Prototype 0.1 is a vertical slice of the first settlement, not a tutorial or tech demo. It prioritizes modular simulation, deterministic state, and classic RTS readability over final art or content volume.

## Finalized decisions

These decisions are fixed for Prototype 0.1. A technical reason and approval are required before changing them.

| Decision | Value |
| --- | --- |
| Calendar | Real-time, 30 days/season, 4 seasons, 120 days/year, configurable |
| Population | Individually simulated villagers, 5 starting villagers |
| Building placement | Hybrid: data-driven footprints with grid snapping and live preview |
| Camera | Rotatable at 0° / 90° / 180° / 270° |
| World | Continuous 128×128 logical cells, 32 world units/cell |
| Starting resources | Wood 100, Stone 50, Food 100 |
| Starting structure | One small keep |
| Map | Grassland with trees and stone deposits; water disabled in 0.1 |
| Enemies | None |
| Stone production | Not required |
| Engine | Godot 4.8, statically typed GDScript, GL Compatibility |

## Five pillars

1. **Civilization** — population, identity, needs, professions, lifecycle foundation.
2. **Economy** — resource definitions, centralized inventory, atomic transactions, subsistence, woodcutting.
3. **Construction** — building definitions, placement, occupancy, builder labour, completion.
4. **Seasons** — deterministic calendar, centralized seasonal modifiers, speed control.
5. **Military** — interface and definitions only in 0.1; combat and enemies are out of scope.

The pillars are architecturally independent. They communicate through `EventBus` signals and well-defined manager interfaces, coordinated by `GameSession`. UI publishes commands; simulation publishes facts. No pillar mutates another pillar's private state directly.

## Core loop

Generate a seeded world → explore with the rotatable camera → select villagers → command movement or wood gathering → spend resources on a house → assign builders → advance seasons → save and restore.

## Prototype acceptance focus

- 128×128 deterministic world with visible boundaries and walkability.
- All four camera orientations, zoom, pan, fixed HUD, and orientation-independent selection/placement.
- Five unique villagers, single/group selection, destination arrival, in-bounds movement, multiple simultaneous movers.
- Nonnegative inventories, rejected invalid transactions, no duplicate gathering rewards.
- Valid/invalid placement, one-time resource deduction, builder contribution, one-time completion, occupancy.
- Spring → Summer → Autumn → Winter → Spring of the next year; pause and configurable speed.
- Save/load preserves world, IDs, positions, professions, buildings, resources, calendar, camera; invalid saves never overwrite valid data.

## Art and licensing

Most visuals are generated procedurally at runtime; the initial keep, house, woodcutter camp, storehouse and oak sprites are AI-generated for this project, with procedural fallbacks. No Stronghold or Age of Empires assets, names, UI artwork, or maps are used.

## Prototype 0.2 scope

Prototype 0.2 keeps all finalized 0.1 decisions unchanged and adds building-linked production chains, housing/morale, interactive minimap pan, notification history, wall repeat placement, localization scaffolding, a 500-villager benchmark, and an embedded-PCK Linux export preset verified headlessly. Starting stock now includes small deterministic amounts of flour and iron for the new chains; the 0.1 baseline of Wood 100 / Stone 50 / Food 100 is unchanged. Save schema remains version 1 with an optional, validated `workplaces` section. The milestone report is `PROTOTYPE_02.md`.

## Status

- **Implemented:** 0.1 core loop and finalized decisions; 0.2 production chains, workplaces, housing effects, minimap interaction, notification history, wall segments, localization scaffolding, benchmark, headless embedded-PCK export validation.
- **Partially implemented:** population lifecycle foundation, daily profession schedules, graphical export and verification, selection feedback richness, final art/audio.
- **Planned:** richer schedules, storage/hauling, locale switching, original sprite/audio pass, scalable pathfinding work.
- **Deferred:** military combat, enemy AI, multiplayer, diplomacy, complete tech tree, advanced castle construction, full lifecycle, complete food chains, campaign, procedural historical scenarios.
