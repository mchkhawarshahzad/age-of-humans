class_name SkyDome
extends RefCounted

## The visible sky: a gradient from horizon to zenith that follows the time of day, a sun and a moon that cross it, stars at
## night, drifting clouds and a warm glow at sunrise and sunset. It is a procedural sky shader, so it costs nothing in
## memory and the sky is seen whenever the camera is tilted up enough to show the horizon.

const CODE: String = """
shader_type sky;
render_mode use_half_res_pass;

uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform float night = 0.0;
uniform float warmth = 0.0;
uniform float cloud_cover = 0.45;
uniform float cloud_time = 0.0;
uniform vec3 tint = vec3(1.0);

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise2(p);
		p = p * 2.03 + 11.7;
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = clamp(dir.y, 0.0, 1.0);
	vec3 day_top = vec3(0.22, 0.44, 0.80);
	vec3 day_horizon = vec3(0.68, 0.80, 0.90);
	vec3 night_top = vec3(0.012, 0.02, 0.07);
	vec3 night_horizon = vec3(0.07, 0.09, 0.19);
	vec3 top = mix(day_top, night_top, night);
	vec3 horizon = mix(day_horizon, night_horizon, night);
	vec3 col = mix(horizon, top, pow(up, 0.5));
	// Below the horizon the sky fades to the haze colour of the far ground.
	col = mix(col, horizon * 0.85, smoothstep(0.0, -0.25, dir.y));

	float sun_dot = dot(dir, sun_dir);
	// Sunrise and sunset colour the sky around the sun.
	vec3 glow = mix(vec3(1.0, 0.62, 0.32), vec3(1.0, 0.45, 0.25), 0.5);
	col += glow * pow(max(sun_dot, 0.0), 5.0) * warmth * 0.9 * (1.0 - night);
	col = mix(col, col * vec3(1.15, 0.85, 0.75), warmth * (1.0 - up) * 0.5);
	// The sun: a bright disc with a soft halo, only when it is above the horizon.
	float sun_visible = smoothstep(-0.05, 0.08, sun_dir.y);
	col += vec3(1.0, 0.93, 0.78) * smoothstep(0.99935, 0.99985, sun_dot) * 4.0 * sun_visible;
	col += vec3(1.0, 0.85, 0.6) * pow(max(sun_dot, 0.0), 40.0) * 0.55 * sun_visible;

	// The moon and the stars.
	float moon_dot = dot(dir, moon_dir);
	float moon_visible = smoothstep(-0.05, 0.1, moon_dir.y) * night;
	float disc = smoothstep(0.99955, 0.9998, moon_dot);
	vec3 moon_col = mix(vec3(0.72, 0.78, 0.9), vec3(0.95, 0.96, 1.0), disc);
	col += moon_col * disc * 2.2 * moon_visible;
	col += vec3(0.5, 0.6, 0.9) * pow(max(moon_dot, 0.0), 60.0) * 0.35 * moon_visible;
	if (dir.y > -0.02) {
		vec3 cell_pos = dir * 150.0;
		vec3 cell = floor(cell_pos);
		float r = hash13(cell);
		float star = step(0.9935, r) * smoothstep(0.42, 0.0, length(fract(cell_pos) - 0.5));
		float twinkle = 0.65 + 0.35 * sin(cloud_time * 3.0 + r * 200.0);
		vec3 star_col = mix(vec3(0.8, 0.85, 1.0), vec3(1.0, 0.9, 0.75), hash13(cell + 7.0));
		col += star_col * star * twinkle * night * night * smoothstep(-0.02, 0.15, dir.y) * 1.6;
	}

	// Clouds on a high plane: lit white by day, dark blue at night, rosy at sunrise and sunset.
	if (dir.y > 0.01) {
		vec2 plane = dir.xz / (dir.y + 0.12) * 0.7 + vec2(cloud_time * 0.012, cloud_time * 0.004);
		float n = fbm(plane * 1.4);
		float density = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.28, n);
		float shade = fbm(plane * 1.4 + sun_dir.xz * 0.35);
		vec3 lit = mix(vec3(0.74, 0.77, 0.83), vec3(1.0, 0.99, 0.97), clamp(1.6 - shade * 1.5, 0.0, 1.0));
		vec3 cloud_col = mix(lit, vec3(0.04, 0.05, 0.10), night);
		cloud_col = mix(cloud_col, vec3(1.0, 0.62, 0.45), warmth * 0.55 * (1.0 - night));
		col = mix(col, cloud_col, density * smoothstep(0.01, 0.22, dir.y) * 0.95);
	}
	COLOR = col * tint;
}
"""

var sky: Sky = null
var material: ShaderMaterial = null


func _init() -> void:
	var shader := Shader.new()
	shader.code = CODE
	material = ShaderMaterial.new()
	material.shader = shader
	sky = Sky.new()
	sky.sky_material = material
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_32


## `elevation` is the sun's height, -1 (midnight) .. 1 (noon). `azimuth_dir` is the horizontal direction the sun stands in
## (unit, xz). `night` is 0 (day) .. 1 (night); `cover` is the share of the sky the clouds take (0..1).
func update(elevation: float, azimuth_dir: Vector2, night: float, cover: float, time: float, tint: Color) -> void:
	var altitude: float = asin(clampf(elevation, -1.0, 1.0)) * 0.92
	var horizontal: float = cos(altitude)
	var sun_direction := Vector3(azimuth_dir.x * horizontal, sin(altitude), azimuth_dir.y * horizontal).normalized()
	# The moon keeps to the far side of the sky, a little off the sun's line so it does not stand dead opposite.
	var moon_direction := Vector3(-sun_direction.x * 0.9 + 0.25, -sun_direction.y, -sun_direction.z * 0.9).normalized()
	# Warm light only while the sun is low.
	var warm: float = clampf(1.0 - absf(elevation) / 0.32, 0.0, 1.0)
	material.set_shader_parameter("sun_dir", sun_direction)
	material.set_shader_parameter("moon_dir", moon_direction)
	material.set_shader_parameter("night", night)
	material.set_shader_parameter("warmth", warm)
	material.set_shader_parameter("cloud_cover", cover)
	material.set_shader_parameter("cloud_time", time)
	material.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
