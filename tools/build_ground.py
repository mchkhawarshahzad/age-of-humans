#!/usr/bin/env python3
"""Builds the three terrain layers (grass, dirt, rock) from CC0 Poly Haven scans: albedo (alpha = ambient occlusion), GL normal (alpha = height) and roughness
at 512 px, written to assets/terrain3d/pbr/. The ground shader multiplies the albedo by its own tint, so each
albedo is normalised to a mid brightness and slightly desaturated. Licence of the sources: CC0.

    python3 tools/build_ground.py
"""
import io, json, urllib.request
import numpy as np
from PIL import Image

OUT = "assets/terrain3d/pbr/"
# layer -> (Poly Haven id, target brightness, kept colour, normal strength)
LAYERS = {"grass": ("sparse_grass", 0.50, 0.85, 1.0), "dirt": ("forest_ground_04", 0.50, 0.80, 1.1), "rock": ("rock_ground", 0.52, 0.70, 1.3)}


def get(url):
    return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "aoh-asset-fetch"}), timeout=90).read()


def load(url, mode):
    return Image.open(io.BytesIO(get(url))).convert(mode).resize((512, 512), Image.LANCZOS)


def main():
    sources = {}
    for layer, (asset, brightness, keep, strength) in LAYERS.items():
        files = json.loads(get("https://api.polyhaven.com/files/" + asset))
        info = json.loads(get("https://api.polyhaven.com/info/" + asset))
        sources[asset] = {"layer": layer, "authors": list(info.get("authors", {}).keys()), "licence": "CC0", "url": "https://polyhaven.com/a/" + asset}
        diff = np.asarray(load(files["Diffuse"]["1k"]["jpg"]["url"], "RGB")).astype(np.float32) / 255.0
        luma = (diff * np.array([0.299, 0.587, 0.114], dtype=np.float32)).sum(axis=2, keepdims=True)
        mixed = luma + (diff - luma) * keep
        mixed *= brightness / max(float(mixed.mean()), 1e-4)
        ao = np.asarray(load(files["AO"]["1k"]["jpg"]["url"], "L")).astype(np.float32)[..., None] / 255.0
        ao = np.clip(0.35 + 0.65 * ao / max(float(np.percentile(ao, 95)), 1e-3), 0.0, 1.0)  # alpha = ambient occlusion
        rgba = np.concatenate([np.clip(mixed, 0, 1), ao], axis=2)
        Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT + layer + "_albedo.png", optimize=True)
        nor = np.asarray(load(files["nor_gl"]["1k"]["jpg"]["url"], "RGB")).astype(np.float32) / 255.0
        nor = np.clip((nor - 0.5) * strength + 0.5, 0, 1)
        height = np.asarray(load(files["Displacement"]["1k"]["jpg"]["url"], "L")).astype(np.float32)[..., None] / 255.0
        low, high = np.percentile(height, 2), np.percentile(height, 98)
        height = np.clip((height - low) / max(float(high - low), 1e-3), 0.0, 1.0)  # alpha = height (parallax)
        rgba = np.concatenate([nor, height], axis=2)
        Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT + layer + "_normal.png", optimize=True)
        load(files["Rough"]["1k"]["jpg"]["url"], "L").save(OUT + layer + "_rough.png", optimize=True)
        print("built", layer, asset)
    json.dump(sources, open(OUT + "SOURCES.json", "w"), indent=1)


if __name__ == "__main__":
    main()
