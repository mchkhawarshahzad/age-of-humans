# Performance audit

Stage 1 of the graphics/performance work: measure first, then change only what
the numbers point at.

## How to measure

```bash
xvfb-run -a godot4 --rendering-method gl_compatibility --path . \
  --script tools/benchmark.gd -- --out=/tmp/bench.json --frames=60 [--only=3d|2d]
```

`tools/benchmark.gd` starts the real game with 60 villagers and a 10-man raid,
then samples four fixed camera set-ups (2D and 3D, overview zoom 0.6 and close
zoom 1.4): engine monitors (draw calls, objects, primitives, texture/buffer
memory, node count) plus timed simulation costs.

**Caveat:** the only renderer available where this was measured is Mesa
llvmpipe (software OpenGL). Absolute FPS/ms there says nothing about a real
GPU. Draw calls, objects, primitives, memory and node counts do not depend on
the renderer, so those are the numbers to compare. Real-GPU FPS has not been
measured.

## Findings (baseline, before any change)

| Fact | Value |
|---|---|
| PNG files in `assets/` | 38 (the game's art is glTF/FBX 3D models) |
| 2D view | ~250 draw calls, ~5–9k canvas objects, 16.6 MB texture memory |
| 3D view | 2665 (overview) / 3263 (close) draw calls, ~6000 nodes, 126 MB texture memory |
| Simulation tick (60 villagers + 10 raiders) | 2.0 ms; population 0.05 ms; military 0.33 ms; one A* query 0.10 ms |

* **Individual PNGs are not the bottleneck.** There are only 38, the 2D view
  already batches into ~250 draw calls, and simulation/pathfinding cost
  ~2 ms per 0.1 s tick.
* **The cost is the 3D view's draw calls.** Trees, rocks and scenery are
  already `MultiMeshInstance3D` chunks (633 resource + 867 decor nodes, ~2000
  surfaces); each chunk costs one draw call per surface *per shadow pass*.
* Replacing chunk size 12 -> 24 cells cut draw calls only ~6%; not adopted
  (coarser culling for a small gain).
* Turning shadows off entirely showed shadows are ~50% of 3D draw calls and
  primitives (close 3324 -> 1388, overview 2665 -> 1637).

## Change made: adaptive shadows

`World3DView._fit_shadows`: 2 shadow cascades instead of 4, shadow range
follows camera distance (50–90), and shadows are skipped when zoomed far out
(camera distance >= 60, shadows are a few pixels there).

| 3D view | draw calls before | after | primitives before | after |
|---|---|---|---|---|
| overview (zoom 0.6) | 2665 | 1637 (-39%) | 1.19 M | 0.71 M (-40%) |
| close (zoom 1.4) | 3263 | 2177 (-33%) | 1.96 M | 1.25 M (-36%) |

Close-zoom shadows are still drawn (checked by screenshot). Zoomed far out the
3D view no longer shows shadows.

## Stage 2: nature texture atlas and person draw calls

Per-category hiding on the benchmark scene (60 villagers + raid, overview)
showed where the draw calls really were: **people ~1100 of 1446**, decor ~140,
resources ~120. So the tree atlas was a smaller win than guessed, and the
largest one was elsewhere.

* **Nature atlas** (`Models3D._build_atlas`): the 12 nature textures
  (bark, leaves, rocks, grass, flowers; 1024 px each) are packed at runtime
  into one 2048 px atlas with one shader material. Bark tiles along the trunk,
  so the shader repeats the model's UVs inside its atlas cell (cell origin in
  UV2). Each tree/rock/bush surface set is merged into a single surface (all
  42 nature models merged, 0 fallbacks for the trees checked). The tangent
  normal maps of the bark are no longer used.
* **People:** the skinned characters were tinted with `material_overlay`, which
  draws every surface twice. They now use shared tinted material copies (33
  cached materials), halving their draw calls.

| 3D view, benchmark scene | draw calls | primitives |
|---|---|---|
| overview: stage 1 -> atlas -> people | 1637 -> 1562 -> 1076 | 0.71 M -> 0.75 M -> 0.64 M |
| close: stage 1 -> atlas -> people | 2177 -> 2156 -> 1687 | 1.25 M -> 1.26 M -> 0.90 M |
| overview total vs. original baseline | 2665 -> 1076 (-60%) | 1.19 M -> 0.64 M |
| close total vs. original baseline | 3263 -> 1687 (-48%) | 1.96 M -> 0.90 M |

Checked by screenshot: forest, ferns, rocks and tinted villagers look correct.
Still software-rendered; no real-GPU FPS.

## Not done / next candidates

* Remaining person cost: health bar, carried goods and 3 hidden tool nodes per
  person; distant people could use a cheaper shared mesh.
* The 2D view draws thousands of individual canvas items for trees; a
  `MultiMeshInstance2D`/atlas path is the candidate if 2D frame time matters on
  real hardware (needs a real-GPU measurement first).
* Terrain, forest placement and the pre-rendered 2D sprite pipeline from the
  brief are not changed here.

## Stage 3: terrain and water

The 3D terrain was already a continuous shader surface (mask-driven coastline
with noise warp, beach, lake depth, forest floor, snow); nothing is drawn per
tile. This stage added the missing natural variation, all in
`TerrainRenderer.gd` shaders (no new nodes, textures or draw calls):

* **Soil variation:** broad lush / parched / bare-earth patches in three noise
  scales, so open land no longer reads as one tint; bare soil never appears on
  beaches.
* **Wet sand:** a darker, glossier band above the waterline.
* **Water:** the solid shoreline stripe became a drifting, broken foam line;
  caustic light on the shallow bed; sky reflection towards grazing angles.

Checked by screenshot (river, beach, forest). Draw calls are unchanged by
design; the extra per-pixel noise cost is not measurable here (software
renderer) and has not been measured on a real GPU.

Not done: real height relief (hills are still flat; units and buildings assume
y = 0), and a 2D-view equivalent (the game defaults to the 3D view).

## Stage 4: forests and resources

Already in place before this stage: species regions (pine / oak / mixed
groves), generator clusters, per-tree rotation and scale, undergrowth, and
deposits drawn as connected rock formations with ore chunks (not one object per
tile). Added (visual only; map generation, saves and gameplay are unchanged):

* **Forest depth:** trees with many neighbours grow taller, lone and edge trees
  are smaller, so groves get a ragged outline; edge trees also spawn saplings
  and more undergrowth (ferns, bushes, mushrooms).
* **Irregular spacing:** jitter inside the cell doubled (+-0.25 -> +-0.47
  cells), random lean (+-4 degrees), non-uniform height, per-tree tint and hue
  (the atlas shader now honours instance colour).
* **Meadow boulder outcrops:** rare clusters of mossy rocks of different sizes
  in open grass (hash-placed, identical on every load, not harvestable).

Benchmark after the change (3D, same scene): overview 1076 -> 1082 draw calls,
close 1687 -> 1697; primitives +1.5%. Checked by screenshot (forest edge, gold
formation).

Not done: ore deposits keep their existing look; map-generator forest shapes
are still circular clusters (changing them would alter every seed's map).

## Stage 5: buildings and units

The brief proposes pre-rendering 3D models to 2D sprites. This game renders a
true 3D scene, so that would add an asset pipeline and lose free camera
rotation without addressing the measured cost. The cost was draw calls from
multi-surface models, so those were merged instead:

* **Characters:** the skinned people had 5-9 surfaces each (skin, eyes, hair,
  shirt, pants, socks...), all flat colours. They are merged into one skinned
  surface per character, with the colours (blended with the profession tint)
  baked into vertex colours, and engine LODs regenerated. Meshes are cached per
  variant and tint.
* **Hand props** (axe 4 surfaces, hammer 4, shields...): untextured props are
  merged into one vertex-coloured surface.

The benchmark scene was extended with a built-up village (10 buildings placed;
the scan is limited by free ground), so the "before" below differs from earlier
tables. Same scene, before vs after this change:

| 3D view | draw calls | primitives |
|---|---|---|
| overview | 1345 -> 749 (-44%) | 0.695 M -> 0.701 M |
| close | 2222 -> 1045 (-53%) | 1.040 M -> 1.040 M |

Triangle counts are unchanged; only the number of draw calls fell. Verified by
screenshot (skin, hair, clothes and tools look as before). Slight loss: metal
sheen on tools (merged props use one roughness).

Not done: buildings themselves were not changed (not the dominant cost in this
scene); sprite pre-rendering was deliberately not adopted.

## Stage 6: final benchmark and validation

Method: the same `tools/benchmark.gd` scene (60 villagers, a 10-man raid,
11 buildings, 1347 trees; 40 sampled frames per phase after a warm-up) was run
on the code from before Stage 1 (checked out in a separate worktree) and on
the current branch, one after the other, under the same software renderer
(Mesa llvmpipe). Draw calls, objects, primitives, memory and node counts are
renderer independent; the `process ms` column is a software-GL time and is
shown only because it moved the same way, not as a GPU figure.

| Scene | Metric | Before | After | Change |
|---|---|---|---|---|
| 3D overview | draw calls | 3190 | 749 | -77% |
| | objects | 5393 | 2962 | -45% |
| | primitives | 1.279 M | 0.704 M | -45% |
| | texture memory | 126.2 MB | 75.9 MB | -40% |
| | buffer memory | 45.2 MB | 65.6 MB | +45% |
| | video memory (total) | 171.4 MB | 141.5 MB | -17% |
| | process time (software GL) | 1551 ms | 1282 ms | -17% |
| 3D close | draw calls | 4076 | 1043 | -74% |
| | objects | 6257 | 3233 | -48% |
| | primitives | 2.200 M | 1.042 M | -53% |
| | process time (software GL) | 882 ms | 754 ms | -14% |
| 2D overview | draw calls | 273 | 272 | unchanged |
| 2D close | draw calls | 259 | 259 | unchanged |
| Simulation | tick (60 villagers + raid) | 2.09 ms | 2.45 ms | +0.4 ms |

Reading the table honestly:

* The whole gain is in the 3D view; the 2D view is untouched (it was already
  ~270 draw calls and was never the bottleneck).
* Buffer memory rose because merged character/prop meshes and the regenerated
  levels of detail hold extra vertex data; total video memory still fell.
* The simulation tick is about 0.4 ms slower. Part is the new systems added to
  the game in the same period (rival lords, events, achievements, etc.), part
  is run-to-run noise; no rendering change touches it.
* Node count is unchanged (~6300): what shrank is the number of draw calls per
  node (surfaces merged), not the node count. Reducing nodes (larger MultiMesh
  chunks) was tested in Stage 1 and gave only about 6%.
* No real-GPU measurement exists. The honest claim is "far fewer draw calls,
  triangles and texture memory", which is what limits GPUs and drivers, not a
  measured FPS number.

Validation: the automated suite passes (1654 checks, 0 failures; one playthrough
check failed once under load and passed on re-run), and screenshots of forest,
terrain and water, villagers with tools, buildings and the keep were inspected
after each stage. The benchmark and the targets to hold from here:

| Target (3D, this scene) | Value |
|---|---|
| draw calls, overview / close | <= 800 / <= 1100 |
| texture memory | <= 80 MB |
| 2D draw calls | <= 300 |

Re-run: `xvfb-run -a godot4 --rendering-method gl_compatibility --path . --script tools/benchmark.gd -- --out=run.json`.
