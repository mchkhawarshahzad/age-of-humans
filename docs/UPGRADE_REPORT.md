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

## Phase 5: the second upgrade request (own pull request; checked item by item)

Test suite after each step: 4129 checks, 0 failures at the last full run. Renders are software GL on a CPU.

| Request item | Status | What was done and how it was checked |
|---|---|---|
| 3 New Skirmish form scrolls | Done | Fields sit in a scroll area (wheel, touchpad, drag, themed scrollbar); Start and Back are pinned below it and the area is capped to the window height. Values survive scrolling. Rendered at 1280x720, wheel scroll confirmed in the render script; other resolutions not rendered |
| 4 Selecting a building opens its interior | Partly | The Inside button is gone; selecting a finished house, tavern, barracks, archery range, stable, siege workshop, mill, bakery, smithy, store, tower, guard post, keep or chapel cuts it open and shows furniture, racks, stalls, forge, etc. The mill's millstone and gear turn. Occupants are shown only in houses (sleepers, as before); other buildings show furniture and machinery but no figures. Unit tests for every interior, one render of the mill |
| 5 Right-click rally points | Done | Right-click on the ground sets the rally point of the selected barracks, archery range, siege workshop, keep, stable, dock, shipyard and garrison buildings (existing marker and line). The Set Rally button is gone; Remove rally stays. Not new: the sound is the existing notification |
| 6 Editable work areas | Done | Left-click a marked area to select it; drag inside to move it, drag the rim (eight white handles) to resize it; invalid spots (water, off map) are refused and shown red; a radius readout and the first assigned villagers' names show on the banner; workers are redirected after a drag. Unit tests and a render of the handles |
| 7 Archers fire arrows | Partly | The combat code already only fires arrows for archers (checked, no melee branch for them). Added: ordering archers at a target beyond bow range shows "Archers: Target out of range, sir!" (subtitle plus a grunt sound, no recorded voice) and they still advance to firing distance and shoot. Line of sight added in a limited form: a mountain between archer and target blocks the shot and the archer moves closer (walls, trees and houses do not block, so wall and tower archers fire as before; unit-tested, balance not play-tested). I could not reproduce your melee sightings, so the cause is unconfirmed. The 'punch' clip is still the fallback for archers on non-authored character models |
| 8 Right buildings train right units | Partly | Archers are trained only at the archery range, spearmen only at the barracks (both add quarters). Cavalry (horsemen from the stable) and siege engines (workshop) were added later and are in the HUD and training queue. Not done: and (added later) a puff of drill dust at the door of a barracks, archery range, stable or siege workshop while it is training someone (unit-tested, not seen on screen) |
| 10 Children | Mostly | Children and elders can no longer build, gather, mine, hold a job or become soldiers (this was the construction bug). The population tooltip lists adults, children, elders, workforce at work and available, soldiers. Children now play by day near home or with other children and run home when raiders are near. The kingdom panel (Popularity button) now also lists population, adults, children, elders, workforce at work and available, and soldiers (unit-tested text, not seen on screen). |
| 14 Chimney smoke | Done | Only occupied homes smoke, with a steady per-house density; winter heats every occupied home. Fixes one house smoking while its neighbour stayed cold for no reason. Tavern and barracks smoke when working or manned |
| 15 Livestock | Done | Pen and pasture animals each wander, graze, stand, rest and drink at a trough, keep apart, stay inside the fence and go into a new shed in winter, storms and snow; they come back out after. No reaction to nearby activity. Unit-tested for behaviour; one render shows the shed and spread-out herd |
| 16 Apple orchard | Partly | Rows of varied trees, hundreds of fruit that show blossom in spring, small green apples in summer, ripe red apples in autumn and none in winter; baskets and an apple crate. Orchardists also have a reach-up-and-pluck pose with a basket (`World3DView.trade_pose`, unit-tested). Not done: new carrying models |
| 19 Production queues | Partly | The per-building queue limit rose from 5 to 20; units are paid for when they finish, so wood and housing still limit it. Continuous production, pause and pause-reason text were added later (checked in code: `TrainingQueue.set_repeating`, `status_reason`). |

### Added after the first pull request description

| Request item | Status | What was done and how it was checked |
|---|---|---|
| 9 Tower garrison | Partly | A tower now has a Select garrison button; the selected soldiers obey a right-click (they step out by the door, then move or attack) and can be posted again. Unit-tested. Opening a garrisoned building's cut-away now draws one figure per resident (up to 12) standing inside, and they leave when the garrison is released (unit-tested; my software-GL screenshot did not frame the tower, so the look is unseen). The authored tower already shows three arrow slits and shields on the front (rendered and looked at). Not done: slits on every side |
| 18 Dock command panel | Partly | The four ship buttons are now drawn icons (fishing boat, trade cog, transport, war galley) with a tooltip giving description, cost, build time, population and the reason a ship is locked (shipyard, resources, dock full, already building). Unit-tested; I could not render it because the test save has no dock. Other panels' text buttons are unchanged |
| 11 Villager tools | Partly | Shepherds hold a crook, fishermen a rod and orchardists a basket while working (before, only builders, woodcutters and miners held tools). Unit-tested for models and mapping; not rendered, and these three use the generic work sway rather than a bespoke casting or picking motion. Farmers' hoe and scythe, and bakers' and smiths' indoor work, were already animated |
| Livestock fix | Fixed | Found while testing: animals heading for the shed could deadlock at the door by yielding to each other; they no longer yield |

### Finishing batch (second request, continued)

| Request item | Status | What was done and how it was checked |
|---|---|---|
| 8 Stable and cavalry | Done for horsemen | The stable trains horsemen (40 wood, 16 s): mounted knight model on a horse, 1.6x walking speed, 1.5x melee damage, counted in soldier quarters, saved and restored, queue strip and icon button added. Unit-tested; the mounted look is the existing rival-cavalry horse rig, not rendered for the player this time. **Siege units for the player are still not built** (the workshop keeps its tower bonus) |
| 17 Flour mill | Partly | Redesigned: whitewashed tapering tower on a stone footing, timber bands, shingled cap, arched door and step, windows, hoist, wheat sheaves, a loading cart and flour sacks; sails are about 30% smaller and clear the roof. Rendered (portrait and in-world) in rain only; the interior with turning stones was done earlier. The grain-to-flour-to-bread chain itself already existed and was not changed |
| 19 Queues | Done | Per-building Pause/Resume, a Repeat toggle (continuous production) and a visible reason when a finished unit cannot be made (no housing, wood or quarters): the unit now waits and retries each second instead of vanishing, with one notification. Settings are saved. Unit-tested. The queue strip shows five slots and an N/20 counter (more would widen the panel); the archery range now has a queue strip too (it had none) |
| 13 Distinct buildings | Partly | Tavern: hanging tankard sign, barrels, table with benches and mugs. Barracks: two banner poles, weapon rack with spears and shields, straw dummy. Chapel: a small stone cross. Unit-tested that they are built; **not rendered** (the test save has no tavern and the barracks shot was taken from above) |

### Siege units and terrain (third batch)

| Request item | Status | What was done and how it was checked |
|---|---|---|
| 8 Siege units for the player | Done (logic, UI) / not rendered | The siege workshop trains a battering ram (60 wood, 10 stone, 22 s) and a catapult (80 wood, 30 stone, 10 iron, 28 s). Each is a one-soldier crew pushing the engine: slow (0.75x / 0.6x), ram 4x damage to structures and 0.3x to people, catapult 2.5x / 0.6x with a 260 range and thrown stones. Costs are checked together and nothing is taken when one resource is short; saved and restored; queue labels, icons, tooltips and Spanish strings. Unit-tested. The engine prop shown beside the soldier reuses the rival siege models and **was not rendered**; balance not played |
| 2 Terrain: erosion | Partly | Slopes get gully cuts (ridged noise running down the slope, darker washed soil). The shader compiles and renders without errors, but the only save I could render has flat ground, so **the gullies were never seen**; values are a first guess |
| 2 Water: flow, refraction | Partly | A noise-driven current carries a second ripple layer (two cross-faded phases), and the bed seen through the surface is refracted by the ripples and tinted by depth. Rendered on a lake (software GL): it draws without errors and looks plausible; compared with before only by eye, no measurements |
| 2 Depth of field and volumetric haze | Untested | Ultra and Cinematic only: a gentle far blur and a thin volumetric fog. These need the Forward+/Mobile renderer, so my software-GL renders cannot show them; the code runs in tests but **I have not seen the effect or measured its cost** on your hardware |
| 2 Reflections, displacement, authored PBR sets | Not done | Water has no planar reflection (sky tint, fresnel and sun glints only); the ground keeps its existing vertex relief and one detail texture rather than new authored material sets |

### Audio, AI and optimisation (fourth batch)

| Request item | Status | What was done and how it was checked |
|---|---|---|
| 12 Ambient and weather audio | Done (logic) / **not heard** | New procedural sounds: crickets, owl, frog, a canopy gust, plus a looping leaf-rustle bed that rises with the amount of forest around the camera. Birds sing by day and fall silent at night and in heavy rain; crickets, owls and (near water) frogs call on dry nights; wind gets louder in rain; thunder now lags the flash by distance and is quieter when far. The choice and level rules are pure functions and unit-tested; the sounds themselves are synthesised noise and tones that **I cannot listen to**, so their balance and taste are unverified. No footsteps or snow muffling were added |
| 20 AI | Partly | The rival attack planner now reads how many horsemen and siege engines the player fields: it favours spearmen and shields against horsemen, riders and archers against engines, and sends fewer riders against horsemen. Unit-tested on the weighting; **not played against**, so whether it makes rivals feel smarter is unknown. No other AI behaviour was changed |
| 21 Optimisation | Partly | Measured with a new script cost bench (`tools/bench_view.gd`, software GL, so script time only): per frame, building animation now skips buildings far outside the view, chimney state and "is it working" are refreshed a few times a second instead of every frame, rival structures and the enemy fort are placed once instead of re-sampling terrain every frame, and people far outside the view are not re-posed. On the 176-building test save the building pass went from about 865 us to about 590 us, `_sync_enemies` from about 470 to 360 us. `_sync_people` (about 1.4 ms with 34 villagers) is still the largest cost and was only trimmed. **No real-GPU or draw-call measurement**, no pooling or new LOD meshes; whether the game feels faster on your Intel UHD 620 is untested |

### Remaining items (fifth batch)

| Request item | Status | What was done and how it was checked |
|---|---|---|
| Stable and siege workshop models | Done / rendered | Stable: plank walls on a plinth, three stalls with half doors and name boards, hay loft with hatch and hoist beam, ridge cap and weathervane, trough, hitching rail, hay. Siege workshop: open timber hall with a bracing frame, hoist, a half-built ram, a bolt thrower, stacked beams, grindstone and anvil. Rendered side by side in software GL (`tools/shot_models.gd`): both read as intended; the loft hatch sits slightly into the roof edge. Unit-tested for triangle counts |
| House variants | Done (extras not seen in-world) | Six wall/roof looks (plaster or brick, five roof colours) chosen by building id, and four small props (woodpile, flower box, rain barrel, bench) that neighbours do not share. Applies to the kit-built house; **the authored `house.gltf` keeps its look and only gets the props**. Unit-tested; the props were not looked at in a game view |
| Tavern, barracks, chapel details | **Bug fixed** | The outside details added in batch 2 were silently skipped, because those buildings use authored models (or the kit path) which returned before the details were added. They now attach on both paths. Rendered: tavern sign and barrels, barracks banners, weapon rack and dummy are visible. Tavern props were pulled in so it still fits its 2x2 footprint |
| 11 Tool motions | Done (logic) / not seen | Fishermen cast, wait and reel; orchardists reach up, pluck and lower the fruit; shepherds lean on the crook and sweep the free arm. Pure function of time (`World3DView.trade_pose`), unit-tested for range and sequence. Only for the procedurally posed rigs; the look in motion was not watched |
| 2 Terrain material layers | Done (look unverified) | Grass, rock and dirt now have generated tileable normal maps (`TerrainMaterials`), each tiled at two scales and blended by what the ground shows (cliffs and rubble rock, yards and sand dirt). Their bumpiness also nudges roughness. Compiles and renders in software GL without errors; **I cannot tell you it looks better**. These are normal maps only, not full authored albedo/AO sets |
| 2 Water reflections | Untested | Screen-space reflections (depth-buffer ray march) mirror shore objects in lakes at grazing angles, enabled only on Ultra and Cinematic when the renderer is Forward+ or Mobile. The shader compiles in the Compatibility renderer with the effect off; **the reflection itself has never been run** and depth conventions may need adjusting on your GPU. No planar mirror camera (it would see the underside of the ground) |
| 18 Icons and tooltips | Partly | A new test selects 14 kinds of building and checks every visible icon-only button has a tooltip: it found and fixed one gap (empty queue slots). The training and dock buttons already had icons and tooltips; no new icon art was drawn for other panels (tech, market, diplomacy) |

### Icons and terrain sets (sixth batch)

| Request item | Status | What was done and how it was checked |
|---|---|---|
| Icons for tech, diplomacy and market | Done / viewed on a contact sheet | 36 technology icons (one per tech, replacing the shared category icon), 7 diplomacy icons (gift, ceasefire, peace, alliance, tribute, war, incite) and buy/sell icons for the market, all code-drawn and original (`TechIcons`, `tools/icon_sheet.gd`). Tech cards, diplomacy buttons and market buy/sell buttons use them. Unit-tested: every technology in the data has an icon, none is blank, no two are identical. Looked at on a generated sheet at 64 px: most read clearly, a few (peace, scythe) are weaker; **not looked at in the actual panels** |
| 2 Terrain sets | Partly (look unverified) | Each ground layer (grass, rock, dirt) now has a generated tileable colour map with baked ambient occlusion on top of the normal map from the previous batch, tiled at two scales and multiplied into the existing tint. About 240 ms extra at start-up. Renders in software GL with visible soft mottling; unit-tested for brightness, occlusion and layer differences. These are generated, not hand-painted, sets: **no height/parallax, no sand or snow layers of their own, and I cannot say whether they look better on your GPU** |

### Planar mirror and height detail (seventh batch)

| Request item | Status | What was done and how it was checked |
|---|---|---|
| 2 Planar water mirror | Done on Ultra/Cinematic / looked at in software GL only | A second viewport renders the world from a camera reflected in the water plane at half the window's size, and the water shader reads it flipped (with the water's ripples bending it). The lake bed is clipped in that pass so the mirror camera is not blocked by the ground. It sleeps when no water is on screen. It **replaces the screen-space reflection** from the previous batch, which was never run. Rendered a lake with trees in software GL: the water turns sky-coloured and soft tree silhouettes appear under the island and shore trees; the geometry maths (same screen x, flipped y) is unit-tested. **Cost on your GPU is unmeasured** (it renders the scene a second time, though at a quarter of the pixels), and I have only seen it under overcast rain; sun glare and night were not checked |
| 2 Height terrain | Partly (a visual effect, not geometry) | Steep parallax mapping with a height map for each ground layer (grass, rock, dirt; six steps, near the camera only, Ultra/Cinematic) so relief shifts with the viewing angle. The mesh itself is **not** displaced: characters, buildings and the CPU height lookups would all have to match, so macro height is still the existing hills and mountains. Unit-tested that each layer's height map has real relief; renders without shader errors, but I **could not tell by eye that it helps** at the camera angles the game uses |

### Geometric displacement and slow-machine guard (eighth batch)

| Item | Status | What was done and how it was checked |
|---|---|---|
| Geometric ground displacement | Done, small amplitude | Open land now has low rounded mounds (up to 0.16 units, about a twelfth of a cell) that are real mesh displacement: they are baked into the relief texture the vertex shader reads, so `height_at` (used by units, buildings, trees) returns the same heights. They fade to zero at shores, so the lake bed and waterline are unchanged. Unit-tested (mounds exist, never go below the flat level, lake stays flat, lookups are continuous); a village and a lake rendered in software GL with no buried decals or floating buildings. Mounds are subtle at the game camera angle; I could not judge the look on your GPU. Mounds are not flattened under buildings, so a building can sit up to the mound height off level |
| Water mirror cost | Reduced after a report of 7 FPS | The user's FPS overlay showed 7 FPS with 1856 draw calls on a Custom preset. The mirror viewport is now a third of the window size, redrawn every third frame and only while water is in view; and if the game stays under 24 FPS for 3 seconds with the mirror on, the mirror and parallax switch themselves off. The real cause of the 7 FPS is **not confirmed**: I cannot measure on that GPU |

### Slow-machine work (ninth batch)

| Item | Status | What was done and how it was checked |
|---|---|---|
| Diagnosis from a user recording | Measured | On the Medium preset, 1407x720, Forward+, debug build, 157 buildings: frame about 133 ms, **render CPU 3-18 ms, GPU 83-159 ms**. The renderer's CPU side is not the problem; the GPU is. The "scripts" number in the overlay was mislabelled (it is the engine's whole-frame process time) and is renamed |
| Automatic quality governor | Done, unit-tested logic | If frames average under 22 FPS for 6 seconds the game drops to Low for this run (saved setting unchanged), and if still slow renders at 0.6 scale. The first window after loading is skipped. Not in headless runs. Tested the decision function only; not run on slow hardware |
| F4 cost probe | Done, not run on a GPU | With the F3 overlay open, F4 switches shadows, glow/AO, ground, water, buildings, trees, grass, people and resolution off one at a time and tabulates the GPU time each saves (also written to perf_probe.txt). The steps and restoring are unit-tested; the numbers need a real GPU |

### Slow-machine findings (tenth batch)

| Item | Status | What was found and done |
|---|---|---|
| The "133 ms, 7 FPS" reading | Explained | It is a **cap, not a measurement**: the engine limits a frame step to 8 physics steps (133.3 ms). On the user's machine the same 133.3 ms appeared on Custom, Medium and Low, and the log files confirm it. The real frame time is longer (the overlay's engine figure said 440-600 ms). The overlay now times frames with the wall clock |
| Scrolling "slow" | Fixed in code, unverified on the user's machine | Camera panning used the capped step, so on a slow machine it crawled at a third of its speed. It now uses the real elapsed time (up to half a second). Frames stay choppy while they are slow; the camera just covers the right distance |
| Script cost | Ruled out | With the renderer switched off the same save runs at about 7 ms per frame (paused or at speed 4), so scripts are not what is slow. Measured with `tools/bench_frames.gd` |
| GPU cost | Partly known, cause not found | User's overlay: Low at 0.6 scale showed GPU 30 ms, Medium 134-159 ms. Neither explains a frame of several hundred ms, so something outside what the renderer timer covers is still unaccounted for. The overlay now also names the graphics adapter (to rule out software rendering) |

### Painted textures (eleventh batch)

| Item | Status | What was done and how it was checked |
|---|---|---|
| Painted ground colour maps | Done, looked at in software GL | Grass, rock and dirt colour maps are now painted from brush strokes (soft round brush dragged along a bending path, bristle streaks, strokes wrap at the edges so the map tiles) instead of smooth noise. Original, generated from a seed, no files. Unit-tested: same seed gives the same picture, strokes vary the colour, the picture wraps. Costs about one second of start-up in a debug build. Whether it looks better than the noise version on your screen is your call |
| Painted building surfaces | Done, looked at in software GL | The packed surface atlas used by every authored building (planks, timber, stone, cobble, plaster, shingle and more) has brush streaks and soft stepped tone patches painted over it by `tools/paint_atlas.py`, per cell and wrap-around so each surface still tiles. Seams, mortar lines and shingle edges are kept. Each surface keeps its original average brightness so the lighting balance is unchanged. The unpainted original is kept in `tools/art_source/` so the script can be re-run or reverted |
| "Hand-painted" | Wording | Nothing here was painted by a person: it is a generated brush-stroke look, not artwork from an artist. A real painted set would still be better |

### First real probe table (twelfth batch)

| Item | Status | What was found and done |
|---|---|---|
| F4 table from the user's laptop | Measured | New 256x256 game, 10 villagers, 21 buildings, Low, Intel UHD 620, Forward+, debug build: 43 ms a frame (23 FPS). With **no 3D drawing at all the frame is still 38 ms** and the GPU 1 ms, so about 90% of the frame is the game's own code and interface, not graphics. Trees and rocks are the only drawing item that matters (saves 11 ms); shadows, water, buildings, people and glow save nothing measurable on Low |
| F5 script probe | Added, not run on the user's machine | Stops one part of the game at a time (HUD, 3D view, simulation, weather and so on) and tables the frame time, so the biggest consumer of the game's own code is named. Parts are always put back; tested that every part is restored |
| Earlier 1 FPS reports | Unexplained | Those were on a larger colony (48 villagers, 157 buildings); the cost clearly grows with colony size. The F5 table on such a colony is the next thing needed |

### Thirteenth batch: the first stall found

| Item | Status | What was found and done |
|---|---|---|
| F5 probe run by me (software GL, 3D off, 128-cell save) | Measured | Frame 33 ms; stopping the 3D view saves 11 ms, simulation 6 ms, the rest is spread thin. No single part dominates, so this is many small costs plus stalls |
| Trees/ground-mask rebuild | Fixed, measured | `_rebuild_masks` took 89 ms and `_rebuild_resources` 30 ms in one frame, and they re-ran every 2.5 s whenever a tree was cut (a freeze, not a smooth cost). Mask rebuild now keeps the water layer between calls, fills layers from the set cells only and uses a two-pass blur: 89 ms to 34 ms (same numbers, unit-tested). After a rebuild the next one waits 30 times as long as it took (2.5-20 s) so it costs at most about 3% of the time |
| Still unknown | Not verified | Real frames on the user's big colony; the F5 table from that machine is still the data needed. These changes are measured only in software GL |

### Fourteenth batch

| Item | Status | What was found and done |
|---|---|---|
| F6 one-key report | Added, tested | In the F3 overlay, F6 runs the drawing probe, then the game-code probe, then writes one file `perf_report.txt` (system line, map/villager/building counts, both tables) |
| Miners flip between mining and idle | Seen in the user's log, not fixed | Several stone miners at the same two work spots alternate "Mining 1-2 s, idle 2-3 s" on days 72-98. Reading `WorkAreaSystem._mine_by_hand` and `nearest_deposit` I found no cause (both check the stock limit the same way); it may be a harmless reassign gap or a real loop. Not reproduced here |

### Fifteenth batch: civilizations, selection tools, terrain, rain

| Requirement | Status | Files | Verification |
|---|---|---|---|
| Civilization architecture (4 civs x 5 stages) | Implemented and tested for the data, kit and wiring; **looks only checked in software-GL renders**, not on a real GPU. Shells exist for house, storage/granary/warehouse, market/trading post/merchant house/tavern, barracks/archery/stable/armory, workshops, chapel, tech centre, keep, tower/guard post, wall. Farms, orchards, pastures and pens keep their crops and animals and gain the civilization's fence, farmhouse or shed; gates keep their swinging leaves and get the civilization's gatehouse; docks, shipyards and huts are workshop shells; the small garden pieces get corner posts and a pennant (`dress`). Aldmere keeps the existing hand-modelled look for the player. | `scripts/world3d/ArchitectureKit.gd`, `Models3D.gd`, `World3DView.gd`, `kingdom/Civilizations.gd`, `data/civilizations/civilizations.json` | `tests/unit/test_civilizations.gd` (distinct meshes per civ, stage growth), `tools/shot_models.gd` renders, one in-game render of a Valmont settlement |
| Rival civilizations and identity | Implemented and tested: each lord gets a civilization other than the player's, its fort and structures use that kit at a stage from its days; economy bias, tower/wall ratios and attack pace come from the civilization data; saved with the lord. Rival soldiers are dyed in their civilization's tunic colour (looked up through the lord that fields them); no per-civ unit models. | `ai/RivalLord.gd`, `RivalBase.gd`, `RivalCouncil.gd` | `test_civilizations.gd`, full suite |
| Research in in-game days | Was already day-based, paused and saved; now shows days left, old saves are clamped on load, and **rival lords research by the same rules** (same data, days, age gate; paid from their stockpile). | `kingdom/ResearchSystem.gd`, `ui/TechPanel.gd`, `ai/RivalLord.gd` | `test_controls.gd`, `test_civilizations.gd` |
| Double-click selection | Implemented and tested at logic level (same unit type / same building type in the visible viewport, summary "12 Archers"); building group gets a soft marker. Not exercised with a real mouse. | `input/SelectionController.gd`, `World3DView.gd`, `ui/SelectionActions.gd` | `test_controls.gd` |
| Remove units / demolish (single and bulk) | Implemented and tested: buttons with a confirmation dialog showing the count, the keep cannot be demolished, no stale ids, not counted as battle losses; units die through the normal death path, buildings slump and sink with dust. | `ui/HUD.gd`, `core/GameSession.gd`, `military/MilitarySystem.gd` | `test_controls.gd` |
| Space toggles the bottom panel | Implemented and tested (state, selection kept); slide tween not watched on screen. | `ui/HUD.gd`, `input/InputRouter.gd`, `KeyBindings.gd` | `test_controls.gd` |
| Q/E four-direction camera | Implemented and tested; free rotation was removed (middle-drag now makes quarter turns). | `camera/CameraController.gd`, `input/InputRouter.gd` | `test_camera.gd` |
| Higher terrain | Partly: mountains are 8 m (was 4.5), hills roll between 0.4 and 1.4 m by fractal noise, mountain ridges use ridged noise; same seed gives identical land. Hill cells stay buildable; mountains stay unwalkable and unbuildable (terrain class); the ground within one cell of a mountain is too steep to build on when the player places something (saves and the AI skip this rule). Relief gets a thermal-erosion pass (crests wear down, scree gathers at their feet); seeded raindrops then carve gullies down the rock and hill flanks; terrain textures were already generated in code, and each map now also gets its own rock colour and snow line from its seed. Not seen on a real GPU. | `world3d/TerrainRenderer.gd` | `test_relief.gd` |
| Rain audio | Implemented and tested at logic level; **not listened to**. Rain is rarer and shorter (weather odds and lingering), 10 dB quieter, light and heavy rain are two different sounds, streams are paused while dry, faded over about three seconds, and silenced while the main menu is shown. | `world/WeatherSystem.gd`, `audio/SfxPlayer.gd`, `SfxBank.gd` | `test_controls.gd`, `test_audio.gd` |

### Not started

A real hand-painted set by an artist.

## Already in the game before this upgrade (checked, not rebuilt)

Rival AI with skill levels, personalities, planner, formations (line, wedge, box), diplomacy, morale, raider camps, naval fleets, siege workshop and siege units (see `docs/ENEMY_AI.md`); villager and soldier animation including death; construction reveal; wind in vegetation; distance-based scenery LOD per graphics level.

## Not done

Checked against the code in the sixteenth batch: several items that older versions of this list called "not done" already exist (construction-stage meshes `Models3D.site_materials`/`scaffold`, vegetation distance culling via `visibility_range_end`, depth of field and volumetric haze, planar water reflection, refracted water bed, tonemapping). What is genuinely not there:

- Photographic PBR scans: none. The ground now ships its own authored sets instead (grass, rock, dirt: albedo+AO, normal+height, roughness; 512 px, seamless) generated by `tools/generate_pbr_ground.py` from my own noise, so they are original. The shader reads the roughness maps too. Rendered once in software GL (loads, no errors, ground still reads as grass/dirt/rock); **not compared against the old generated maps on real hardware**, and these are procedural, not hand-painted or scanned.
- Motion blur is a custom full-screen pass (`MotionBlur.gd`, Ultra/Cinematic): pan/turn blur from the camera's own movement. Unit-tested on the blur vector only; **never seen running**.
- AI: naval fleets (`NavalAi`), a sector defence/heat map (`DefenceMap`, `AttackPlanner`) already exist; rival research is now chosen by a utility scorer (`UtilityAi`: outmatched, hungry, raided or at peace, plus the civilization's plan as a bonus); building and attack decisions still use the earlier rule-based planners, and there are no behaviour trees. Rivals also get civilization plans, research and counter-weighting against horsemen and siege.
- Foot IK on slopes is in (`FootIk.gd`, High quality and above; a custom skeleton modifier with an analytic two-bone solver). Godot's own `TwoBoneIK3D` did nothing when I tried it, so I wrote the solver. Seen only in software GL on a stand-in ground (feet planted 0.25 above the body's ground mid-walk, leg bends, foot keeps its pose); **not seen on real terrain in a running game**. No hand IK (tools still follow the clips).
- Per-civilization soldier *bodies*: soldiers share one body but now differ by uniform colour, sash and headgear (plumed helm, horned cap with fur collar, turban with gem, crested helm with cheek plates). Rendered once in software GL.
- Performance work was only script-side; nothing profiled on a real GPU.

## Not verified anywhere

Everything visual was rendered with software OpenGL (Mesa) on a CPU. Not seen on a real GPU: the Vulkan Forward+ look (SSAO, glow, MSAA), frame rate at any size or level, whether puddles and ripples read well at real frame rates, how lightning looks and sounds, and how roads, bridges, damage and the new menu rows feel in a played game. Balance of every new option (start layouts, fair starts, roads, bridges, passes, fords) is unplayed.

## Corrections made along the way

- A render tool loaded the default slot instead of the save it was given, so some earlier "your save" screenshots showed the container's test colony. Fixed and re-rendered on the real saves (PR 41).
- Sun/clock mismatch, rival lords stranded on islands, a validator crash on a save without a version number: found while testing and fixed.

## Not done, or not verified

- Not done: see the "Not done" list above. Roof damage now has geometry (charred hole, snapped rafters, slumped corner, fallen beams) and colour grading has six presets; the hole slab did not show in my one software render of a thatched house, the rafters, corner and beams did.
- Needs a real GPU or a long play session and could not be verified here: frame rate and look of any of the above (especially Huge/Gigantic maps and Cinematic), the new menu rows in a running window, how Highland/Marshlands/other new maps play, long games at large sizes with a grown colony, combat between lords and the player.
- Day length: one game day is 24 real seconds at normal speed (the config value), so the sun now cycles that fast. Not changed because it was not requested.

## Final checks (seventeenth pass)

- Continue/Load: a unit test saves a named slot, changes the stockpile, loads the slot through `GameManager.load_game()` (the core of Continue) and checks stockpile and civilization come back; the menu's `latest_save_slot()` finds the save. The loading-screen overlay itself is skipped when headless and was not seen.
- Input: real `InputEventKey` (Space, E) and `InputEventMouseButton` (double-click) events are fed to `InputRouter` / `SelectionController`; Space toggles the panel, E is one exact quarter turn, a double-click on a house selects all houses in view.
- Villager ping-pong: a 205-day headless soak (`tools/soak.gd`, 2 years requested, cut at 280 s) printed no `ping_pong` warning from the behaviour recorder. That is absence of evidence in one colony, not proof; the soak colony also ended small (8 people) with several workplaces blocked on missing storage, which I did not investigate.
- Mountain relief: one software-GL render of a `mountain_pass` colony at a lowered camera shows the ground rising into a rock ridge. Frame rate and look on a real GPU remain unchecked.

## Visual pass 1 (photo-scanned materials)

First, partial step of the visual overhaul request. Real CC0 Poly Haven scans (see `docs/ASSET_LICENCES.md`) replace the
procedural building-atlas cells for planks, timber, stone, cobble, plaster, shingle, tile, thatch and soil
(`tools/build_atlas.py`), and the grass/dirt/rock ground layers (`tools/build_ground.py`, with real AO, height, normal and
roughness). The steppe and desert ground tints were toned down because they gave the yellow wash. Before/after
screenshots: `docs/previews/visual_*_before_after.png` (software GL, rain scene).

Not done: new building/character meshes, new animations, trees/vegetation replacement, water shader work, LOD changes.
The network allowed Poly Haven and ambientCG; Quaternius packs are served via itch.io/Google Drive and could not be fetched.

## Visual pass 2 (water)

The lake shader had regular horizontal banding from fixed-direction sine waves and sparkle/caustic grids. It now
domain-warps the wave coordinates, fades fine ripple, sparkle and caustic detail with camera distance, breaks the
sparkle up with noise, darkens/cools deeper water, and samples the planar reflection with a soft 9-tap blur at a lower
cap. Before/after: `docs/previews/visual_water_before_after.png` (software GL, rain).

Looked at and left alone: Quaternius CC0 trees/bushes/rocks are already used (MultiMesh, visibility ranges, Low..Cinematic
presets, civilization architecture with ages, scaffold + progressive construction materials). Poly Haven's trees are
4-17 million triangles of scanned foliage and cannot be decimated into usable game meshes, so they were not imported.
Not verified: the construction-stage look on screen (the screenshot tool got a `site=` option but the test frame was not
centred on the changed building). Not done: new hand-authored building/character meshes and animations.

## Visual pass 3 (buildings: materials and authored civilization houses)

Done and visually checked (software GL, gameplay camera plus lineup close-ups; not on a real GPU):

- **Code-built civilization shells now use the photo-scanned atlas.** `LowPoly` colours can carry a surface id
  (`LowPoly.tag`); tagged vertices are textured with world-space projection (no UVs needed) from the same CC0 Poly
  Haven atlas as the authored models, with normal mapping, drift tone and a contact shade towards the ground.
  `ArchitectureKit.Pal._tag_materials` assigns surfaces per civilization and stage (plaster / planks / stone, thatch → tile,
  turf → shingle, slate). Palette hues are compressed in brightness so dark timber no longer renders as black slabs.
- **Box edges are chamfered and roofs have thickness** (fascia, soffit, capped ridge) so silhouettes catch the light.
- **Authored Blender houses for Skarhold, Valmont and Sahrabad** (`tools/blender/build_arch_houses.py`, three tiers each,
  chosen from the architecture stage: 0-1, 2-3, 4): notched log walls with turf/board roofs and carved gables; ashlar with
  quoins, voussoir arches, slate roofs, crow-steps and a turret; rendered walls with vigas, lattice windows, awning and dome.
  `Models3D.authored_civ_model` uses them when present and falls back to the code-built shell. Aldmere keeps the
  existing authored house.

Preview (top: Skarhold before, middle: Skarhold after, bottom: Valmont after): `docs/previews/visual_buildings_pass3.png`.

Not done in this pass: other building types still use the code-built shell (with the new materials); construction/destruction
stages not re-verified; each authored house is 6-17k triangles, so per-building LOD is required before large settlements
(next).

## Visual pass 4 (watchtowers, barracks, construction stages)

- Authored Blender **watchtowers** and **barracks** for Skarhold, Valmont and Sahrabad, three tiers each
  (`tools/blender/build_arch_military.py`, 2.5k–5.3k triangles): Skarhold's tapering timber tower with a shingled
  gallery, Valmont's ashlar tower with crenellations and slate cone, Sahrabad's rendered tower with a tiled cone;
  long barracks halls with weapon racks, a training dummy and banners. They use the same near/far LOD swap as houses.
- **Construction stages verified visually** with a new `site=` option in `tools/shot_models.gd`
  (footing → rising walls with scaffold → roof → finished). The rising-wall cut works on the authored meshes too.
  Preview: `docs/previews/visual_buildings_pass4.png` (top: house site 15/45/75/100 %, middle: towers, bottom: barracks).
- Still not done: market, farm, resource buildings and the keep as authored models; destruction stages not re-checked;
  characters and animations; terrain; character LOD.

## Visual pass 5 (markets, storehouses, woodcutters, keeps)

- Authored Blender **markets** (paved square, striped-awning stalls, well, trading hall from tier 1), **storehouses**,
  **woodcutter lodges** (chopping block, log pile, drying rack) and **keeps** (battered plinth, courses, four corner
  towers with conical or domed roofs, gatehouse with portcullis, battlements, banner) for Skarhold, Valmont and
  Sahrabad, three tiers each (`tools/blender/build_arch_civic.py`, 4–8k triangles), with the near/far LOD swap.
- Checked in a lineup and at the gameplay camera on a Valmont settlement (`docs/previews/visual_buildings_pass5.png`;
  software GL only). The Valmont town now reads as stone houses under slate with a towered keep instead of grey blocks.
- Still on the code-built shell: farms, quarry, mines, mills, bakery, smithy, tavern, chapel, granary and the rest.
  Aldmere keeps its earlier authored models. Destruction stages not re-checked. Characters, animations, terrain and
  character LOD are untouched.

## Visual pass 6 (culture-based civilizations)

The four fictional civilizations (Aldmere, Skarhold, Sahrabad, Valmont) are **replaced** by four real-culture ones, keeping each
one's gameplay role. Old saves and ids map across (`Civilizations.LEGACY_IDS`): Aldmere → Chinese (farming bonus, default),
Skarhold → Mongol (soldier armour), Sahrabad → Turkish (trade), Valmont → Indian (build speed).

- **Chinese:** stone terraces, white walls between vermilion columns with bracket sets, curved hip roofs with swept-up eaves
  (grey tile, jade at the last age, imperial yellow on the keep), a pagoda watchtower, a paifang market gate.
- **Mongol:** felt gers on stone rings with rope bands, crown rings and painted doors; a stilted timber watchtower with a felt
  hut; ger camps, a hitching rail, wagons; the khan's great gold-crowned ger inside a palisade with horsehair standards.
- **Turkish:** whitewashed stone, lead and turquoise domes, arcaded barracks, a domed covered bazaar, minarets; a palace-mosque
  keep with a great dome, half domes and four minarets.
- **Indian:** red and cream sandstone with string courses, jali screens, multifoil arches, chhatri pavilions and onion domes;
  a stepped tower, a pillared bazaar, a fort-palace keep with bastions.

Authored Blender models (`tools/blender/build_cultures.py`, three tiers each, up to 10k triangles) for house, tower, barracks,
market, storage, woodcutter and keep. The code-built shells (used at distance and for every other building type) were
redrawn for the house form and re-tinted/re-textured for the rest. Soldier headgear is per culture.
Preview: `docs/previews/visual_cultures.png` (gameplay camera, software GL).

Honest limits: farms, mills, smithy, bakery, tavern, chapel, quarry/mines, walls, gates and the other building types still use the generic working
models plus the culture palette and trim, so they are not yet culture-specific in form. The code-built far-LOD shells for
tower/barracks/market/keep still follow the earlier generic shapes with the new palettes. Civilization names and descriptions are not localised.
Units still wear the generic body models with a culture helmet; culture-specific clothing and animations are not done.

## Visual pass 7 (remaining culture buildings)

Authored culture models (`tools/blender/build_cultures_civic.py`, three tiers each, four cultures) added for: temple (chapel),
forge (smithy, armory), workshop (bakery, fishing hut, hunting lodge), mine (quarry, iron mine, gold mine) and academy (tech
centre). Existing models are reused for more ids (`Models3D.CIV_MODEL_KIND`): guard post → tower; archery range and stable →
barracks; granary → storage. Preview: `docs/previews/visual_cultures_civic.png` (lineups plus a Turkish settlement at the
gameplay camera; software GL).

Still generic (working models with culture palette/trim or the older shells): farms and orchards (culture farmhouse and
fence annex only), mill, tavern, merchant house, trading post, warehouse, siege workshop, shipyard, dock, walls and gates.

## Visual pass 8 (culture clothing for people)

- New `Models3D.add_civ_outfit`: every villager and soldier of the player's culture (and every rival's soldiers) now wears that
  culture's clothes on top of the working body: Chinese cross-collared robe with a broad sash and black cap; Mongol wrapped
  blue/ochre deel with orange trim, fur collar and fur hat; Turkish kaftan, vest, baggy trousers and fez; Indian dhoti, kurta,
  shoulder cloth and turban. Soldiers keep their culture helmet. Previously only rival soldiers had any culture gear and the
  player's own people were generic.
- Checked with a new lineup tool (`tools/shot_people.gd`, preview `docs/previews/visual_people_cultures.png`, software GL).
  The robes are static overlays, so leg swing is hidden under skirts; arm/leg animation itself is unchanged.
- Not done: new animations (gather/build/fight/death clips already exist from the earlier rig and were not changed), male/female
  body variants per culture, equipment upgrades by age beyond the existing gear, character LOD, terrain and vegetation work.

## Visual pass 9 (one model per building type)

Correction to passes 7: several building types shared one culture model (bakery, fishing hut and hunting lodge were all
the same "workshop"; granary and storehouse the same model; the archery range and stable reused the barracks, the guard
post the tower, quarry and both mines one "mine"). That is removed. `tools/blender/build_cultures_full.py` now builds a
separate model, in each of the four cultures and three age tiers, for: granary (stilted bin / felt silo / stone silo / clay
kothi), warehouse, bakery (domed oven, chimney, bread racks), smithy (open forge, hearth, anvil), armory (shield wall,
racks), fishing hut (stilts, jetty, nets, boat), hunting lodge (log walls, antlers, hide frames, smoking rack), quarry
(stepped pit, crane, cut blocks), iron mine (adit, rails, smelter and chimney), gold mine (adit, headframe, sluice, pans),
tavern, trading post, merchant house, archery range (targets), stable (horse heads at half-doors, trough, hay), siege
workshop (engine frame and trebuchet), guard post (timber lookout, beacon), shipyard (hull on the slipway, scaffolding,
crane) and dock (pier, crane, moored boat). `Models3D.CIV_MODEL_KIND` maps each building id to its own model and a test
asserts that no two building types share one. Previews: `docs/previews/visual_building_types_a.png`, `_b.png`,
`visual_mongol_settlement.png` (gameplay camera, software GL).

Still generic: farms, orchards, pastures, sheep pens, mill (its animated sails live on the generic model), walls, gates,
platforms and the decoration objects. The Mongol gabled roofs are plain felt with rope ribs and read flatter than the
other cultures' roofs. Not measured: frame cost of the heavier models on a real GPU.

## Visual pass 10 (mill and holdings)

- **Mill**: four culture towers (Chinese pavilion mill with curved roof, Mongol timber round tower under a felt cone,
  Turkish whitewashed stone windmill, Indian red sandstone tower with a chhatri), three tiers each. Before this the
  culture mill was a plain hall with no sails at all. The turning sails are added by the game on a hub at the tower front
  (`Models3D.MILL_HUB_HEIGHT` / `MILL_HUB_FRONT`); the animation, the work-state check and the watermill swap still use them.
- **Orchard, pasture, sheep pen** no longer share the same "fence plus shed" annex: the orchard has a picking shed, fruit
  crates, a ladder and bee skeps; the pasture an open herd shelter (felt dome for the Mongols), trough, hay rack and
  bales; the sheep pen a shepherd's hut, wool bales, shearing post, hurdles and feed trough; the farm keeps its farmhouse
  and gets haystacks, a well and a scarecrow. These are code-built and simple compared with the Blender models.
- Preview: `docs/previews/visual_mills_and_holdings.png` (software GL, stage 3 lineup). The sail hub position was checked
  in a still render only, not with the sails turning in game.
- Still generic: walls and gates (culture forms from the earlier code shells), platforms, decorations, the far-LOD code
  shells of the older building types, and all character animation/LOD work.

## Visual pass 11 (city walls)

The wall segment (135 of the 176 buildings in the test settlements) was a 1 m picket or stump. `ArchitectureKit._wall` now
draws a culture wall, 2 m or more high and 1 m thick: Chinese whitewashed rammed wall on a stone plinth with a grey-tile
coping, ridge and vermilion posts; Mongol palisade of thick sharpened logs lashed to rails over an earth bank; Turkish
dressed-stone wall with a turquoise string course, crenellated parapet and slit; Indian red sandstone wall with a cream
coping, string course, pointed kangura merlons and arrow slits. Segments still tile edge to edge. Preview:
`docs/previews/visual_walls.png` (single-segment lineup and the Chinese settlement at the gameplay camera, software GL).
Gates are redrawn to match: Chinese whitewashed piers with vermilion posts carrying a double-roofed gate tower; Mongol lashed log posts under a horned cross-beam with felt banners; Turkish round crenellated towers with terracotta cones joined by an arch block; Indian red sandstone bastions with chhatri domes and a merlon row (`docs/previews/visual_gates.png`, gameplay camera, software GL). Not verified: corner/T-junction joins in a long player-built wall, and
frame cost with hundreds of the richer segments on a real GPU.

## Visual pass 12 (character detail LOD)

Culture clothing and helmet overlays and the soldiers' spears, shields, swords and bows now have a visibility range
(`Models3D.PERSON_DETAIL_RANGE`, 75 m): beyond it only the base body is drawn. Measured with `tools/measure_people.gd`
(60 soldiers, archers and villagers, software GL draw-call counter): 150 draw calls from 32 m (unchanged) and 150 -> 60
from 108 m. This is a draw-call count, not a frame time on a real GPU, and it covers the code-built people only (the
skinned FBX characters and the old shadow cut-off at far zoom are unchanged). At 75 m a person is a few pixels tall, so the
popping is not expected to be visible, but that was not judged in motion.

Reviewed and left alone: the terrain and vegetation at the gameplay camera (ground painting, mixed conifers and
broadleaf, shrubs, rocks, ferns, flowers, cattle) already read well in the screenshots taken this pass; no change was
made there. Remaining known gaps: new character animation clips and male/female bodies per culture.

## Visual pass 13 (clothing follows the animated skeleton)

Correction: every person in the game is a skinned, animated model (clips: idle, walk, run, gather, build, chop, mine,
attack, shoot, defend, death), but the culture clothing from pass 8 was added as one static mesh on the body, so it would not
have followed the limbs and head while a figure walked or worked. Clothing and helmets are now separate head, chest and hips
pieces, each hung on the matching bone with a `BoneAttachment3D` (`Models3D._dress_parts`), so hats nod and robes lean with
the body. Lineups rendered mid-stride (walk) and mid-swing (attack) with `tools/shot_people.gd clip=walk t=0.3` show the
pieces moving with the figure (`docs/previews/visual_people_animated.png`). Limits: the skirt piece is hung on the hips, so
it does not swing with each leg; the pieces are sized for the standard male model and the female villager model wears the
same cut; checked in stills only, not in continuous motion, and not in the running game camera.

## Visual pass 14 (culture wells)

The well was one generic model for every culture. It is now built per culture in code: Chinese whitewashed ring with four
vermilion posts under a black-tiled pavilion roof; Mongol open stone shaft with a sweep pole, leather bucket and felt trough;
Turkish octagonal stone well house with slim columns, turquoise band and grey dome; Indian stepped red-sandstone rim with a
cream chhatri dome (`docs/previews/visual_wells.png`, lineup only: the lineup tool adds its own marker props, so I did not judge
them at the gameplay camera). Still generic: platform, moat, road, bridge and the far-LOD code shells of older building forms.

## Visual pass 15 (culture platforms, moats, roads, bridges)

Platform, moat, road and bridge were single generic models. Each is now built per culture in code: platform (Chinese
whitewashed base with a tiled watch roof, Mongol log deck with sharpened screen, Turkish crenellated stone tower base,
Indian sandstone terrace with pointed merlons and domes), moat (stone, earth-and-stake, turquoise-banded and sandstone
lips), road (grey flagstones, rutted earth, dressed cobbles, red sandstone slabs) and bridge (red-railed arched deck, lashed
logs, stone parapets, sandstone deck with domed corner pillars). `docs/previews/visual_infrastructure.png` shows them in
lineups only (software GL); not judged at the gameplay camera, and the bridge/moat differences are modest at that distance.
Tests assert all five infrastructure kinds, including the well, differ between the four cultures. Still generic: the far-LOD
code shells of older building forms.

## Visual pass 16 (far-distance shells)

Checked the far zoom of the Mongol and Turkish settlements: beyond 55 m buildings switch to the code-built shell, and the
Mongol halls and stores read as flat pale slabs with a very low roof. Their shell roofs are now steeper with a dark ridge board
(`ArchitectureKit._hall` and `_store`, Mongol branch). This is a small silhouette change, seen only in a single-building
shell render (software GL), not re-judged at far zoom in a settlement. The shells still share the culture-agnostic building
forms (dwelling, store, hall, market, barracks) with only per-culture roofs and trim, so distant buildings of different types
within one culture look alike; the authored models take over inside 55 m. Not attempted: a shell per building type.

## Visual pass 17 (a far-distance shell per building type)

Buildings of the same form (store, market, barracks, hall) used one shared far-distance shell, so a distant granary,
warehouse and storehouse (or bakery, smithy, quarry, mines...) looked alike. `ArchitectureKit._type_mark` now adds one
type-specific feature to each shell: silo drum, warehouse wing, trading-post flag mast, merchant balcony, tavern sign,
archery targets, stable paddock, armory shields, siege crane, bakery oven, smithy anvil and forge, log pile, quarry
blocks, mine head-frame with an ore or gold heap, fishing mast and sail, antlers, shipyard ribs, dock pier. A test asserts
the shells of the building types within each form differ. Lineups: `docs/previews/visual_far_shells_a.png`, `_b.png`
(software GL, shells built directly). Not judged at the real far zoom in a settlement; the markers are small and several
(target rack, shields, log pile) are only a few pixels across from far away. Still open: per-culture male/female bodies.

## Localization of civilization texts

The civilization names, epithets, descriptions and bonus lines lived only in `data/civilizations/civilizations.json` in
English, so the skirmish civilization picker stayed English in Spanish. `Civilizations.localized(id, key)` and `display_name`
now pass them through `Tx.t` (the English text is the catalog key, falling back to English); the Spanish catalog has all 20
texts and a test checks that each one is translated. Only the main-menu picker and description use them today; I did not find
other screens that show these texts. The Spanish was written by me and has not been reviewed by a native speaker.

## Real-camera check of damage and construction

Damage: a Turkish settlement with every building at 20 % health, gameplay camera (software GL), shows charred patches and
scattered debris on the walls and roofs, so the destruction stage reads in the real view. The dark prong shapes over some
roofs in these shots are the ambient crows frozen by the paused screenshot, not damage geometry.

Construction: the first attempt (`site=`, which flips an existing building's state) did not rebuild the model, so it proved
nothing. `tools/screenshot_save.gd place=<building>,<progress>` now places a real new site near the keep through the building
manager. Gameplay-camera shots (software GL): a Chinese bakery at 50 % shows a scaffold cage around a half-raised whitewashed
wall with vermilion posts and no roof yet; a Turkish barracks at 25 % shows the scaffold over a low foundation slab. Both read
as construction in the real view. Other buildings and stages (75 %+) were not re-shot at the gameplay camera. The tool also
gained `frame=` to wait longer before the shot.

## Visual pass 18 (women in the civilian trades)

Every civilian trade model (farmer, woodcutter, miner, builder) was male, and the only female model was used just for
trades that have no model of their own. `tools/blender/build_characters.py` now also builds `farmer_f`, `woodcutter_f`,
`miner_f` and `builder_f` (the existing female body with each trade's clothes, gear and headwear, same rig and clips), and
`Models3D._apply_pilot_person` gives every third civilian of a trade the women's model (`rig["female"]`). Fighters are
unchanged. The culture clothing from pass 8/13 is still the same cut on both bodies, and the culture outfits were sized for
the male body, so a woman's robe fits less exactly. Lineup: `docs/previews/visual_people_women.png` (seen mostly from behind,
long hair visible on the women); a side-on mid-stride walk render (`tools/shot_people.gd yaw=90 clip=walk`) shows the women's models walking with the same clip, long hair, and the culture robe sitting acceptably on the narrower body; the chop clip (arms raised overhead, same as the men, in a still at one moment; tools are attached by the game, not shown in the lineup) was also rendered; attack, mine and build on them were not. Models are generated by our own
Blender scripts (no third-party assets), so the licence register is unchanged.

## Civilization- and age-specific build-menu icons

Problem (reported): the bottom construction panel showed one fixed icon per building (`assets/buildings/<id>.png` or a
code-drawn fallback), the same for every civilization and age. `BuildingIconStudio` now renders each icon from the real 3D
model: the player's civilization, its current age (stage) and the building's upgrade level, one fixed camera angle and light
rig, transparent background, cached by (building, civilization, stage, level) and drawn in the background one per frame.
`HUD._icon_for` is the single path for the tiles, the preview card and the selected-building card; `refresh_building_icons`
runs on an age advance and when the civilization is set. Until an icon is drawn (and in headless runs) the old art shows, so a
tile is never empty. Tooltips with name, description, cost, locked-age and missing-technology reasons already existed and are
unchanged. Evidence (software GL): `docs/previews/visual_icons_civs.png` (8 buildings x 4 civilizations, age 2) and
`visual_icons_ages.png` (4 buildings x Chinese and Turkish x ages 0-4, jade and gold roofs appear in later ages); a gameplay
shot of the Mongol game shows the yurt icon on the tile and the preview card. Not done: a hand-painted PNG per building (the
brief preferred renders from the models, which is what this is); the corner posts some models carry show in the icon.

## Roads as one continuous surface

Finished roads used to be one flat slab per cell, which read as rectangular strips with seams. `RoadRibbon` now draws all
finished road cells as one terrain-following surface (built in 8x8-cell chunks, only the touched chunks rebuild): cells join
sideways and diagonally, the outline is smoothed so diagonals and corners curve, junctions merge, the edge fades into soil and
turf, and the material follows the civilization's age (dirt, compacted earth, gravel, flagstone, cobblestone) tinted by the
civilization's stone colour. The old per-cell model stays only for roads still under construction. Movement speed bonus and
navigation are unchanged (they already used `road_cells`). Evidence: `visual_road_materials.png` (four materials on a test
field with a curve, junction, branch and plaza) and `visual_roads_in_game.png` (a track and branch in the Chinese game).
Not done in this pass: road-width choice, paid upgrades between materials (the material follows age, not a purchase), worn
paths from traffic, automatic connection to building entrances, a multi-click curve tool, stylized slope cuts.

## Wells, bridges and line placement (pass 2 of the wells/roads/bridges brief)

- **Wells:** a finished well within 12 cells raises the yield of farms by 20 % (`WorkplaceSystem.irrigation_factor`). The
  existing behaviour (villagers drink and fill jugs, the well's water refills daily) is unchanged. Rival lords now put a
  well into their build order after the second farm and their farms get the same +20 %. Tests cover both.
- **Bridges:** the culture's bridge now also follows the age (`Models3D._bridge_age`): timber trestle early, stone piers from
  age 2, dressed-stone parapets from age 3, gilded end posts from age 4 (`visual_bridges_ages.png`, four civilizations x ages 0, 2, 3, 4).
  Building, destroying and crossing bridges (unfinished pieces block, finished ones are walkable, demolition re-closes) was
  already covered by tests and is unchanged.
- **Dragged runs (roads, bridges, walls, moats):** the preview status now shows the run's length and total price, and the
  real reason when nothing in it can be built, instead of a fixed wall message.
- Not done: the two-click bank-to-bank bridge tool with automatic length, bridge width choice and distinct bridge types
  (arch, fortified, drawbridge), ships passing beneath raised spans, an AI that builds bridges, a bucket animation on the well
  model, and a well/bridge upgrade or repair button.

## Pass 3: two-cell wells and bridges, one-cell roads/walls/moats, worn paths

- Sizes: roads, walls and moats stay one cell wide; the well is 2x2 and the bridge is now 2x2 as well (two cells wide, laid
  in two-cell pieces). A farm is watered only by a finished well within 2 cells of it (was 12).
- **Bridge tool:** drag from the bank; the span carries on by itself across the water (up to 8 more pieces) until it reaches
  the opposite bank, every piece rests on the one before it in the preview, and the deck turns to follow an east-west run. The
  status shows length, total cost, and the real reason when invalid. Tests cover the run.
- **Ships** sail on terrain water only, so they already pass under bridges. Unfinished pieces block walkers; demolition re-closes them.
- **Worn paths:** every frame a walker stands in a cell adds to a footfall count (`WorldManager.tread`); at 500 the cell
  is a worn path: +12 % walking speed and drawn as a narrow bare-earth track (`World3DView._rebuild_worn`, refreshed every 3 s).
  Footfall is saved and restored. Tested.
- **Wells** show a bucket that is lowered into the shaft and hauled up on its rope.
- Repair already works for every building; a bridge/well "upgrade" is the automatic age look (timber -> stone piers -> parapets -> gilded posts).
- Not done / not verified: a gameplay screenshot of a bridge over a river and of the bucket (the test camera missed the well; no script errors),
  separate bridge types (arch, fortified, drawbridge), AI lords building bridges (their bases are abstract), a paid
  road upgrade, automatic links from roads to building entrances.

## Pass 4: bridge forms, door spurs, bridge seen in play

- Bridge pieces now take a form by age: timber trestle (0-1), stone piers (2), stone arch courses under the deck (3), fortified
  crenellated parapet with gate-blocks and gilded posts (4), in each civilization's style.
- Roads now reach the doorsteps of finished buildings within four cells of them (a drawn spur; buildings and navigation are unchanged).
- A two-piece bridge built in a running game across a lake (`visual_bridge_in_game.png`, age 0 timber): the deck turns to follow
  the run and the rails stay beside the way.
- Still not done: a drawbridge type, AI lords building bridges, a paid road upgrade, and a gameplay view of the door spurs
  and of the bucket on a well.

## Pass 5: in-game check of road, door spur and bridge together

`visual_road_spur_bridge_in_game.png` (software GL, Arabia save, Chinese civilization): a finished street runs from the
lake bridge past two houses; the curved branch to the upper house's doorstep is the road-to-entrance spur, the road is one
smooth surface with a soft edge and the two-piece timber bridge joins the bank. The well placed in the same scene was not
visible in the frame (its placement was probably refused), so the well bucket is still unchecked in play. Not built: drawbridge,
AI lords building bridges, paid road upgrade.

## Pass 6: paid road upgrade

Roads have three levels like walls, gates and towers: select a finished road, press Upgrade (level 2: 40 stone + 20 wood, level 3:
100 stone + 40 wood). It applies to every road at once: +0.1 walking speed per level on roads (1.4 -> 1.6), and the road
surface steps to the next finer material (dirt -> compacted -> gravel -> flagstone -> cobble, on top of the age's material).
Saved with the other defence levels; a new game starts at level 1. Tested (cost exists, purchase succeeds, speed rises, reset).
Not seen in the running game (the button uses the existing Upgrade control). Still not built: the drawbridge type (needs an
animated leaf bound to the gate open/close logic) and AI lords building bridges (their bases have no map to route over).

## Pass 7 – Complete visual overhaul brief (partial)

**Completed and tested (suite 5025 checks, 0 failures):**
- Research is time-based (15 s / 45 s / 120 s by tier, `seconds` in `technologies.json`), follows the simulation clock (pause and speed), is independent of day/night; the Technology Center opens the research panel on selection; the panel shows percent and time left; old saves convert. Rival lords still count days.
- Smooth 360° camera: held Q/E and middle-drag turn continuously; minimum pitch lowered to 9° so the horizon shows.
- Visible sky (`SkyDome` shader): gradient, sun disc, moon, stars, drifting clouds, sunrise/sunset glow, weather cloud cover (`docs/previews/visual_sky_times.png`, software GL).
- Longer day: the sun is up for ~79 % of the clock, villagers' night 0.88–0.12.
- Walls: each wall cell reads its eight neighbours (walls, gates, towers) and draws arms towards them, so runs, corners, T and cross junctions and diagonals are continuous in every style (`docs/previews/visual_walls_connected_palisade.png`, software GL); neighbours rebuild on add/remove.
- Doors: `BuildingInstance.front_dir()/front_cell()` give the door side for every rotation (the drawn door and the doorstep agree, tested); villagers' entry point, spawn point, daily-life door, quarry slots and road door spurs now use it (before, doors were always treated as south even when the model was turned).
- Commands: gate/repair/upgrade refusals always show a reason (default text when a system gives none). Stress tooling: `tools/bench_frames.gd` and `tools/bench_scriptprobe.gd` take `stress=N` (adds N houses, a 370-cell wall ring and villagers). Measured with software GL on the Chinese save: script cost at speed 1 rose from ~23 ms to ~53 ms per frame with +250 houses/+83 villagers (675 buildings); the 3D view's own per-frame update functions total ~2 ms, so the growth is in the simulation/villager side (not yet pinned down or fixed). Real first-click failures were not reproduced.
- Training grades: Swordsman (barracks, needs Steel Weapons, wood+iron), Crossbowman (archery range, needs Archery, wood+iron), Scout (stable, faster, weaker) - each fights as its base kind with its own cost/damage/speed/queue time, shows in the building card with its cost and the reason when locked, and is saved. They reuse the existing spear/archer/horse command icons and portraits (no new art yet). Pikemen and crossbow-era age gating beyond the tech are not done.
- Shorter nights exposed a flaky schedule test: villagers who reached bed right before dawn were up again at once; everyone now sleeps at least 0.08 of a day once in bed.
- Ships: shift-click, box-select, double-click same kind, one right-click moves the whole group to separate spots, ring per selected ship.

**Partly verified only:** sky checked in a standalone dome scene, not with real GPU; ship selection is unit-tested, not played.
**Not started:** new character models, formation audit in play, per-building entrance markers for unusual footprints, building-specific training UI audit, first-click reliability under load, stress settlement, LOD/MultiMesh work.

## Pass 8 – Cavalry horses
- The first rebuild looked wrong from the side (a goat-like shape: the neck leaned backwards because the tilt sign was wrong, body was two balls, legs straight posts). Rebuilt again: one long barrel with chest and croup, a forward-leaning tapering neck with mane, a long downward-pointing head with muzzle, eyes and ears, a tail, slender two-section legs with fetlocks and hooves, and tack. Side and three-quarter views on a software-GL sheet (`docs/previews/visual_cavalry_horse_volume.png`, `..._three_quarter.png`). Rider modelling is unchanged (legs still mostly hidden behind the horse); not seen in the running game.
- Riders: the skinned rider stood straight inside the horse (only the hidden procedural body had been moved), which is why it looked like a robot on a horse. `RiderPose` (a skeleton modifier, like `FootIk`) now seats it after the animation runs: hips on the saddle, thighs over the barrel, knees forward, feet in stirrups, hands at the reins, slight lean; the skirt that hid the legs is hidden and foot planting is off for riders (`docs/previews/visual_cavalry_rider_seated.png`, software GL, two civs). Not yet seen in a running game with real cavalry; shield and armour remain chunky low-poly.
