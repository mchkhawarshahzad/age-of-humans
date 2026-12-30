class_name PaintedTextures
extends RefCounted
## Brush-stroke painting for the ground's colour maps. Strokes are laid down one after another on a canvas
## that wraps around (a stroke leaving one edge re-enters at the opposite one), so the result tiles.
## Everything is generated from a seed: the same call always paints the same picture and no files are needed.

## A stroke: a soft round brush dragged along a slightly bending path, with bristle streaks across it.
## `palette` colours are picked at random and jittered; `angle` is the mean brush direction in radians.
static func paint(size: int, base: Color, palette: Array[Color], strokes: int, length: Vector2, width: Vector2, angle: float, spread: float, seed_value: int) -> PackedFloat32Array:
	var canvas := PackedFloat32Array()
	canvas.resize(size * size * 3)
	for i: int in range(size * size):
		canvas[i * 3] = base.r
		canvas[i * 3 + 1] = base.g
		canvas[i * 3 + 2] = base.b
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for _s: int in range(strokes):
		var colour: Color = palette[rng.randi() % palette.size()]
		var jitter: float = rng.randf_range(-0.06, 0.06)
		colour = Color(clampf(colour.r + jitter, 0.0, 1.0), clampf(colour.g + jitter * 0.8, 0.0, 1.0), clampf(colour.b + jitter * 0.6, 0.0, 1.0))
		var heading: float = angle + rng.randfn(0.0, spread)
		var steps: int = int(rng.randf_range(length.x, length.y))
		var radius: float = rng.randf_range(width.x, width.y) * 0.5
		var x: float = rng.randf() * float(size)
		var y: float = rng.randf() * float(size)
		var bend: float = rng.randf_range(-0.05, 0.05)
		var opacity: float = rng.randf_range(0.35, 0.8)
		var bristle_phase: float = rng.randf() * 6.28
		for step: int in range(steps):
			# the stroke fades in and out, like a brush touching down and lifting off
			var press: float = sin(PI * (float(step) + 0.5) / float(steps))
			var reach: int = int(ceilf(radius))
			for oy: int in range(-reach, reach + 1):
				for ox: int in range(-reach, reach + 1):
					var d: float = sqrt(float(ox * ox + oy * oy)) / maxf(radius, 0.5)
					if d > 1.0:
						continue
					# bristles: stripes along the stroke direction
					var across: float = float(ox) * -sin(heading) + float(oy) * cos(heading)
					var bristle: float = 0.84 + 0.16 * sin(across * 2.6 + bristle_phase)
					var a: float = opacity * press * (1.0 - d * d) * bristle
					var px: int = posmod(int(x) + ox, size)
					var py: int = posmod(int(y) + oy, size)
					var o: int = (py * size + px) * 3
					canvas[o] = lerpf(canvas[o], colour.r, a)
					canvas[o + 1] = lerpf(canvas[o + 1], colour.g, a)
					canvas[o + 2] = lerpf(canvas[o + 2], colour.b, a)
			heading += bend
			x += cos(heading) * 0.8
			y += sin(heading) * 0.8
	return canvas


## RGBA8 image from a painted canvas: ambient occlusion (alpha) is darkest where the paint is darkest.
static func to_image(canvas: PackedFloat32Array, size: int, occlusion_floor: float) -> Image:
	var bytes := PackedByteArray()
	bytes.resize(size * size * 4)
	var low: float = 1.0
	var high: float = 0.0
	for i: int in range(size * size):
		var l: float = (canvas[i * 3] + canvas[i * 3 + 1] + canvas[i * 3 + 2]) / 3.0
		low = minf(low, l)
		high = maxf(high, l)
	var span: float = maxf(high - low, 0.001)
	for i: int in range(size * size):
		var l2: float = (canvas[i * 3] + canvas[i * 3 + 1] + canvas[i * 3 + 2]) / 3.0
		var o: int = i * 4
		bytes[o] = int(clampf(canvas[i * 3], 0.0, 1.0) * 255.0)
		bytes[o + 1] = int(clampf(canvas[i * 3 + 1], 0.0, 1.0) * 255.0)
		bytes[o + 2] = int(clampf(canvas[i * 3 + 2], 0.0, 1.0) * 255.0)
		bytes[o + 3] = int(lerpf(occlusion_floor, 1.0, smoothstep(0.0, 0.7, (l2 - low) / span)) * 255.0)
	return Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, bytes)
