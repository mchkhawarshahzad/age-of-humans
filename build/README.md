# Linux build artifacts

- `age-of-humans.x86_64` — generated, Git-ignored Linux x86_64 executable with an embedded PCK. The custom artifact tested here is **headless-only**: its source-built template has OpenGL disabled. Use a standard OpenGL-enabled Godot 4.8 template for a graphical export. Rebuild with the Godot 4.8 editor and matching export templates:
  ```bash
  godot4 --headless --path . --export-release "Linux x86_64"
  ```
- `age-of-humans.pck` — generated, Git-ignored packed project data for an external Godot 4.8 runtime.
- `run-linux.sh` — tracked launcher. It needs a Godot 4.8 runtime (`godot4` on `PATH`, `./godot`, or `GODOT_BIN`).
- `godot` — optional, Git-ignored local copy of a compatible runtime binary.

Regenerate the PCK from the project root:

```bash
godot4 --headless --path . --script res://tools/pack_pck.gd
```

Launch the PCK through the runtime wrapper:

```bash
./build/run-linux.sh
```

Launch the self-contained executable directly:

```bash
./build/age-of-humans.x86_64
```

Headless validation:

```bash
GODOT_BIN=/path/to/godot4 ./build/run-linux.sh --headless \
  --rendering-method dummy --audio-driver Dummy --quit-after 120

./build/age-of-humans.x86_64 --headless --rendering-method dummy \
  --audio-driver Dummy --quit-after 120

./build/age-of-humans.x86_64 --headless --rendering-method dummy \
  --audio-driver Dummy --fixed-fps 60 --scene res://tests/Tests.tscn
```

`export_presets.cfg` sets `binary_format/embed_pck=true` and `include_filter="*.json"` so the self-contained executable embeds the PCK and includes all versioned JSON data. In this sandbox the editor and export template were both built from Godot 4.8-stable source because official prebuilt binaries were unreachable; they report `4.8.stable.custom_build` and are not repository assets. The custom template cannot render a graphical window (`opengl3=no`), and graphical rendering was not tested because no X server was available.
