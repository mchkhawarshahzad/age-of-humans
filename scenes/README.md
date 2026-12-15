# Scenes

- `main/Main.tscn` — entry point; instantiates `GameSession`.
- `units/Villager.tscn` — reusable `CharacterBody2D` villager scene stub.
- `world/WorldView.tscn` — reusable world presentation root.
- `interface/HUD.tscn` — fixed-screen `CanvasLayer` HUD root.

Most presentation nodes are constructed by `WorldView` and `HUD` at runtime to keep scene files small.
