#!/bin/sh
# Copies the generated GLBs into the folder the game loads from (assets/models/),
# where Models3D.authored() picks them up: house -> house.glb, tower -> tower.glb,
# villager -> villager.glb. Run from the repository root after the build_* scripts.
set -e
cp assets/models_pilot/house_wooden.glb assets/models/house.glb
cp assets/models_pilot/watchtower.glb assets/models/tower.glb
cp assets/models_pilot/villager_pilot.glb assets/models/villager.glb
godot4 --headless --import --path .
