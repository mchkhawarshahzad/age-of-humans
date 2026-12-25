class_name LowPoly
extends RefCounted

## Tiny flat-shaded mesh toolkit. Every shape is appended to a SurfaceTool with
## per-vertex colours and explicit outward normals, so no external model files
## are needed and winding order cannot flip the lighting.

const DETAIL_TEXTURE: String = "res://assets/terrain3d/ground_detail.png"
static var _material: ShaderMaterial = null

## Vertex-coloured, world-triplanar grain texture. `build_cut` (per instance) hides everything
## above that world height: buildings under construction rise from the ground by raising it.
const SHADER: String = """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D detail : source_color, repeat_enable, filter_linear_mipmap;
uniform vec4 albedo_color : source_color = vec4(1.9, 1.9, 1.9, 1.0);
instance uniform float build_cut = 100000.0;
varying vec3 wpos;
varying vec3 wnormal;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	if (wpos.y > build_cut) {
		discard;
	}
	vec3 w = abs(wnormal);
	w = w / max(w.x + w.y + w.z, 0.0001);
	vec3 grain = texture(detail, wpos.zy * 0.5).rgb * w.x + texture(detail, wpos.xz * 0.5).rgb * w.y + texture(detail, wpos.xy * 0.5).rgb * w.z;
	ALBEDO = COLOR.rgb * grain * albedo_color.rgb;
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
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


static func box(
	st: SurfaceTool, center: Vector3, size: Vector3, color: Color, xf: Transform3D = Transform3D.IDENTITY
) -> void:
	var h: Vector3 = size * 0.5
	var p: Array[Vector3] = []
	for i: int in range(8):
		var corner := Vector3(
			-h.x if (i & 1) == 0 else h.x,
			-h.y if (i & 2) == 0 else h.y,
			-h.z if (i & 4) == 0 else h.z
		)
		p.append(xf * (center + corner))
	var origin: Vector3 = xf * center
	# Faces as corner index loops, lightly shaded so the cube reads as a solid.
	var faces: Array = [
		[0, 1, 3, 2, 0.82], [4, 6, 7, 5, 0.9], [0, 2, 6, 4, 0.78],
		[1, 5, 7, 3, 0.86], [2, 3, 7, 6, 1.0], [0, 4, 5, 1, 0.6],
	]
	for face: Array in faces:
		var shade: float = float(face[4])
		var tone := Color(color.r * shade, color.g * shade, color.b * shade, color.a)
		var a: Vector3 = p[int(face[0])]
		var b: Vector3 = p[int(face[1])]
		var c: Vector3 = p[int(face[2])]
		var d: Vector3 = p[int(face[3])]
		quad(st, a, b, c, d, tone, (a + b + c + d) * 0.25 - origin)


## Gable roof: ridge runs along x. `size` is (length, rise, depth).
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
