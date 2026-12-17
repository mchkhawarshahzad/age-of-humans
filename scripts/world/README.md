# world

This directory is part of the Age of Humans project structure. See `documentation/ARCHITECTURE.md`.

## Unit effects in 2D (`Effects2D`)

Child of `WorldView`. Wood chips, stone sparks and hammer dust follow workers
in view (one swing roughly every 0.9 s), hit sparks come from
`MilitarySystem.attack_performed`, and a poof / dust cloud marks every new
villager, soldier and raider. One capped list of tiny rectangles and circles
(400 at most); silent in the 3D view and for 0.6 s after a new game or load.
