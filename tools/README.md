# Tools

- `prepare_headless_cache.py` — generates `.godot/global_script_class_cache.cfg` from `class_name` declarations for source-built template binaries, which lack the editor filesystem scanner. Run it after adding a new global class.
- `pack_pck.gd` — creates `build/age-of-humans.pck` with `PCKPacker`, including the generated global-class cache and all versioned JSON data. Run with a Godot 4.8 runtime that has `disable_path_overrides=no`.

For the self-contained executable, the tracked `export_presets.cfg` replaces the custom packer:

```bash
godot4 --headless --path . --export-release "Linux x86_64"
```

Both scripts are development utilities, not runtime dependencies of the exported binary.
