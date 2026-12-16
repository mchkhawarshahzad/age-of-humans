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
(`scripts/world3d/`). To use authored models, drop glTF binaries here and Godot will
import them; each file replaces its procedural stand-in:

- `assets/models/<building id>.glb` — e.g. `house.glb`, `keep.glb`, `farm.glb`.
  Model origin at the ground centre of the footprint, 2 units per cell, front towards +Z.
- Trees, people and rocks currently use the procedural models only.

Press F3 (or Menu → 3D View) to switch between the 3D and flat 2D views.
