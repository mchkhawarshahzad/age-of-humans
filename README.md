# Age of Humans — Prototype 0.2: Workplaces, Walls and a Self-Contained Build

An original, single-player, 2D HD medieval RTS prototype for Linux, written in statically typed GDScript for Godot 4.8. Prototype 0.1 delivered the playable first settlement; Prototype 0.2 adds building-linked production, housing morale, an interactive minimap, notification history, wall-segment placement, localization scaffolding, a 500-villager benchmark, and an embedded-PCK Linux export configuration.

> Most artwork is procedurally drawn at runtime. The keep, house, woodcutter camp, storehouse, bakery, smithy, quarry, iron mine, market and oak use AI-generated sprites created for this project, with procedural fallbacks. No proprietary sprites, UI, maps, sounds, or names from commercial RTS titles are used. See `LICENSE` (MIT) and `assets/README.md`.

## Status

**Implemented:** deterministic 128×128 world; four-orientation camera with fixed HUD; five unique villagers; selection/movement; centralized atomic economy; woodcutting; house construction with builders; Spring→Summer→Autumn→Winter calendar; pause/1×/2×/4×; versioned save/load with malformed-file rejection; classic-RTS HUD; automated tests; PCK build; and an embedded-PCK Linux export preset tested headlessly.

**Prototype 0.2 additions:** quarry/iron/bakery/blacksmith/market production chains with building-linked workers; housing capacity and morale; click/drag minimap camera control; bounded notification history; wall-segment repeat placement; English localization catalog with fallback; 500-villager benchmark.

**Prototype 0.3 in progress:** completed wall segments join visually to completed cardinal neighbors, and the five building-linked workplaces follow configurable daily shifts. The minimap sits in the bottom-left corner under the selection panel, and sprites cover the keep, house, woodcutter camp, storehouse, bakery, smithy, quarry, iron mine, market and oak, with procedural fallbacks. Group selection shows idle/active counts and average health and morale, with localizable group strings and basic one/other count forms. Workplace lookup uses a runtime index, path retries rotate fairly as request slots become available, and partial paths retain their reachable endpoint. Group-selection updates coalesce during bursts; a 600-villager synthetic benchmark exercises assignment, a burst of path requests and simulated retry windows. Villager movement now pauses and scales with the simulation speed. The construction panel offers an English/Spanish selector that persists separately from settlement saves. Building, workplace, resource and villager values have broader HUD coverage; some gameplay messages remain English. Placement status now updates on hover, rotation and inventory changes even while paused, with localized reasons and correctly sized invalid previews. Duplicate invalid-placement notifications have been removed. A top-right Objectives checklist (keep, 500 food, 3 houses, 300 wood; derived from live state, localized EN/ES) starts the move toward a classic town-builder HUD. Farming now works end to end: a Wheat Farm (farmers; stops in winter) feeds a Flour Mill (millers) that feeds the Bakery, and villagers eat bread first (3 rations per loaf) and then raw food; the Food counter and objective show total rations. Right-click with villagers selected builds sites, works workplaces, gathers trees, or moves. Storage is now capped: the keep holds 300 materials, 300 food and 100 goods; a Storehouse adds 400 materials and 150 goods, and a Granary adds 400 food. A full group blocks new deliveries and production pauses until you build more storage (hover a resource in the top bar to see its capacity). A Barracks (military tab) trains soldiers: right-click it with villagers selected (10 wood each, 5 per barracks). Right-click a raider with soldiers selected to attack; idle soldiers also defend themselves, and Stop cancels attack orders. The Menu has a Call Raiders button for testing, and raiders can kill villagers. Soldiers, raiders and combat are prototype-level (no enemy waves yet).

The latest layout and artwork still need a graphical playtest.

**Partially implemented:** production is abstract and cycle-based; workplace shifts do not include personal routines or travel; graphical export and appearance have not been verified. The custom validation template has no OpenGL renderer and cannot launch a graphical game. Selection feedback remains minimal.

**Deferred:** military combat, enemies, multiplayer, advanced castle construction, full lifecycle, complete food chains, technology tree, campaign, and final sprite/audio art. See `documentation/ROADMAP.md`.

## Requirements

- Linux x86_64 (Ubuntu 24.04+ target)
- Godot **4.8** with the **Forward+** renderer (needs Vulkan; falls back to OpenGL/Compatibility without it, losing ambient occlusion)
- Godot 4.8 export templates installed for self-contained executable export
- No third-party runtime dependencies for the exported binary

The sandbox used for development had no system Godot and no reachable official prebuilt editor/template download, so both the editor and export template were built from the Godot 4.8-stable source tarball. Those validation binaries are not part of the repository.

## Launch

From source, first import the project with a Godot 4.8 **editor** binary after a fresh clone or when script classes or assets change:

```bash
godot4 --headless --editor --path . --import
```

Then launch normally (the import step is not needed on every launch):

```bash
godot4 --path .
```

If a launch reports an undeclared project class after an update, close the game and rerun the import command. A runtime-only export template cannot perform the editor import.

Generate and launch a PCK with an external Godot 4.8 runtime:

```bash
godot4 --headless --path . --script res://tools/pack_pck.gd
./build/run-linux.sh
```

`build/run-linux.sh` also accepts `GODOT_BIN=/path/to/godot4`.

Export with a standard OpenGL-enabled Godot 4.8 editor and matching export templates, then launch:

```bash
godot4 --headless --path . --export-release "Linux x86_64"
./build/age-of-humans.x86_64
```

The generated `build/age-of-humans.x86_64` embeds its PCK and is Git-ignored. It requires matching 4.8 export templates at export time, but no external Godot runtime afterward. The custom executable produced in this sandbox is **headless-only**; a graphical export requires an OpenGL-enabled template and has not been tested.

## Controls

| Action | Input |
| --- | --- |
| Pan camera | `WASD` or screen edge |
| Rotate world | `Q` / `E` (0° / 90° / 180° / 270°) |
| Zoom | Mouse wheel |
| Center on selection | `Space` |
| Pan from minimap | Left-click or left-drag the minimap |
| Select villagers | Left-click or left-drag; `Shift` adds to selection |
| Move selected villagers | Right-click, or `2` then left-click |
| Gather wood | `3` then left-click a tree |
| Build | `4` or the Build command, pick a tile in the bottom build bar (tabs: Economy, Military, Infrastructure), left-click a valid tile; scroll the bar for more buildings |
| Rotate building preview | `R` |
| Assign builders / workers | Select villagers, then right-click a construction site or workplace |
| Building options | Left-click a building: a card beside it shows details, hints, **Unassign** and **Demolish** (half the cost is refunded; the keep is protected) |
| Place wall segments | Open **Menu**, toggle **Wall Segment (repeat)**, then left-click adjacent valid tiles |
| Notification history and language | **Menu** (top right) |
| Cancel / deselect | `Esc` |
| Speed | `0`/`P` pause, `F1` 1×, `F2` 2×, `F3` 4×, or the top-left speed buttons |
| Save / load / new | `Ctrl+S` / `Ctrl+L` / `Ctrl+N`, or the top-left speed buttons |

The HUD is a fixed `CanvasLayer`; world rotation never changes logical coordinates, villager positions, or HUD placement. Building details appear in a card beside the selected building; language and the notification log live in the top-right Menu. Hover a build tile to see its name and cost; the bottom build bar has its own scrollbar.

## Tests and benchmark

```bash
godot4 --headless --rendering-method dummy --audio-driver Dummy \
  --fixed-fps 60 --path . res://tests/Tests.tscn
```

The lightweight custom test framework passes **758 checks**, covering world determinism, all four camera orientations, selection, movement, economy transactions, woodcutting, construction, seasons, pause/speed, save/load, invalid saves, minimap pan, notification history, housing, localization, production chains, workplace shifts, HUD layout and scrolling, optional sprite loading and fallbacks, wall segments and their connectivity, and a scripted real-time playthrough.

```bash
godot4 --headless --rendering-method dummy --audio-driver Dummy \
  --fixed-fps 60 --path . res://tests/Benchmark.tscn
```

A separate 600-villager synthetic benchmark exercises workplace registration, assignment and a selected-group burst of movement path requests; see `tests/README.md` for its limitations and results.

The 500-villager benchmark runs 100 scheduled population ticks and 10 day events (not rendering, movement or pathfinding); the last measured result was **104.618 ms total / 1.0462 ms per tick-equivalent (including day events) (PASS, unoptimized headless build)**.

Quick project smoke test:

```bash
godot4 --headless --rendering-method dummy --audio-driver Dummy --path . --quit
```

The PCK can be rebuilt and tested from an isolated working directory (set `GODOT_BIN` if necessary) with `./tests/test_packed.sh`. The test prevents source files, including the global class cache, from masking missing packed files. The suite can also run from the PCK or the self-contained executable:

```bash
godot4 --headless --rendering-method dummy --audio-driver Dummy --fixed-fps 60 \
  --main-pack build/age-of-humans.pck --scene res://tests/Tests.tscn

./build/age-of-humans.x86_64 --headless --rendering-method dummy \
  --audio-driver Dummy --fixed-fps 60 --scene res://tests/Tests.tscn
```

## Documentation

- `documentation/GDD.md` — game vision, finalized 0.1 decisions, scope
- `documentation/ARCHITECTURE.md` — pillars, composition root, data flow
- `documentation/IMPLEMENTATION.md` — current implementation status, engine environment, exact commands
- `documentation/PROTOTYPE_01.md` — Prototype 0.1 milestone report
- `documentation/PROTOTYPE_02.md` — Prototype 0.2 milestone report
- `documentation/ECONOMY.md`, `POPULATION.md`, `SEASONS.md`, `BUILDING_SYSTEM.md`, `CAMERA_SYSTEM.md`
- `documentation/ROADMAP.md` — phase status and next milestone

## License

MIT. See `LICENSE`.
