# Camera System

## Four orientations

`CameraController` extends `Camera2D` and uses discrete 0° / 90° / 180° / 270° rotations. Godot 4.8 defaults `Camera2D.ignore_rotation` to `true`; the controller explicitly sets it to `false` after inspecting the engine source. `Q` / `E` rotate through the four states and emit `camera_orientation_changed`.

## Coordinate conversion

`CameraCoordinates` centralizes screen→world, world→screen, screen-direction→world-direction, and world/cell conversions. The logical `GridManager` is unaffected by rotation. Tests verify round-trip coordinates, direction mapping, drag selection, and building placement at all four orientations.

## Movement and zoom

`WASD` and optional edge scrolling pan in screen space; the direction is transformed by the active orientation before being applied to the camera position. Mouse wheel zoom is anchored at the cursor. Camera limits use the map bounds plus a configurable margin, clamped to points strictly inside the `Rect2`. `Space` centers on the current selection.

## Fixed HUD and upright units

`HUD` is a `CanvasLayer`, so top bar, panels, toolbar, notifications, and minimap stay fixed during world rotation. `Villager` nodes counter-rotate by the camera angle so character art is never upside-down. Selection rectangles are screen-space and transformed through `CameraCoordinates`, not rotated with world art.

## Status

- **Implemented:** four orientations, rotation event, coordinate transforms, WASD/edge pan, wheel zoom, limits, center-on-selection, fixed HUD, upright villager art, orientation-independent selection/placement, camera save/restore.
- **Partially implemented:** minimap shows a viewport rectangle but is read-only.
- **Planned:** click-to-pan minimap, smooth rotation transition option, bookmarked camera positions.
- **Deferred:** free continuous rotation, picture-in-picture views.
