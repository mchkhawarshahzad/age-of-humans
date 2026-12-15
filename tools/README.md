# Tools

- `prepare_headless_cache.py` — generates `.godot/global_script_class_cache.cfg` for source-built template binaries, which lack the editor filesystem scanner.
- `pack_pck.gd` — creates `build/age-of-humans.pck` with `PCKPacker`, including the generated global-class cache. Run with a Godot 4.8 runtime that has `disable_path_overrides=no`.

Both are development utilities, not runtime dependencies.
