#!/usr/bin/env python3
"""Renders the project's original placeholder-quality artwork with PIL + numpy.

Everything here is procedural (noise, gradients, shading), so the art is
original to this project. Run from the repo root:

    python3 tools/generate_art.py            # writes into assets/
    python3 tools/generate_art.py farm mill  # only some assets

It is a stand-in until hand-painted art replaces the PNGs in assets/.
"""
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1] / "assets"
SS = 2  # supersampling factor for smooth edges


# ---------------------------------------------------------------- helpers


def hexc(value, alpha=255):
    value = value.lstrip("#")
    return (int(value[0:2], 16), int(value[2:4], 16), int(value[4:6], 16), alpha)


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(4))


def shade(color, factor):
    return tuple(max(0, min(255, int(c * factor))) for c in color[:3]) + (color[3],)


def periodic_noise(size, scale, seed):
    """Tileable low-pass noise in 0..1; bigger scale means smoother."""
    rng = np.random.default_rng(seed)
    spectrum = np.fft.fft2(rng.standard_normal((size, size)))
    fx = np.fft.fftfreq(size)[:, None]
    fy = np.fft.fftfreq(size)[None, :]
    lowpass = np.exp(-((np.sqrt(fx**2 + fy**2) * scale) ** 2))
    out = np.real(np.fft.ifft2(spectrum * lowpass))
    out -= out.min()
    return out / max(1e-9, out.max())


class Canvas:
    """RGBA canvas addressed in 1x coordinates, drawn at SS x resolution."""

    def __init__(self, width, height):
        self.w, self.h = width, height
        self.img = Image.new("RGBA", (width * SS, height * SS), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def p(self, pts):
        return [(x * SS, y * SS) for x, y in pts]

    def poly(self, pts, fill, outline=None, width=1):
        self.d.polygon(self.p(pts), fill=fill, outline=outline)
        if outline and width > 1:
            self.d.line(self.p(list(pts) + [pts[0]]), fill=outline, width=width * SS)

    def rect(self, x0, y0, x1, y1, fill, outline=None):
        self.d.rectangle([x0 * SS, y0 * SS, x1 * SS, y1 * SS], fill=fill, outline=outline)

    def ellipse(self, x0, y0, x1, y1, fill):
        self.d.ellipse([x0 * SS, y0 * SS, x1 * SS, y1 * SS], fill=fill)

    def line(self, pts, fill, width=1):
        self.d.line(self.p(pts), fill=fill, width=max(1, int(width * SS)))

    def gradient_poly(self, pts, top, bottom, y0, y1, horizontal=False, x0=0, x1=0):
        """Fill a polygon with a vertical (or horizontal) colour gradient."""
        mask = Image.new("L", self.img.size, 0)
        ImageDraw.Draw(mask).polygon(self.p(pts), fill=255)
        grad = Image.new("RGBA", self.img.size)
        arr = np.zeros((self.img.size[1], self.img.size[0], 4), dtype=np.uint8)
        if horizontal:
            t = np.clip((np.arange(self.img.size[0]) / SS - x0) / max(1e-6, x1 - x0), 0, 1)
            for i in range(4):
                arr[:, :, i] = (top[i] + (bottom[i] - top[i]) * t)[None, :]
        else:
            t = np.clip((np.arange(self.img.size[1]) / SS - y0) / max(1e-6, y1 - y0), 0, 1)
            for i in range(4):
                arr[:, :, i] = (top[i] + (bottom[i] - top[i]) * t)[:, None]
        grad = Image.fromarray(arr, "RGBA")
        self.img.paste(grad, (0, 0), mask)
        return mask

    def texture(self, mask, strength, seed, scale=1.5):
        """Speckle the masked area so flat fills read as material."""
        w, h = self.img.size
        rng = np.random.default_rng(seed)
        grain = rng.standard_normal((h, w))
        fx = np.fft.fftfreq(h)[:, None]
        fy = np.fft.fftfreq(w)[None, :]
        grain = np.real(np.fft.ifft2(np.fft.fft2(grain) * np.exp(-((fx**2 + fy**2) * (2 * math.pi * scale) ** 2) / 2)))
        grain = (grain - grain.mean()) / max(1e-9, grain.std())
        arr = np.array(self.img).astype(np.float32)
        m = (np.array(mask).astype(np.float32) / 255.0)[:, :, None]
        arr[:, :, :3] += grain[:, :, None] * strength * m
        self.img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
        self.d = ImageDraw.Draw(self.img)

    def shadow(self, pts, blur=6, opacity=110, offset=(4, 5)):
        layer = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
        ImageDraw.Draw(layer).polygon(self.p([(x + offset[0], y + offset[1]) for x, y in pts]), fill=(10, 16, 6, opacity))
        layer = layer.filter(ImageFilter.GaussianBlur(blur * SS))
        self.img = Image.alpha_composite(layer, self.img)
        self.d = ImageDraw.Draw(self.img)

    def under(self, other):
        """Draw `other` canvas image beneath the current content."""
        self.img = Image.alpha_composite(other, self.img)
        self.d = ImageDraw.Draw(self.img)

    def overlay(self):
        """A blank canvas of the same size; call merge() to blend it on top."""
        other = Canvas(self.w, self.h)
        return other

    def merge(self, other):
        self.img = Image.alpha_composite(self.img, other.img)
        self.d = ImageDraw.Draw(self.img)

    def save(self, path):
        out = self.img.resize((self.w, self.h), Image.LANCZOS)
        path.parent.mkdir(parents=True, exist_ok=True)
        out.save(path)
        print("wrote", path.relative_to(ROOT.parent))


def stone_blocks(target, box, base, seed, rows=5, cols=6, mortar=None):
    c = target.overlay()
    x0, y0, x1, y1 = box
    rng = random.Random(seed)
    mortar = mortar or shade(base, 0.55)
    rh = (y1 - y0) / rows
    for r in range(rows):
        offset = (r % 2) * 0.5
        cw = (x1 - x0) / cols
        for k in range(-1, cols + 1):
            bx0 = x0 + (k + offset) * cw
            bx1 = bx0 + cw
            by0, by1 = y0 + r * rh, y0 + (r + 1) * rh
            bx0c, bx1c = max(x0, bx0), min(x1, bx1)
            if bx1c <= bx0c:
                continue
            tone = rng.uniform(0.86, 1.1)
            c.rect(bx0c, by0, bx1c, by1, shade(base, tone), outline=mortar)
            c.line([(bx0c + 1, by0 + 1), (bx1c - 1, by0 + 1)], shade(base, tone * 1.18), 1)
    target.merge(c)


def planks(target, box, base, seed, vertical=True, count=10):
    c = target.overlay()
    x0, y0, x1, y1 = box
    rng = random.Random(seed)
    for i in range(count):
        if vertical:
            a, b = x0 + (x1 - x0) * i / count, x0 + (x1 - x0) * (i + 1) / count
            c.rect(a, y0, b, y1, shade(base, rng.uniform(0.82, 1.08)), outline=shade(base, 0.5))
        else:
            a, b = y0 + (y1 - y0) * i / count, y0 + (y1 - y0) * (i + 1) / count
            c.rect(x0, a, x1, b, shade(base, rng.uniform(0.82, 1.08)), outline=shade(base, 0.5))
    target.merge(c)


def shingles(c, pts_top, pts_bottom, base, seed, rows=7):
    """Rows of roof tiles between a top edge and a bottom edge (each [(x, y), (x, y)])."""
    rng = random.Random(seed)
    (tl, tr), (bl, br) = pts_top, pts_bottom
    for r in range(rows):
        t0, t1 = r / rows, (r + 1) / rows

        def lerp(a, b, t):
            return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)

        l0, r0 = lerp(tl, bl, t0), lerp(tr, br, t0)
        l1, r1 = lerp(tl, bl, t1), lerp(tr, br, t1)
        tone = 1.12 - 0.3 * t0
        c.poly([l0, r0, r1, l1], shade(base, tone * rng.uniform(0.94, 1.05)), outline=shade(base, 0.5))
        n = 9
        for k in range(1, n):
            xa = lerp(l0, r0, k / n)
            xb = lerp(l1, r1, (k + (r % 2) * 0.5) / n)
            c.line([xa, xb], shade(base, 0.58), 1)


# ---------------------------------------------------------------- terrain


def make_grass():
    size = 256
    base = np.zeros((size, size, 3), dtype=np.float32)
    n1 = periodic_noise(size, 28, 1)
    n2 = periodic_noise(size, 9, 2)
    n3 = periodic_noise(size, 3, 3)
    dark, light = np.array([52, 92, 38]), np.array([108, 150, 62])
    t = (0.55 * n1 + 0.3 * n2 + 0.15 * n3)[:, :, None]
    base[:] = dark + (light - dark) * t
    img = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    d = ImageDraw.Draw(img)
    rng = random.Random(11)
    for _ in range(2600):
        x, y = rng.uniform(0, size), rng.uniform(0, size)
        length = rng.uniform(3, 7)
        bend = rng.uniform(-2, 2)
        tone = rng.choice([(44, 84, 30, 150), (140, 186, 80, 120), (96, 140, 54, 140), (170, 200, 100, 90)])
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                d.line([(x + ox, y + oy), (x + ox + bend, y + oy - length)], fill=tone, width=1)
    for _ in range(40):  # tiny flowers
        x, y = rng.uniform(0, size), rng.uniform(0, size)
        col = rng.choice([(236, 226, 120, 200), (240, 240, 240, 190), (214, 150, 200, 180)])
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                d.ellipse([x + ox - 1, y + oy - 1, x + ox + 1, y + oy + 1], fill=col)
    out = ROOT / "terrain/grass.png"
    img.convert("RGB").save(out)
    print("wrote", out.relative_to(ROOT.parent))


def make_water():
    size = 256
    n1 = periodic_noise(size, 20, 5)
    n2 = periodic_noise(size, 6, 6)
    deep, shallow = np.array([28, 76, 128]), np.array([64, 140, 170])
    t = (0.65 * n1 + 0.35 * n2)[:, :, None]
    arr = deep + (shallow - deep) * t
    ripple = np.sin((np.arange(size)[None, :] * 0.18) + n2 * 9.0) * np.sin(np.arange(size)[:, None] * 0.09 + n1 * 6)
    arr += (ripple[:, :, None] * 9).clip(-9, 12)
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    d = ImageDraw.Draw(img)
    rng = random.Random(7)
    for _ in range(36):
        x, y = rng.uniform(0, size), rng.uniform(0, size)
        w = rng.uniform(6, 16)
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                d.line([(x + ox, y + oy), (x + ox + w, y + oy + rng.uniform(-1, 1))], fill=(220, 240, 250, 90), width=1)
    out = ROOT / "terrain/water.png"
    img.convert("RGB").save(out)
    print("wrote", out.relative_to(ROOT.parent))


def make_rock():
    c = Canvas(128, 128)
    pts = [(22, 92), (14, 66), (34, 38), (66, 26), (98, 40), (114, 70), (104, 96), (60, 104)]
    c.shadow(pts, blur=6, opacity=120, offset=(6, 8))
    mask = c.gradient_poly(pts, hexc("#a2a69c"), hexc("#5d6159"), 26, 104)
    c.texture(mask, 10, 3)
    c.poly([(34, 38), (66, 26), (98, 40), (84, 54), (50, 56)], hexc("#c6c9bf", 200))
    c.poly([(98, 40), (114, 70), (104, 96), (90, 84), (88, 56)], hexc("#46493f", 170))
    c.line([(50, 56), (62, 80), (58, 100)], hexc("#3b3e36", 200), 2)
    c.line([(70, 60), (82, 74)], hexc("#3b3e36", 170), 2)
    c.save(ROOT / "terrain/rock.png")


# ---------------------------------------------------------------- buildings


def make_farm():
    c = Canvas(256, 256)
    field = [(16, 40), (240, 40), (240, 232), (16, 232)]
    c.shadow(field, blur=5, opacity=90, offset=(3, 5))
    mask = c.gradient_poly(field, hexc("#6b4a2a"), hexc("#4e3520"), 40, 232)
    c.texture(mask, 12, 4)
    rng = random.Random(21)
    rows = 8
    for r in range(rows):
        y0 = 54 + r * 21
        # furrow shadow then ripe wheat
        c.rect(26, y0 + 14, 230, y0 + 18, hexc("#3b2816", 200))
        for x in range(28, 230, 5):
            height = rng.uniform(10, 16)
            sway = rng.uniform(-1.5, 1.5)
            tone = rng.choice(["#e3c25a", "#d4aa40", "#efd36f", "#c99a35"])
            c.line([(x, y0 + 14), (x + sway, y0 + 14 - height)], hexc(tone), 2)
            c.ellipse(x + sway - 2, y0 + 14 - height - 4, x + sway + 2, y0 + 14 - height + 1, hexc("#f4dc84"))
    # fence along the edges
    wood, dark = hexc("#8a6038"), hexc("#4b3320")
    for x in range(16, 241, 28):
        c.rect(x - 2, 30, x + 2, 46, wood, dark)
        c.rect(x - 2, 226, x + 2, 242, wood, dark)
    c.rect(16, 36, 240, 39, wood, dark)
    c.rect(16, 232, 240, 235, wood, dark)
    for y in range(40, 233, 32):
        c.rect(12, y - 2, 20, y + 2, wood, dark)
        c.rect(236, y - 2, 244, y + 2, wood, dark)
    # scarecrow
    c.line([(196, 196), (196, 150)], hexc("#6b4a2e"), 3)
    c.line([(182, 164), (210, 164)], hexc("#6b4a2e"), 3)
    c.ellipse(190, 138, 202, 150, hexc("#d9b97a"))
    c.poly([(184, 140), (208, 140), (196, 124)], hexc("#7a5230"))
    c.save(ROOT / "buildings/farm.png")


def make_mill():
    c = Canvas(256, 256)
    base_poly = [(86, 214), (170, 214), (162, 96), (94, 96)]
    c.shadow([(70, 218), (200, 218), (214, 236), (60, 236)], blur=7, opacity=120, offset=(10, 4))
    mask = c.gradient_poly(base_poly, hexc("#d9d0b8"), hexc("#8f8670"), 0, 0, horizontal=True, x0=86, x1=170)
    c.texture(mask, 9, 8)
    stone_blocks(c, (92, 100, 166, 212), hexc("#c3b99f", 90), 5, rows=7, cols=5, mortar=hexc("#6f6753", 120))
    # cap
    c.poly([(84, 98), (172, 98), (128, 40)], hexc("#7a4a30"), outline=hexc("#3d2417"))
    c.poly([(128, 40), (172, 98), (150, 98)], hexc("#5e3623"))
    for i in range(5):
        c.line([(96 + i * 4, 96 - i * 11), (160 - i * 4, 96 - i * 11)], hexc("#4a2b1b", 160), 2)
    # door & window
    c.poly([(116, 214), (140, 214), (140, 182), (128, 172), (116, 182)], hexc("#3b2818"), outline=hexc("#241a10"))
    c.ellipse(120, 124, 136, 140, hexc("#2c3a4a"))
    c.ellipse(122, 126, 134, 138, hexc("#7fa6c4"))
    # sails
    hub = (128, 82)
    for k in range(4):
        ang = math.radians(45 + 90 * k)
        tip = (hub[0] + math.cos(ang) * 84, hub[1] + math.sin(ang) * 84)
        c.line([hub, tip], hexc("#5b3b22"), 5)
        perp = (-math.sin(ang), math.cos(ang))
        for s in (0.35, 0.62, 0.88):
            mid = (hub[0] + math.cos(ang) * 84 * s, hub[1] + math.sin(ang) * 84 * s)
            c.line([(mid[0] - perp[0] * 9, mid[1] - perp[1] * 9), (mid[0] + perp[0] * 9, mid[1] + perp[1] * 9)], hexc("#7a5330"), 3)
        wing = [
            (hub[0] + math.cos(ang) * 22 + perp[0] * 2, hub[1] + math.sin(ang) * 22 + perp[1] * 2),
            (tip[0] + perp[0] * 3, tip[1] + perp[1] * 3),
            (tip[0] + perp[0] * 22, tip[1] + perp[1] * 22),
            (hub[0] + math.cos(ang) * 22 + perp[0] * 20, hub[1] + math.sin(ang) * 22 + perp[1] * 20),
        ]
        c.poly(wing, hexc("#efe4c4", 230), outline=hexc("#8a7650"))
    c.ellipse(120, 74, 136, 90, hexc("#3a2c20"))
    c.save(ROOT / "buildings/mill.png")


def make_granary():
    c = Canvas(256, 256)
    body = [(40, 220), (216, 220), (216, 116), (40, 116)]
    c.shadow([(34, 226), (224, 226), (236, 242), (28, 242)], blur=7, opacity=120, offset=(8, 2))
    mask = c.gradient_poly(body, hexc("#b88a58"), hexc("#7d5a36"), 116, 220)
    c.texture(mask, 8, 12)
    planks(c, (42, 118, 214, 218), hexc("#b78a58", 70), 3, vertical=True, count=14)
    # raised stone footing
    stone_blocks(c, (36, 206, 220, 224), hexc("#9a9484"), 9, rows=2, cols=9)
    # double doors with cross braces
    c.poly([(98, 206), (158, 206), (158, 150), (98, 150)], hexc("#5b3d24"), outline=hexc("#2b1c10"), width=2)
    c.line([(128, 150), (128, 206)], hexc("#2b1c10"), 2)
    c.line([(98, 150), (128, 206)], hexc("#3b2816"), 2)
    c.line([(158, 150), (128, 206)], hexc("#3b2816"), 2)
    # roof
    c.poly([(26, 122), (230, 122), (190, 52), (66, 52)], hexc("#a05a36"), outline=hexc("#3d2417"), width=2)
    shingles(c, [(66, 52), (190, 52)], [(26, 122), (230, 122)], hexc("#a85d38"), 4, rows=8)
    c.line([(66, 52), (190, 52)], hexc("#d9a070"), 3)
    c.ellipse(116, 80, 140, 104, hexc("#2b1c10"))
    c.ellipse(119, 83, 137, 101, hexc("#caa05f"))
    c.save(ROOT / "buildings/granary.png")


def make_barracks():
    c = Canvas(384, 384)
    body = [(40, 330), (344, 330), (344, 176), (40, 176)]
    c.shadow([(30, 338), (356, 338), (372, 366), (20, 366)], blur=9, opacity=125, offset=(10, 2))
    mask = c.gradient_poly(body, hexc("#c4bfae"), hexc("#7f7b6c"), 176, 330)
    c.texture(mask, 9, 15)
    stone_blocks(c, (44, 180, 340, 326), hexc("#bdb8a6", 80), 6, rows=8, cols=10, mortar=hexc("#5f5b4e", 140))
    # crenellated parapet
    for x in range(40, 330, 36):
        c.rect(x, 154, x + 22, 182, hexc("#a9a493"), outline=hexc("#4f4b3f"))
    # roof band (red tiles)
    c.poly([(28, 178), (356, 178), (316, 96), (68, 96)], hexc("#9a3f35"), outline=hexc("#3a1612"), width=2)
    shingles(c, [(68, 96), (316, 96)], [(28, 178), (356, 178)], hexc("#a8473a"), 9, rows=9)
    c.line([(68, 96), (316, 96)], hexc("#d9806e"), 3)
    # door with arch
    c.poly([(158, 330), (226, 330), (226, 252), (192, 230), (158, 252)], hexc("#3b2818"), outline=hexc("#1e140a"), width=2)
    c.line([(192, 232), (192, 330)], hexc("#1e140a"), 2)
    # windows
    for x in (76, 268):
        c.poly([(x, 286), (x + 34, 286), (x + 34, 246), (x + 17, 232), (x, 246)], hexc("#262e38"), outline=hexc("#4f4b3f"), width=2)
    # banner
    c.line([(52, 150), (52, 40)], hexc("#5b3b22"), 4)
    c.poly([(54, 42), (104, 52), (54, 78)], hexc("#b8332c"), outline=hexc("#5a1612"), width=2)
    c.ellipse(64, 54, 76, 66, hexc("#e8c96a"))
    # weapon rack
    c.rect(284, 296, 332, 304, hexc("#6b4a2e"))
    for i in range(5):
        c.line([(290 + i * 9, 298), (286 + i * 10, 244)], hexc("#8a6038"), 2)
        c.poly([(284 + i * 10, 244), (288 + i * 10, 244), (286 + i * 10, 234)], hexc("#c9ccd1"))
    c.save(ROOT / "buildings/barracks.png")


# ---------------------------------------------------------------- characters


def figure(c, coat, trim, head_gear, prop=None, skin="#d9b08a"):
    """Standing 64x72 figure drawn in 1x coordinates."""
    c.ellipse(16, 60, 50, 70, (10, 16, 6, 90))
    coat_c, trim_c = hexc(coat), hexc(trim)
    c.rect(24, 58, 31, 68, hexc("#3a2c20"))  # legs
    c.rect(34, 58, 41, 68, hexc("#3a2c20"))
    body = [(18, 60), (46, 60), (42, 30), (22, 30)]
    c.gradient_poly(body, shade(coat_c, 1.18), shade(coat_c, 0.72), 30, 60)
    c.line([(22, 30), (18, 60)], shade(coat_c, 0.55), 2)
    c.line([(42, 30), (46, 60)], shade(coat_c, 0.55), 2)
    c.rect(20, 46, 44, 50, hexc("#593e2a"))
    c.rect(30, 45, 35, 51, hexc("#d8b45c"))
    c.line([(26, 30), (38, 30)], trim_c, 3)
    c.ellipse(22, 8, 42, 30, hexc(skin))
    c.ellipse(27, 17, 30, 20, hexc("#2a231b"))
    c.ellipse(34, 17, 37, 20, hexc("#2a231b"))
    c.line([(28, 24), (36, 24)], hexc("#a0735a"), 1)
    head_gear(c)
    # arms
    c.line([(22, 32), (14, 50)], shade(coat_c, 0.8), 5)
    c.line([(42, 32), (50, 50)], shade(coat_c, 0.8), 5)
    c.ellipse(11, 48, 17, 54, hexc(skin))
    c.ellipse(47, 48, 53, 54, hexc(skin))
    if prop:
        prop(c)


def hood(c):
    c.poly([(20, 16), (44, 16), (42, 6), (32, 2), (22, 6)], hexc("#5b4630"), outline=hexc("#2e2216"))


def helmet(c):
    c.poly([(21, 16), (43, 16), (42, 6), (32, 1), (22, 6)], hexc("#8c9097"), outline=hexc("#3b3e44"))
    c.line([(32, 1), (32, 14)], hexc("#c9ccd1"), 2)


def make_villager():
    c = Canvas(64, 72)
    figure(c, "#5d7ba6", "#d8c07a", hood)
    c.save(ROOT / "characters/villager.png")


def make_soldier():
    c = Canvas(64, 72)

    def spear(cv):
        cv.line([(52, 62), (52, -2)], hexc("#6b4a2e"), 3)
        cv.poly([(49, 6), (55, 6), (52, -4)], hexc("#d9dce0"))
        cv.ellipse(8, 36, 24, 56, hexc("#9a3f35"))
        cv.ellipse(11, 39, 21, 53, hexc("#c9b06a"))

    figure(c, "#8c4b45", "#e0c070", helmet, prop=spear)
    c.save(ROOT / "characters/soldier.png")


def make_raider():
    c = Canvas(64, 72)

    def axe(cv):
        cv.line([(52, 64), (52, 16)], hexc("#6b4a2e"), 3)
        cv.poly([(52, 14), (62, 20), (62, 32), (52, 30)], hexc("#b8bcc2"), outline=hexc("#5a5d63"))

    def cap(cv):
        cv.poly([(21, 16), (43, 16), (42, 7), (32, 3), (22, 7)], hexc("#4a4d52"), outline=hexc("#202226"))
        cv.line([(22, 12), (42, 12)], hexc("#2a2c30"), 2)

    figure(c, "#7a2b25", "#2a1a14", cap, prop=axe)
    c.save(ROOT / "characters/raider.png")


def portrait(name, coat, gear):
    c = Canvas(128, 128)
    bg = Image.new("RGBA", (128 * SS, 128 * SS))
    arr = np.zeros((128 * SS, 128 * SS, 4), dtype=np.uint8)
    t = np.linspace(0, 1, 128 * SS)[:, None]
    for i, (a, b) in enumerate(zip((52, 66, 58, 255), (28, 36, 30, 255))):
        arr[:, :, i] = a + (b - a) * t
    c.img = Image.fromarray(arr, "RGBA")
    c.d = ImageDraw.Draw(c.img)
    coat_c = hexc(coat)
    c.poly([(14, 128), (24, 98), (48, 88), (80, 88), (104, 98), (114, 128)], coat_c)
    c.gradient_poly([(14, 128), (24, 98), (48, 88), (80, 88), (104, 98), (114, 128)], shade(coat_c, 1.2), shade(coat_c, 0.65), 88, 128)
    c.rect(54, 78, 74, 94, hexc("#c99f7c"))
    c.ellipse(34, 20, 94, 90, hexc("#d9b08a"))
    shadow_layer = c.overlay()
    shadow_layer.poly([(36, 62), (92, 62), (88, 84), (64, 94), (40, 84)], hexc("#7a4a30", 70))
    c.merge(shadow_layer)
    c.ellipse(46, 50, 56, 58, hexc("#fff8ee"))
    c.ellipse(72, 50, 82, 58, hexc("#fff8ee"))
    c.ellipse(49, 51, 55, 57, hexc("#3a2a1a"))
    c.ellipse(75, 51, 81, 57, hexc("#3a2a1a"))
    c.line([(46, 44), (56, 42)], hexc("#4a3524"), 3)
    c.line([(72, 42), (82, 44)], hexc("#4a3524"), 3)
    c.line([(64, 52), (62, 66), (67, 67)], hexc("#a8785a"), 2)
    c.poly([(44, 74), (84, 74), (80, 90), (64, 96), (48, 90)], hexc("#5b4026", 220))
    c.line([(54, 78), (74, 78)], hexc("#d9b08a"), 3)
    gear(c)
    c.save(ROOT / f"portraits/{name}.png")


def portrait_hood(c):
    c.poly([(30, 50), (34, 22), (64, 6), (94, 22), (98, 50), (88, 30), (64, 22), (40, 30)], hexc("#5b4630"), outline=hexc("#2e2216"), width=2)


def portrait_helmet(c):
    c.poly([(30, 50), (34, 22), (64, 6), (94, 22), (98, 50), (90, 32), (64, 26), (38, 32)], hexc("#8c9097"), outline=hexc("#3b3e44"), width=2)
    c.line([(64, 6), (64, 26)], hexc("#d0d3d8"), 4)


ASSETS = {
    "grass": make_grass,
    "water": make_water,
    "rock": make_rock,
    "farm": make_farm,
    "mill": make_mill,
    "granary": make_granary,
    "barracks": make_barracks,
    "villager": make_villager,
    "soldier": make_soldier,
    "raider": make_raider,
    "portrait_villager": lambda: portrait("villager", "#5d7ba6", portrait_hood),
    "portrait_soldier": lambda: portrait("soldier", "#8c4b45", portrait_helmet),
}


if __name__ == "__main__":
    wanted = sys.argv[1:] or list(ASSETS)
    for key in wanted:
        ASSETS[key]()
