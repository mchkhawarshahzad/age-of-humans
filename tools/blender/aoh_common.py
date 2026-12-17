"""Shared helpers for the Age of Humans Blender (bpy) asset generators.

Run with a Python that has the `bpy` module installed, e.g.
    python3 -m venv venv && venv/bin/pip install bpy numpy
    venv/bin/python tools/blender/build_house_wooden.py

Conventions (match assets/ART_GUIDE.md): metres, origin at ground centre,
the model faces Blender -Y, which the glTF exporter turns into Godot +Z.
Every model uses ONE material: a shared 8x4 colour palette texture, so a model
is one draw call per surface and meshes can share the material.
"""
import math
import os
import struct
import zlib

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "assets", "models_pilot")

# name -> sRGB hex. 8 columns x 4 rows of 16 px cells.
PALETTE = [
    ("skin", "#d9a679"), ("hair", "#4a3322"), ("tunic", "#76865a"), ("trousers", "#5b4631"),
    ("belt", "#3b2a1c"), ("boots", "#33261b"), ("eye", "#1c1612"), ("sleeve", "#8a6f4a"),
    ("plank", "#b48e5c"), ("plank_dark", "#8f6c42"), ("wood", "#5e4026"), ("wood_dark", "#3f2a18"),
    ("stone", "#8f8c85"), ("stone_dark", "#6f6c66"), ("stone_light", "#aaa79f"), ("shingle", "#6b4630"),
    ("shingle_dark", "#4f3322"), ("glass", "#34505c"), ("shutter", "#4d6b47"), ("door", "#5a3b22"),
    ("red", "#a63a2c"), ("cream", "#e3d6b4"), ("gold", "#d6aa3a"), ("iron", "#5d6166"),
    ("straw", "#c9a94e"), ("grass", "#5f8a3c"), ("flag", "#b3302a"), ("roof_red", "#8a4333"),
    ("roof_red_dark", "#693025"), ("rope", "#a28a5e"), ("black", "#1a1a1a"), ("white", "#eeeae0"),
]
COLS, ROWS, CELL = 8, 4, 16


def _hex_to_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def palette_index(name):
    for i, (n, _) in enumerate(PALETTE):
        if n == name:
            return i
    raise KeyError(name)


def write_palette_png(path):
    """Writes the palette texture with a pure-python PNG encoder."""
    w, h = COLS * CELL, ROWS * CELL
    rows = []
    for y in range(h):
        row = bytearray([0])
        for x in range(w):
            idx = (y // CELL) * COLS + (x // CELL)
            r, g, b = _hex_to_rgb(PALETTE[idx][1]) if idx < len(PALETTE) else (255, 0, 255)
            row += bytes((r, g, b))
        rows.append(bytes(row))
    raw = b"".join(rows)

    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_material(png_path):
    img = bpy.data.images.load(png_path)
    img.name = "aoh_palette"
    mat = bpy.data.materials.new("aoh_palette")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.9
    bsdf.inputs["Metallic"].default_value = 0.0
    return mat


class Builder:
    """Collects flat-shaded solids into one bmesh, each face tagged with a palette colour."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.col = self.bm.faces.layers.int.new("col")
        self.groups = {}
        self.smooth_next = False

    # -- low level ---------------------------------------------------------
    def solid(self, verts, faces, color, group=None):
        bv = [self.bm.verts.new(Vector(v)) for v in verts]
        self.bm.verts.index_update()
        if group is not None:
            self.groups.setdefault(group, []).extend(v.index for v in bv)
        idx = palette_index(color)
        made = []
        for f in faces:
            try:
                face = self.bm.faces.new([bv[i] for i in f])
            except ValueError:
                continue
            face[self.col] = idx
            face.smooth = self.smooth_next
            made.append(face)
        return made

    def poly(self, pts, color, group=None):
        return self.solid(pts, [list(range(len(pts)))], color, group)

    # -- primitives --------------------------------------------------------
    def box(self, center, size, color, rot=(0, 0, 0), group=None):
        sx, sy, sz = (s / 2 for s in size)
        local = [(-sx, -sy, -sz), (sx, -sy, -sz), (sx, sy, -sz), (-sx, sy, -sz),
                 (-sx, -sy, sz), (sx, -sy, sz), (sx, sy, sz), (-sx, sy, sz)]
        m = Matrix.Translation(Vector(center)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
        pts = [m @ Vector(v) for v in local]
        faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        return self.solid(pts, faces, color, group)

    def prism(self, base, r0, r1, height, sides, color, scale=(1.0, 1.0), rot=(0, 0, 0), group=None, start=0.0, smooth=False):
        """Vertical cylinder / cone / frustum; r1 == 0 gives a cone."""
        m = Matrix.Translation(Vector(base)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
        bottom, top = [], []
        for i in range(sides):
            a = start + 2 * math.pi * i / sides
            bottom.append(m @ Vector((math.cos(a) * r0 * scale[0], math.sin(a) * r0 * scale[1], 0)))
            top.append(m @ Vector((math.cos(a) * r1 * scale[0], math.sin(a) * r1 * scale[1], height)))
        faces = []
        if r1 < 1e-6:
            pts = bottom + [m @ Vector((0, 0, height))]
            for i in range(sides):
                faces.append((i, (i + 1) % sides, sides))
            faces.append(tuple(reversed(range(sides))))
            return self.solid(pts, faces, color, group)
        pts = bottom + top
        for i in range(sides):
            j = (i + 1) % sides
            faces.append((i, j, sides + j, sides + i))
        if smooth:
            self.smooth_next = True
            made = self.solid(pts, faces, color, group)
            self.smooth_next = False
            made += self.solid(bottom + top, [tuple(reversed(range(sides))), tuple(range(sides, 2 * sides))], color, group)
            return made
        faces.append(tuple(reversed(range(sides))))
        faces.append(tuple(range(sides, 2 * sides)))
        return self.solid(pts, faces, color, group)

    def ellipsoid(self, centre, radii, color, rings=5, segs=8, group=None, smooth=False):
        """Low-poly UV sphere scaled by radii (x, y, z)."""
        cx, cy, cz = centre
        rx, ry, rz = radii
        pts = [(cx, cy, cz + rz)]
        for r in range(1, rings):
            phi = math.pi * r / rings
            for sgm in range(segs):
                th = 2 * math.pi * sgm / segs
                pts.append((cx + rx * math.sin(phi) * math.cos(th), cy + ry * math.sin(phi) * math.sin(th), cz + rz * math.cos(phi)))
        pts.append((cx, cy, cz - rz))
        faces = []
        for sgm in range(segs):
            faces.append((0, 1 + sgm, 1 + (sgm + 1) % segs))
        for r in range(rings - 2):
            a = 1 + r * segs
            for sgm in range(segs):
                j = (sgm + 1) % segs
                faces.append((a + sgm, a + segs + sgm, a + segs + j, a + j))
        last = len(pts) - 1
        a = 1 + (rings - 2) * segs
        for sgm in range(segs):
            faces.append((last, a + (sgm + 1) % segs, a + sgm))
        self.smooth_next = smooth
        made = self.solid(pts, faces, color, group)
        self.smooth_next = False
        return made

    def frustum(self, z0, z1, size0, size1, color, centre=(0, 0), group=None):
        """Rectangular tapered block; size = (x, y)."""
        cx, cy = centre
        pts = []
        for z, (sx, sy) in ((z0, size0), (z1, size1)):
            for dx, dy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                pts.append((cx + dx * sx / 2, cy + dy * sy / 2, z))
        faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        return self.solid(pts, faces, color, group)

    def pyramid(self, z0, z1, size, color, centre=(0, 0), group=None):
        cx, cy = centre
        sx, sy = size
        pts = [(cx - sx / 2, cy - sy / 2, z0), (cx + sx / 2, cy - sy / 2, z0),
               (cx + sx / 2, cy + sy / 2, z0), (cx - sx / 2, cy + sy / 2, z0), (cx, cy, z1)]
        faces = [(0, 3, 2, 1), (0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)]
        return self.solid(pts, faces, color, group)

    def slab(self, a, b, c, d, thickness, color, group=None):
        """Quad a-b-c-d extruded by `thickness` along the side its normal faces upwards."""
        a, b, c, d = (Vector(p) for p in (a, b, c, d))
        n = (b - a).cross(d - a).normalized()
        if n.z < 0:
            n = -n
        off = -n * thickness
        pts = [a, b, c, d, a + off, b + off, c + off, d + off]
        faces = [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
        return self.solid(pts, faces, color, group)

    def beam(self, p0, p1, ta, tb, color, up=(0, 0, 1), group=None):
        """Square-ish bar from p0 to p1 with cross-section ta x tb."""
        p0, p1 = Vector(p0), Vector(p1)
        axis = (p1 - p0)
        length = axis.length
        ax = axis.normalized()
        upv = Vector(up)
        if abs(ax.dot(upv)) > 0.98:
            upv = Vector((0, 1, 0))
        side = ax.cross(upv).normalized()
        top = side.cross(ax).normalized()
        pts = []
        for end in (p0, p1):
            for sa, sb in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                pts.append(end + side * sa * ta / 2 + top * sb * tb / 2)
        faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        return self.solid(pts, faces, color, group)

    # -- finishing ---------------------------------------------------------
    def finish(self, material, parent_collection=None):
        bm = self.bm
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        uv = bm.loops.layers.uv.new("UVMap")
        for f in bm.faces:
            idx = f[self.col]
            u = ((idx % COLS) + 0.5) / COLS
            v = 1.0 - ((idx // COLS) + 0.5) / ROWS
            for loop in f.loops:
                loop[uv].uv = (u, v)
        mesh = bpy.data.meshes.new(self.name)
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(self.name, mesh)
        (parent_collection or bpy.context.scene.collection).objects.link(obj)
        mesh.materials.append(material)
        for name, indices in self.groups.items():
            vg = obj.vertex_groups.new(name=name)
            vg.add(sorted(set(indices)), 1.0, "REPLACE")
        return obj


def mesh_stats(obj):
    mesh = obj.data
    mesh.calc_loop_triangles()
    return len(mesh.loop_triangles), len(mesh.vertices)


def export_glb(objects, path, animations=False):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    kwargs = dict(
        filepath=path, export_format="GLB", use_selection=True, export_yup=True,
        export_apply=False, export_animations=animations, export_materials="EXPORT",
        export_image_format="AUTO", export_cameras=False, export_lights=False,
    )
    if animations:
        kwargs.update(export_animation_mode="ACTIONS", export_force_sampling=True, export_skins=True)
    bpy.ops.export_scene.gltf(**kwargs)
    print("EXPORTED", path, os.path.getsize(path), "bytes")
