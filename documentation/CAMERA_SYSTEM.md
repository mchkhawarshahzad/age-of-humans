# Camera System

## Four orientations

`CameraController` extends `Camera2D` and uses discrete 0° / 90° / 180° / 270° rotations. Godot 4.8 defaults `Camera2D.ignore_rotation` to `true`; the controller explicitly sets it to `false` after inspecting the engine source. `Q` / `E` rotate through the four states and emit `camera_orientation_changed`. The discrete method is named `rotate_camera` to avoid conflicting with the inherited `Node2D.rotate` method; building placement retains its separate `rotate` command.

## Coordinate conversion

`CameraCoordinates` centralizes screen→world, world→screen, screen-direction→world-direction, and world/cell conversions. The logical `GridManager` is unaffected by rotation. Tests verify round-trip coordinates, direction mapping, drag selection, and building placement at all four orientations.

## Movement and zoom

`WASD` and optional edge scrolling pan in screen space; the direction is transformed by the active orientation before being applied to the camera position. Mouse wheel zoom is anchored at the cursor. Camera limits use the map bounds plus a configurable margin, clamped to points strictly inside the `Rect2`. `Space` centers on the current selection.

## Fixed HUD and upright units

`HUD` is a `CanvasLayer`, so top bar, panels, toolbar, notifications, and minimap stay fixed during world rotation. `Villager` nodes counter-rotate by the camera angle so character art is never upside-down. Selection rectangles are screen-space and transformed through `CameraCoordinates`, not rotated with world art.

## Prototype 0.2 interactive minimap

`Minimap` now handles left-button and motion input, maps local minimap coordinates into clamped world coordinates, and emits `EventBus.command_center_world(world_position)`. `GameSession` centers `CameraController` on that position. The minimap remains a fixed-screen `CanvasLayer` control and still draws terrain, resource nodes, buildings, seasonal tint, and the camera viewport rectangle. Automated tests verify center-click mapping, drag direction, release behavior, out-of-bounds clamping, and camera position restoration after the test.

## Status

- **Implemented:** four orientations, rotation event, coordinate transforms, WASD/edge pan, wheel zoom, limits, center-on-selection, fixed HUD, upright villager art, orientation-independent selection/placement, camera save/restore, click/drag minimap pan.
- **Partially implemented:** minimap remains schematic rather than a full terrain/texture render.
- **Planned:** smooth rotation transition option, bookmarked camera positions, minimap unit dots.
- **Deferred:** free continuous rotation, picture-in-picture views.
