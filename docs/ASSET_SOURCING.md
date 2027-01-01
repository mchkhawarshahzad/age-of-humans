# Professional asset sourcing (status)

Policy: no humans, horses or animals from primitives; no buildings from stacked boxes; "exported from Blender"
does not make a model professional. Procedural generation stays for terrain, roads, connected walls and placement.

## Done
| Asset | Change | Source / licence |
|---|---|---|
| Cavalry horse | `Models3D.mount_horse` now uses the rigged `assets/models/props/Horse_White.gltf` (Idle/Walk/Gallop clips, coat tinted per unit). The primitive horse and `_horse_leg` were deleted. | Quaternius, documented CC0 (no licence text shipped yet) |

## Sources checked (this environment, today)
| Source | Result |
|---|---|
| Quaternius (quaternius.com) | Pages list CC0 packs (Animated Knight, Medieval Village MegaKit, Modular Medieval Buildings, Pirate Kit, Ultimate Animals). **Downloads are on Google Drive and returned "Too many users have viewed or downloaded this file recently" (quota)**; not obtained. |
| Kenney (kenney.nl) | CC0 kits exist (Castle Kit, Fantasy Town Kit, Pirate Kit, Mini/Blocky Characters), but the zip links are generated behind a download dialog and could not be fetched. |
| Poly Haven | API reachable. Models are photoscans of props, ships (`dutch_ship_*`) and furniture; no medieval buildings, characters or horses. |
| Poly Pizza | Blocked by a bot challenge (HTTP 403). |
| OpenGameArt | Reachable; searches for Chinese, Mongol, Turkish and Indian architecture returned no usable rigged or architectural 3D packs. |
| Sketchfab | Search API works (CC0, downloadable filter). Hits are museum scans of 50k to 1M+ triangles, unrigged, not game-ready. Downloads need an account token. |
| itch.io | Reachable, not yet searched. |

## Not yet possible
No professionally authored **characters** (villager, soldier, archer, knight) or **civilization architecture**
(Chinese, Mongol, Turkish, Indian) could be downloaded. Nothing was generated as a stand-in.

## Received from the project owner (Kenney, CC0, not yet imported)
Castle Kit 2.0, Fantasy Town Kit 2.0, Retro Fantasy Kit 2.0, Animated Characters Protagonists 1.2, Isometric Miniature
Farm (2D sprites only). Each pack's `License.txt` states CC0 1.0. Sample renders: `docs/previews/kenney_sample_*.png`.
Findings: clean, professionally made, rigged characters (10 clips) but a toy/cartoon style; the characters are
modern (skater, criminal, cyborg) with chibi proportions and untextured until a skin is applied; no Chinese, Mongol,
Turkish or Indian architecture; useful whole pieces are siege engines, towers, gates, stalls, mills, fountains, carts.
