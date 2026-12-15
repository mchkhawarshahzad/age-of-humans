# Tests

Dependency-free lightweight test framework for Godot 4.8. Latest source and packed-PCK result: **501 checks, 0 failures**.

Run from the project root:

```bash
godot4 --headless --rendering-method dummy --audio-driver Dummy \
  --fixed-fps 60 --path . res://tests/Tests.tscn
```

- `TestAssertions.gd` — checks, sections, and compact failure reporting.
- `run_tests.gd` / `Tests.tscn` — composition root; instantiates `Main.tscn`.
- `unit/` — definitions, world, camera, HUD geometry and scrolling, sprite loading and fallbacks, minimap, notifications, localization, population, economy, construction, housing, production and daily workplace shifts, wall placement and connectivity, calendar.
- `integration/` — persistence and a scripted real-time playthrough.

Standalone 500-villager scheduled-update benchmark:

```bash
godot4 --headless --rendering-method dummy --audio-driver Dummy \
  --fixed-fps 60 --path . res://tests/Benchmark.tscn
```

Last measured result: 500 villagers, 100 scheduled ticks + 10 day events, **48.974 ms total / 0.4897 ms per tick-equivalent (including day events), PASS**.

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
