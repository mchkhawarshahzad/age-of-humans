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
| `aoh_common.py` | shared | primitives, per-face surface + vertex-colour tint, baked ambient occlusion, box-projected UVs, glTF export |
| `aoh_materials.py` | `aoh_tex/*.png` | procedural tileable albedo (greyscale detail) + normal maps: planks, timber, stone, plaster, shingle, tile, thatch, cloth, leather, metal, chain mail, skin, hair, soil |
| `aoh_rig.py` | shared | 16-bone rig and the 11 clips |
| `build_house_wooden.py`, `build_watchtower.py` | `<id>.gltf` + `.bin` | 2x2 cells (4 x 4 m) |
| `build_characters.py` | `villager_male`, `villager_female`, `farmer`, `woodcutter`, `miner`, `builder`, `soldier`, `spearman`, `archer`, `knight` | weapons and armour are part of the mesh, bound to bones |
| `install_models.py` | copies to `assets/models/` | maps names to the ids `Models3D.authored()` looks up |

Output is `.gltf` + `.bin` with textures in `aoh_tex/` shared by every model (a `.glb` would embed a copy
of each texture per model). Godot does not notice a changed `.bin` beside an unchanged `.gltf`, so delete
the `.gltf.import` files before re-importing after a rebuild (`install_models.py` does it for the installed copies).

## Look
Colour comes from the vertex colour (palette name of each solid, with a small per-solid jitter and
baked ambient occlusion); surface detail comes from the texture and normal map of the face's
material (`SURFACE` / `CHARACTER_SURFACE` in `aoh_common.py`). One draw call per material, 5-7 per model.
The meshes are still low-poly (about 2000 triangles); this is a textured, semi-realistic style, not
photorealism.

## Conventions (same as `assets/ART_GUIDE.md`)
* Metres, origin at the ground centre of the footprint, front towards Godot +Z (Blender -Y), people
  about 1.8 m tall with feet on the origin.
* No collision shapes (the game uses grid footprints).

## Villager rig and clips
Bones: `hips spine chest head`, and per side `upper_arm forearm hand thigh shin foot` (`.L` / `.R`).
Clips (24 fps): `idle walk run gather chop mine build defend` (loop) and `attack shoot death` (once).
Godot imports them without loop flags; `Models3D.play_any` sets the loop mode.

## In the game
`python3 tools/blender/install_models.py` installs the models; `Models3D._apply_pilot_person` uses them
(civilians by profession, soldiers and archers with weapons built in; rival raiders keep the Quaternius
character) and `World3DView._pose_skinned` picks the clip. Delete the installed files in `assets/models/` to
return to the earlier look.

## Checking the result
* `scenes/pilot/PilotShowcase.tscn` (F6): pilot assets beside the game's.
* `tools/pilot_lineup.gd`: front-view lineup of every character (any clip and time).
* `tools/pilot_contact_sheet.gd`: side-view sheet of every clip.
* `tools/pilot_benchmark.gd`: draw calls, objects and primitives per asset.

## Buildings (`build_buildings.py`)

`python tools/blender/build_buildings.py [name ...]` generates house_stone, bakery, smithy, tavern, chapel, storage,
lumber_camp, granary, market, keep, farm, quarry, iron_mine, gold_mine and barracks from the shared parts in
`aoh_parts.py` (halls, roofs, windows, doors, crates, barrels, fences). `install_models.py` maps `lumber_camp` to the
game id `woodcutter`. Bakery, smithy and the mines keep their chimney smoke (`Models3D.AUTHORED_SMOKE`). The mill, walls,
gates and the animal/orchard/fishing/hunting buildings remain procedural.

## Environment (`build_environment.py`)

Generates `deposit_{stone,iron,gold}_{1,2,3}` (faceted rock clusters with iron-ore chunks or gold nuggets and veins)
and `stump`. `Models3D.tinted_rock` uses them for iron/gold/stone deposit chunks (`granite` is the stone kind) and for
felled-tree stumps; trees, bushes, grass and plain rocks stay on the licensed Quaternius nature pack.

## One material per model (texture atlas)

All models share a single glTF material (`aoh_atlas`). `Builder.finish` stores the surface id (index in
`aoh_materials.MATERIALS`) in the vertex colour alpha; `aoh_materials.generate` packs every albedo and normal map into
`aoh_atlas_albedo.png` / `aoh_atlas_normal.png` (5x4 cells) and writes `aoh_atlas.json` (roughness, metallic). In game
`Models3D.apply_atlas` (called by `authored()` and `authored_baked()`) swaps the placeholder for one `ShaderMaterial`
that picks the cell from the alpha, tiles the texture inside it and builds the tangent frame from derivatives.
Tools that load `assets/models_pilot/*.gltf` directly must call `Models3D.apply_atlas(node)`.
Per asset this is 8 draw calls with shadows on (empty scene 4) instead of 24-48.
The two atlas PNGs are imported VRAM-compressed with mipmaps (their `.import` files are committed via a `.gitignore` exception); uncompressed they cost 40 MB more texture memory.
