# Age of Humans — Prototype 0.1: The First Settlement

An original, single-player, 2D HD medieval RTS prototype for Linux, written in statically typed GDScript for Godot 4.8. The goal of this milestone is a playable first settlement: generate a deterministic grassland world, move and rotate the camera, select and command five individually simulated villagers, gather wood, manage resources, construct a house, advance through seasons, and save/restore the settlement.

> All artwork is original and procedurally drawn at runtime. No proprietary sprites, UI, maps, sounds, or names from commercial RTS titles are used. See `LICENSE` (MIT).

## Status

**Implemented:** foundation, deterministic world, four-orientation camera, fixed HUD, villager selection/movement, atomic economy, woodcutting, building placement/construction, seasonal calendar, pause/speed, versioned save/load, automated tests, and a Linux PCK build.

**Partially implemented:** population lifecycle foundation, data-driven professions, strategic minimap, and building definitions for deferred production chains.

**Deferred:** military combat, enemies, multiplayer, advanced castle construction, full lifecycle, complete food chains, technology tree, campaign, and final art/audio. See `documentation/ROADMAP.md`.

## Requirements

- Linux (Ubuntu 24.04+ target)
- Godot **4.8** with the **GL Compatibility** renderer
- No third-party runtime dependencies

The sandbox used for development had no system Godot, so a stripped 4.8-stable `template_release` binary was built from source for headless validation. That binary is not part of the repository.

## Launch

From the project root:

```bash
godot4 --path .
```

Or launch the packed build (after generating the PCK):

```bash
godot4 --headless --path . --script res://tools/pack_pck.gd
./build/run-linux.sh
```

If your binary is named `godot` instead of `godot4`, substitute accordingly. `build/run-linux.sh` also accepts `GODOT_BIN=/path/to/godot4`.

## Controls

| Action | Input |
| --- | --- |
| Pan camera | `WASD` or screen edge |
| Rotate world | `Q` / `E` (0° / 90° / 180° / 270°) |
| Zoom | Mouse wheel |
| Center on selection | `Space` |
| Select villagers | Left-click or left-drag; `Shift` adds to selection |
| Move selected villagers | Right-click, or `2` then left-click |
| Gather wood | `3` then left-click a tree |
| Build | `4`, choose a building, left-click a valid tile |
| Rotate building preview | `R` |
| Assign builders | Select villagers, then **Assign Builders** |
| Cancel / deselect | `Esc` |
| Speed | `0`/`P` pause, `F1` 1×, `F2` 2×, `F3` 4×, or HUD buttons |
| Save / load / new | `Ctrl+S` / `Ctrl+L` / `Ctrl+N`, or HUD buttons |

The HUD is a fixed `CanvasLayer`; world rotation never changes logical coordinates, villager positions, or HUD placement.

## Tests

```bash
godot4 --headless --rendering-method dummy --audio-driver Dummy \
  --fixed-fps 60 --path . res://tests/Tests.tscn
```

This runs the lightweight custom test framework in `tests/` (201 checks at the time of this milestone). It covers world determinism, all four camera orientations, selection, movement, economy transactions, woodcutting, construction, seasons, pause/speed, save/load, invalid saves, and a scripted real-time playthrough.

Quick project smoke test:

```bash
godot4 --headless --rendering-method dummy --audio-driver Dummy --path . --quit
```

## Documentation

- `documentation/GDD.md` — game design and finalized decisions
- `documentation/ARCHITECTURE.md` — pillars, composition root, data flow
- `documentation/IMPLEMENTATION.md` — actual status, engine build, commands
- `documentation/PROTOTYPE_01.md` — milestone report and acceptance mapping
- `documentation/ECONOMY.md`, `POPULATION.md`, `SEASONS.md`, `BUILDING_SYSTEM.md`, `CAMERA_SYSTEM.md`
- `documentation/ROADMAP.md` — phases and next milestone

## License

MIT. See `LICENSE`.
