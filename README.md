# Age of Humans

An original, single-player medieval colony and defence RTS for Linux, written in statically typed GDScript for Godot 4.8. It is rendered entirely in 3D (the old flat 2D view was removed) and has a data-driven economy, population, defence and combat model.

> No proprietary sprites, UI, maps, sounds or names from commercial games are used. Procedural art is generated in code; optional third-party models (Quaternius, CC0/free licence, quaternius.com) live in `assets/models/props/`. See `LICENSE` (MIT), `assets/README.md` and `assets/ART_GUIDE.md`.

## What is in the game

- **Settlement:** 128×128 deterministic map with grass, forest, fertile meadow, hills, marsh, rivers, lakes with islands, and mountain ranges; four seasons, weather, day/night shifts.
- **Economy:** woodcutting, quarry, iron and gold mines; wheat farm → mill → bakery; sheep pens, cattle pastures, orchards, fishing huts (on a shore) and hunting lodges; smithy and market. Villagers haul goods (wood to the nearest woodcutter camp, then a storehouse, then the keep; stone and iron to a storehouse, else the keep; food to granaries). Storage groups are capped.
- **People:** housing and growth, popularity, taxes and per-food rations (granary and keep cards), professions with visible tools.
- **Defence and combat:** scheduled raid waves, winter wolf packs, barracks (spearmen or archers), walls (drag a row), gates, watch towers with three upgrade levels, flying arrows, combat poses, corpses, hover and selection health bars; villagers fight back with their trade tools.
- **Kingdom:** research tree (`T`), market trading for gold (`B`), taverns and chapels that raise popularity, raider archers from wave 3.
- **Game flow:** objectives panel, victory (40 villagers and 3 raid waves faced, no raiders left) and defeat (no villagers), three save slots plus autosave, in-game help (`H`).
- **Sound:** synthesised effects, a music loop and birdsong; volume sliders in the Menu, `M` to mute.
- **3D art:** textured trees, bushes, flowers and rocks from the nature pack, animated villagers and raiders (walk, run, work, fight, die), fish and dolphins in lakes, textured ground, animated water, authored-model slots (`.glb/.gltf/.fbx/.obj/.blend`), animals, boats and mega-kit houses with automatic scale fitting.

**Not yet:** multiplayer, campaign, final audio and hand-painted art, sieges by raiders on the keep itself. Balance numbers (raids, defence, upgrades, victory goals) are first guesses awaiting play-testing. See `documentation/ROADMAP.md`.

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

After pulling new models or scripts run `godot4 --headless --import --path .` once.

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
| Place a wall row | Pick the wall, then press, drag in a straight line and release; select a wall to turn it into a gate or upgrade all walls |
| Notification history and language | **Menu** (top right) |
| Cancel / deselect | `Esc` |
| Speed | `0`/`P` pause, `F1` 1×, `F2` 2×, `F4` 4×, or the top-left speed buttons |
| Save / load / new | `Ctrl+S` / `Ctrl+L` / `Ctrl+N`; pick the slot with the Slot button in the Menu (autosave every 3 days) |
| Help | `H` |

The HUD is a fixed `CanvasLayer`; world rotation never changes logical coordinates, villager positions, or HUD placement. Building details appear in a card beside the selected building; language and the notification log live in the top-right Menu. Hover a build tile to see its name and cost; the bottom build bar has its own scrollbar.

## Tests and benchmark

```bash
godot4 --headless --rendering-method dummy --audio-driver Dummy \
  --fixed-fps 60 --path . res://tests/Tests.tscn
```

The lightweight custom test framework covers world determinism, all four camera orientations, selection, movement, economy transactions, woodcutting, construction, seasons, pause/speed, save/load, invalid saves, minimap pan, notification history, housing, localization, production chains, workplace shifts, HUD layout and scrolling, optional sprite loading and fallbacks, wall segments and their connectivity, and a scripted real-time playthrough.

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
- `assets/ART_GUIDE.md` — model and texture slots, props and licences
- `documentation/ECONOMY.md`, `POPULATION.md`, `SEASONS.md`, `BUILDING_SYSTEM.md`, `CAMERA_SYSTEM.md`
- `documentation/ROADMAP.md` — phase status and next milestone

## License

MIT. See `LICENSE`.
