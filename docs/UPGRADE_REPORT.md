# Visual, environment and gameplay upgrade: progress report

Phases 1-3 are merged to `main`; phase 4 is on its own branch and pull request, not merged. "Verified" says what was actually checked; screenshots are software GL (Mesa) renders from this container's CPU, not a GPU. The whole test suite (headless) was green after every change: 3946 checks, 0 failures at the last full run (phase 4 branch). `docs/previews/maps/` holds the images.

## Delivered (all phases)

Phase 1 to 3 (earlier PRs, merged): map types, map options, map size, rival placement, day/night, house and roof fixes, climate trees, Cinematic and Custom graphics, Highland/Marshlands character. See git history; each PR body says how it was checked.

Phase 4 (this branch, not merged; one pull request):

| Area | What changed | How it was checked |
|---|---|---|
| Start positions | New-game options "Start positions" (Default corners / Ring round you / Random) and "Fair starts". Ring puts every rival at the same distance from you; Random is seeded; Fair starts moves each rival's site (within 14 cells, on land you can reach) to the spot whose nearby trees, ore and farmland match yours | Unit tests (ring distances, repeatable random, fair is never further from your resources than plain on 3 seeds); probe over 4 seeds: ring starts' worst-over-best richness 0.38-0.66, with Fair starts 0.72-0.98 |
| Player count | Already there: 1-3 rival lords (up to 4 players), plus game modes | Existing tests |
| Mountain Pass | Two narrow passes (7 cells wide) in each cross-map wall instead of one wide one | Unit test (2+ passes on most seeds); map preview |
| Riverlands | Rivers run side by side 20 cells apart with rare, short fords (a 3-cell crossing every 64), so crossings are chokepoints | Map preview; every map still passes validation |
| Wet weather | Rain and storms soak the ground: darker soil, puddles in low open ground, ripples on water, greyer water | Software-GL renders (clear vs rain, lake in rain); unit tests |
| Ground micro relief | A small procedural bump on open ground that catches the low sun (fades with distance, off on sand, water and snow). Subtle: side-by-side renders show a finer grain, nothing dramatic | Software-GL render with the bump off vs on |
| Cliffs | Steep slopes show layered rock whatever their height | In the ground shader; visible on hills in renders; no dedicated test beyond the shader code check |
| Storms | Lightning flashes (sky and ambient jump white, quick flicker) every 7-16 s, with thunder after a random delay | Unit tests (no strikes in clear weather, strikes in storms); thunder sound is synthesised, not listened to |
| Colour grading | Storm, rain and snow drain colour; autumn warms; winter cools | Unit test of the saturation easing; not judged by eye |
| Roads and bridges | New buildings. Roads: villagers, carts and soldiers walk 40% faster on them (also over marsh). Bridges: built out from a shore or another bridge, make water walkable once finished, and can be demolished to cut raiders off. Both are dragged in rows, have models and build-menu icons | Unit tests (anchoring, unfinished bridge blocks, finished bridge walkable, chaining, removal closes it, road speed bonus and its removal); software-GL renders of a bridge over a lake and a road beside the keep |
| Damage | Below 60% health buildings puff dust; below 30% they also throw sparks. Scorch and grime spread over damaged buildings and clear after repair | Unit tests; software-GL render of the player's save with every building at 20% |
| Adaptive audio | Rain bed that follows wetness, thunder after lightning, music ducks under threat (raiders present), at night and in storms | Unit tests of the levels and the wiring; audio ran on a dummy driver, so nothing was listened to |
| Vignette | Soft corner darkening: off on Low and Medium, 0.18 High, 0.24 Ultra, 0.32 Cinematic | Unit test; software-GL render shows it faintly |
| Performance read-out | F3 shows FPS, frame time (average, worst), draw calls, objects, triangles, graphics level, map size, villagers and buildings, and logs a line every 2 s to `user://perf_log.csv` | Unit tests for the maths and the log line; no real-GPU numbers exist yet |
| Asset licences | `docs/ASSET_LICENCES.md`: provenance table and four concrete gaps | Based on the repository's own documents and a file scan |

## Already in the game before this upgrade (checked, not rebuilt)

Rival AI with skill levels, personalities, planner, formations (line, wedge, box), diplomacy, morale, raider camps, naval fleets, siege workshop and siege units (see `docs/ENEMY_AI.md`); villager and soldier animation including death; construction reveal; wind in vegetation; distance-based scenery LOD per graphics level.

## Not done

- Terrain: authored PBR texture sets with normal maps and erosion. The ground is still one detail texture plus shader noise (now with a procedural micro bump and cliff rock).
- Water: no refraction or planar reflection, no depth fog.
- Vegetation: no new species or LOD scheme beyond what exists.
- Post-processing: no depth of field, no colour-grading presets, no motion blur.
- New building models, construction stage meshes, roof damage geometry.
- New AI behaviour (nothing was added to the AI in this phase).
- UI polish beyond the new menu rows and icons.
- Performance optimisation: only the measuring tool (F3 and the log) was added. Nothing was profiled on a real GPU.

## Not verified anywhere

Everything visual was rendered with software OpenGL (Mesa) on a CPU. Not seen on a real GPU: the Vulkan Forward+ look (SSAO, glow, MSAA), frame rate at any size or level, whether puddles and ripples read well at real frame rates, how lightning looks and sounds, and how roads, bridges, damage and the new menu rows feel in a played game. Balance of every new option (start layouts, fair starts, roads, bridges, passes, fords) is unplayed.

## Corrections made along the way

- A render tool loaded the default slot instead of the save it was given, so some earlier "your save" screenshots showed the container's test colony. Fixed and re-rendered on the real saves (PR 41).
- Sun/clock mismatch, rival lords stranded on islands, a validator crash on a save without a version number: found while testing and fixed.

## Not done, or not verified

- Not done: terrain PBR textures and erosion, water upgrades, vegetation species and LOD work, weather/atmosphere effects beyond what already existed, new building models and construction stages, unit animation and IK, new AI systems (naval, siege, utility/behaviour trees, influence maps), formations, roads/walls/bridges/docks upgrades, camera/post-processing additions, audio, UI polish, performance work (LOD, culling) and a full asset-licence audit.
- Needs a real GPU or a long play session and could not be verified here: frame rate and look of any of the above (especially Huge/Gigantic maps and Cinematic), the new menu rows in a running window, how Highland/Marshlands/other new maps play, long games at large sizes with a grown colony, combat between lords and the player.
- Day length: one game day is 24 real seconds at normal speed (the config value), so the sun now cycles that fast. Not changed because it was not requested.
