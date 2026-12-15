# Assets

The keep, house and oak sprites in `buildings/` and `terrain/` were AI-generated for this project, then cropped, keyed for transparency and resized for use in-game. They are included in the repository under its MIT license. Buildings and trees retain procedural fallbacks if the optional sprites cannot be loaded. Terrain, other buildings, villagers, UI and resource nodes are still drawn procedurally; final artwork and audio are not complete.

Godot editor exports load the imported textures; the source-only PCK loader reads the PNGs directly. The PNGs must remain at their documented paths. These sprites are an initial art pass and have not yet been visually tested in a running graphical game.
