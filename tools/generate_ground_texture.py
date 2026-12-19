#!/usr/bin/env python3
"""Generates the tileable ground detail texture used by the 3D view.

The texture is neutral (mean ~0.5 grey with a hint of colour): the game
multiplies it with the terrain colour, so it adds grain, soil patches and
speckle without changing the hue. Replace assets/terrain3d/ground_detail.png
with your own tileable photo/PBR albedo (keep it mid-grey) to override it.
"""
import numpy as np
from PIL import Image

SIZE = 512
rng = np.random.default_rng(20240607)


def band(power: float, low: float, high: float) -> np.ndarray:
    """Periodic noise (so it tiles) filtered to a spatial frequency band."""
    spectrum = np.fft.fft2(rng.standard_normal((SIZE, SIZE)))
    fx = np.fft.fftfreq(SIZE)[:, None]
    fy = np.fft.fftfreq(SIZE)[None, :]
    radius = np.sqrt(fx * fx + fy * fy) * SIZE
    mask = np.where((radius >= low) & (radius <= high), 1.0 / np.maximum(radius, 1.0) ** power, 0.0)
    out = np.real(np.fft.ifft2(spectrum * mask))
    out -= out.mean()
    return out / (np.abs(out).max() + 1e-9)


broad = band(1.0, 1, 6)       # large soil / grass patches
medium = band(0.8, 6, 24)     # clumps
fine = band(0.2, 40, 200)     # grain
specks = (rng.random((SIZE, SIZE)) > 0.985).astype(float) * rng.random((SIZE, SIZE))

luma = 0.5 + 0.16 * broad + 0.12 * medium + 0.07 * fine - 0.12 * specks
warm = 0.02 * band(1.0, 2, 10)
rgb = np.stack([luma + warm, luma, luma - warm], axis=-1)
img = Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8), "RGB")
img.save("assets/terrain3d/ground_detail.png")
print("wrote assets/terrain3d/ground_detail.png", float(luma.mean()))
