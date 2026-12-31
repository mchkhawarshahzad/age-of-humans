class_name LowPoly
extends RefCounted

## Tiny flat-shaded mesh toolkit. Every shape is appended to a SurfaceTool with
## per-vertex colours and explicit outward normals, so no external model files
## are needed and winding order cannot flip the lighting.

const DETAIL_TEXTURE: String = "res://assets/terrain3d/ground_detail.png"
const ATLAS_DIR: String = "res://assets/models/aoh_tex/"
## Atlas cells a vertex colour's alpha can select (see `tag`): the building materials.
const PLANKS: int = 0
const TIMBER: int = 1
const STONE: int = 2
const COBBLE: int = 3
const PLASTER: int = 4
const SHINGLE: int = 5
const TILE: int = 6
const THATCH: int = 7
const SOIL: int = 14
static var _material: ShaderMaterial = null


## The colour with its alpha set to pick atlas cell `surface` (alpha 1 stays the generic grain).
static func tag(color: Color, surface: int) -> Color:
	return Color(color.r, color.g, color.b, (float(surface) + 0.5) / 32.0)

## Vertex-coloured, world-triplanar grain texture. `build_cut` (per instance) hides everything
## above that world height: buildings under construction rise from the ground by raising it.
const SHADER: String = """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D detail : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D albedo_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_atlas : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
// per surface: x roughness, y metallic, z metres per texture repeat
uniform vec4 surface_params[32];
uniform vec4 albedo_color : source_color = vec4(1.9, 1.9, 1.9, 1.0);
instance uniform float build_cut = 100000.0;
const float COLUMNS = 5.0;
const float ROWS = 4.0;
const float INSET = 0.0006;
varying vec3 wpos;
varying vec3 wnormal;
varying float rel_y;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	rel_y = wpos.y - MODEL_MATRIX[3].y;
}
void fragment() {
	if (wpos.y > build_cut) {
		discard;
	}
	vec3 w = abs(wnormal);
	float a = COLOR.a;
	if (a > 0.99) {
		// untagged geometry (props, ornaments): the generic world-space grain
		w = w / max(w.x + w.y + w.z, 0.0001);
		vec3 grain = texture(detail, wpos.zy * 0.5).rgb * w.x + texture(detail, wpos.xz * 0.5).rgb * w.y + texture(detail, wpos.xy * 0.5).rgb * w.z;
		ALBEDO = COLOR.rgb * grain * albedo_color.rgb;
		ROUGHNESS = 0.92;
		METALLIC = 0.0;
	} else {
		// tagged geometry: the alpha picks a real material (planks, stone, plaster, tiles...) from the atlas,
		// projected from the dominant axis so walls, roofs and floors all get undistorted texture
		int id = int(floor(a * 32.0));
		vec4 sp = surface_params[id];
		vec2 p;
		vec3 t_axis;
		vec3 b_axis;
		if (w.y >= w.x && w.y >= w.z) {
			p = wpos.xz;
			t_axis = vec3(1.0, 0.0, 0.0);
			b_axis = vec3(0.0, 0.0, 1.0);
		} else if (w.x >= w.z) {
			p = vec2(wpos.z, -wpos.y);
			t_axis = vec3(0.0, 0.0, 1.0);
			b_axis = vec3(0.0, -1.0, 0.0);
		} else {
			p = vec2(wpos.x, -wpos.y);
			t_axis = vec3(1.0, 0.0, 0.0);
			b_axis = vec3(0.0, -1.0, 0.0);
		}
		vec2 uvt = p / sp.z;
		vec2 cell = vec2(1.0 / COLUMNS, 1.0 / ROWS);
		vec2 origin = vec2(float(id % 5), float(id / 5)) * cell;
		vec2 span = cell - vec2(2.0 * INSET);
		vec2 uv = origin + vec2(INSET) + fract(uvt) * span;
		vec2 gx = dFdx(uvt) * span;
		vec2 gy = dFdy(uvt) * span;
		vec3 tex = textureGrad(albedo_atlas, uv, gx, gy).rgb;
		vec3 n = textureGrad(normal_atlas, uv, gx, gy).rgb * 2.0 - 1.0;
		n = normalize(mix(vec3(0.0, 0.0, 1.0), n, id == 5 ? 0.35 : 0.8));
		vec3 nw = normalize(t_axis * n.x + b_axis * n.y + wnormal * n.z);
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
		// broad tone drift over the surface so repeats do not show
		float drift = 0.88 + 0.24 * texture(detail, p * 0.09).r;
		// contact shade: dirt and damp gather where the building meets the ground
		float contact = mix(0.62, 1.0, smoothstep(0.0, 0.75, rel_y));
		// the civilization palette is a hue, not a brightness: compress its range so dark timber stays darker
		// than plaster without turning the photographed texture black
		float lum = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11));
		float target = mix(lum, 0.9, 0.6);
		vec3 tint = COLOR.rgb * (target / max(lum, 0.03));
		ALBEDO = min(tex * tint * albedo_color.rgb * 0.64 * drift, vec3(1.0)) * contact;
		ROUGHNESS = sp.x;
		METALLIC = sp.y;
	}
}
"""


static func shared_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		var shader := Shader.new()
		shader.code = SHADER
		_material.shader = shader
		# Grainy world-space texture on every model: stone, plaster, bark and cloth
		# stop looking like flat plastic.
		if ResourceLoader.exists(DETAIL_TEXTURE):
			var detail: Texture2D = load(DETAIL_TEXTURE) as Texture2D
			if detail != null:
				_material.set_shader_parameter("detail", detail)
		_material.set_shader_parameter("albedo_atlas", load(ATLAS_DIR + "aoh_atlas_albedo.png") as Texture2D)
		_material.set_shader_parameter("normal_atlas", load(ATLAS_DIR + "aoh_atlas_normal.png") as Texture2D)
		var params := PackedVector4Array()
		params.resize(32)
		var table: Dictionary = {}
		var file := FileAccess.open(ATLAS_DIR + "aoh_atlas.json", FileAccess.READ)
		if file != null:
			table = JSON.parse_string(file.get_as_text()) as Dictionary
		var surfaces: Array = table.get("surfaces", []) as Array
		for i: int in range(32):
			if i < surfaces.size():
				var entry: Dictionary = surfaces[i] as Dictionary
				params[i] = Vector4(float(entry["roughness"]), float(entry["metallic"]), float(entry["tile"]), 0.0)
			else:
				params[i] = Vector4(0.85, 0.0, 1.0, 0.0)
		_material.set_shader_parameter("surface_params", params)
	return _material


static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func finish(st: SurfaceTool) -> ArrayMesh:
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, shared_material())
	return mesh


## One triangle with a normal pushed away from `outward` (a direction hint).
static func tri(
	st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color, outward: Vector3
) -> void:
	var normal: Vector3 = (b - a).cross(c - a)
	if normal.length_squared() < 0.0000001:
		return
	normal = normal.normalized()
	if outward != Vector3.ZERO and normal.dot(outward) < 0.0:
		normal = -normal
	for point: Vector3 in [a, b, c]:
		st.set_color(color)
		st.set_normal(normal)
		st.add_vertex(point)


## Triangle with a colour per corner (smooth blends, used by the ground).
static func tri_colors(
	st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color
) -> void:
	for pair: Array in [[a, ca], [b, cb], [c, cc]]:
		st.set_color(pair[1] as Color)
		st.set_normal(Vector3.UP)
		st.add_vertex(pair[0] as Vector3)


static func quad(
	st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, outward: Vector3
) -> void:
	tri(st, a, b, c, color, outward)
	tri(st, a, c, d, color, outward)


## Edges of boxes and roofs are chamfered by this much (metres), so they catch the light like worked
## stone and timber instead of reading as raw cubes. Boxes thinner than 2.5x this stay sharp.
const BEVEL: float = 0.045


static func box(
	st: SurfaceTool, center: Vector3, size: Vector3, color: Color, xf: Transform3D = Transform3D.IDENTITY
) -> void:
	var h: Vector3 = size * 0.5
	var origin: Vector3 = xf * center
	# Faces as corner index loops, lightly shaded so the cube reads as a solid.
	var faces: Array = [
		[0, 1, 3, 2, 0.82], [4, 6, 7, 5, 0.9], [0, 2, 6, 4, 0.78],
		[1, 5, 7, 3, 0.86], [2, 3, 7, 6, 1.0], [0, 4, 5, 1, 0.6],
	]
	var bevel: float = minf(BEVEL, minf(size.x, minf(size.y, size.z)) * 0.4)
	if minf(size.x, minf(size.y, size.z)) < BEVEL * 2.5:
		bevel = 0.0
	var p: Array[Vector3] = []
	for i: int in range(8):
		var corner := Vector3(
			-h.x if (i & 1) == 0 else h.x,
			-h.y if (i & 2) == 0 else h.y,
			-h.z if (i & 4) == 0 else h.z
		)
		p.append(xf * (center + corner))
	if bevel <= 0.0:
		for face: Array in faces:
			var shade: float = float(face[4])
			var tone := Color(color.r * shade, color.g * shade, color.b * shade, color.a)
			var a: Vector3 = p[int(face[0])]
			var b: Vector3 = p[int(face[1])]
			var c: Vector3 = p[int(face[2])]
			var d: Vector3 = p[int(face[3])]
			quad(st, a, b, c, d, tone, (a + b + c + d) * 0.25 - origin)
		return
	# Chamfered: each face shrinks by `bevel`, and a 45 degree strip joins neighbouring faces; corners get a triangle.
	var inset: Array = []
	for face: Array in faces:
		var corners: Array[Vector3] = []
		var centre := Vector3.ZERO
		for k: int in range(4):
			centre += p[int(face[k])]
		centre *= 0.25
		for k: int in range(4):
			var v: Vector3 = p[int(face[k])]
			corners.append(v + (centre - v).normalized() * bevel * 1.4142)
		inset.append(corners)
		var shade: float = float(face[4])
		var tone := Color(color.r * shade, color.g * shade, color.b * shade, color.a)
		quad(st, corners[0], corners[1], corners[2], corners[3], tone, centre - origin)
	# Strips: for every pair of faces sharing an edge (two shared corner indices) bridge the inset edges.
	for i: int in range(6):
		for j: int in range(i + 1, 6):
			var fi: Array = faces[i]
			var fj: Array = faces[j]
			var shared: Array[int] = []
			for k: int in range(4):
				if (fj as Array).has(fi[k]):
					shared.append(k)
			if shared.size() != 2:
				continue
			var ia: int = int(fi[shared[0]])
			var ib: int = int(fi[shared[1]])
			var ja: int = (fj as Array).find(ia)
			var jb: int = (fj as Array).find(ib)
			var shade_mid: float = (float(fi[4]) + float(fj[4])) * 0.5
			var tone_mid := Color(color.r * shade_mid, color.g * shade_mid, color.b * shade_mid, color.a)
			var a1: Vector3 = (inset[i] as Array[Vector3])[shared[0]]
			var b1: Vector3 = (inset[i] as Array[Vector3])[shared[1]]
			var a2: Vector3 = (inset[j] as Array[Vector3])[ja]
			var b2: Vector3 = (inset[j] as Array[Vector3])[jb]
			var mid: Vector3 = (a1 + b1 + a2 + b2) * 0.25
			quad(st, a1, b1, b2, a2, tone_mid, mid - origin)
	# Corner triangles: each box corner is shared by three faces.
	for corner_index: int in range(8):
		var verts: Array[Vector3] = []
		var tint: float = 0.0
		for i: int in range(6):
			var fi: Array = faces[i]
			var at: int = (fi as Array).find(corner_index)
			if at >= 0:
				verts.append((inset[i] as Array[Vector3])[at])
				tint += float(fi[4])
		if verts.size() == 3:
			tint /= 3.0
			var tone_c := Color(color.r * tint, color.g * tint, color.b * tint, color.a)
			tri(st, verts[0], verts[1], verts[2], tone_c, (verts[0] + verts[1] + verts[2]) / 3.0 - origin)


## Gable roof: ridge runs along x. `size` is (length, rise, depth). The slopes have a visible thickness
## (a fascia board along each eave, a darker soffit under it) and a capped ridge.
static func gable(
	st: SurfaceTool, base_center: Vector3, size: Vector3, color: Color, xf: Transform3D = Transform3D.IDENTITY
) -> void:
	var l: float = size.x * 0.5
	var d: float = size.z * 0.5
	var y0: float = base_center.y
	var y1: float = base_center.y + size.y
	var c: Vector3 = base_center
	var a0: Vector3 = xf * Vector3(c.x - l, y0, c.z - d)
	var a1: Vector3 = xf * Vector3(c.x + l, y0, c.z - d)
	var a2: Vector3 = xf * Vector3(c.x + l, y0, c.z + d)
	var a3: Vector3 = xf * Vector3(c.x - l, y0, c.z + d)
	var r0: Vector3 = xf * Vector3(c.x - l, y1, c.z)
	var r1: Vector3 = xf * Vector3(c.x + l, y1, c.z)
	var mid: Vector3 = xf * Vector3(c.x, y0 + size.y * 0.4, c.z)
	quad(st, a0, a1, r1, r0, color.darkened(0.08), (a0 + a1 + r1 + r0) * 0.25 - mid)
	quad(st, a3, a2, r1, r0, color.lightened(0.04), (a3 + a2 + r1 + r0) * 0.25 - mid)
	tri(st, a0, a3, r0, color.darkened(0.2), (a0 + a3 + r0) / 3.0 - mid)
	tri(st, a1, a2, r1, color.darkened(0.2), (a1 + a2 + r1) / 3.0 - mid)
	if size.x < 0.8 or size.z < 0.8:
		return
	var thick: float = clampf(size.y * 0.09, 0.07, 0.16)
	var down := Vector3(0, -thick, 0)
	var timber := Color(color.r * 0.55, color.g * 0.5, color.b * 0.45, color.a)
	var x0: Vector3 = xf * Vector3(c.x - l, y0, c.z - d)
	# fascia boards along both eaves and under the gable ends, and the soffit between them
	quad(st, a0, a1, xf * Vector3(c.x + l, y0 - thick, c.z - d), xf * Vector3(c.x - l, y0 - thick, c.z - d), timber, (a0 + a1) * 0.5 - mid + (xf.basis * Vector3(0, 0, -1)))
	quad(st, a3, a2, xf * Vector3(c.x + l, y0 - thick, c.z + d), xf * Vector3(c.x - l, y0 - thick, c.z + d), timber, (a3 + a2) * 0.5 - mid + (xf.basis * Vector3(0, 0, 1)))
	quad(st, a0, a3, xf * Vector3(c.x - l, y0 - thick, c.z + d), xf * Vector3(c.x - l, y0 - thick, c.z - d), timber.darkened(0.1), (a0 + a3) * 0.5 - mid + (xf.basis * Vector3(-1, 0, 0)))
	quad(st, a1, a2, xf * Vector3(c.x + l, y0 - thick, c.z + d), xf * Vector3(c.x + l, y0 - thick, c.z - d), timber.darkened(0.1), (a1 + a2) * 0.5 - mid + (xf.basis * Vector3(1, 0, 0)))
	quad(st, xf * Vector3(c.x - l, y0 - thick, c.z - d), xf * Vector3(c.x + l, y0 - thick, c.z - d), xf * Vector3(c.x + l, y0 - thick, c.z + d), xf * Vector3(c.x - l, y0 - thick, c.z + d), timber.darkened(0.25), xf.basis * Vector3(0, -1, 0))
	# ridge cap: a small dark bar the length of the ridge
	box(st, Vector3(c.x, y1 + 0.02, c.z), Vector3(size.x + 0.08, 0.12, 0.2), Color(timber.r, timber.g, timber.b, 1.0), xf)


static func cylinder(
	st: SurfaceTool, base: Vector3, radius: float, height: float, segments: int, color: Color,
	xf: Transform3D = Transform3D.IDENTITY, top_radius: float = -1.0
) -> void:
	var tr: float = radius if top_radius < 0.0 else top_radius
	var mid: Vector3 = xf * (base + Vector3(0, height * 0.5, 0))
	for i: int in range(segments):
		var a0: float = TAU * float(i) / float(segments)
		var a1: float = TAU * float(i + 1) / float(segments)
		var b0: Vector3 = xf * (base + Vector3(cos(a0) * radius, 0, sin(a0) * radius))
		var b1: Vector3 = xf * (base + Vector3(cos(a1) * radius, 0, sin(a1) * radius))
		var t0: Vector3 = xf * (base + Vector3(cos(a0) * tr, height, sin(a0) * tr))
		var t1: Vector3 = xf * (base + Vector3(cos(a1) * tr, height, sin(a1) * tr))
		var shade: float = 0.78 + 0.22 * (0.5 + 0.5 * cos((a0 + a1) * 0.5 - 0.8))
		var tone := Color(color.r * shade, color.g * shade, color.b * shade, color.a)
		quad(st, b0, b1, t1, t0, tone, (b0 + b1 + t1 + t0) * 0.25 - mid)
		tri(st, t0, t1, xf * (base + Vector3(0, height, 0)), color.lightened(0.05), Vector3.UP)


static func cone(
	st: SurfaceTool, base: Vector3, radius: float, height: float, segments: int, color: Color,
	xf: Transform3D = Transform3D.IDENTITY
) -> void:
	var apex: Vector3 = xf * (base + Vector3(0, height, 0))
	var mid: Vector3 = xf * (base + Vector3(0, height * 0.35, 0))
	for i: int in range(segments):
		var a0: float = TAU * float(i) / float(segments)
		var a1: float = TAU * float(i + 1) / float(segments)
		var b0: Vector3 = xf * (base + Vector3(cos(a0) * radius, 0, sin(a0) * radius))
		var b1: Vector3 = xf * (base + Vector3(cos(a1) * radius, 0, sin(a1) * radius))
		var shade: float = 0.74 + 0.26 * (0.5 + 0.5 * cos((a0 + a1) * 0.5 - 0.8))
		var tone := Color(color.r * shade, color.g * shade, color.b * shade, color.a)
		tri(st, b0, b1, apex, tone, (b0 + b1 + apex) / 3.0 - mid)


static func sphere(
	st: SurfaceTool, center: Vector3, radius: float, color: Color, squash: Vector3 = Vector3.ONE,
	rings: int = 5, segments: int = 8, xf: Transform3D = Transform3D.IDENTITY
) -> void:
	for r: int in range(rings):
		var p0: float = PI * float(r) / float(rings)
		var p1: float = PI * float(r + 1) / float(rings)
		for s: int in range(segments):
			var t0: float = TAU * float(s) / float(segments)
			var t1: float = TAU * float(s + 1) / float(segments)
			var a: Vector3 = _sphere_point(center, radius, squash, p0, t0, xf)
			var b: Vector3 = _sphere_point(center, radius, squash, p0, t1, xf)
			var c: Vector3 = _sphere_point(center, radius, squash, p1, t1, xf)
			var d: Vector3 = _sphere_point(center, radius, squash, p1, t0, xf)
			var middle: Vector3 = xf * center
			var up: float = 0.84 + 0.2 * cos((p0 + p1) * 0.5)
			var tone := Color(color.r * up, color.g * up, color.b * up, color.a)
			quad(st, a, b, c, d, tone, (a + b + c + d) * 0.25 - middle)


static func _sphere_point(
	center: Vector3, radius: float, squash: Vector3, phi: float, theta: float, xf: Transform3D
) -> Vector3:
	return xf * (
		center
		+ Vector3(
			sin(phi) * cos(theta) * radius * squash.x,
			cos(phi) * radius * squash.y,
			sin(phi) * sin(theta) * radius * squash.z
		)
	)
