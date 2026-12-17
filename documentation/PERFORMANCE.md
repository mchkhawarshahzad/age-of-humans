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

## Not done / next candidates (measured need, not yet implemented)

* Trees and rocks use several textured surfaces each (bark, leaves). Merging
  them through one texture atlas would roughly halve the ~2000 remaining
  surface draws; it needs atlas baking and a visual check.
* The 2D view draws thousands of individual canvas items for trees; a
  `MultiMeshInstance2D`/atlas path is the candidate if 2D frame time matters on
  real hardware (needs a real-GPU measurement first).
* Terrain, forest placement and the pre-rendered 2D sprite pipeline from the
  brief are not changed here.
