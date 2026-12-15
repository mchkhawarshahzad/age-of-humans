# Tests

Dependency-free lightweight test framework for Godot 4.8.

Run from the project root:

```bash
godot4 --headless --rendering-method dummy --audio-driver Dummy \
  --fixed-fps 60 --path . res://tests/Tests.tscn
```

- `TestAssertions.gd` — checks, sections, and compact failure reporting.
- `run_tests.gd` / `Tests.tscn` — composition root; instantiates `Main.tscn`.
- `unit/` — definitions, world, camera, population, economy, construction, calendar.
- `integration/` — persistence and a scripted real-time playthrough.

The same suite can run from the packed PCK:

```bash
godot4 --headless --rendering-method dummy --audio-driver Dummy --fixed-fps 60 \
  --main-pack build/age-of-humans.pck --scene res://tests/Tests.tscn
```
