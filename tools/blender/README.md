# Blender asset generators (pilot)

Python scripts that build the pilot 3D assets with Blender's `bpy` module and
export them as `.glb` into `assets/models_pilot/`. Everything is generated from
code: no third-party meshes or textures are used, so the assets are original and
covered by the repository licence.

```bash
python3 -m venv /tmp/blend_venv && /tmp/blend_venv/bin/pip install bpy numpy   # ~430 MB wheel, bpy 5.3
/tmp/blend_venv/bin/python tools/blender/build_house_wooden.py
/tmp/blend_venv/bin/python tools/blender/build_watchtower.py
/tmp/blend_venv/bin/python tools/blender/build_villager.py
godot4 --headless --import --path .
```

| Script | Output | Notes |
|---|---|---|
| `aoh_common.py` | shared | palette texture, flat-shaded primitives, UV-to-palette, exporter wrapper |
| `build_house_wooden.py` | `house_wooden.glb` | 2x2 cells (4x4 m), 1924 triangles, 1 material |
| `build_watchtower.py` | `watchtower.glb` | 2x2 cells, 1582 triangles, 1 material |
| `build_villager.py` | `villager_pilot.glb` | 16 bones, 1848 triangles, 10 clips |

## Conventions (same as `assets/ART_GUIDE.md`)
* Metres, origin at the ground centre of the footprint, front towards Godot +Z
  (Blender -Y), people about 1.8 m tall with feet on the origin.
* One material for everything: `aoh_palette.png`, an 8x4 grid of 16 px colour
  cells. Every face is UV-mapped to the centre of its cell, so a model is one draw
  call per surface and colours are changed by editing `PALETTE` in `aoh_common.py`.
* Flat shading, no collision shapes (the game uses grid footprints).

## Villager rig and clips
Bones: `hips spine chest head`, and per side `upper_arm forearm hand thigh shin foot`
(`.L` / `.R`). Clips (24 fps): `idle walk run gather chop mine build defend` (loop)
and `attack death` (play once). Godot imports them without loop flags, so the
game (or `PilotShowcase`) must set `loop_mode`, as `Models3D.play_any` already does.

Not yet wired into the game: `World3DView.CLIP_WORDS` looks for `slash`/`punch`
for work and attack. The pilot has `chop`, `mine`, `build`, `attack`, so a few
entries must be added before the pilot villager replaces the Quaternius one.

## Checking the result
* `scenes/pilot/PilotShowcase.tscn` (F6 in the editor): each pilot asset beside
  the game asset it would replace, plus all villager clips.
* `tools/pilot_contact_sheet.gd`: side-view sheet of every clip at 8 times.
* `tools/pilot_benchmark.gd`: draw calls, objects and primitives per asset.

## In the game
`tools/blender/install_models.sh` copies the three models to `assets/models/house.glb`,
`tower.glb` and `villager.glb`, where `Models3D.authored()` loads them in place of the
procedural stand-ins (see `assets/ART_GUIDE.md`, "3D models"). The authored villager is used for
every civilian profession (soldiers, archers and raiders keep the Quaternius character) and is
tinted per profession; `Models3D._apply_pilot_person` attaches the hammer, axe and pick to `hand.R`,
and `World3DView._pose_skinned` picks the `chop`, `mine`, `build`, `gather` and `attack` clips.
To go back to the old look, delete those three files.
