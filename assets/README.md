# Assets

The keep, house, woodcutter camp, storehouse, bakery, smithy, quarry, iron mine, market and oak sprites in `buildings/` and `terrain/` were AI-generated for this project, then cropped, keyed for transparency and resized for use in-game. They are included in the repository under its MIT license. Buildings and trees retain procedural fallbacks if the optional sprites cannot be loaded. Terrain, farms, walls, villagers, UI and stone resource nodes are still drawn procedurally; final artwork and audio are not complete.

Godot editor exports load the imported textures; the source-only PCK loader reads the PNGs directly. The PNGs must remain at their documented paths. A user-provided screenshot showed the initial keep, house and oak sprites in-game; the newer workplace sprites still need a graphical playtest.
