#!/usr/bin/env python3
"""Authors the ground's PBR texture sets (original, generated here; no third-party images).

For each layer (grass, rock, dirt) it writes three seamless 512 px maps into assets/terrain3d/pbr/:
  <layer>_albedo.png  RGB colour variation around mid-grey (the ground shader multiplies it into the terrain
                      tint), alpha = ambient occlusion
  <layer>_normal.png  RGB tangent-space normal (OpenGL +Y), alpha = height (used for parallax)
  <layer>_rough.png   grey roughness, 0..1

Run:  python3 tools/generate_pbr_ground.py     then   godot4 --headless --import --path .
"""
from pathlib import Path
import numpy as np
from PIL import Image

SIZE = 512
OUT = Path(__file__).resolve().parent.parent / "assets" / "terrain3d" / "pbr"


def noise(rng, low, high, power=1.0, aniso=(1.0, 1.0)):
    """Seamless band-limited noise in -1..1 (FFT-filtered white noise, so it tiles)."""
    spec = np.fft.fft2(rng.standard_normal((SIZE, SIZE)))
    fy = np.fft.fftfreq(SIZE)[:, None] * SIZE / aniso[0]
    fx = np.fft.fftfreq(SIZE)[None, :] * SIZE / aniso[1]
    r = np.sqrt(fx * fx + fy * fy)
    mask = np.where((r >= low) & (r <= high), 1.0 / np.maximum(r, 1.0) ** power, 0.0)
    out = np.real(np.fft.ifft2(spec * mask))
    out -= out.mean()
    return out / (np.abs(out).max() + 1e-9)


def norm01(a):
    return (a - a.min()) / (a.max() - a.min() + 1e-9)


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    n = np.dstack([-dx * strength, -dy * strength, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def ramp(t, dark, light):
    dark = np.array(dark)
    light = np.array(light)
    return dark[None, None, :] * (1 - t[..., None]) + light[None, None, :] * t[..., None]


def grass(rng):
    blades = noise(rng, 6, 70, 0.6, aniso=(1.0, 0.25))     # vertical streaks
    tufts = noise(rng, 2, 14, 1.0)
    h = norm01(0.6 * blades + 0.4 * tufts)
    patches = norm01(noise(rng, 1, 6, 1.0))
    t = np.clip(0.35 * h + 0.55 * patches + 0.1 * norm01(noise(rng, 20, 120, 0.3)), 0, 1)
    col = ramp(t, (0.38, 0.49, 0.28), (0.60, 0.66, 0.38))
    dry = np.clip((patches - 0.65) * 3.0, 0, 1)[..., None]
    col = col * (1 - dry * 0.35) + np.array([0.62, 0.55, 0.34]) * dry * 0.35
    return h, col, 0.88 - 0.12 * h, 3.0


def rock(rng):
    base = noise(rng, 2, 30, 1.1)
    cracks = 1.0 - np.abs(noise(rng, 3, 40, 0.9))            # ridged: dark thin cracks where the value nears 0
    cracks = np.clip((cracks - 0.88) * 8.0, 0, 1)
    strata = np.sin((np.arange(SIZE)[:, None] / SIZE) * 2 * np.pi * 9 + 2.2 * noise(rng, 1, 5, 1.0)) * 0.5 + 0.5
    h = norm01(0.7 * base + 0.25 * strata - 0.9 * cracks)
    t = np.clip(0.5 * norm01(base) + 0.3 * strata + 0.2 * norm01(noise(rng, 30, 150, 0.3)), 0, 1)
    col = ramp(t, (0.36, 0.34, 0.33), (0.64, 0.60, 0.55))
    col *= (1 - 0.55 * cracks)[..., None]
    return h, col, 0.80 + 0.18 * (1 - h), 10.0


def dirt(rng):
    soil = noise(rng, 2, 40, 1.0)
    h = norm01(soil)
    # pebbles: bright rounded bumps scattered on the soil
    peb = np.zeros((SIZE, SIZE))
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    for _ in range(260):
        cx, cy = rng.integers(0, SIZE, 2)
        r = rng.uniform(3, 9)
        dx = np.minimum(np.abs(xx - cx), SIZE - np.abs(xx - cx))
        dy = np.minimum(np.abs(yy - cy), SIZE - np.abs(yy - cy))
        d = np.sqrt(dx * dx + dy * dy) / r
        peb = np.maximum(peb, np.clip(1 - d * d, 0, 1) * rng.uniform(0.5, 1.0))
    h = norm01(0.7 * h + 0.5 * peb)
    t = np.clip(0.45 * norm01(soil) + 0.45 * peb + 0.1 * norm01(noise(rng, 30, 150, 0.3)), 0, 1)
    col = ramp(t, (0.40, 0.33, 0.27), (0.62, 0.52, 0.42))
    return h, col, 0.90 - 0.15 * peb, 6.0


def save(name, h, col, rough, bump):
    # Mean-centre the colour so the shader's 2x multiply keeps the terrain tint's brightness.
    ao = np.clip(0.55 + 0.45 * h, 0, 1)
    OUT.mkdir(parents=True, exist_ok=True)
    albedo = np.dstack([np.clip(col, 0, 1), ao])
    Image.fromarray((albedo * 255).astype(np.uint8), "RGBA").save(OUT / f"{name}_albedo.png", optimize=True)
    normal = normal_from_height(h, bump * 2.6)
    nm = np.dstack([normal, h])
    Image.fromarray((nm * 255).astype(np.uint8), "RGBA").save(OUT / f"{name}_normal.png", optimize=True)
    Image.fromarray((np.clip(rough, 0, 1) * 255).astype(np.uint8), "L").save(OUT / f"{name}_rough.png", optimize=True)


def main():
    for i, (name, fn) in enumerate([("grass", grass), ("rock", rock), ("dirt", dirt)]):
        rng = np.random.default_rng(7000 + i)
        h, col, rough, bump = fn(rng)
        save(name, h, col, rough, bump)
        print(name, "ok")


if __name__ == "__main__":
    main()
