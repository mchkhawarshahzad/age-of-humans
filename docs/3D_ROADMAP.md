# Age of Humans: 3D-only migration roadmap

Status key: **done** (in the game and tested), **partial** (exists, needs work), **todo**.
Audit date: start of the 3D-only direction. Statuses come from reading the code and
running the test suite, not from visual review on a real GPU.

## Phase plan (each phase ends with the test suite and a screenshot check)

| Phase | Goal | State |
|---|---|---|
| 1 | 3D is the only view. Removed the 2D toggle (F3, side button, settings, start option) and the 2D renderers (buildings, resource nodes, fog, terrain tilemap, boundary, effects, arrows, unit and corpse drawing, walk cycle) with their 2D-only tests. Simulation, saves, HUD, minimap and the screen-space rain overlay stay. | done |
| 2 | Graphics settings (Low / Medium / High / Ultra) and camera upgrade (tilt, smooth transitions, close-up). Quality is in Settings > Graphics and saved; first run picks a level from the GPU type. Camera: Page Up/Down or Ctrl+wheel tilt, eased zoom/turn/tilt, zoom-to-cursor, zoom up to 4x. | done |
| 3 | Living world: night lighting and torches, windmill/water wheel/forge animation, working villagers visible in buildings, construction stages. | done (see notes below); villagers do not gather at markets |
| 4 | Effects and audio: wakes, splashes, falling trees, research and construction finish effects, projectile trails, ambient sound. | done (sounds are synthesised, no looping ambient beds) |
| 5 | Military: formations, siege animation, gate movement, shield and weapon variety. | formations and siege animation done; gates unchanged; no new shield/weapon variety |
| 6 | Naval gameplay: free ship movement and commands, transport, warships, shipyard, sails reacting to wind. | done except a separate shipyard building (ships are built at the dock) and sail flapping (hulls heel instead) |
| 7 | AI and gameplay depth: smarter enemy AI, naval AI, events and objectives. | army retreat, pirate and rival raiding fleets; no new objectives or events beyond pirates |
| 8 | Performance pass with real benchmarks (tools/benchmark.gd), LOD, culling, shadow tuning. | measured; people shadows off when zoomed out; no real-GPU timing |

## Requirement audit

### 1. Graphics
- Terrain with hills, mountains, relief shader, biomes: done (no tile edges via shader blending).
- Water: partial (shaded water and shore foam; no real reflections or waves).
- Forests, grass, flowers, wind sway on GPU: done (wind system).
- Sun cycle and shadows: done. Night darkness, lit windows, torches: todo.
- Rain, snow, fog, seasons: done in the 3D view (weather tint, fog plane, snow cover). Fog banks and storms: todo.
- Building detail and materials: partial (authored kit pieces, procedural models, some still plain).

### 2. Living civilization
- Walk, run, work, carry animations: done. Idle variety: partial.
- Tree cutting, mining, farming, hunting, building: done (tool animations). Cooking and baking visible: todo.
- Families, marriage, children, aging: done (logic and child size). Villagers gathering at markets: todo.
- Chimney smoke: done. Forge fire/heat, windmill blades, water wheel: todo or partial.
- Torches and lights at night: todo. Staged construction: partial (scaffold and growth).

### 3. Effects and audio
- Dust, chips, sparks, completion burst, demolition debris, hit sparks: done.
- Wakes, splashes, falling trees, research-complete effect, projectile trails: todo.
- Sound: partial (SfxBank synthesised effects). Ambient loops: todo.

### 4. Military
- Soldiers, archers, combat animations, posts on walls/towers/gates: done.
- Formations: todo. Siege animation: partial. Gate movement through gates: partial.

### 5. Naval
- Dock, fishing boats, trade cogs, voyages: done (basic).
- Free movement, transports, warships, naval AI, wakes, sail animation: todo.

### 6. Camera
- Zoom, rotation, pan, edge scroll, bounds, tilt, eased transitions, close-up zoom: done. Free (non-90°) rotation: todo.

### 7. Interface
- Resource bar, build panel, minimap with territory, queues, research, health bars, selection rings, notifications: done.
- Destination indicators and upgrade previews: partial.

### 8. Gameplay
- Fog of war, tech tree, hunting, farming, trading, family, enemies, events, map types, objectives: done.
- Naval warfare, smarter AI: todo.

### 9. Performance
- MultiMesh, distance culling, GPU vegetation: done. LOD: partial. Quality presets: done (no frame-time numbers measured yet).
- Benchmarks must be run before any claim.

### 10. Migration
- Preserve gameplay and saves; delete 2D renderers only after 3D coverage is checked.
- Phase 3 (partly): day/night cycle with a moon, dusk/dawn colours, and lit lamps and torches on the keep, towers, gates, houses, tavern, chapel, market, barracks and more (the forge glows while it works). Lamp lights are pooled and follow the camera; the count depends on the graphics level (0/6/12/20). Watermills beside water get a turning wheel instead of sails. Building sites show stacked materials as work advances. Checked in night and dusk screenshots on software GL; no frame-time measurements yet.
- Camera: free rotation. Hold the middle mouse button and drag to turn to any angle (vertical drag tilts); Q/E still snap to the next quarter turn; WASD panning follows the shown angle; the angle is saved. Covered by unit tests; not tried with a real mouse in this environment.
- Phase 4 (partly): new effects (ship wake foam, splash, falling trees with dust and leaves, research sparkles over the Technology Center, arrow smoke trails) and new synthesised sounds (splash, tree fall, research chime, ship creak, hammer). Effects and sounds are unit-tested for existence and triggering only; not yet judged in a rendered screenshot. Still open: ambient fire/crackle loops, construction hammer sound hooked to villagers, siege and gate effects.
- Phase 5 (partly): group move formations (Loose, Line, Column, Wedge, Hollow square; press C), oriented along the direction of travel. Unit-tested for shape and for orders reaching everyone; not yet seen in a rendered screenshot. Open: siege animation, gate flow.
- Phase 6 (partly): ships can be commanded. Click a ship to select it (a ring marks it), right-click open water to sail, "Recall ship" sends it back to duty; ordered fishing boats stop adding to the catch, ordered cogs skip voyages; orders are saved. New War galley (120 wood, 25 iron) fires on raiders within about 300 px of where it floats. Seen in a screenshot (model fits and renders); the click/right-click path is covered by unit tests of the ship system only. Not built: ship-versus-ship combat, rival navies, transports, sails that follow the wind.
- Phase 7 (partly): a rival lord pulls back an attack army that has fallen to a third of its size; survivors that reach the fortress rejoin its barracks (unit-tested). The existing scouting, sieges, sallies, walls and border raids are unchanged.
- Phase 8 (measurement only, no speed-up claimed): `tools/benchmark.gd` now takes `--quality=0..3` and reports a census of visible meshes per scene branch. Measured on software GL (frame rates are meaningless there), busy village of 60 villagers, 10 raiders, 40 buildings, 60 frames per view: Low overview 551 draw calls / 1,624 objects / 0.70 M primitives, Low close 431 / 1,493 / 0.60 M; Ultra overview 1,703 / 2,772 / 1.97 M, Ultra close 862 / 1,919 / 1.23 M. So Ultra costs about three times Low in draw calls at overview, mostly from shadows and denser scenery. At Low overview the instances are: ~790 scenery/resource multimesh chunks, ~590 decoration chunks, ~760 character meshes (about 11 per figure). Tried 20-cell instead of 12-cell chunks: 541 vs 551 draw calls, not worth it, reverted. Not done: character LOD, impostors, merged character meshes, and any real-GPU timing.
- Phase 4/5 follow-up: ambient forge clink/crackle and mill creak when a working forge or mill is near the camera; axe, pick and hammer impact sounds on villagers; siege weapons animate (the ram's beam thrusts, the catapult's arm snaps up, with debris/dust and a thud on each blow, and the machine rattles while moving). All unit-tested for presence and response only; none checked in a screenshot. Gates already swing open for friends before this work; no further gate-flow changes were made.
- Ships heel with the wind (more with a side wind, more for sailing ships, and the bobbing grows with wind strength). This tilts the whole hull; the sails themselves are part of the imported model and do not flap separately. Unit-tested for the lean maths only. Siege weapons were scaled up 1.6x and lightened after a screenshot showed them too small and dark to read; the beam thrust itself was not captured in a screenshot.
- Indoor trades are visible: while a smithy, mill or market is running, its blacksmith, miller or merchant stands at the front of the building instead of vanishing (the blacksmith with the hammer animation). Checked in a screenshot for the blacksmith (standing at the front of the smithy); the door side of each building is not matched exactly, and the miller and merchant were not looked at.
- Naval threat: from day 25, when you own a dock, a pirate ship has a 7% daily chance to appear off it and sail in. War galleys within about 300 px shoot it (60 health, 9 damage per 2.5 s each); sink it for 30 gold, or it lands 3 raiders at the dock. Unit-tested (sinking, bounty, landing); a pirate ship is drawn with the Viking boat model but I have not seen it in a screenshot. Pirates are saved with the game. With one galley and a narrow channel the pirates can still land; two galleys are safer. Still no ship-versus-ship fire from pirates, rival navies or transports.
- Naval combat: ships now have health (fishing boat 40, cog 60, galley 90). A pirate ship within 190 px shoots the nearest of your ships (7 damage per 3 s) and sinks it when its health runs out; pirate fleets grow from 1 to 3 ships as the days pass. Unit-tested. "Rival navy" is only this: no rival lord sails ships.
- Performance (measured): people stop casting shadows when the camera is zoomed out (zoom below 0.8). Ultra overview on software GL went from 1,703 to 1,490 draw calls (-13%) and from 1.97 M to 1.50 M primitives (-24%); Ultra close-up unchanged (862 vs 850, noise). Same 60-villager, 40-building scene as above. Low is unaffected because shadows are already off there. No real-GPU frame times.
- Transport ships (built): a Transport (100 wood, carries 8) ferries villagers. Order villagers to a shore they cannot walk to; if a free transport waits at a dock, they walk to the dock, ride the boat along a water route, and are put ashore near the target. Ships now follow real water routes around land (A* over water cells) instead of straight lines. Unit-tested on an artificially isolated shore; ferry jobs are not saved (a save mid-crossing leaves the riders where they are, in the water, and they walk out). Not seen in a screenshot.
- Rival navies (built, simple): with rival lords in the game, pirate raids come more often and in bigger fleets (+1 ship per lord, max 4), announced as the rival lord's raiding ships. No rival lord owns or builds ships.
- Character impostors / merged meshes: not needed. A corrected census (visible-in-tree only) shows people are about 130 meshes for 70 figures (the earlier "11 per figure" counted hidden procedural parts), and the skinned figures already carry engine-generated LODs. The draw calls come from the ~800 scenery and ~590 decoration multimesh chunks and from shadows.
- Destination markers: a ring contracts and fades where an order was sent (green move, red attack, blue sail). Unit-tested; the one screenshot I took missed it because it had already faded.
- Dawn mist and weather haze: fog density rises after dawn and in rain, snow and storms. Unit-tested for the curve; not compared in screenshots.
- Water: it already has waves, a sky reflection that grows at grazing angles, foam and caustics. It does not reflect buildings or ships (no screen-space reflections in the compatibility renderer).
- Still open at the end of this pass: villagers gathering at markets, a separate shipyard building, looping ambient sound beds, new events/objectives, real-GPU timings.
- Closed in the last pass: looping wind and water ambient beds (water louder near shores/rivers; follow the effects volume and mute); townsfolk browse around working markets by day and go home at night (seen in a screenshot; decorative, not simulated villagers); three more objectives (market, dock, tavern; 15 in all, English and Spanish); a Shipyard building (140 wood, 30 stone, on the shore) that is now required to build war galleys and transports at a dock. The shipyard model is procedural and was not viewed in a screenshot. A harbour with a market also gets foreign merchant visits (5% a day from day 15, +20 gold). Still open: real-GPU timings.
- Screenshot check of the shipyard, dock, order marker and a pirate raid warning: the destination ring is visible (green); the shipyard and dock render as dark timber slabs in the rainy, overcast default weather (the whole scene is dim there, including a tavern); I could not tell the pirate hull apart from the other boats in the frames I took.
- Pirate hulls carry a black pennant with a red band. In the software-GL screenshot the pirate (red/white sail, top) reads as distinct from the brown fishing boat; the pennant itself is too small to make out at that zoom, so its visibility is unconfirmed.

## Design-brief pass (buildings, castle, ages, society, tutorial)
- Ten new buildings, each with a working effect and a procedural 3D model: Warehouse (+1000 materials/+300 food/+300 goods), Trading Post (+5% sale price, up to 3), Merchant House (+4 gold/day, up to 3), Archery Range (+12% arrow damage, up to 2), Stable (+10% walking speed, up to 2), Armory (+10% soldier damage, up to 2), Siege Workshop (towers +20% damage, +10% reach, up to 2), Guard Post (shoots, shelters 3), Defensive Platform (shoots, three archer posts), Moat (raiders wade at 40% speed; dragged in a line like walls). Gate levels 3-4 already draw the stone gatehouse with flanking towers, so no separate gatehouse building was added.
- Five ages (Tribal, Early Settlement, Medieval, High Medieval, Late Medieval) in `AgeSystem`: advancing is a deliberate act (villagers, finished buildings, technologies and a payment), shown and triggered in the Technology window (T). Buildings and technologies carry `min_age`; the build menu greys locked tiles with a tooltip.
- A Society technology category (Schooling, Public Administration, Healthcare, Population Development, Royal Administration) with popularity, tax, healing and training effects.
- Raiders that reach the keep now batter it (2 structure points a blow); masons mend 20 a day; a fallen keep loses the game.
- A seven-page first-run walkthrough (once per player, replayable from Help), English and Spanish.
- Verified by unit tests (2453 checks). A software-GL screenshot shows all ten new models render and sit next to each other, but the scene was dim (rain, overcast), so their look has not been judged. Balance numbers are first guesses, not play-tested. Still not done: hand-painted art, final audio, campaign, multiplayer, a graphical (non-headless) Linux export, and a real play-tested balance pass.

## Play-report fixes
- Bell: it now tolls every 2.4 s until stopped, a pulsing red glow rings the screen edge while it sounds, and stragglers (late arrivals, newborns, anyone pulled back to work) are called to shelter every 1.5 s. Villagers still cannot enter a full shelter.
- Raiders circling: military buildings (archery range, stable, armory, siege workshop) and the moat no longer count as walls; a raider that has slid along a wall for 4 s now breaks it instead of circling forever. Seen only in unit tests, not in a played raid.
- Assigning workers: an explicit order moves already-employed villagers to the new farm or pasture if it has room, and the refusal names the reason.
- Build panel: tiles show only a picture; name, cost and description appear on hover and in the preview card. 14 buildings that had no picture now have one rendered from their model (`tools/render_building_icons.gd --only=...`).
- The market and help windows have a frame and padding.
- Territory border is now a dashed line whose dashes march along it (shader on the ribbon). A software-GL screenshot pair shows the dashes and a change between frames.
- Buildings really rotate: the model is built for the unrotated footprint and turned a quarter per press of R (button or key), in the placement preview and once built; night lamps follow. A screenshot of four barracks at rotations 0-3 shows them facing different ways (the chimney and door sides differ). Gates and the bakery interior/farm crops are not turned.

### Pass: marker, panel, flags, border, decorations
- Destination rings now stay (pulsing) until every ordered villager/soldier arrives, the target dies, or 60 s pass; unit tests cover the lifetime cap only, not a live walk.
- Construction panel: "Back" sits at the right of the title, tiles are 60 px with the scrollbar hidden (mouse wheel still scrolls). Checked in a software-GL screenshot.
- Flags are separate meshes with a wind-driven cloth shader (keep/fort/tower/gate banners, rival banners, rally flag, pirate pennant, heraldic banners); amplitude and speed follow wind strength. Only the unit tests and an icon render exercise it; waving itself was not watched in motion.
- Territory border is draped on the terrain (per-vertex ground height, depth-tested). Not checked on steep hills.
- Raiders/enemies glide toward their simulated position with smoothed velocity to reduce leg jitter; not verified in a real raid.
- 14 decorations (Other tab): maypole, flower bed, rose garden, wayside shrine, wooden cross, lily pond, heraldic banners add popularity (cap +12); burning stake, pillory, stocks, gallows, whipping post, iron cages, dungeon add fear (cap 10): -1 popularity and +2% work speed per point. Models are original procedural meshes; icons rendered from them. Balance numbers are untested guesses.

### Pass: farms, running, rising construction
- Farm model: the fence was cut out of the authored farm mesh (and the Blender script) so wheat fields are open. Wheat now grows over 150 s per cycle; cut rows leave tied sheaves that disappear as they are collected, and farmers carry a wheat sheaf load to the store. Farmers only pose as working while the farm is on shift; with no row to plough/sow/reap they weed a row inside the field instead of standing outside.
- Double right-click makes the selected units run (1.8x speed, run clip) until the path ends or a new order is given.
- Construction: buildings under construction are revealed from the ground up by a per-instance height cut in the shared shaders (procedural models now use a ShaderMaterial instead of StandardMaterial3D); flags appear on completion. Seen once in a software-GL screenshot (barracks at 50%); wind-sway, night look and other shaders were not re-compared.
- Pasture and sheep pen: trough and hay moved to the front side (+z) instead of the back.

### Pass: raider archers
- Raider archers used to walk up to the keep and silently chip it (and bash walls in melee). They now stop at bow range and shoot arrows at the nearest building (towers, walls, gates and posts first, then anything, then the keep); arrows fly and damage on landing. Unit test only (an archer in range keeps firing, holds position, wears the keep down); not watched in a live raid.
- A headless 40-day playthrough-bot run showed no script errors but ended with a food shortage (2 farms, 10 villagers); not investigated whether that is balance or a regression.

### Pass: wheat plants, farmers in the field, builders at the wall
- Wheat rows are now real plants (slim stalks, nodding ears with awns, leaf blades; green while growing, straw-gold when ripe) instead of cones. Checked in a software-GL screenshot with the growth timer forced.
- Farmers on shift now step into the field (the in-field job also applies while the sim says "gathering", and within 7 units of the farm); not watched live.
- Builders turn to face the site while building and kick up chips with each hammer blow; not watched live.

### Pass: quarry workers
- Quarrymen used to swing their pick on the grass beside the quarry (they were drawn at their simulated position, the pad's edge). On shift they now walk onto the quarry pad and work at the rock face (rotated with the building), with the chips thrown there. Seen once in a software-GL screenshot with one worker; mines (workers inside) unchanged.

### Pass: gates, hunting, exhausted quarries
- Gates: the drawn gate only learned its open/closed state when buildings were rebuilt, so auto and manual gates never swung. The view now follows the live gate state every frame (unit test checks the target and that the leaves start to swing; not watched live).
- Hunting is now a visible trip tied to the real kill: the lodge's hunter marks a nearby animal (it stands still), the hunter walks out, aims and shoots at half-cycle (tracer), the animal dies at that moment, the hunter walks back carrying the meat, dresses it at the doorstep, and the existing hauling then carries the meat to a store. Hunt cycle lengthened from 10 s to 24 s so there is time to walk; meat per day is therefore lower (balance untested). Seen in a software-GL run with the progress forced (out, carrying, doorstep); the shot/tracer and a full natural cycle were not watched. No cut-away like the bakery: the dressing happens at the doorstep.
- Quarries/mines with no deposit left in reach now wait with "ore or rock left to dig" and warn once, instead of silently producing nothing.
- Hunting lodge walls and roof lightened (they read almost black).

### Pass: RTS command and management systems (12-part spec)
Verified by unit tests unless noted; none of it was played by hand, and screenshots are software-GL stills.
- **Stances / patrol / attack-move** (`SoldierOrders`, `MilitarySystem`): aggressive, defensive (default), stand ground, passive, hold position. Stance decides who is engaged, how far they chase and whether they return to their post. Patrol (click waypoints, right-click to start) loops forever; attack-move fights on the way and ends at the target. A plain move order ends a route and becomes the new post. Saved with the military state. Tests walk a 4-soldier patrol under real physics frames.
- **Formations**: 13 kinds (loose, single row, column, wedge, square, double row, three rows, four rows, double column, rectangle, defensive, scattered, circle). Selector in the soldier command panel, the cursor shows a ghost of the formation before a move/patrol/attack-move order. Not done: narrowing through gates (units path individually) and rotating formations with patrol legs beyond the leader's facing.
- **Command panel**: stance buttons with active highlight and tooltips, attack-move, patrol, garrison, ungarrison, formation selector (the Stop button stays above it). Patrol routes of the selected soldiers are drawn on the map.
- **Rally points**: any completed building with garrison room (towers, gates, keep, ...) or a barracks/stable can have one. Right-click the ground with such a building selected, or use the button; "Remove rally"; ungarrisoned soldiers walk to it; point snaps to walkable ground; removed with the building; saved. The flag takes the civilisation colour. Holding Shift when setting one applies it to every building of the same type; selecting several different buildings at once is not supported.
- **Resource limits** (`ResourceLimits`, `ResourcePanel`): per resource unlimited / fixed / disabled / per-villager / automatic, priority 1-5, stock/limit/worker/storage columns with a warning near full. Producers wait at the limit ("room under the gathering limit") and resume with 10 % hysteresis; workers released from limited workplaces move to wanted ones (one stays behind; 20 s grace, 60 s cooldown). Stock above a limit is never discarded. Only the resources the game has are listed (no clay, copper, berries or ingots exist in this project).
- **Work areas** (`WorkAreaSystem`): mark forest, stone, iron, gold, hunting, fishing or berry circles; radius, max workers, priority, enable, move, delete. Idle villagers fell trees inside forest areas; for the other kinds they staff the nearest matching camp/quarry/mine/lodge/hut in reach. Free villagers cannot yet gather stone, ore, fish or game without a building, so those areas rely on a camp. Trees (or matching rock/ore) inside enabled areas are marked with yellow discs while the window or tool is active (seen in a still). Circles are drawn while the window or tool is active.
- **Age-aware build panel**: ten data-driven categories (`panel_category` in buildings.json), only the current age's buildings are listed, tabs with nothing available hide, NEW badges (tab shows `*`) until hovered, unaffordable/locked tiles disabled with the shortfall in the tooltip, panel refreshes the moment the age changes. `requires_tech` is checked at placement and shown in the tooltip; the siege workshop now needs the Fortification technology.
- **Age upgrades** (`BuildingUpgrades`, data/buildings/upgrades.json): house, walls, gates, towers, guard posts, barracks, storage, granary, warehouse and keep gain tiers at ages 1, 2 and 4 (wood, improved, stone, grand): more health (percentage kept), a new wall material, rise-from-the-ground animation with dust and a notification. Buildings are changed in place so owner, position, rotation, workers and rally points are untouched; the tier is derived from the age so saves need nothing extra. Visually this is a material change, not new architecture (checked in a screenshot; subtle).
- **Banners and flags** (`BannerSystem`, `BannerModel`, `BannerPanel`): flag/banner/pennant, five patterns, five emblems, eight colours or the civilisation colour, three poles and sizes. A banner planted beside a building is fixed to its roof and destroyed with it; R turns the preview; designs restyle in place; waving cloth shares the wind shader. Seen in a software-GL still.
- **Performance**: 150 soldiers + 20 raiders cost about 3 ms per simulated tick (headless, no rendering). Rendering cost was not measured on integrated GPUs.
- Work areas can be sized with the mouse wheel: while aiming a new area (a preview circle follows the cursor) or moving one, and on an existing area under the cursor while the work-area window is open (wheel up = larger, 1 cell per notch, 2-16). Logic is unit-tested; the live wheel feel was not tried.
- Work areas window steps aside while aiming (it covered the map, so clicks never placed the area) and returns when the tool is put away.
- Marked work areas pulse (breathing circle plus an outward ripple ring) and show a floating title banner (kind, number, workers/limit) at their centre while the window is open.
- Work areas: the worker limit counts only villagers the area sent (hand-ordered woodcutters no longer show 7/3), and an area that cannot be staffed says why (needs a mine/camp nearby, no free slots, limit reached, no trees) in the window and on its banner.
- Stone, iron and gold work areas: idle villagers now mine the deposits inside the circle by hand (slower than a mine or quarry, which is still preferred when it has a free place), move on to the next deposit when one runs out, and stop when the resource limit is reached.
- Villager task display: one VillagerStatus describes the current activity (wood cutting, stone/iron/gold mining, farming, baking, transporting a named resource, ...) and the selection panel and workplace lists read it; an idle villager is a plain Villager, never a woodcutter by default; carried goods are shown.
- Building health: the panel used the base definition maximum, so upgraded buildings read 250 / 150; it now shows the real maximum. One rescale policy (keep the percentage) serves age, level and research changes; the research bonus applies to walls, gates and towers only; health is clamped after loading.
- Command indicators: selected villagers show an animated dashed green line along their remaining path to a pulsing ground ring (attack red, attack-move orange, patrol blue, rally gold, unreachable dark red); a marker is hidden when its units are deselected and vanishes on arrival or a new order.
- Trees and wild animals are clickable (animal > deposit > tree): an info card (WorldObjectInfo/WorldObjectPanel) with live values, a highlight ring, and "Mark for hunting" which points the nearest hunting lodge at the animal.
- Daily life (core): a fire pit in front of the keep where idle villagers gather (stand/sit slots, 3 s idle before heading there), hunger/thirst/fatigue per villager, meals paid from the stores (prepaying the day's rations), drinking at wells/shore, household larders, sleeping in assigned houses at night with alarm wake-up. Villagers with orders or a workplace keep at it and meet needs in place. Not yet: fire/well/door visuals, house panel and Inspect Interior, manual assignment UI (see PR notes).
- Daily life (completed): a Well building (drawn, listed in Infrastructure, villagers drink and fill jugs there); hinged house doors that swing open when someone walks in or out; an "Inside" button on houses that cuts the house open (beds, table, hearth, sleepers lying in bed, snoring); skeleton-driven sit, eat, drink, talk, warm-hands and lie poses with held bread, cup and bucket (the villager model has no such clips); log benches at the fire; new synthesised sounds (door, munch, gulp, snore, bucket) plus fire crackle; per-area Assign (selected villagers) and Free buttons in the Work areas window. Workers with a workplace now go home to bed at night instead of standing hidden in their workshop.
- Villager AI fix: one sleep window shared by leaving/entering/waking, arrival validation, commute-aware departure, logged state changes with reasons, F9 debug panel (see `docs/VILLAGER_AI.md`).
