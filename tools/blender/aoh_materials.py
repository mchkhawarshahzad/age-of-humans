"""Procedural PBR textures for the Age of Humans models (numpy only, tileable).

Textures are greyscale detail (mean ~0.75) so the colour comes from the vertex colour
(the palette name of each solid) and the surface (grain, masonry, weave...) from the
texture: albedo = texture x vertex colour. Each material also gets a tangent-space
normal map from the same height field.
"""
import os
import struct
import zlib

import numpy as np

SIZE = 512


def write_png(path, array):
    """8-bit PNG writer: array is HxW (grey) or HxWx3 (RGB), floats 0..1."""
    a = np.clip(array, 0.0, 1.0)
    a = (a * 255.0 + 0.5).astype(np.uint8)
    if a.ndim == 2:
        a = np.repeat(a[:, :, None], 3, axis=2)
    h, w, _ = a.shape
    raw = b"".join(b"\x00" + a[y].tobytes() for y in range(h))

    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


# ------------------------------------------------------------------ noise helpers
def value_noise(size, fx, fy, rng):
    """Tileable value noise with fx x fy lattice cells, smooth interpolation."""
    grid = rng.random((fy, fx))
    ys = (np.arange(size) / size) * fy
    xs = (np.arange(size) / size) * fx
    y0 = np.floor(ys).astype(int)
    x0 = np.floor(xs).astype(int)
    ty = ys - y0
    tx = xs - x0
    ty = ty * ty * (3 - 2 * ty)
    tx = tx * tx * (3 - 2 * tx)
    y1 = (y0 + 1) % fy
    x1 = (x0 + 1) % fx
    top = grid[y0][:, x0] * (1 - tx) + grid[y0][:, x1] * tx
    bottom = grid[y1][:, x0] * (1 - tx) + grid[y1][:, x1] * tx
    return top * (1 - ty)[:, None] + bottom * ty[:, None]


def fbm(size, fx, fy, rng, octaves=5, gain=0.5):
    out = np.zeros((size, size))
    amp, total = 1.0, 0.0
    for o in range(octaves):
        out += amp * value_noise(size, fx * 2 ** o, max(1, fy * 2 ** o), rng)
        total += amp
        amp *= gain
    return out / total


def normal_from_height(h, strength=2.0):
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * strength
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * strength
    nx, ny, nz = -dx, dy, np.ones_like(h)
    length = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.stack([nx / length, ny / length, nz / length], axis=2) * 0.5 + 0.5


def grid_uv(size):
    u = (np.arange(size) + 0.5) / size
    return np.meshgrid(u, u)           # (U, V): U varies along columns, V along rows


# ------------------------------------------------------------------ materials
# each returns (luminance 0..1, height 0..1)
def tex_planks(rng, boards=4, seam=0.012, grain=22):
    U, V = grid_uv(SIZE)
    idx = np.floor(U * boards)
    local = (U * boards) % 1.0
    rows = rng.random(boards + 1)
    shade = 0.82 + 0.16 * rows[idx.astype(int) % boards]
    warp = fbm(SIZE, 3, 2, rng) * 2.0
    streak = 0.5 + 0.5 * np.sin((U * grain + warp * 4.0 + idx * 7.3) * 2 * np.pi * 0.5)
    fine = fbm(SIZE, 40, 2, rng, 3)
    lum = shade * (0.84 + 0.1 * streak + 0.1 * fine)
    knots = np.zeros_like(lum)
    for _ in range(3):
        kx, ky = rng.random(2)
        d = np.sqrt(((U - kx) * 4) ** 2 + ((V - ky) * 1.0) ** 2)
        knots += np.exp(-(d * 9) ** 2) * 0.5 + 0.12 * np.sin(d * 60) * np.exp(-d * 6)
    lum = lum - 0.35 * np.clip(knots, 0, 1)
    gap = np.minimum(local, 1 - local) < seam * boards
    lum = np.where(gap, lum * 0.35, lum)
    height = 0.55 + 0.25 * streak + 0.15 * fine - 0.3 * np.clip(knots, 0, 1)
    height = np.where(gap, 0.0, height)
    return lum, height


def tex_timber(rng):
    U, V = grid_uv(SIZE)
    warp = fbm(SIZE, 2, 2, rng) * 2.0
    streak = 0.5 + 0.5 * np.sin((U * 14 + warp * 6.0) * np.pi)
    crack = np.clip(fbm(SIZE, 18, 2, rng, 3) - 0.62, 0, 1) * 4
    lum = 0.72 + 0.18 * streak + 0.1 * fbm(SIZE, 30, 3, rng, 3) - 0.35 * crack
    height = 0.5 + 0.3 * streak - 0.5 * crack
    return lum, height


def tex_stone(rng, row_h=0.25, bw=(0.30, 0.62)):
    U, V = grid_uv(SIZE)
    lum = np.zeros_like(U)
    height = np.zeros_like(U)
    rows = int(round(1 / row_h))
    for r in range(rows):
        y0, y1 = r * row_h, (r + 1) * row_h
        x = rng.random() * 0.5
        blocks = []
        while x < 1.0 + bw[1]:
            w = bw[0] + rng.random() * (bw[1] - bw[0])
            blocks.append((x, x + w))
            x += w
        for (x0, x1) in blocks:
            tone = 0.78 + 0.22 * rng.random()
            mask = np.zeros_like(U, dtype=bool)
            for shift in (-1.0, 0.0, 1.0):
                mask |= (U >= x0 + shift) & (U < x1 + shift) & (V >= y0) & (V < y1)
            if not mask.any():
                continue
            # bevel: distance to the block border
            du = np.minimum(np.abs((U - x0) % 1.0), np.abs((x1 - U) % 1.0))
            dv = np.minimum(V - y0, y1 - V)
            edge = np.clip(np.minimum(du, dv) * 40, 0, 1)
            lum = np.where(mask, tone * (0.78 + 0.22 * edge), lum)
            height = np.where(mask, 0.55 + 0.4 * edge, height)
    grain = fbm(SIZE, 20, 20, rng, 5)
    mortar = height == 0
    lum = np.where(mortar, 0.5, lum) * (0.82 + 0.3 * grain)
    height = np.where(mortar, 0.0, height) + 0.15 * grain
    return lum, height


def tex_cobble(rng):
    return tex_stone(rng, row_h=0.125, bw=(0.12, 0.22))


def tex_plaster(rng):
    lum = 0.84 + 0.12 * fbm(SIZE, 6, 6, rng, 5) + 0.06 * fbm(SIZE, 64, 64, rng, 2)
    stains = np.clip(fbm(SIZE, 3, 3, rng, 3) - 0.55, 0, 1)
    lum = lum - 0.25 * stains
    height = 0.5 + 0.5 * fbm(SIZE, 30, 30, rng, 4)
    return lum, height


def tex_shingle(rng, rows=8, per_row=8):
    U, V = grid_uv(SIZE)
    lum = np.zeros_like(U)
    height = np.zeros_like(U)
    rh = 1.0 / rows
    for r in range(rows):
        off = (r % 2) * 0.5 / per_row
        y0 = r * rh
        mask_row = (V >= y0) & (V < y0 + rh)
        cell = ((U + off) * per_row)
        ci = np.floor(cell).astype(int)
        tones = 0.7 + 0.3 * rng.random(per_row + 1)
        within_x = cell % 1.0
        within_y = (V - y0) / rh
        # shingle: darker toward its upper end (covered by the row above), rounded bottom
        grad = 0.65 + 0.35 * (within_y)
        round_cut = within_y < (0.12 * (1 - np.abs(within_x * 2 - 1)))
        edge = np.minimum(within_x, 1 - within_x) < 0.05
        value = tones[ci % per_row] * grad
        value = np.where(edge, value * 0.45, value)
        value = np.where(round_cut, value * 0.5, value)
        lum = np.where(mask_row, value, lum)
        height = np.where(mask_row, within_y * (0.7 + 0.3 * tones[ci % per_row]) * np.where(edge, 0.3, 1.0), height)
    n = fbm(SIZE, 30, 30, rng, 4)
    return lum * (0.85 + 0.25 * n), height + 0.1 * n


def tex_tile(rng, rows=5):
    U, V = grid_uv(SIZE)
    rh = 1.0 / rows
    within_y = (V % rh) / rh
    ridge = 0.5 + 0.5 * np.sin(U * 2 * np.pi * 8)          # barrel tiles
    row_shade = 0.78 + 0.22 * rng.random(rows)[(V * rows).astype(int) % rows]
    lum = (0.62 + 0.38 * ridge) * (0.55 + 0.45 * within_y) * row_shade
    n = fbm(SIZE, 24, 24, rng, 4)
    lum = lum * (0.8 + 0.3 * n)
    lum = np.where(within_y < 0.04, lum * 0.5, lum)
    height = (0.4 + 0.5 * ridge) * (0.3 + 0.7 * within_y) + 0.1 * n
    return lum, height


def tex_thatch(rng):
    U, V = grid_uv(SIZE)
    d = (U * 0.4 + V) * 1.0
    streak = fbm(SIZE, 70, 6, rng, 3)
    lum = 0.62 + 0.38 * streak
    lum = lum * (0.85 + 0.2 * np.sin(d * 2 * np.pi * 10 + fbm(SIZE, 4, 4, rng) * 8))
    height = 0.4 + 0.6 * streak
    return lum, height


def tex_cloth(rng):
    U, V = grid_uv(SIZE)
    n = 64
    warp = 0.5 + 0.5 * np.sin(U * 2 * np.pi * n)
    weft = 0.5 + 0.5 * np.sin(V * 2 * np.pi * n)
    check = (np.floor(U * n) + np.floor(V * n)) % 2
    weave = np.where(check == 0, warp, weft)
    slub = fbm(SIZE, 12, 12, rng, 4)
    lum = 0.82 + 0.07 * weave + 0.09 * slub
    return lum, 0.5 * weave + 0.3 * slub


def tex_leather(rng):
    U, V = grid_uv(SIZE)
    pts = rng.random((90, 2))
    best = np.full(U.shape, 9.0)
    second = np.full(U.shape, 9.0)
    for px, py in pts:
        dx = np.abs(U - px); dx = np.minimum(dx, 1 - dx)
        dy = np.abs(V - py); dy = np.minimum(dy, 1 - dy)
        d = np.sqrt(dx * dx + dy * dy)
        second = np.minimum(second, np.maximum(best, d))
        best = np.minimum(best, d)
    crease = np.clip((second - best) * 30, 0, 1)
    lum = (0.8 + 0.16 * crease) * (0.92 + 0.12 * fbm(SIZE, 10, 10, rng, 4))
    return lum, 0.4 + 0.6 * crease


def tex_metal(rng):
    brushed = fbm(SIZE, 2, 90, rng, 3)
    lum = 0.7 + 0.28 * brushed
    scratches = np.clip(fbm(SIZE, 6, 70, rng, 2) - 0.7, 0, 1) * 2
    return lum + 0.2 * scratches, 0.5 + 0.1 * brushed


def tex_chain(rng):
    U, V = grid_uv(SIZE)
    n = 24
    fu, fv = (U * n) % 1.0, (V * n) % 1.0
    r1 = np.sqrt((fu - 0.5) ** 2 + (fv - 0.5) ** 2)
    shifted_u, shifted_v = ((U * n + 0.5) % 1.0), ((V * n + 0.5) % 1.0)
    r2 = np.sqrt((shifted_u - 0.5) ** 2 + (shifted_v - 0.5) ** 2)
    ring = np.maximum(np.exp(-((r1 - 0.36) * 14) ** 2), np.exp(-((r2 - 0.36) * 14) ** 2))
    lum = 0.3 + 0.7 * ring
    return lum * (0.85 + 0.2 * fbm(SIZE, 8, 8, rng)), ring


def tex_skin(rng):
    lum = 0.9 + 0.1 * fbm(SIZE, 5, 5, rng, 4)
    pores = fbm(SIZE, 90, 90, rng, 2)
    return lum - 0.04 * pores, 0.5 + 0.2 * pores


def tex_hair(rng):
    streak = fbm(SIZE, 90, 4, rng, 3)
    lum = 0.55 + 0.45 * streak
    return lum, 0.4 + 0.6 * streak


def tex_soil(rng):
    lum = 0.6 + 0.4 * fbm(SIZE, 10, 10, rng, 6)
    clods = fbm(SIZE, 24, 24, rng, 3)
    return lum * (0.8 + 0.3 * clods), clods


def tex_plain(rng):
    return np.ones((SIZE, SIZE)) * 0.92, np.full((SIZE, SIZE), 0.5)


# key -> (generator, tile size in metres, roughness, metallic, normal strength)
MATERIALS = {
    "planks": (tex_planks, 1.0, 0.8, 0.0, 2.0),
    "timber": (tex_timber, 0.8, 0.85, 0.0, 2.5),
    "stone": (tex_stone, 1.5, 0.95, 0.0, 3.0),
    "cobble": (tex_cobble, 1.5, 0.95, 0.0, 3.0),
    "plaster": (tex_plaster, 1.2, 0.95, 0.0, 1.5),
    "shingle": (tex_shingle, 1.0, 0.85, 0.0, 3.0),
    "tile": (tex_tile, 1.2, 0.7, 0.0, 3.0),
    "thatch": (tex_thatch, 0.8, 1.0, 0.0, 2.0),
    "cloth": (tex_cloth, 0.12, 0.95, 0.0, 0.5),
    "leather": (tex_leather, 0.12, 0.55, 0.0, 1.0),
    "metal": (tex_metal, 0.5, 0.45, 0.35, 1.0),
    "chain": (tex_chain, 0.22, 0.5, 0.3, 1.5),
    "skin": (tex_skin, 0.4, 0.6, 0.0, 0.6),
    "hair": (tex_hair, 0.3, 0.6, 0.0, 1.0),
    "soil": (tex_soil, 1.0, 1.0, 0.0, 3.0),
    "plain": (tex_plain, 1.0, 0.75, 0.0, 0.0),
    "gold": (tex_plain, 1.0, 0.35, 0.45, 0.0),
    "glass": (tex_plain, 1.0, 0.08, 0.0, 0.0),
}


ATLAS_COLUMNS, ATLAS_ROWS = 5, 4


def generate(out_dir):
    """Writes the packed atlas the game uses (the per-material maps only live inside it):
    aoh_atlas_albedo.png and aoh_atlas_normal.png (5x4 grid of 512 px cells, cell = index in MATERIALS) and
    aoh_atlas.json (per surface: tile size in metres, roughness, metallic). The game shades all authored models
    with one material that picks the cell from the vertex colour alpha (see Models3D.atlas_material)."""
    import json

    os.makedirs(out_dir, exist_ok=True)
    albedo_atlas = np.zeros((ATLAS_ROWS * SIZE, ATLAS_COLUMNS * SIZE, 3), dtype=np.float32)
    normal_atlas = np.zeros_like(albedo_atlas)
    normal_atlas[:, :, :] = (0.5, 0.5, 1.0)
    table = []
    for index, (key, (fn, tile, rough, metal, strength)) in enumerate(MATERIALS.items()):
        rng = np.random.default_rng(1000 + index)
        lum, height = fn(rng)
        lum = np.clip(lum * (0.9 / max(1e-3, float(lum.mean()))), 0.0, 1.0)   # keep the vertex colour's brightness
        normal = normal_from_height(height, strength)
        cx, cy = index % ATLAS_COLUMNS, index // ATLAS_COLUMNS
        albedo_atlas[cy * SIZE:(cy + 1) * SIZE, cx * SIZE:(cx + 1) * SIZE] = lum[:, :, None] if lum.ndim == 2 else lum
        normal_atlas[cy * SIZE:(cy + 1) * SIZE, cx * SIZE:(cx + 1) * SIZE] = normal
        table.append({"key": key, "tile": tile, "roughness": rough, "metallic": metal})
    write_png(os.path.join(out_dir, "aoh_atlas_albedo.png"), albedo_atlas)
    write_png(os.path.join(out_dir, "aoh_atlas_normal.png"), normal_atlas)
    with open(os.path.join(out_dir, "aoh_atlas.json"), "w") as f:
        json.dump({"columns": ATLAS_COLUMNS, "rows": ATLAS_ROWS, "surfaces": table}, f, indent=1)
