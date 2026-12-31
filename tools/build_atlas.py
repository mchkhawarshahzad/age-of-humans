#!/usr/bin/env python3
"""Builds the building atlas from real CC0 photo-scanned materials (tools/fetch_polyhaven.py).

The game multiplies the atlas by each building's colour, so every photo cell is brought to a common
brightness and partly desaturated (the colour then comes from the building, the structure and grain from the
photograph). Cells that are not listed (cloth, leather, metal, skin...) keep the base atlas.

    python3 tools/build_atlas.py
"""
import numpy as np
from PIL import Image

SRC = "tools/art_source/polyhaven/"
BASE_ALBEDO = "tools/art_source/aoh_atlas_albedo_painted_base.png"
BASE_NORMAL = "tools/art_source/aoh_atlas_normal_base.png"
OUT_ALBEDO = "assets/models/aoh_tex/aoh_atlas_albedo.png"
OUT_NORMAL = "assets/models/aoh_tex/aoh_atlas_normal.png"
COLUMNS, ROWS, CELL = 5, 4, 512
# atlas index -> (surface file, target mean brightness, kept colour fraction, normal strength)
CELLS = {
    0: ("planks", 0.78, 0.30, 1.0), 1: ("timber", 0.62, 0.20, 1.0), 2: ("stone", 0.80, 0.30, 1.2), 3: ("cobble", 0.80, 0.30, 1.2),
    4: ("plaster", 0.88, 0.30, 0.8), 5: ("shingle", 0.74, 0.30, 1.2), 6: ("tile", 0.72, 0.40, 1.0), 7: ("thatch", 0.80, 0.45, 1.0),
    14: ("soil", 0.78, 0.50, 1.0),
}


def slot(index):
    return (index % COLUMNS) * CELL, (index // COLUMNS) * CELL


def main():
    albedo = np.asarray(Image.open(BASE_ALBEDO).convert("RGB")).astype(np.float32) / 255.0
    normal = np.asarray(Image.open(BASE_NORMAL).convert("RGB")).astype(np.float32) / 255.0
    for index, (name, brightness, keep, strength) in CELLS.items():
        x, y = slot(index)
        photo = np.asarray(Image.open(SRC + name + "_diff.png").convert("RGB")).astype(np.float32) / 255.0
        luma = (photo * np.array([0.299, 0.587, 0.114], dtype=np.float32)).sum(axis=2, keepdims=True)
        mixed = luma + (photo - luma) * keep
        mixed *= brightness / max(float(mixed.mean()), 1e-4)
        albedo[y:y + CELL, x:x + CELL] = np.clip(mixed, 0.0, 1.0)
        nor = np.asarray(Image.open(SRC + name + "_nor.png").convert("RGB")).astype(np.float32) / 255.0
        nor = (nor - 0.5) * strength + 0.5
        normal[y:y + CELL, x:x + CELL] = np.clip(nor, 0.0, 1.0)
    Image.fromarray((albedo * 255.0 + 0.5).astype(np.uint8), "RGB").save(OUT_ALBEDO, optimize=True)
    Image.fromarray((normal * 255.0 + 0.5).astype(np.uint8), "RGB").save(OUT_NORMAL, optimize=True)
    print("wrote atlas")


if __name__ == "__main__":
    main()
