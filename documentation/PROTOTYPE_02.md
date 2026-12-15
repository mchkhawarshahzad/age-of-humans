# Progress Report — Prototype 0.2: Workplaces, Walls and Export Scaffolding

Date: 2026-12-15 UTC

Branch: `arena/37bdd074-age-of-humans`

Engine validated: Godot `4.8.stable.custom_build` (source-built editor and matching source-built export template)

## 1. Work completed

Prototype 0.2 extends the merged Prototype 0.1 vertical slice without changing its fixed decisions: the 128×128 deterministic world, four-orientation camera, five starting villagers, centralized atomic economy, versioned save/load, and classic fixed HUD all remain intact.

New work:

- **Linux x86_64 export configuration**, exercised headlessly with an embedded PCK using a source-built Godot 4.8-stable editor and custom `linux_release.x86_64` template. That particular binary has no graphical renderer and is not a playable windowed build. `export_presets.cfg` now embeds the PCK and includes all JSON data through `include_filter="*.json"`.
- **Building-linked production chains**: quarry → stone, iron mine → iron, bakery → bread, blacksmith → tools, market → gold. Each chain is a versioned `WorkplaceDefinition` with inputs, output, yield, cycle length, profession, and worker capacity. `WorkplaceSystem` assigns villagers to completed buildings, applies the centralized seasonal `production_speed` modifier, and commits every recipe through one atomic `ResourceTransaction`. Stone-node harvests are refunded if a credit is rejected.
- **Workforce/HUD integration**: selected villagers can be assigned or unassigned from a selected workplace. Assignment updates `VillagerData.workplace_id` and profession. The right panel shows workplace profession, output, worker count, cycle progress, and lifetime production.
- **Housing and morale**: completed buildings' `housing_capacity` is summed by `HousingSystem`; a configurable daily morale bonus applies while beds are available and a per-missing-bed penalty applies when overcrowded. The HUD top bar shows `Population current / capacity`.
- **Interactive minimap**: left-click or drag on the minimap emits `command_center_world(world_position)`; `GameSession` clamps and centers the camera. The viewport rectangle and seasonal tint still update as before.
- **Notification history**: `NotificationLog` keeps a bounded 32-entry UI-side history with calendar labels; a toggleable `RichTextLabel` shows the eight most recent entries. This is presentation state, deliberately not part of the save schema.
- **Wall-segment interface**: a 1×1 `Wall Segment` building and a repeat-placement toggle. While active, successful placements keep build mode alive so adjacent segments can be placed without reselecting the tool.
- **Localization scaffolding**: `localization/strings.en.json` plus `LocalizationRepository` with active/fallback locales and deterministic key fallback. HUD labels, toolbar/speed/session buttons, panel titles, and the controls hint use it.
- **500-villager benchmark**: `tests/Benchmark.tscn` spawns 500 villagers, runs 100 scheduled population ticks plus 10 day events, and reports elapsed time and a pass/fail threshold.
- **Expanded test suite**: six new suites cover the minimap, notification history, housing, localization, production chains, and wall segments.

All art remains original and procedurally drawn at runtime. No proprietary assets were introduced. A full original sprite/audio pass remains deferred.

## 2. Architecture additions

- `scripts/production/WorkplaceDefinition.gd` — static, versioned recipe blueprint.
- `scripts/production/WorkplaceSystem.gd` — per-building workers, progress, cycle counters, production totals, and atomic transaction commits.
- `scripts/population/HousingSystem.gd` — derived capacity and day-boundary morale effects.
- `scripts/ui/NotificationLog.gd` — bounded presentation history.
- `scripts/core/LocalizationRepository.gd` — locale catalog loader with fallback.
- `data/production/workplaces.json`, `localization/strings.en.json` — new versioned data.
- `EventBus` commands: `command_center_world`, `command_assign_workers`, `command_unassign_workers`, `command_wall_toggled`.
- `PlacementManager.repeat_mode` and `set_repeat_mode()` for wall segments.
- `WorldManager` stone-node harvest/refund helpers; `PopulationManager.assign_workplace()` / `clear_workplace()`.
- `SaveValidator` accepts an optional, validated `workplaces` section. Save schema remains **version 1**; older valid saves without that section still load.

## 3. Validation executed

| Check | Result |
| --- | --- |
| `gdformat --check $(find scripts tests tools -name '*.gd' -print)` | **78 files unchanged** |
| `python3 tools/prepare_headless_cache.py` | wrote `.godot/global_script_class_cache.cfg` with **70 classes** |
| Source project headless boot | exit 0, no script errors |
| Source `res://tests/Tests.tscn` | **318 checks, 0 failures** |
| `res://tests/Benchmark.tscn` | 500 villagers, 100 ticks + 10 day events, **48.974 ms total / 0.4897 ms per tick-equivalent (including day events), PASS** |
| PCK regeneration | `Packed 161 files into /home/user/age-of-humans/build/age-of-humans.pck` |
| PCK headless boot (`--quit-after 600`) | exit 0 |
| PCK test suite | **318 checks, 0 failures** |
| Self-contained executable headless boot | exit 0 |
| Self-contained executable test suite | **318 checks, 0 failures** |
| `build/run-linux.sh` headless launch | exit 0 |

The two expected `ERROR: Parse JSON failed. Error at line 0: Expected key` lines come from the intentional malformed-save rejection tests, not unresolved runtime errors.

## 4. Build artifact

`build/age-of-humans.x86_64` was generated locally as a 32 MB, headless-only Linux x86_64 executable with an embedded PCK. It is generated output and is Git-ignored via `build/*.x86_64`; the tracked `export_presets.cfg` and source data are sufficient to regenerate it with a Godot 4.8 editor and matching export templates.

Because official prebuilt 4.8 editor/template downloads remained unreachable in this sandbox, both the editor and template were built from the 4.8-stable source tarball. The resulting binaries report `4.8.stable.custom_build`. They are validation tooling, not repository assets. The custom editor reported missing fontconfig support while exporting; the export completed, but these diagnostics further limit what this environment verifies.

## 5. Known limits

- **No graphical playable export or visual playtest**: no X server / Xvfb is available in this sandbox, and the validation template was built with `opengl3=no`. An OpenGL-enabled Godot 4.8 editor and matching template are required to generate a windowed build. Headless boot, packed boot, coordinate/HUD geometry tests, and the full automated suite pass; windowed appearance and input feel have not been visually inspected.
- **Production is abstract and cycle-based, not schedule-based**: assigned idle villagers produce without travelling to workplaces or resource nodes; baker/blacksmith/merchant professions have building-linked recipes, but no daily shift schedules, hauling, or staffing simulation.
- **Improved selection feedback** beyond the existing drag overlay and the new minimap interaction remains future work.
- **Original sprite/audio pass** remains deferred; all visuals are still procedural placeholders.
- Storage capacity, repair, upgrade chains, full food chains, advanced flexible-castle simulation, combat, enemies, multiplayer, full lifecycle, technology tree, and campaign remain deferred.

## 6. Status

- **Implemented:** headless embedded-PCK export validation, interactive minimap, notification history, housing/morale, building-linked production chains, wall repeat placement, localization scaffolding, 500-villager benchmark, 318-check automated suite, save/load compatibility.
- **Partially implemented:** graphical export and verification, profession schedules, selection feedback richness, art/audio polish.
- **Deferred:** out-of-scope systems listed in `GDD.md` and `ROADMAP.md`.
