# Implementation Status

## Engine inspection and environment

The repository originally contained only a 16-byte `README.md` and `.git`. No Godot binary was installed, no apt package metadata was available, and official prebuilt 4.8 editor/template downloads were unreachable. Godot 4.8-stable source was downloaded from `codeload.github.com/godotengine/godot` and inspected for the exact 4.8 APIs used by this project: `Camera2D.ignore_rotation` (default `true`), `AStarGrid2D` heuristics and `update()`, `TileMapLayer.set_cell()`, `TileSetAtlasSource`, `Image.create_empty()/fill_rect()`, `ImageTexture.create_from_image()`, `DirAccess` atomic rename helpers, `Color.html()`, `PCKPacker`, and `--rendering-method dummy`.

Two source-built binaries were produced with SCons 4.10.1, `gdtoolkit` 4.8.0, `zstandard`, `scu_build=yes`, `use_sowrap=yes`, `disable_path_overrides=no`, with different feature sets: the release template disables 3D/physics/navigation and OpenGL, while the editor retains editor-required 3D support. Both disable OpenGL and several audio/video features:

- a stripped LinuxBSD `template_release` runtime, `4.8.stable.custom_build`, for headless source/PCK validation;
- a LinuxBSD `editor` binary, also `4.8.stable.custom_build`, for self-contained executable export.

Because template builds do not scan the editor filesystem, `tools/prepare_headless_cache.py` generates `.godot/global_script_class_cache.cfg` from `class_name` declarations before headless runs. The cache is ignored by Git but included in generated PCKs. The source-built template was also copied to `~/.local/share/godot/export_templates/4.8.stable/linux_release.x86_64` (and `linux_debug.x86_64`) so the source-built editor could export. These binaries are validation tooling, not repository assets.

`project.godot` declares `config_version=5` and `PackedStringArray("4.8", "GL Compatibility")`.

## Files created / modified

- **Root:** `README.md`, `LICENSE`, `project.godot`, `icon.svg`, `.gitignore`, `export_presets.cfg`.
- **Data:** `data/config/game_config.json`; `resources/`, `professions/`, `buildings/`, `seasons/`, `world/`, `units/` JSON; 0.2 `data/production/workplaces.json`; `localization/strings.en.json`.
- **Core / save:** `GameEnums.gd`, `ConfigRepository.gd`, `DefinitionRepository.gd`, `LocalizationRepository.gd`, `IdGenerator.gd`, `GameSettings.gd`, `EventBus.gd`, `SimulationManager.gd`, `GameManager.gd`, `GameSession.gd`; `SaveValidator.gd`, `SaveSerializer.gd`, `SaveManager.gd`.
- **Calendar:** `SeasonDefinition.gd`, `SeasonalEffects.gd`, `GameClock.gd`, `SeasonManager.gd`, `CalendarManager.gd`.
- **World / pathfinding:** `TerrainDefinition.gd`, `GridManager.gd`, `ResourceNode.gd`, `MapGenerator.gd`, `WorldManager.gd`, `WorldView.gd`, `TerrainManager.gd`, `ResourceNodeView.gd`, `BuildingsView.gd`, `WorldBoundaryView.gd`, `NavigationService.gd`, `AStarNavigationService.gd`.
- **Population:** `ProfessionDefinition.gd`, `VillagerData.gd`, `VillagerTask.gd`, `Villager.gd`, `NameGenerator.gd`, `PopulationManager.gd`, `HousingSystem.gd`.
- **Economy / production:** `ResourceDefinition.gd`, `ResourceTransaction.gd`, `ResourceManager.gd`, `WoodcuttingSystem.gd`, `SubsistenceSystem.gd`, `WorkplaceDefinition.gd`, `WorkplaceSystem.gd`.
- **Buildings / construction:** `BuildingDefinition.gd`, `BuildingInstance.gd`, `BuildingManager.gd`, `PlacementManager.gd`, `PlacementPreview.gd`, `ConstructionManager.gd`.
- **Camera / input / UI:** `CameraCoordinates.gd`, `CameraController.gd`, `SelectionController.gd`, `InputRouter.gd`, `HUD.gd`, `Minimap.gd`, `NotificationLog.gd`, `ThemeFactory.gd`, `DragSelectionOverlay.gd`.
- **Scenes:** `scenes/main/Main.tscn`, `scenes/units/Villager.tscn`, `scenes/world/WorldView.tscn`, `scenes/interface/HUD.tscn`.
- **Tests:** `tests/TestAssertions.gd`, `tests/Tests.tscn`, `tests/run_tests.gd`, 17 unit suites, 2 integration suites, `tests/Benchmark.tscn` / `benchmark_population.gd`.
- **Tools / build:** `tools/prepare_headless_cache.py`, `tools/pack_pck.gd`, `build/run-linux.sh`, `build/README.md`.
- **Documentation:** this directory's 12-document set, including `PROTOTYPE_02.md`.

All GDScript files in `scripts/`, `tests/`, and `tools/` are normalized with `gdformat` 4.8.0; `gdformat --check` reports **83 files unchanged**.

## Prototype 0.2 implementation notes

- `WorkplaceSystem` owns per-building workers, progress, cycle counters, and production totals; it does not own villager or building state. Assignment updates `VillagerData.workplace_id` and profession.
- Inventory recipes use one `ResourceTransaction` containing all debits and the output credit, so a missing input cannot partially consume resources. Stone-node harvests use a stable source ID and are refunded if the credit is rejected.
- `HousingSystem` derives capacity from completed buildings and applies configurable morale deltas on day boundaries. It owns no population state.
- `Minimap` emits `command_center_world(world_position)` on click/drag; `GameSession` clamps and centers the camera.
- `NotificationLog` is bounded UI-side presentation state; it is not serialized.
- `LocalizationRepository` loads `strings.<locale>.json` with fallback-locale and key fallback. HUD labels and controls use it.
- `PlacementManager.repeat_mode` keeps wall-segment placement active after each successful placement; `SelectionController` only exits build mode when placement is no longer active.
- Save schema remains **version 1**. `SaveValidator` validates an optional `workplaces` section; older valid saves without it still load.
- `export_presets.cfg` sets `binary_format/embed_pck=true` and `include_filter="*.json"` so the self-contained executable embeds the PCK and all versioned JSON data.

## Source startup and stale class cache

The tree and building views explicitly preload the optional artwork loader rather than relying on the global `AssetTextures` class registration. A separate regression script runs the full suite in a temporary checkout with that one class absent from the global cache. The previous code reproduces the reported parse error with that cache; the fix passes **510 checks, 0 failures** there and in source and isolated packed suites. On a fresh checkout, or after updates introducing other new global classes, the Godot editor still needs to import the project. Persistence tests use a unique test save path rather than the player's normal save file; sentinel checks confirmed that the normal save remained unchanged.

## Camera rotation method compatibility

The discrete camera command is `rotate_camera(int)`, avoiding a name conflict with `Node2D.rotate(float)`. Camera input and the scripted playthrough call the new method; building placement continues to use its separate `rotate()` method. The source and isolated PCK suites each passed **509 checks, 0 failures**, including both camera command directions, wrapping and the building rotation command. Validation was headless.

## Prototype 0.3 depleted resource sites

Harvested-out trees and stone deposits expose grass for construction; depleted stone cells also become walkable. The original generated terrain and resource nodes remain as tombstones so harvest IDs and rollback stay stable. Partial harvests update the resource view without rebuilding the terrain map; transitions update the affected tile, navigation and placement feedback. Refunds restore the obstacle and terrain, respecting existing building occupancy. Save schema 1 is unchanged: resource node records restore cleared sites, and legacy `depleted_trees`-only saves are honored; explicit node records win if both disagree. Source, isolated PCK and stale-cache suites each passed 835 checks, including rejected-delivery rollback, pathfinding and actual disk save/load with buildings on cleared sites. A headless boot, catalog tests and synthetic benchmarks also passed. No graphical playtest was performed.

## Prototype 0.3 live placement feedback

Placement changes emit a dedicated status signal so the HUD updates on begin, hover, rotation, cancellation, repeat placement and affordability changes without waiting for a simulation tick. Invalid previews retain the selected building’s full rotated footprint. Validation dictionaries retain their English `reason` while adding stable reason codes and structured terrain IDs; the HUD translates these with an English fallback. Placement-invalid remains an event, and the HUD now displays the corresponding notification only once. Season-change and language-preference-write warnings are also localized. Existing gameplay-generated notifications (including invalid-placement toasts) still use their existing English messages; the bounded notification history is not retroactively translated. Source, isolated PCK and stale-cache suites each passed 758 checks; catalog, headless boot and synthetic benchmarks also passed. Graphical and translation review remain outstanding.

## Prototype 0.3 persistent language and expanded HUD coverage

The English/Spanish selector saves its choice in `user://preferences.json`, independently of settlement saves. Missing, invalid or unsupported preferences fall back to the configured locale. Writes use a same-directory temporary file and rename; on failure the current language remains active for the session and the player sees a warning. The HUD now localizes shipped building, resource, profession and workplace names, villager task/movement values, construction and placement status, and resource-gain labels. Existing definition IDs and English fallbacks support unknown content. Placement failure reasons, preview text, other gameplay messages and old notification history remain untranslated. Catalog tests enforce matching keys, placeholders and shipped definition-name coverage. Source, isolated PCK and stale-cache suites each passed 707 checks; Spanish wording and graphical layout still need human review.

## Prototype 0.3 in-session language selection

A language selector in the scrollable construction panel switches the existing HUD between English and Spanish without rebuilding controls or changing saved simulation state. Locale changes refresh bound static text and dynamic calendar, resource, speed, workplace and selection labels; unknown catalogs are rejected without changing the current language. Missing keys fall back to the configured fallback catalog (English by default). Single-villager labels and calendar dates/seasons have catalog entries. The preference is session-only; names, task values, gameplay messages and existing notification history are not fully localized. A catalog test checks shipped keys and placeholders. Headless source, isolated PCK and stale-class-cache suites each passed 677 checks; graphical layout and translations still need visual review.

## Prototype 0.3 movement speed and live HUD localization

Villager physics movement now uses the effective simulation speed, freezes without discarding orders when paused, resumes after speed or pause-state restoration, and limits displacement per physics frame to avoid overshooting waypoints. Scheduled systems remain on the existing wall-clock fixed-step scheduler; movement still runs on physics frames and can be affected by collisions or stalls. Live resource counters and speed-status text now use catalog strings on every refresh, with English defaults and a custom-speed placeholder. No locale-switching UI or full gameplay localization is implied. The Godot 4.8 headless source, isolated PCK and stale-cache suites each passed 646 checks. A previous-code control reproduced pause/speed movement and localized-label failures. No graphical validation was performed.

## Prototype 0.3 partial paths and large-selection feedback

AStar partial paths now keep their reachable endpoint rather than replacing it with an unreachable click across an obstacle. Fully reached walkable goals still preserve the exact clicked point; blocked goals retain their adjusted endpoint. Units can still stop at a partial endpoint and retry, so this does not guarantee eventual reachability or collision-free physical movement. Selected-villager membership uses ID dictionaries and no-op selection assignments avoid redraws. HUD state signals schedule one deferred selection refresh per burst; selection changes and explicit HUD refreshes update immediately and invalidate stale callbacks. The source, isolated PCK and stale-cache suites each passed 622 checks. The 600-villager benchmark now selects the group before issuing commands and checks the coalesced HUD result; see `tests/README.md` for results and limitations. No graphical validation was performed.

## Prototype 0.3 retry fairness, workplace lookup and selection localization

Villager retries are selected in round-robin order when path request slots are available. Requests still pending a slot do not start the existing retry cooldown; cancellation or a new command clears the previous cooldown. Unreachable paths continue to retry on cooldown, and new immediate player commands still share the same capped service. The runtime workplace ID index references the existing ordered records and is rebuilt on reset/restore; serialized data is unchanged. The selection HUD uses catalog entries, including simple one/other count forms with fallback and `{count}` substitution. This is not full CLDR pluralization or a locale-switching UI. The Godot 4.8 headless source, isolated PCK and stale-cache suites each passed 598 checks. In one synthetic run, 600 assignments took 5.492 ms; the command burst produced 120 initial paths, and five manually replenished retry windows produced 600 nonempty (possibly partial) paths in 58.228 ms. See `tests/README.md` for workload details and limitations.

## Prototype 0.3 workplace artwork, group feedback and stress workload

Bakery, smithy, quarry, iron mine and market now have optional AI-generated sprites with procedural fallbacks. A rotated rectangular sprite uses the unrotated footprint size before rotation, keeping the market within its footprint. Multi-selection displays idle/active counts and average health and morale, updating when a selected villager changes. The separate 600-villager benchmark registers synthetic completed bakeries, checks assignment consistency and issues a movement burst through the real navigation service; it exposes the initial path request cap rather than claiming full-frame or end-to-end performance. Source, isolated PCK and stale-cache suites each passed 569 checks. One headless 600-villager run assigned all 600 across 300 synthetic bakeries in 16.739 ms; its 600-command burst took 11.407 ms and yielded 120 initial paths under the 120-per-second cap. This is not a frame-rate or travel/retry benchmark. The new sprites and HUD changes still require a graphical playtest and editor-export verification.

## Prototype 0.3 workplace sprites and terrain refinement

The woodcutter camp and storehouse use separate AI-generated sprites with the same rotation and procedural fallback behavior as the house. Forest cells draw grass-colored ground beneath trees rather than dark square patches; their logical terrain IDs, walkability and serialized world remain unchanged. At that stage, other workplaces still used procedural art. The headless source, isolated PCK and stale-class-cache suites each passed **531 checks, 0 failures**, covering artwork loading and fallbacks, rotation branches, logical terrain and walkability. This incremental art pass needs a graphical playtest and editor-export verification.

## Prototype 0.3 initial settlement sprites

The keep, house and oak use AI-generated transparent PNG sprites created for this project. They load as imported textures in editor builds and as raw PNGs in the hand-packed PCK; missing assets fall back to procedural drawing. House sprites rotate with building orientation, tree appearance follows the calendar tint, and neither sprite selection nor shading changes game or save state. Most art remains procedural, and this sprite pass needs a graphical playtest and editor-export verification. Source and isolated PCK suites both passed **501 checks, 0 failures**; the global class cache has 75 classes. The PCK packer now explicitly includes the hidden global class cache and fails if it is missing. Earlier packed tests ran from the checkout and could accidentally use its cache; `tests/test_packed.sh` now runs the packaged suite from an empty working directory.

## Prototype 0.3 HUD and procedural-art refinement

The right panel and minimap occupy separate vertical regions; the panel and construction list scroll independently and building buttons wrap long labels. Terrain uses deterministic visual variants without the old tile-edge stripes, and the keep, buildings, trees and villagers have more detailed procedural placeholders. Those refinements were presentation-only, not gameplay systems. A source-built Godot 4.8 headless template ran the source and packed-PCK suites with **481 checks, 0 failures** each, including panel geometry and scrolling checks at 1280×720, 1366×768 and 1024×600; source and packed launcher smoke tests also passed. The global class cache contains 73 classes. The latest changes still require a graphical playtest at actual window sizes, including mouse-wheel interaction.

## Prototype 0.3 wall connectivity and workplace shift validation

The headless 4.8 source-built template ran the source suite and freshly packed PCK suite with **399 checks, 0 failures** each; a source boot and PCK launcher smoke test also passed. The cache contains 72 global classes and `gdformat --check` reports 80 files unchanged. Coverage includes every cardinal wall-neighbor mask, construction completion, reconstruction after save/load, workplace shift boundaries, overnight shifts, pause/speeds, and persistence of time and production progress. The template uses the dummy renderer, so it does not verify the visual appearance. No new graphical executable or visual playtest was produced.

## Prototype 0.2 runtime validation performed

1. Headless source project boot: no script errors.
2. `tests/Tests.tscn`: **318 checks, 0 failures**.
3. `tests/Benchmark.tscn`: 500 villagers, 100 scheduled ticks + 10 day events, **48.974 ms total / 0.4897 ms per tick-equivalent (including day events), PASS**.
4. Scripted real-time playthrough inside the suite: world generation, all four camera orientations, group selection, woodcutting, house construction, season advance, save/load.
5. Packed PCK boot and full packed suite: exit 0 and **318 checks, 0 failures**.
6. `build/run-linux.sh` headless launch: no errors.
7. Embedded-PCK `build/age-of-humans.x86_64` headless boot: exit 0.
8. Headless-only executable full test suite: **318 checks, 0 failures**.
9. `gdformat --check`: 78 files unchanged; headless global-class cache: 70 classes.

The source-built editor logged missing fontconfig support while exporting.

Expected `ERROR: Parse JSON failed. Error at line 0: Expected key` lines come from the intentional malformed-save rejection tests.

## Exact commands

```bash
# Regenerate the headless global-class cache (template builds only)
python3 tools/prepare_headless_cache.py

# Boot smoke test
godot4 --headless --rendering-method dummy --audio-driver Dummy --path . --quit

# Full automated tests
godot4 --headless --rendering-method dummy --audio-driver Dummy \
  --fixed-fps 60 --path . res://tests/Tests.tscn

# 500-villager benchmark
godot4 --headless --rendering-method dummy --audio-driver Dummy \
  --fixed-fps 60 --path . res://tests/Benchmark.tscn

# Format check
gdformat --check $(find scripts tests tools -name '*.gd' -print)

# Build a PCK without the editor
godot4 --headless --path . --script res://tools/pack_pck.gd

# Run the PCK with a 4.8 runtime
./build/run-linux.sh

# Export the self-contained executable (requires matching 4.8 export templates)
godot4 --headless --path . --export-release "Linux x86_64"
./build/age-of-humans.x86_64

# Run tests from the PCK or the self-contained executable
godot4 --headless --rendering-method dummy --audio-driver Dummy --fixed-fps 60 \
  --main-pack build/age-of-humans.pck --scene res://tests/Tests.tscn

./build/age-of-humans.x86_64 --headless --rendering-method dummy \
  --audio-driver Dummy --fixed-fps 60 --scene res://tests/Tests.tscn
```

In this sandbox the runtime was `/tmp/bin/godot` and the editor was `/tmp/bin/godot-editor`; substitute them for `godot4` above where appropriate.

## Known issues and limits

- **Limited graphical verification:** no X server / Xvfb is available in the validation environment, and its template was built with `opengl3=no`. A user shared screenshots of an earlier build, but this incremental art pass and graphical export have not been visually inspected. Headless boot, packed boot, coordinate/HUD geometry tests, and the full suite pass.
- Production is abstract and cycle-based, with daily workplace shifts; assigned idle villagers do not travel to workplaces, and there is no hauling, storage capacity, repair, or upgrade simulation. Seasonal rates use the season after the tick’s calendar update, even when a tick crosses a season boundary.
- Selection feedback remains the existing drag overlay plus the new minimap interaction; richer feedback is future work.
- Localization supports persistent English/Spanish selection and simple one/other plurals; richer pluralization and complete gameplay coverage remain future work.
- A complete sprite and audio pass remains deferred; the keep, house, woodcutter camp, storehouse and oak sprites are AI-generated, while most visuals remain procedural placeholders.
- Deferred definitions and systems remain listed in `GDD.md` and `ROADMAP.md`.

## Status

- **Implemented:** Prototype 0.1 acceptance scope, Prototype 0.2 additions, PCK build, headless embedded-PCK export validation, 318-check 0.2 source/PCK/executable suite, 531-check current source/isolated-PCK suite, 500-villager benchmark, save/load compatibility.
- **Partially implemented:** graphical export and verification, personal profession schedules, selection feedback richness, localization coverage.
- **Deferred:** out-of-scope systems listed in `GDD.md` and `ROADMAP.md`.
