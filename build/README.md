# Linux build artifacts

- `age-of-humans.pck` — generated, Git-ignored packed project data. Rebuild with the command below.
- `run-linux.sh` — tracked launcher. It needs a Godot 4.8 runtime (`godot4` on `PATH`, `./godot`, or `GODOT_BIN`).
- `godot` — optional, Git-ignored local copy of a compatible runtime binary.

Regenerate the PCK from the project root:

```bash
godot4 --headless --path . --script res://tools/pack_pck.gd
```

Launch:

```bash
./build/run-linux.sh
```

Headless validation of the packed artifact:

```bash
GODOT_BIN=/path/to/godot4 ./build/run-linux.sh --headless \
  --rendering-method dummy --audio-driver Dummy --quit-after 120
```

The custom sandbox runtime used for verification was built from Godot 4.8-stable source as a stripped `template_release` binary. A full self-contained executable export additionally requires the official 4.8 export templates in the Godot editor; see `documentation/IMPLEMENTATION.md`.
