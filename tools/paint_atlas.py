#!/usr/bin/env python3
"""Paints the building surface atlas: brush streaks and soft painted tone patches over the packed surfaces.

Reads tools/art_source/aoh_atlas_albedo_source.png (the original, unpainted atlas, kept so this can be
re-run) and writes assets/models/aoh_tex/aoh_atlas_albedo.png. Every cell is filtered with periodic
(wrap-around) filters, so each surface stays tileable. The painting only darkens and warms: the atlas is
near white and the game multiplies it by the building colours, and the seams, mortar lines and shingle
edges already in it stay where they are.

    python3 tools/paint_atlas.py
"""
import numpy as np
from PIL import Image

SOURCE = "tools/art_source/aoh_atlas_albedo_source.png"
TARGET = "assets/models/aoh_tex/aoh_atlas_albedo.png"
COLUMNS, ROWS = 5, 4
# brush direction (degrees, 0 = horizontal strokes) per surface cell, in atlas order
ANGLES = [90, 90, 15, 35, 40, 0, 0, 0, 25, 0, 0, 0, 20, 90, 30, 0, 0, 0, 0, 0]
AMOUNT = 0.20


def anisotropic(noise, sigma_along, sigma_across, angle):
    """Periodic Gaussian blur stretched along `angle` (done in the Fourier domain, so it wraps)."""
    n = noise.shape[0]
    f = np.fft.fftfreq(n)
    fx, fy = np.meshgrid(f, f)
    a = np.radians(angle)
    u = fx * np.cos(a) + fy * np.sin(a)
    v = -fx * np.sin(a) + fy * np.cos(a)
    gauss = np.exp(-2.0 * (np.pi ** 2) * ((u * sigma_along) ** 2 + (v * sigma_across) ** 2))
    out = np.real(np.fft.ifft2(np.fft.fft2(noise) * gauss))
    out -= out.mean()
    return out / (out.std() * 3.0 + 1e-9)


def paint_cell(size, angle, rng):
    white = rng.standard_normal((size, size))
    streaks = anisotropic(rng.standard_normal((size, size)), 22.0, 1.3, angle)       # bristle lines
    strokes = anisotropic(white, 12.0, 4.0, angle + 8.0)                             # single brush strokes
    tone = anisotropic(rng.standard_normal((size, size)), 34.0, 22.0, angle + 20.0)  # broad patches
    # painted look: tone patches are flattened into a few soft steps instead of a smooth gradient
    stepped = np.round(np.clip(tone * 0.5 + 0.5, 0.0, 1.0) * 3.0) / 3.0
    flat = 0.5 * stepped + 0.5 * np.clip(tone * 0.5 + 0.5, 0.0, 1.0)
    brush = np.clip(0.5 + 0.9 * strokes + 0.45 * streaks, 0.0, 1.0)
    return np.clip(0.55 * flat + 0.45 * brush, 0.0, 1.0)


def main():
    atlas = np.asarray(Image.open(SOURCE).convert("RGB")).astype(np.float32) / 255.0
    h, w, _ = atlas.shape
    cw, ch = w // COLUMNS, h // ROWS
    out = atlas.copy()
    rng = np.random.default_rng(20250101)
    for index in range(COLUMNS * ROWS):
        cx, cy = index % COLUMNS, index // COLUMNS
        cell = atlas[cy * ch:(cy + 1) * ch, cx * cw:(cx + 1) * cw]
        if cell.mean() < 0.05 or cell.std() < 0.002:
            continue  # empty or flat cells (the plain fill colour and the unused corner) stay untouched
        angle = ANGLES[index] if index < len(ANGLES) else 0
        field = paint_cell(cw, angle, rng)
        dark = (1.0 - field)[..., None]
        warm = np.array([1.0, 0.965, 0.915], dtype=np.float32)
        shade = 1.0 - AMOUNT * dark
        tint = 1.0 - (1.0 - warm) * dark
        painted = cell * shade * tint
        # keep each surface as bright overall as it was: the game's lighting was balanced for the original
        painted = np.clip(painted * (cell.mean() / max(painted.mean(), 1e-6)), 0.0, 1.0)
        out[cy * ch:(cy + 1) * ch, cx * cw:(cx + 1) * cw] = painted
    Image.fromarray((out * 255.0 + 0.5).astype(np.uint8), "RGB").save(TARGET, optimize=True)
    print("painted", TARGET)


if __name__ == "__main__":
    main()
