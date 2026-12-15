# Tests

Dependency-free lightweight test framework for Godot 4.8. Latest source, isolated PCK and stale-cache results: **835 checks, 0 failures**.

Run from the project root (use a Godot editor import first on a fresh checkout). Persistence checks use separate temporary save and preference paths and do not overwrite the player's files:

```bash
godot4 --headless --rendering-method dummy --audio-driver Dummy \
  --fixed-fps 60 --path . res://tests/Tests.tscn
```

- `TestAssertions.gd` — checks, sections, and compact failure reporting.
- `run_tests.gd` / `Tests.tscn` — composition root; instantiates `Main.tscn`.
- `unit/` — definitions, world, camera, HUD geometry and scrolling, sprite loading and fallbacks, minimap, notifications, localization, population, pause/speed-controlled physics movement, economy, resource depletion and rollback, live and localized placement feedback, construction, housing, production and daily workplace shifts, wall placement and connectivity, calendar.
- `integration/` — persistence, cleared-site save/load, and a scripted real-time playthrough.

Check localization catalogs, their interpolation placeholders, shipped gameplay definition-name coverage, and placement reason/terrain coverage:

```bash
python3 tests/test_catalogs.py
```

To reproduce an older global class cache missing `AssetTextures` and run the suite against it in a temporary project:

```bash
GODOT_BIN=/path/to/godot4 python3 tests/test_stale_class_cache.py
```

Standalone 500-villager scheduled-update benchmark:

```bash
godot4 --headless --rendering-method dummy --audio-driver Dummy \
  --fixed-fps 60 --path . res://tests/Benchmark.tscn
```

Last measured result: 500 villagers, 100 scheduled ticks + 10 day events, **119.245 ms total / 1.1925 ms per tick-equivalent (including day events), PASS (unoptimized headless build)**.

600-villager synthetic workplace-assignment, group selection, and path-request burst:

```bash
godot4 --headless --rendering-method dummy --audio-driver Dummy \
  --fixed-fps 60 --path . res://tests/BenchmarkWorkplaces.tscn
```

One unoptimized headless build run assigned 600 villagers to 300 synthetic bakeries in **16.027 ms**, selected all 600 in **9.332 ms**, and performed one coalesced selection refresh in **8.708 ms**. The selected-group 600-command burst took **26.592 ms**, producing 120 initial nonempty paths; after five manually replenished retry windows, all 600 had nonempty paths in **117.969 ms** for the retry passes. Nonempty paths can be partial; these numbers do not establish reachability or arrival. Timings vary with machine and load.

The benchmark registers 300 synthetic bakeries (two workers each), checks 600 assignments, selects all 600, issues a simultaneous movement command and flushes one HUD update, then simulates five replenished navigation request windows without moving units. It requires retry progress but does not prove all paths are reachable or that units arrive. The navigation cap is 120 requests per second; a missing path can also mean an unreachable destination. The scenario does not measure real-time retries, travel, production, placement, rendering, or frame rate, and its PASS is not a performance guarantee. Timings depend on hardware and load.

Build and test the PCK from an isolated working directory (without source-tree fallback):

```bash
GODOT_BIN=/path/to/godot4 ./tests/test_packed.sh
```

The same suite can also run from the packed PCK:

```bash
godot4 --headless --rendering-method dummy --audio-driver Dummy --fixed-fps 60 \
  --main-pack build/age-of-humans.pck --scene res://tests/Tests.tscn
```

Or from the self-contained executable:

```bash
./build/age-of-humans.x86_64 --headless --rendering-method dummy \
  --audio-driver Dummy --fixed-fps 60 --scene res://tests/Tests.tscn
```

Expected output includes two `ERROR: Parse JSON failed. Error at line 0: Expected key` lines from the intentional malformed-save rejection tests.
