class_name TerrainRenderer
extends Node3D

## Continuous terrain for the 3D view. The logical grid only feeds a small mask
## texture (water, trodden yards, rubble); the picture itself is a smooth mesh
## whose shoreline, beach, lake depth and ground blending are all computed in
## shaders from that blurred, noise-warped mask. No tile edges are drawn.

const SUBDIVISIONS: int = 2
const WATER_LEVEL: float = -0.14
## Relief: rocky hills are gentle swells, mountains real massifs. The grid stays
## flat for gameplay; this is only how high the ground is drawn.
## Metres a hill swells and a mountain stands above the plain (hills roll between 40% and 130% of this).
const HILL_HEIGHT: float = 1.1
const MOUNTAIN_HEIGHT: float = 8.0
const MASK_SCALE: int = 4
## Height of the biggest mound on open ground (3D units).
const BUMP_HEIGHT: float = 0.16
static var _bump_noise: FastNoiseLite = null
const DETAIL_TEXTURE: String = "res://assets/terrain3d/ground_detail.png"

const SHORE_GLSL: String = """
uniform sampler2D shore_mask : filter_linear, repeat_disable;
uniform sampler2D relief_map : filter_linear, repeat_disable;
uniform float relief_scale = 4.5;
uniform vec2 map_size = vec2(256.0, 256.0);
float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}
// Water amount at a world position: blurred mask plus a noise warp that makes
// every coastline irregular. Above 0.5 is water.
float shore_w(vec2 p) {
	float m = textureLod(shore_mask, p / map_size, 0.0).r;
	float warp = (vnoise(p * 0.45) - 0.5) * 0.34 + (vnoise(p * 1.3) - 0.5) * 0.16 + (vnoise(p * 3.1) - 0.5) * 0.05;
	return m + warp * smoothstep(0.0, 0.18, m) * (1.0 - smoothstep(0.85, 1.0, m));
}
float relief_at(vec2 p) {
	return textureLod(relief_map, p / map_size, 0.0).r;
}
float ground_h(vec2 p) {
	float r = relief_at(p);
	// Crags: noise roughens only the high ground, so open land stays smooth.
	float crag = (vnoise(p * 0.8) - 0.5) * 1.1 * smoothstep(0.35, 0.8, r) + (vnoise(p * 2.3) - 0.5) * 0.3 * smoothstep(0.35, 0.8, r);
	return r * relief_scale + crag - 0.62 * smoothstep(0.36, 0.64, shore_w(p));
}
"""

const GROUND_SHADER: String = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform float strength = 1.0;
uniform float snow = 0.0;
uniform float rain_wet = 0.0;
uniform float near_size = 3.0;
uniform float far_size = 19.0;
uniform sampler2D grass_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_r : filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_r : filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_r : filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_a : filter_linear_mipmap, repeat_enable;
uniform float material_bump = 1.0;
uniform float material_colour = 0.75;
// Height detail: steep parallax mapping with each layer's height map (alpha of its normal map), so
// rock and dirt show relief when seen at an angle. 0 = off.
uniform float height_detail = 0.0;
// Each map has its own rock: grey granite, red sandstone, brown shale or pale limestone.
uniform vec3 rock_tint = vec3(1.0);
uniform float snow_line = 0.6;
vec2 parallax_pos(sampler2D tex, vec2 p, float tile, vec2 dir, float depth_units) {
	const int N = 6;
	float layer_step = 1.0 / float(N);
	vec2 move = dir * depth_units / float(N);
	float cur = 0.0;
	vec2 q = p;
	float h = textureLod(tex, q / tile, 0.5).a;
	for (int i = 0; i < N; i++) {
		if (cur >= 1.0 - h) {
			break;
		}
		q -= move;
		cur += layer_step;
		h = textureLod(tex, q / tile, 0.5).a;
	}
	return q;
}
""" + SHORE_GLSL + """
varying vec3 world_pos;
varying float steep;
varying vec3 wnormal;
void vertex() {
	vec2 p = VERTEX.xz;
	float h = ground_h(p);
	float e = 0.5;
	float hx = ground_h(p + vec2(e, 0.0)) - ground_h(p - vec2(e, 0.0));
	float hz = ground_h(p + vec2(0.0, e)) - ground_h(p - vec2(0.0, e));
	VERTEX.y = h;
	NORMAL = normalize(vec3(-hx / (2.0 * e), 1.0, -hz / (2.0 * e)));
	steep = 1.0 - NORMAL.y;
	wnormal = NORMAL;
	world_pos = vec3(p.x, h, p.y);
}
void fragment() {
	// Mirror pass for the water: the reflection camera sits below the water plane, so everything below
	// it (the lake bed) is left out.
	if (INV_VIEW_MATRIX[3].y < -0.2 && world_pos.y < -0.14) {
		discard;
	}
	vec2 p = world_pos.xz;
	vec4 m = textureLod(shore_mask, p / map_size, 0.0);
	float w = shore_w(p);
	float depth = -0.14 - (-0.62 * smoothstep(0.36, 0.64, w));
	vec3 far_tex = texture(detail, p / far_size).rgb;
	vec3 near_tex = texture(detail, p / near_size + vec2(0.37, 0.11)).rgb;
	vec3 grain = clamp(mix(far_tex, near_tex, 0.5) * 2.0, 0.45, 1.55);
	vec3 col = COLOR.rgb * mix(vec3(1.0), grain, strength);
	float high = relief_at(p);
	// Soil variation: broad patches of lush, parched and bare ground so open
	// land never reads as one flat tint. Kept subtle and low-frequency.
	float lush = vnoise(p * 0.07 + vec2(11.0, 4.0)) * 0.6 + vnoise(p * 0.19) * 0.4;
	float parched = smoothstep(0.52, 0.8, vnoise(p * 0.11 + vec2(3.0, 17.0)));
	float bare = smoothstep(0.66, 0.82, vnoise(p * 0.33 + vec2(7.0, 2.0)) * 0.7 + vnoise(p * 1.4) * 0.3);
	col *= mix(vec3(0.86, 0.95, 0.84), vec3(1.08, 1.06, 0.92), lush);
	col = mix(col, col * vec3(1.22, 1.08, 0.7) + vec3(0.04, 0.02, 0.0), parched * 0.45);
	vec3 soil = vec3(0.47, 0.36, 0.24) * (0.8 + 0.3 * vnoise(p * 6.0) + 0.15 * vnoise(p * 21.0));
	float soil_amount = bare * 0.4 * (1.0 - smoothstep(0.1, 0.3, shore_w(p)));
	// Beach: warm sand with fine grain and scattered pebbles, fading into grass.
	float sand_mix = smoothstep(0.07, 0.2, w);
	vec3 sand = vec3(0.90, 0.76, 0.52) * (0.9 + 0.18 * vnoise(p * 7.0) + 0.08 * vnoise(p * 23.0));
	float pebble = smoothstep(0.8, 0.84, vnoise(p * 15.0)) * 0.45;
	sand = mix(sand, vec3(0.55, 0.5, 0.45), pebble);
	sand *= mix(1.0, 0.78, smoothstep(0.3, 0.5, w));
	col = mix(col, soil, soil_amount);
	col = mix(col, sand, sand_mix);
	// Wet sand: a darker, glossier band just above the waterline.
	float wet = smoothstep(0.17, 0.36, w) * (1.0 - smoothstep(0.36, 0.5, w));
	col *= 1.0 - 0.28 * wet;
	// Trodden yards and quarry rubble.
	float yard = clamp(m.g, 0.0, 1.0) * (0.75 + 0.25 * vnoise(p * 4.0));
	col = mix(col, vec3(0.55, 0.43, 0.29) * (0.85 + 0.25 * vnoise(p * 9.0)), yard * 0.85);
	float rubble = clamp(m.b, 0.0, 1.0) * (0.6 + 0.4 * vnoise(p * 6.0));
	col = mix(col, vec3(0.44, 0.40, 0.35) * (0.8 + 0.4 * vnoise(p * 11.0)), rubble * 0.9);
	// Forest floor: darker, mossy ground with leaf litter under the canopy.
	float canopy = clamp(m.a, 0.0, 1.0) * (0.7 + 0.3 * vnoise(p * 2.5));
	vec3 floor_col = col * vec3(0.58, 0.7, 0.5) + vec3(0.05, 0.035, 0.015) * vnoise(p * 13.0);
	col = mix(col, floor_col, canopy * 0.8 * (1.0 - sand_mix));
	// Lake bed: sand sinking into blue-green silt.
	vec3 bed = mix(sand * 0.85, vec3(0.10, 0.30, 0.38), smoothstep(0.0, 0.55, depth));
	col = mix(col, bed, smoothstep(0.0, 0.04, depth));
	// Winter: patchy snow on dry land, thinner under the trees and on yards.
	float snow_cover = snow * smoothstep(0.02, -0.03, depth) * (1.0 - sand_mix * 0.85);
	snow_cover *= clamp(1.0 - canopy * 0.55 - yard * 0.5 - rubble * 0.4, 0.0, 1.0);
	snow_cover *= 0.45 + 0.75 * vnoise(p * 2.2) + 0.25 * vnoise(p * 9.0);
	col = mix(col, vec3(0.88, 0.92, 0.97) * (0.94 + 0.08 * vnoise(p * 17.0)), clamp(snow_cover, 0.0, 0.8));
	// Bare rock on the high ground, thin snow on the very top in winter.
	float rock_mix = smoothstep(0.3, 0.7, high);
	vec3 rock = vec3(0.47, 0.45, 0.42) * rock_tint * (0.8 + 0.35 * vnoise(p * 3.0) + 0.2 * vnoise(p * 11.0));
	col = mix(col, rock, rock_mix * 0.7);
	col = mix(col, vec3(0.9, 0.93, 0.97), snow * smoothstep(snow_line, snow_line + 0.25, high) * 0.8);
	// Cliffs: steep slopes show layered bare rock whatever their height.
	float cliff = smoothstep(0.1, 0.28, steep);
	vec3 strata = vec3(0.5, 0.47, 0.43) * rock_tint * (0.78 + 0.3 * vnoise(vec2(p.x * 0.9 + p.y * 0.7, world_pos.y * 7.0)) + 0.2 * vnoise(p * 5.0));
	col = mix(col, strata, cliff * 0.8 * (1.0 - sand_mix));
	// Erosion: ridged noise stretched down the slope cuts gullies into steep ground; the gully floors
	// are darker, washed-out soil. Only slopes show it, so flat fields stay clean.
	vec2 down = normalize(wnormal.xz + vec2(0.0001));
	float along = dot(p, down);
	float across = dot(p, vec2(-down.y, down.x));
	float rills = 1.0 - abs(vnoise(vec2(across * 2.6, along * 0.3)) * 2.0 - 1.0);
	rills = pow(rills, 3.0) * smoothstep(0.05, 0.2, steep) * (1.0 - sand_mix) * (1.0 - smoothstep(0.0, 0.04, depth));
	col = mix(col, col * vec3(0.6, 0.53, 0.47), rills * 0.5);
	// Rain: damp ground is darker, and shallow puddles collect in the low open spots.
	float damp = rain_wet * (1.0 - clamp(snow_cover, 0.0, 1.0)) * (1.0 - cliff * 0.5);
	float puddle_n = vnoise(p * 0.55 + vec2(5.0, 9.0)) * 0.6 + vnoise(p * 1.6) * 0.4;
	float puddle = damp * smoothstep(0.55, 0.62, puddle_n) * (1.0 - smoothstep(0.12, 0.3, high)) * (1.0 - canopy * 0.6) * (1.0 - sand_mix);
	col *= 1.0 - 0.24 * damp;
	col = mix(col, col * 0.5 + vec3(0.03, 0.05, 0.07), puddle);
	// Drifting cloud shadows.
	float cloud = vnoise(p * 0.05 + vec2(TIME * 0.35, TIME * 0.12)) * 0.65 + vnoise(p * 0.11 - vec2(TIME * 0.2, 0.0)) * 0.35;
	col *= 1.0 - 0.16 * smoothstep(0.5, 0.75, cloud);
	// Ground material layers. Weights follow what the ground shows (cliffs and rubble rock, yards and sand
	// dirt, the rest grass). Each layer has a tileable colour map (with ambient occlusion) and normal map,
	// tiled at two scales to hide the repetition. Colour is multiplied in around 1.0 so the tint above stays.
	float near_fade = 1.0 - smoothstep(55.0, 150.0, length(VERTEX));
	float w_rock = clamp(max(cliff * 0.85, rock_mix * 0.7) + rubble * 0.8, 0.0, 1.0);
	float w_dirt = clamp(soil_amount * 1.6 + yard * 0.85 + sand_mix * 0.7, 0.0, 1.0) * (1.0 - w_rock);
	float w_grass = clamp(1.0 - w_rock - w_dirt, 0.0, 1.0);
	float soft = (1.0 - smoothstep(0.0, 0.04, depth)) * (1.0 - 0.6 * clamp(snow_cover, 0.0, 1.0));
	// Parallax: where a layer matters and the ground is close, shift where its maps are read.
	vec2 pg = p;
	vec2 pr = p;
	vec2 pd = p;
	float par_k = height_detail * near_fade * soft;
	if (par_k > 0.05) {
		vec3 vw = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
		vec2 dir = vw.xz / max(vw.y, 0.25);
		if (w_grass > 0.1) {
			pg = mix(p, parallax_pos(grass_n, p, 2.6, dir, 0.10), par_k);
		}
		if (w_rock > 0.1) {
			pr = mix(p, parallax_pos(rock_n, p, 3.4, dir, 0.4), par_k);
		}
		if (w_dirt > 0.1) {
			pd = mix(p, parallax_pos(dirt_n, p, 2.2, dir, 0.16), par_k);
		}
	}
	vec4 ca = texture(grass_a, pg / 3.1) * 0.6 + texture(grass_a, p / 11.0 + vec2(0.2, 0.6)) * 0.4;
	vec4 cr = texture(rock_a, pr / 4.0) * 0.6 + texture(rock_a, p / 14.0 + vec2(0.4, 0.1)) * 0.4;
	vec4 cd = texture(dirt_a, pd / 2.6) * 0.6 + texture(dirt_a, p / 9.0 + vec2(0.7, 0.3)) * 0.4;
	vec4 layer_c = ca * w_grass + cr * w_rock + cd * w_dirt;
	col *= mix(vec3(1.0), clamp(layer_c.rgb * 2.0, 0.4, 1.6), material_colour * soft);
	col *= mix(1.0, layer_c.a, 0.7 * soft * near_fade);
	ALBEDO = col;
	float bump_k = material_bump * near_fade * soft;
	float layer_rough = 0.0;
	if (bump_k > 0.01) {
		vec2 g1 = texture(grass_n, pg / 2.6).xy * 2.0 - 1.0;
		vec2 g2 = texture(grass_n, p / 9.0 + vec2(0.3, 0.7)).xy * 2.0 - 1.0;
		vec2 r1 = texture(rock_n, pr / 3.4).xy * 2.0 - 1.0;
		vec2 r2 = texture(rock_n, p / 13.0 + vec2(0.5, 0.2)).xy * 2.0 - 1.0;
		vec2 d1 = texture(dirt_n, pd / 2.2).xy * 2.0 - 1.0;
		vec2 d2 = texture(dirt_n, p / 8.0 + vec2(0.1, 0.9)).xy * 2.0 - 1.0;
		vec2 ng = (g1 + g2 * 0.7) * 0.45;
		vec2 nr = (r1 + r2 * 0.7) * 0.8;
		vec2 nd = (d1 + d2 * 0.7) * 0.5 * (1.0 - 0.4 * sand_mix);
		vec2 nm = ng * w_grass + nr * w_rock + nd * w_dirt;
		layer_rough = length(nm);
		// Authored roughness maps nudge it further: rock and dry soil are rougher than damp grass.
		float rm = texture(grass_r, pg / 2.6).r * w_grass + texture(rock_r, pr / 3.4).r * w_rock + texture(dirt_r, pd / 2.2).r * w_dirt;
		layer_rough = mix(layer_rough, (rm - 0.35) * 1.4 + 0.35, 0.5);
		vec3 nw = normalize(wnormal + vec3(nm.x, 0.0, nm.y) * bump_k);
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	}
	ROUGHNESS = mix(mix(0.95, 0.45, wet * (1.0 - snow_cover)), 0.08, puddle);
	ROUGHNESS = mix(ROUGHNESS, ROUGHNESS * 0.7, damp);
	ROUGHNESS = clamp(ROUGHNESS + (layer_rough - 0.35) * 0.12 * (1.0 - puddle), 0.05, 1.0);
	SPECULAR = 0.05 + 0.2 * wet + 0.5 * puddle;
}
"""

const WATER_SHADER: String = """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform vec4 shallow : source_color = vec4(0.22, 0.76, 0.80, 1.0);
uniform vec4 deep : source_color = vec4(0.03, 0.30, 0.62, 1.0);
uniform float rain_wet = 0.0;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
// Planar mirror: the scene as seen by a camera reflected in the water plane (see World3DView); 0 = off.
uniform sampler2D reflect_tex : filter_linear, repeat_disable;
uniform float planar = 0.0;
""" + SHORE_GLSL + """
varying vec3 world_pos;
float waves(vec2 p, float t, out vec2 slope) {
	vec2 d1 = vec2(1.0, 0.3);
	vec2 d2 = vec2(-0.4, 1.0);
	vec2 d3 = vec2(0.8, -0.9);
	float a1 = dot(p, d1);
	float a2 = dot(p, d2);
	float a3 = dot(p, d3);
	float h = 0.5 * sin(a1 * 1.3 + t * 1.2) + 0.3 * sin(a2 * 2.1 + t * 1.7) + 0.2 * sin(a3 * 3.4 + t * 2.3);
	slope = 0.65 * cos(a1 * 1.3 + t * 1.2) * d1 + 0.63 * cos(a2 * 2.1 + t * 1.7) * d2 + 0.68 * cos(a3 * 3.4 + t * 2.3) * d3;
	return h;
}
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 sl;
	VERTEX.y += waves(world_pos.xz, TIME, sl) * 0.04;
}
void fragment() {
	if (INV_VIEW_MATRIX[3].y < -0.2) {
		discard;  // seen from the mirror camera: the water itself is not part of its own reflection
	}
	vec2 p = world_pos.xz;
	float w = shore_w(p);
	float depth = -0.14 - (-0.62 * smoothstep(0.36, 0.64, w));
	// Distance from the camera: fine detail fades out so far water does not shimmer into stripes.
	float view_dist = length((VIEW_MATRIX * vec4(world_pos, 1.0)).xyz);
	float detail = 1.0 - smoothstep(18.0, 75.0, view_dist);
	// Domain warp: the straight wave fronts bend, which removes the regular banding of plain sines.
	vec2 pw = p + (vec2(vnoise(p * 0.17 + vec2(3.7, 1.3)), vnoise(p * 0.17 + vec2(11.3, 6.1))) - 0.5) * 5.0;
	vec2 slope;
	float h = waves(pw, TIME, slope);
	slope *= mix(0.55, 1.0, detail);
	// Flow map: a slowly turning current (noise direction field) carries a fine ripple layer; two
	// phase-shifted copies cross-fade so the drift never visibly loops.
	vec2 current = (vec2(vnoise(p * 0.05 + vec2(3.0, 1.0)), vnoise(p * 0.05 + vec2(9.0, 5.0))) - 0.5) * 0.9;
	float phase_a = fract(TIME * 0.12);
	float phase_b = fract(TIME * 0.12 + 0.5);
	vec2 ripple_a;
	vec2 ripple_b;
	waves(pw * 2.3 - current * phase_a * 6.0, TIME * 0.7, ripple_a);
	waves(pw * 2.3 - current * phase_b * 6.0, TIME * 0.7, ripple_b);
	slope += mix(ripple_a, ripple_b, abs(phase_a * 2.0 - 1.0)) * 0.45 * detail;
	vec3 n = normalize(vec3(-slope.x * 0.2, 1.0, -slope.y * 0.2));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float t = smoothstep(0.0, 0.5, depth);
	vec3 col = mix(shallow.rgb, deep.rgb, t);
	// Refraction: the bed seen through the surface is shifted by the ripples and tinted by depth.
	vec2 refracted_uv = clamp(SCREEN_UV + NORMAL.xy * 0.035 * smoothstep(0.0, 0.3, depth), vec2(0.001), vec2(0.999));
	vec3 bed_seen = textureLod(screen_tex, refracted_uv, 0.0).rgb * mix(vec3(0.85, 1.0, 1.0), deep.rgb * 1.6, t);
	float blotch = vnoise(p * 0.16 + vec2(TIME * 0.015, 0.0)) * 0.6 + vnoise(p * 0.5) * 0.4;
	col *= 0.78 + 0.45 * blotch;
	col += vec3(0.05, 0.08, 0.09) * (0.5 + 0.5 * h);
	float lap = 0.5 + 0.5 * sin(TIME * 1.3 + p.x * 0.7 + p.y * 0.5);
	float rim = 1.0 - smoothstep(0.0, 0.05 + 0.04 * lap, depth);
	float ring = exp(-pow((depth - (0.09 + 0.06 * lap)) / 0.028, 2.0));
	float glint_mask = smoothstep(0.45, 0.8, vnoise(p * 1.3 + vec2(TIME * 0.05, 4.0)));
	float sparkle = smoothstep(0.84, 1.0, sin(pw.x * 11.0 + TIME * 2.3 + 3.0 * vnoise(p * 2.0)) * sin(pw.y * 9.0 - TIME * 1.9 + 3.0 * vnoise(p * 2.0 + 8.0))) * glint_mask * detail;
	// Foam: a broken, drifting line along the shore instead of a solid stripe.
	float breakup = smoothstep(0.3, 0.7, vnoise(p * 5.0 + vec2(TIME * 0.4, -TIME * 0.25)) * 0.65 + vnoise(p * 13.0 - vec2(TIME * 0.3, 0.0)) * 0.35);
	float foam = clamp(rim * (0.35 + 0.65 * breakup) + ring * 0.5 * breakup, 0.0, 1.0);
	// Light caustics on the shallow bed.
	float caustic = pow(1.0 - abs(sin(pw.x * 3.1 + TIME * 0.8 + 2.0 * vnoise(p * 1.7)) * sin(pw.y * 2.7 - TIME * 0.7 + 2.0 * vnoise(p * 1.9 + 5.0))), 6.0);
	col += vec3(0.16, 0.2, 0.14) * caustic * (1.0 - smoothstep(0.0, 0.3, depth)) * detail;
	// Deep water darkens and cools with depth; a faint green-blue scatter keeps shallows lively.
	col = mix(col, col * vec3(0.55, 0.72, 0.85), smoothstep(0.15, 0.6, depth) * 0.6);
	col += vec3(0.0, 0.035, 0.03) * (1.0 - t) * (0.5 + 0.5 * h);
	// Sky reflection grows towards grazing angles.
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	col = mix(col, vec3(0.62, 0.78, 0.92), fres * 0.45);
	if (planar > 0.0 && depth > 0.03) {
		// The mirror image is the screen flipped upside down, rippled by the water's normal.
		vec2 ruv = clamp(vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + NORMAL.xy * 0.025, vec2(0.002), vec2(0.998));
		// A soft 9-tap blur (wider with the ripples) so reflections read as shimmering colour, not hard blocks.
		float blur = 0.006 + 0.012 * (1.0 - detail);
		vec3 mirrored = textureLod(reflect_tex, ruv, 0.0).rgb * 0.28;
		for (int k = 0; k < 8; k++) {
			float a = float(k) * 0.7853982;
			mirrored += textureLod(reflect_tex, clamp(ruv + vec2(cos(a), sin(a)) * blur, vec2(0.002), vec2(0.998)), 0.0).rgb * 0.09;
		}
		float mirror_k = planar * (0.2 + 0.55 * fres) * smoothstep(0.03, 0.2, depth);
		col = mix(col, mirrored, clamp(mirror_k, 0.0, 0.6));
	}
	col = mix(col, vec3(0.96, 0.99, 1.0), foam);
	col += vec3(sparkle * 0.12 * t);
	// Rain: drops landing on the surface leave small expanding rings; the water goes greyer.
	if (rain_wet > 0.0) {
		float ripples = 0.0;
		for (int layer = 0; layer < 2; layer++) {
			float scale = layer == 0 ? 2.6 : 4.1;
			vec2 q = p * scale + vec2(float(layer) * 17.0, float(layer) * 9.0);
			vec2 id = floor(q);
			vec2 f = fract(q) - 0.5;
			float born = hash21(id + float(layer));
			float age = fract(TIME * (0.55 + 0.3 * born) + born * 7.0);
			vec2 centre = (vec2(hash21(id + 3.1), hash21(id + 7.7)) - 0.5) * 0.5;
			float d = length(f - centre);
			float ring_r = age * 0.42;
			ripples += exp(-pow((d - ring_r) / 0.03, 2.0)) * (1.0 - age) * step(hash21(id + 11.0), rain_wet);
		}
		col = mix(col, col * 0.85 + vec3(0.05, 0.06, 0.07), rain_wet * 0.5);
		col += vec3(0.55, 0.62, 0.68) * ripples * 0.5;
	}
	float opacity = mix(0.5, 0.94, smoothstep(0.0, 0.45, depth));
	col = mix(bed_seen, col, clamp(opacity + foam * 0.5, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = smoothstep(0.0, 0.05, depth);
	ROUGHNESS = 0.06;
	METALLIC = 0.1;
	SPECULAR = 0.95;
}
"""

var _grid_size: Vector2i = Vector2i.ZERO
var _cell: float = 2.0
var _ground: MeshInstance3D = null
var _water: MeshInstance3D = null
var _rims: Array[MeshInstance3D] = []
var _ground_material: ShaderMaterial = null
var _water_material: ShaderMaterial = null
var _reflections: bool = false
var _water_layer: PackedFloat32Array = PackedFloat32Array()
var _water_key: int = 0
var _mirror_texture: Texture2D = null
var _height_detail: bool = false
var _mask_texture: ImageTexture = null
var _relief_texture: ImageTexture = null
var _relief: PackedFloat32Array = PackedFloat32Array()
var _relief_size: Vector2i = Vector2i.ZERO
static var _ground_shader: Shader = null
static var _water_shader: Shader = null


## `base_colors`: one colour per grid corner ((w+1)*(h+1)), interpolated over the mesh.
func build(grid_size: Vector2i, cell_units: float, base_colors: Array[Color]) -> void:
	_grid_size = grid_size
	_cell = cell_units
	_materials()
	_build_ground(base_colors)
	_build_water()
	_build_rim()


func _materials() -> void:
	if _ground_shader == null:
		_ground_shader = Shader.new()
		_ground_shader.code = GROUND_SHADER
		_water_shader = Shader.new()
		_water_shader.code = WATER_SHADER
	if _ground_material == null:
		_ground_material = ShaderMaterial.new()
		_ground_material.shader = _ground_shader
		var texture: Texture2D = load(DETAIL_TEXTURE) as Texture2D if ResourceLoader.exists(DETAIL_TEXTURE) else null
		if texture != null:
			_ground_material.set_shader_parameter("detail", texture)
		else:
			_ground_material.set_shader_parameter("strength", 0.0)
		for layer: String in TerrainMaterials.LAYERS.keys():
			_ground_material.set_shader_parameter(layer + "_n", TerrainMaterials.normal_map(layer))
			_ground_material.set_shader_parameter(layer + "_a", TerrainMaterials.albedo_map(layer))
			_ground_material.set_shader_parameter(layer + "_r", TerrainMaterials.roughness_map(layer))
		_ground_material.set_shader_parameter("height_detail", 1.0 if _height_detail else 0.0)
		_water_material = ShaderMaterial.new()
		_water_material.shader = _water_shader
		_water_material.set_shader_parameter("planar", 1.0 if _reflections and _mirror_texture != null else 0.0)
		if _mirror_texture != null:
			_water_material.set_shader_parameter("reflect_tex", _mirror_texture)
	var map_size := Vector2(float(_grid_size.x), float(_grid_size.y)) * _cell
	_ground_material.set_shader_parameter("map_size", map_size)
	_water_material.set_shader_parameter("map_size", map_size)
	_ground_material.set_shader_parameter("relief_scale", MOUNTAIN_HEIGHT)
	_water_material.set_shader_parameter("relief_scale", MOUNTAIN_HEIGHT)
	if _mask_texture != null:
		_ground_material.set_shader_parameter("shore_mask", _mask_texture)
		_water_material.set_shader_parameter("shore_mask", _mask_texture)
	if _relief_texture != null:
		_ground_material.set_shader_parameter("relief_map", _relief_texture)
		_water_material.set_shader_parameter("relief_map", _relief_texture)


## Builds the height map from the terrain: hills and mountains rise, everything
## else stays at zero. Blurred and smoothly upscaled so slopes are gentle.
func update_relief(terrain: PackedByteArray, hills_value: int, mountain_value: int, water_value: int = -1, seed_value: int = 0) -> void:
	var w: int = _grid_size.x
	var h: int = _grid_size.y
	if w <= 0 or terrain.size() < w * h:
		return
	var heights := PackedFloat32Array()
	heights.resize(w * h)
	var hill_level: float = HILL_HEIGHT / MOUNTAIN_HEIGHT
	for i: int in range(w * h):
		var kind: int = int(terrain[i])
		heights[i] = 1.0 if kind == mountain_value else (hill_level if kind == hills_value else 0.0)
	# Fractal noise gives the land its character: hills roll (low swells and tall knolls), mountains
	# form ridges with sharp crests and notched saddles. The same seed always gives the same land.
	var rolling := FastNoiseLite.new()
	rolling.seed = seed_value * 31 + 7
	rolling.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	rolling.frequency = 0.07
	rolling.fractal_type = FastNoiseLite.FRACTAL_FBM
	rolling.fractal_octaves = 4
	var ridges := FastNoiseLite.new()
	ridges.seed = seed_value * 17 + 3
	ridges.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ridges.frequency = 0.09
	ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridges.fractal_octaves = 3
	for y: int in range(h):
		for x: int in range(w):
			var j: int = y * w + x
			var kind_here: int = int(terrain[j])
			if kind_here == hills_value:
				var swell: float = rolling.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
				heights[j] *= 0.4 + 0.9 * swell
			elif kind_here == mountain_value:
				var crest: float = ridges.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
				var rise: float = rolling.get_noise_2d(float(x) + 91.0, float(y) - 37.0) * 0.5 + 0.5
				heights[j] = clampf(0.62 + 0.38 * crest * (0.6 + 0.4 * rise), 0.5, 1.0)
	if _ground_material != null:
		var look: Dictionary = rock_look(seed_value)
		var tint: Color = look["tint"]
		_ground_material.set_shader_parameter("rock_tint", Vector3(tint.r, tint.g, tint.b))
		_ground_material.set_shader_parameter("snow_line", float(look["snow_line"]))
	heights = _erode(heights, w, h, 6, 0.12)
	heights = _rain_erode(heights, w, h, seed_value, terrain, mountain_value, hills_value)
	for _pass: int in range(3):
		heights = _blur(heights, w, h)
	# Blurring thins narrow ridges; lift them back so ranges still read as peaks.
	for i: int in range(w * h):
		if int(terrain[i]) == mountain_value:
			heights[i] = maxf(heights[i], 0.55)
	var image: Image = Image.create_from_data(w, h, false, Image.FORMAT_RF, heights.to_byte_array())
	image.resize(w * MASK_SCALE, h * MASK_SCALE, Image.INTERPOLATE_CUBIC)
	_relief_size = Vector2i(image.get_width(), image.get_height())
	_relief = image.get_data().to_float32_array()
	_add_ground_bumps(terrain, w, h, water_value)
	var bytes := PackedByteArray()
	bytes.resize(_relief.size())
	for i: int in range(_relief.size()):
		_relief[i] = clampf(_relief[i], 0.0, 1.0)
		bytes[i] = int(_relief[i] * 255.0)
	var texture_image: Image = Image.create_from_data(_relief_size.x, _relief_size.y, false, Image.FORMAT_R8, bytes)
	if _relief_texture == null:
		_relief_texture = ImageTexture.create_from_image(texture_image)
	else:
		_relief_texture.update(texture_image)
	if _ground_material != null:
		_ground_material.set_shader_parameter("relief_map", _relief_texture)
		_water_material.set_shader_parameter("relief_map", _relief_texture)


## Real mesh displacement on open ground: low rounded mounds, rising from the flat level, baked into the
## relief texture so the vertex shader and `height_at` read the very same heights (units and buildings
## stand on them). Fades to nothing towards water, so shores and the lake bed are untouched.
func _add_ground_bumps(terrain: PackedByteArray, w: int, h: int, water_value: int) -> void:
	if water_value < 0 or BUMP_HEIGHT <= 0.0:
		return
	var land := PackedFloat32Array()
	land.resize(w * h)
	for i: int in range(w * h):
		land[i] = 0.0 if int(terrain[i]) == water_value else 1.0
	for _pass: int in range(2):
		land = _blur(land, w, h)
	var land_image: Image = Image.create_from_data(w, h, false, Image.FORMAT_RF, land.to_byte_array())
	land_image.resize(_relief_size.x, _relief_size.y, Image.INTERPOLATE_BILINEAR)
	var land_full: PackedFloat32Array = land_image.get_data().to_float32_array()
	var texel: float = float(_grid_size.x) * _cell / float(_relief_size.x)
	for z: int in range(_relief_size.y):
		for x: int in range(_relief_size.x):
			var i: int = z * _relief_size.x + x
			var near_land: float = smoothstep(0.75, 0.97, land_full[i])
			if near_land <= 0.0:
				continue
			var bump: float = ground_bump((float(x) + 0.5) * texel, (float(z) + 0.5) * texel)
			_relief[i] += bump * near_land * BUMP_HEIGHT / MOUNTAIN_HEIGHT


## Thermal erosion: wherever a cell stands more than `talus` above a neighbour, part of the excess slides
## down to it. Crests wear down and gather as scree at their feet, so ridges get believable flanks.
## Deterministic (fixed scan order, no randomness).
## The look of a map's rock and the height of its snow line, from its seed: {"tint": Color, "snow_line": float}.
static func rock_look(seed_value: int) -> Dictionary:
	var palette: Array[Color] = [Color(1.0, 1.0, 1.0), Color(1.28, 0.9, 0.74), Color(0.92, 0.84, 0.76), Color(1.12, 1.1, 1.02)]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 131 + 5
	return {"tint": palette[rng.randi() % palette.size()], "snow_line": rng.randf_range(0.5, 0.72)}


static func _erode(source: PackedFloat32Array, w: int, h: int, iterations: int, talus: float) -> PackedFloat32Array:
	var heights: PackedFloat32Array = source.duplicate()
	for _i: int in range(iterations):
		for y: int in range(h):
			for x: int in range(w):
				var here: int = y * w + x
				for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
					var nx: int = x + step.x
					var ny: int = y + step.y
					if nx < 0 or ny < 0 or nx >= w or ny >= h:
						continue
					var other: int = ny * w + nx
					var drop: float = heights[here] - heights[other]
					if drop > talus:
						var moved: float = (drop - talus) * 0.25
						heights[here] -= moved
						heights[other] += moved
	return heights


## Hydraulic erosion: seeded raindrops land on hills and mountains, run downhill and carve the cells they
## cross, dropping the sediment where the slope flattens. Gullies and valleys form down the flanks.
## Only rock and hills are touched, so open ground and shores stay level. Deterministic per seed.
static func _rain_erode(source: PackedFloat32Array, w: int, h: int, seed_value: int, terrain: PackedByteArray, mountain_value: int, hills_value: int) -> PackedFloat32Array:
	var heights: PackedFloat32Array = source.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 977 + 13
	var drops: int = clampi(w * h / 6, 200, 4000)
	for _d: int in range(drops):
		var x: int = rng.randi_range(0, w - 1)
		var y: int = rng.randi_range(0, h - 1)
		var kind: int = int(terrain[y * w + x])
		if kind != mountain_value and kind != hills_value:
			continue
		var sediment: float = 0.0
		for _step: int in range(24):
			var here: int = y * w + x
			var best: int = here
			var bx: int = x
			var by: int = y
			for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + step.x
				var ny: int = y + step.y
				if nx < 0 or ny < 0 or nx >= w or ny >= h:
					continue
				var other: int = ny * w + nx
				if heights[other] < heights[best]:
					best = other
					bx = nx
					by = ny
			if best == here:
				heights[here] += sediment
				break
			var drop: float = heights[here] - heights[best]
			var kind_here: int = int(terrain[here])
			if kind_here == mountain_value or kind_here == hills_value:
				var carve: float = minf(drop * 0.3, 0.02)
				heights[here] -= carve
				sediment += carve
			else:
				heights[here] += sediment
				sediment = 0.0
			x = bx
			y = by
	return heights


## The mound height 0..1 at a world position (before scaling by BUMP_HEIGHT).
static func ground_bump(x: float, z: float) -> float:
	if _bump_noise == null:
		_bump_noise = FastNoiseLite.new()
		_bump_noise.seed = 4711
		_bump_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_bump_noise.frequency = 0.11
		_bump_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	var n: float = _bump_noise.get_noise_2d(x, z) * 0.5 + 0.5
	return smoothstep(0.42, 0.85, n)


## Ground height (3D units) at a 3D-world x/z position, matching the shader
## (minus the fine crag noise on high ground, where nothing stands).
func height_at(x: float, z: float) -> float:
	if _relief.is_empty():
		return 0.0
	var fx: float = clampf(x / (float(_grid_size.x) * _cell), 0.0, 1.0) * float(_relief_size.x) - 0.5
	var fz: float = clampf(z / (float(_grid_size.y) * _cell), 0.0, 1.0) * float(_relief_size.y) - 0.5
	var x0: int = clampi(int(floor(fx)), 0, _relief_size.x - 1)
	var z0: int = clampi(int(floor(fz)), 0, _relief_size.y - 1)
	var x1: int = mini(x0 + 1, _relief_size.x - 1)
	var z1: int = mini(z0 + 1, _relief_size.y - 1)
	var tx: float = clampf(fx - float(x0), 0.0, 1.0)
	var tz: float = clampf(fz - float(z0), 0.0, 1.0)
	var row0: float = lerpf(_relief[z0 * _relief_size.x + x0], _relief[z0 * _relief_size.x + x1], tx)
	var row1: float = lerpf(_relief[z1 * _relief_size.x + x0], _relief[z1 * _relief_size.x + x1], tx)
	return lerpf(row0, row1, tz) * MOUNTAIN_HEIGHT


## Rebuilds the mask: R water, G trodden yards, B deposit rubble. Cheap enough to
## run whenever buildings or deposits change.
func set_snow(amount: float) -> void:
	if _ground_material != null:
		_ground_material.set_shader_parameter("snow", clampf(amount, 0.0, 1.0))


## Rain wetness 0..1: damp dark ground, puddles, and ripples on the water.
## Planar water reflections: `mirror` is the texture of the mirrored camera's viewport (null turns them off).
func set_reflections(on: bool, mirror: Texture2D = null) -> void:
	_reflections = on
	_mirror_texture = mirror
	if _water_material != null:
		_water_material.set_shader_parameter("planar", 1.0 if on and mirror != null else 0.0)
		if mirror != null:
			_water_material.set_shader_parameter("reflect_tex", mirror)


func reflections_enabled() -> bool:
	return _reflections


## Height detail (parallax) on the ground layers.
func set_height_detail(on: bool) -> void:
	_height_detail = on
	if _ground_material != null:
		_ground_material.set_shader_parameter("height_detail", 1.0 if on else 0.0)


func height_detail_enabled() -> bool:
	return _height_detail


## Water level of the planar mirror.
static func water_level() -> float:
	return WATER_LEVEL


func set_wet(amount: float) -> void:
	if _ground_material != null:
		_ground_material.set_shader_parameter("rain_wet", clampf(amount, 0.0, 1.0))
	if _water_material != null:
		_water_material.set_shader_parameter("rain_wet", clampf(amount, 0.0, 1.0))


func update_masks(terrain: PackedByteArray, water_value: int, yard_cells: Dictionary, rubble_cells: Dictionary, forest_cells: Dictionary = {}) -> void:
	var w: int = _grid_size.x
	var h: int = _grid_size.y
	if w <= 0 or terrain.size() < w * h:
		return
	# Water never changes while the terrain does not, so its (blurred) layer is kept between calls; the
	# other layers are filled from the cells that are set instead of asking every cell.
	var terrain_key: int = hash(terrain)
	if terrain_key != _water_key or _water_layer.size() != w * h:
		var raw := PackedFloat32Array()
		raw.resize(w * h)
		for i: int in range(w * h):
			raw[i] = 1.0 if int(terrain[i]) == water_value else 0.0
		_water_layer = _blur(_blur(raw, w, h), w, h)
		_water_key = terrain_key
	var water: PackedFloat32Array = _water_layer
	var yard := PackedFloat32Array()
	var rubble := PackedFloat32Array()
	var forest := PackedFloat32Array()
	yard.resize(w * h)
	rubble.resize(w * h)
	forest.resize(w * h)
	_mark_cells(yard, yard_cells, w, h)
	_mark_cells(rubble, rubble_cells, w, h)
	_mark_cells(forest, forest_cells, w, h)
	yard = _blur(yard, w, h)
	rubble = _blur(rubble, w, h)
	forest = _blur(_blur(forest, w, h), w, h)
	var bytes := PackedByteArray()
	bytes.resize(w * h * 4)
	for i: int in range(w * h):
		bytes[i * 4] = int(clampf(water[i], 0.0, 1.0) * 255.0)
		bytes[i * 4 + 1] = int(clampf(yard[i] * 1.4, 0.0, 1.0) * 255.0)
		bytes[i * 4 + 2] = int(clampf(rubble[i] * 1.5, 0.0, 1.0) * 255.0)
		bytes[i * 4 + 3] = int(clampf(forest[i] * 1.8, 0.0, 1.0) * 255.0)
	var image: Image = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes)
	image.resize(w * MASK_SCALE, h * MASK_SCALE, Image.INTERPOLATE_CUBIC)
	if _mask_texture == null:
		_mask_texture = ImageTexture.create_from_image(image)
	else:
		_mask_texture.update(image)
	if _ground_material != null:
		_ground_material.set_shader_parameter("shore_mask", _mask_texture)
		_water_material.set_shader_parameter("shore_mask", _mask_texture)


static func _mark_cells(layer: PackedFloat32Array, cells: Dictionary, w: int, h: int) -> void:
	for key: Variant in cells.keys():
		var cell: Vector2i = key as Vector2i
		if cell.x >= 0 and cell.y >= 0 and cell.x < w and cell.y < h:
			layer[cell.y * w + cell.x] = 1.0


## 3x3 box blur with edge clamping, done as a horizontal pass then a vertical pass (6 reads a cell, no
## clamping inside the map).
func _blur(source: PackedFloat32Array, w: int, h: int) -> PackedFloat32Array:
	var across := PackedFloat32Array()
	across.resize(w * h)
	for y: int in range(h):
		var row: int = y * w
		across[row] = (source[row] * 2.0 + source[row + mini(1, w - 1)]) / 3.0
		for x: int in range(1, w - 1):
			across[row + x] = (source[row + x - 1] + source[row + x] + source[row + x + 1]) / 3.0
		if w > 1:
			across[row + w - 1] = (source[row + w - 2] + source[row + w - 1] * 2.0) / 3.0
	var out := PackedFloat32Array()
	out.resize(w * h)
	for x: int in range(w):
		out[x] = (across[x] * 2.0 + across[x + w * mini(1, h - 1)]) / 3.0
	for y: int in range(1, h - 1):
		var row2: int = y * w
		for x: int in range(w):
			out[row2 + x] = (across[row2 - w + x] + across[row2 + x] + across[row2 + w + x]) / 3.0
	if h > 1:
		var last: int = (h - 1) * w
		for x: int in range(w):
			out[last + x] = (across[last - w + x] + across[last + x] * 2.0) / 3.0
	return out


func _build_ground(base_colors: Array[Color]) -> void:
	if _ground != null:
		_ground.queue_free()
	var steps_x: int = _grid_size.x * SUBDIVISIONS
	var steps_y: int = _grid_size.y * SUBDIVISIONS
	var columns: int = steps_x + 1
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	vertices.resize(columns * (steps_y + 1))
	colors.resize(columns * (steps_y + 1))
	var corners_per_row: int = _grid_size.x + 1
	for j: int in range(steps_y + 1):
		for i: int in range(columns):
			var fx: float = float(i) / float(SUBDIVISIONS)
			var fz: float = float(j) / float(SUBDIVISIONS)
			vertices[j * columns + i] = Vector3(fx * _cell, 0.0, fz * _cell)
			var x0: int = mini(int(floor(fx)), _grid_size.x)
			var z0: int = mini(int(floor(fz)), _grid_size.y)
			var x1: int = mini(x0 + 1, _grid_size.x)
			var z1: int = mini(z0 + 1, _grid_size.y)
			var tx: float = fx - float(x0)
			var tz: float = fz - float(z0)
			var top: Color = base_colors[z0 * corners_per_row + x0].lerp(base_colors[z0 * corners_per_row + x1], tx)
			var bottom: Color = base_colors[z1 * corners_per_row + x0].lerp(base_colors[z1 * corners_per_row + x1], tx)
			colors[j * columns + i] = top.lerp(bottom, tz)
	indices.resize(steps_x * steps_y * 6)
	var n: int = 0
	for j: int in range(steps_y):
		for i: int in range(steps_x):
			var a: int = j * columns + i
			indices[n] = a
			indices[n + 1] = a + 1
			indices[n + 2] = a + columns + 1
			indices[n + 3] = a
			indices[n + 4] = a + columns + 1
			indices[n + 5] = a + columns
			n += 6
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# Vertices are displaced in the shader, so the culling box must cover the lake beds.
	mesh.custom_aabb = AABB(Vector3(0, -2, 0), Vector3(float(_grid_size.x) * _cell, 4, float(_grid_size.y) * _cell))
	_ground = MeshInstance3D.new()
	_ground.name = "Ground"
	_ground.mesh = mesh
	_ground.material_override = _ground_material
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ground)


func _build_water() -> void:
	if _water != null:
		_water.queue_free()
	var plane := PlaneMesh.new()
	var size := Vector2(float(_grid_size.x), float(_grid_size.y)) * _cell
	plane.size = size
	plane.subdivide_width = _grid_size.x * 2
	plane.subdivide_depth = _grid_size.y * 2
	_water = MeshInstance3D.new()
	_water.name = "Water"
	_water.mesh = plane
	_water.material_override = _water_material
	_water.position = Vector3(size.x * 0.5, WATER_LEVEL, size.y * 0.5)
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_water)


func _build_rim() -> void:
	for old: MeshInstance3D in _rims:
		old.queue_free()
	_rims.clear()
	var map_w: float = float(_grid_size.x) * _cell
	var map_h: float = float(_grid_size.y) * _cell
	var reach: float = 800.0
	var strips: Array[Rect2] = [
		Rect2(-reach, -reach, map_w + reach * 2.0, reach), Rect2(-reach, map_h, map_w + reach * 2.0, reach),
		Rect2(-reach, 0.0, reach, map_h), Rect2(map_w, 0.0, reach, map_h),
	]
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#4a6a3d")
	material.roughness = 1.0
	for strip: Rect2 in strips:
		var rim := MeshInstance3D.new()
		rim.name = "Rim"
		var plane := PlaneMesh.new()
		plane.size = strip.size
		rim.mesh = plane
		rim.material_override = material
		rim.position = Vector3(strip.position.x + strip.size.x * 0.5, -0.06, strip.position.y + strip.size.y * 0.5)
		rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rim)
		_rims.append(rim)
