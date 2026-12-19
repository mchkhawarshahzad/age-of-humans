# world

This directory is part of the Age of Humans project structure. See `documentation/ARCHITECTURE.md`.

## Unit effects in 2D (`Effects2D`)

Child of `WorldView`. Wood chips, stone sparks and hammer dust follow workers
in view (one swing roughly every 0.9 s), hit sparks come from
`MilitarySystem.attack_performed`, and a poof / dust cloud marks every new
villager, soldier and raider. One capped list of tiny rectangles and circles
(400 at most); silent in the 3D view and for 0.6 s after a new game or load.

## Fog of war

`FogOfWar` tracks which cells the player has explored (remembered, dimmed) and which
are in sight right now (buildings, villagers, soldiers, towers and the keep see up to
6-14 cells). It is updated twice a second from `GameSession._fog_sources`. Views:
`FogView2D` (2D), a dark sheet over the 3D ground, and the minimap. Enemy units are
hidden outside sight and enemy buildings outside explored ground
(`MilitarySystem.apply_fog` sets `Raider.visible`). Nothing in the simulation depends on
it; towers and soldiers still engage what they cannot "see". Saved in the game; old
saves show the whole map. `set_enabled(false)` turns it off.
