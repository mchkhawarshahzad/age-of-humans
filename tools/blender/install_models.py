#!/usr/bin/env python3
"""Copies the generated glTF models from assets/models_pilot/ to assets/models/ under the ids the
game looks up (Models3D.authored), with their shared textures (aoh_tex/). Run from the repo root:
    python3 tools/blender/install_models.py && godot4 --headless --import --path .
Old .glb copies of the same ids are removed (a .glb would shadow the new .gltf)."""
import glob
import json
import os
import shutil

SRC, DST = "assets/models_pilot", "assets/models"
IDS = {
    "house_wooden": "house", "watchtower": "tower",
    "villager_male": "villager", "villager_female": "villager_female", "farmer_f": "villager_farmer_f", "woodcutter_f": "villager_woodcutter_f", "miner_f": "villager_miner_f", "builder_f": "villager_builder_f", "woodcutter": "villager_woodcutter",
    "builder": "villager_builder", "farmer": "villager_farmer", "miner": "villager_miner",
    "soldier": "soldier", "archer": "archer", "spearman": "spearman", "knight": "knight",
    "house_stone": "house_stone", "bakery": "bakery", "smithy": "smithy", "tavern": "tavern", "chapel": "chapel",
    "storage": "storage", "lumber_camp": "woodcutter", "granary": "granary", "market": "market", "keep": "keep",
    "stump": "stump",
    **{"deposit_%s_%d" % (k, n): "deposit_%s_%d" % (k, n) for k in ("stone", "iron", "gold") for n in (1, 2, 3)},
    "farm": "farm", "quarry": "quarry", "iron_mine": "iron_mine", "gold_mine": "gold_mine", "barracks": "barracks",
}
IDS.update(json.load(open("tools/blender/building_ids.json")) if os.path.exists("tools/blender/building_ids.json") else {})
os.makedirs(os.path.join(DST, "aoh_tex"), exist_ok=True)
for png in glob.glob(os.path.join(SRC, "aoh_tex", "aoh_atlas*.png")) + glob.glob(os.path.join(SRC, "aoh_tex", "aoh_atlas.json")):
    shutil.copy(png, os.path.join(DST, "aoh_tex"))
for source, target in IDS.items():
    gltf = os.path.join(SRC, source + ".gltf")
    if not os.path.exists(gltf):
        continue
    data = json.load(open(gltf))
    for buffer in data["buffers"]:
        buffer["uri"] = target + ".bin"
    shutil.copy(os.path.join(SRC, source + ".bin"), os.path.join(DST, target + ".bin"))
    json.dump(data, open(os.path.join(DST, target + ".gltf"), "w"), indent=1)
    for stale in glob.glob(os.path.join(DST, target + ".glb*")) + glob.glob(os.path.join(DST, target + "_aoh_palette.png*")):
        os.remove(stale)
    # Godot does not notice a changed .bin next to an unchanged .gltf: drop the cached import.
    for cached in glob.glob(os.path.join(DST, target + ".gltf.import")):
        os.remove(cached)
    print("installed", target)

# Civilization architecture models: assets/models_pilot/arch/<name>.gltf -> assets/models/arch/<name>.gltf
os.makedirs(os.path.join(DST, "arch"), exist_ok=True)
for gltf in glob.glob(os.path.join(SRC, "arch", "*.gltf")):
    name = os.path.splitext(os.path.basename(gltf))[0]
    data = json.load(open(gltf))
    for buffer in data["buffers"]:
        buffer["uri"] = name + ".bin"
    shutil.copy(os.path.join(SRC, "arch", name + ".bin"), os.path.join(DST, "arch", name + ".bin"))
    json.dump(data, open(os.path.join(DST, "arch", name + ".gltf"), "w"), indent=1)
    for cached in glob.glob(os.path.join(DST, "arch", name + ".gltf.import")):
        os.remove(cached)
    print("installed arch", name)
