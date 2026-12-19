# Art guide: drop-in artwork

Every slot below is optional. If a file is missing, the game keeps drawing its
built-in shapes, so you can add art one piece at a time. Use **PNG with a
transparent background** (except terrain tiles). No files other than the ones
named here are loaded.

Art must be original or properly licensed (GDD section 16). Do not copy
artwork from other games.

## Generated stand-ins
`python3 tools/generate_art.py` renders original, procedurally shaded art for
grass, water, rock, farm, mill, granary, barracks, villager, soldier, raider and
two portraits (needs Pillow and numpy). They are stand-ins: replace any file with
hand-painted art of the same name and it is used instead.

## Style
- One consistent painted style and the same light direction (from the top-left) in every file.
- Camera: the game is a square grid seen from above at a slight angle. Draw buildings and
  characters as a **three-quarter view** (you see the roof and the front wall), not as
  isometric diamonds.
- Keep the building footprint filling the whole image so it lines up with its tiles.

## Slots

| File | Size | Notes |
| --- | --- | --- |
| `assets/terrain/grass.png` | 256x256 | **Seamless** tile. Mirrored copies are used for variation. |
| `assets/terrain/water.png` | 256x256 | Seamless tile. |
| `assets/terrain/oak.png` | 256x256 | Tree, transparent background. (Already present.) |
| `assets/terrain/rock.png` | 128x128 | Stone deposit. |
| `assets/buildings/<id>.png` | 256x256 (2x2), 384x384 (3x3) | See ids below. Square images are squashed to the footprint. |
| `assets/characters/villager.png` | 64x72 | Default villager, standing, feet at the bottom edge. |
| `assets/characters/<profession>.png` | 64x72 | Optional per profession: `woodcutter`, `builder`, `farmer`, `miller`, `stone_miner`, `iron_miner`, `baker`, `soldier`. |
| `assets/characters/raider.png` | 64x72 | Hostile raider. |
| `assets/portraits/villager.png` | 128x128 | Bust portrait for the info panel. Also `<profession>.png` (for example `soldier.png`). |

Building ids: `keep`, `house`, `woodcutter`, `storage`, `farm`, `quarry`,
`iron_mine`, `bakery`, `smithy`, `market`, `mill`, `granary`, `barracks`.
Art-less (code-drawn fallbacks): sheep_pen, orchard, gold_mine.
Already drawn: keep, house, woodcutter, storage, bakery, smithy, quarry, iron_mine, market.
Still code-drawn: farm, mill, granary, barracks (and the wall, which is built
from segments and stays procedural).

## Tips
- Generate a **single reference building first** and check it in game before making the rest.
- After adding files, run `godot4 --headless --import --path .` once, then start the game.
- Terrain is drawn at 32 px per tile, so very fine detail in a 256 px tile is lost. If the
  sample looks too small in game, the tile size and sprite scale can be raised in one place.

## 3D models (optional)

The 3D view builds every tree, building and villager from low-poly shapes in code
(`scripts/world3d/`). To use authored models, drop `.glb` (best), `.gltf`, `.fbx`, `.obj` or `.blend` files here
(same names as below, any one extension per model) and Godot will import them; each file replaces its procedural stand-in:

- `assets/models/<building id>.glb` — e.g. `house.glb`, `keep.glb`, `farm.glb`.
  Model origin at the ground centre of the footprint, 2 units per cell, front towards +Z.
- `tree_oak.glb`, `tree_pine.glb`, `tree_birch.glb`, `tree_dead.glb` (or one `tree.glb` for
  all kinds), `rock.glb`, `grass_tuft.glb` — the first mesh in the file is used, with its own
  materials, and drawn as thousands of instances. Origin at the base; keep them low-poly
  (a few hundred triangles) and 1 unit ≈ half a cell; trees ~4–6 units tall.
- People: `villager.glb` for everyone, `villager_<profession>.glb` (e.g. `villager_farmer.glb`),
  `soldier.glb`, `raider.glb`. About 1.8 units tall, feet at the origin, facing +Z. If the file has
  an AnimationPlayer, clips named `idle`, `walk` and `work` are played automatically.
  Selection ring and carried sack are still added by the game.

Press F3 (or Menu → 3D View) to switch between the 3D and flat 2D views.

## 3D ground texture

`assets/terrain3d/ground_detail.png` is a tileable, mid-grey detail texture multiplied with the
terrain colours (it adds grain and soil patches without changing the hue). Regenerate it with
`python3 tools/generate_ground_texture.py`, or replace it with your own seamless albedo — keep it
mid-grey (average about 50%) so the terrain colours stay correct. It is sampled at two scales
(about 1.5 and 9.5 cells) to hide repetition.

### File formats
`.glb` is the most reliable. `.fbx` works (Godot 4.3+ imports it natively; export with
"Apply Transform" and embedded textures, Y-up, metres). `.obj` has no skeleton, animation or
materials beyond a basic `.mtl`, so use it for static things (buildings, rocks, trees).
`.blend` is imported by Godot only if Blender is installed and set in
Editor Settings → FileSystem → Import → Blender. If a file does not look right, export it as
`.glb` from Blender (File → Export → glTF 2.0).

## Props (animals, weapons, boats) — `assets/models/props/`
Third-party Quaternius packs (CC0 / free licence, quaternius.com). Files are matched by name and
normalised in code (scale, centring, orientation of weapons), so any export works:
`Sheep`, `Pig` (sheep pen animals), `Boat` (fishing hut), `Hammer_Small`, `Axe` (builder and
woodcutter tools), `Spear` + `Shield_Round` (soldiers), `Sword_Big` (raiders), `Bow_Wooden` (archers).
Ambient herds (`scripts/world3d/AmbientLife.gd`): `Cow`, `Horse`, `Horse_White`, `Donkey` graze on meadows; `Deer`, `Stag`, `Fox` at forest edges; `Wolf` packs raid in winter. `BoatWSail` and `Viking_boat` sail on the lakes.

## Mega-kit houses and hunting
`house`, `bakery`, `smithy`, `woodcutter`, `storage`, `granary` and `barracks` are assembled from Quaternius mega-kit modules in `assets/models/props/`
(`Wall_Plaster_*`, `Wall_UnevenBrick_*`, `Corner_Exterior_*`, `Door_1_Round`, `Roof_RoundTiles_<w>x<d>`).
Modules are 2 units wide, so one module per cell side. The kit's textures (`T_*.png`) were not in the zip,
so materials get flat colours by material name (plaster, tiles, brick, trim); if you add the textures next
to the FBX files Godot uses them instead. Without the files the houses fall back to the built-in cottage.
The Hunting Lodge's hunters take down the nearest deer, stag or fox shown in the meadows; a new one
appears about 90 seconds later.
