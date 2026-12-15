# Milestone Report — Prototype 0.1: The First Settlement

Date: 2026-12-15 UTC
Branch: `arena/35f10d3d-age-of-humans`
Engine validated: Godot `4.8.stable.custom_build` (source-built stripped template)

## 1. Implemented work

A launchable Linux Godot 4 project that generates a deterministic 128×128 grassland world, renders it with `TileMapLayer`, spawns five unique villagers and one small keep, supports a four-orientation rotatable camera with a fixed classic-RTS HUD, allows single/group selection and commands, gathers wood through centralized atomic transactions, constructs a house with builder labour, advances through four seasons at configurable speeds, and saves/restores the full settlement with graceful invalid-file handling.

Architectural work: five independent pillars communicating through `EventBus` and manager interfaces; static JSON/`Resource` definitions separated from runtime state; real-time fixed-step simulation clock; replaceable `NavigationService`; scheduled need updates; rate-limited path requests; no direct inventory mutation from arbitrary scripts; no duplicated game state in the HUD; atomic versioned persistence.

## 2. Files created / modified

See `IMPLEMENTATION.md` for the complete categorized list. Highlights: `project.godot`, `README.md`, `LICENSE`, `export_presets.cfg`, 7 versioned JSON data files, 66 formatted GDScript files across `scripts/`, `tests/`, and `tools/`, 4 scenes, `tools/prepare_headless_cache.py`, `tools/pack_pck.gd`, `build/run-linux.sh`, and the documentation set in `documentation/`.

## 3. Tests executed and results

| Test | Command / context | Result |
| --- | --- | --- |
| Headless boot | `godot --headless --rendering-method dummy --audio-driver Dummy --path . --quit` | Pass; no errors |
| Full suite | `godot ... res://tests/Tests.tscn` | **201 checks, 0 failures** |
| Definitions/config | `test_definitions.gd` | 17 checks pass |
| World/grid | `test_world.gd` | 17 checks pass |
| Camera | `test_camera.gd` | 35 checks pass |
| Population/movement | `test_population.gd` | 18 checks pass |
| Economy | `test_economy.gd` | 17 checks pass |
| Construction | `test_construction.gd` | 23 checks pass |
| Calendar/speed | `test_calendar.gd` | 16 checks pass |
| Persistence | `test_persistence.gd` | 26 checks pass |
| Scripted playthrough | `test_playthrough.gd` | 32 checks pass |
| PCK boot | `--main-pack build/age-of-humans.pck --quit-after 600` | Pass; no errors |
| PCK full suite | `--main-pack ... --scene res://tests/Tests.tscn` | **201 checks, 0 failures** |
| Launcher | `GODOT_BIN=... ./build/run-linux.sh --headless ...` | Pass; no errors |
| Format | `gdformat --check $(find scripts tests tools -name '*.gd')` | 66 files unchanged |

Expected JSON parse errors appear twice in persistence tests because the suite deliberately writes malformed save text to prove rejection. They are not product defects.

## 4. Acceptance criteria mapping (§18)

- **World:** 128×128 cells, deterministic seed, visible boundaries, walkability, resource nodes — verified.
- **Camera:** all four orientations, zoom, pan, fixed HUD, selection and placement at each orientation — verified.
- **Population:** 5 unique IDs/names/professions, single/group selection, destination arrival, in-bounds movement, multiple simultaneous movers — verified.
- **Economy:** starting totals, nonnegative inventory, rejected overdraft/unknown-resource/duplicate-source transactions, no duplicate wood rewards, multi-villager gathering — verified.
- **Construction:** valid/invalid placement, one-time deduction, duplicate placement rejected, builder contribution, completion once, occupancy — verified.
- **Seasons:** Spring→Summer→Autumn→Winter→Spring next year, pause, 1×/2×/4× fixed steps — verified.
- **Save/load:** world seed, IDs, positions, professions, buildings/progress/workers, resources, calendar, camera position/orientation, settings; malformed/invalid saves rejected without overwriting — verified.
- **Playthrough:** real-time gathering, construction, season advance, save/restore through the public autoload API — verified.

## 5. Known issues

- No official self-contained Linux executable export was produced; export templates and an editor build were unavailable in the sandbox. A validated PCK, launcher, and `export_presets.cfg` are provided.
- Graphical rendering was not visually inspected because the validation binary was built with `opengl3=no`; an official 4.8 GL Compatibility build is required for the playable window.
- Minimap is read-only; click-to-pan is not implemented.
- Final art, audio, animation, and localization are placeholders or absent.
- 500+ villager performance has not been benchmarked.
- Deferred professions/buildings have definitions but no production simulation.

## 6. Deferred work

Full military combat, enemy AI, multiplayer, advanced diplomacy, complete technology tree, advanced castle construction, full lifecycle, complete food chains, campaign, procedural historical scenarios, and final asset production. Wall-segment placement is an interface-only candidate for the next milestone.

## 7. Exact launch commands

```bash
# From source, with official Godot 4.8
godot4 --path .

# Generate and run the Linux PCK
godot4 --headless --path . --script res://tools/pack_pck.gd
./build/run-linux.sh

# Headless validation
godot4 --headless --rendering-method dummy --audio-driver Dummy --path . --quit
godot4 --headless --rendering-method dummy --audio-driver Dummy --fixed-fps 60 --path . res://tests/Tests.tscn
```

## 8. Next milestone

Prototype 0.2 work has since been started. See `PROTOTYPE_02.md` for the headless-tested embedded-PCK export preset, production chains, interactive minimap, housing/morale, 500-villager benchmark, wall segments, localization scaffolding, and remaining limits. Graphical verification and the original art/audio pass remain future work.
