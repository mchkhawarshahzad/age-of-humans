extends SceneTree
## The sky dome at four times of day (software GL): out=/abs/file.png
var n := 0
var out := "/tmp/sky.png"
var dome: SkyDome
var cam: Camera3D
var times := [0.5, 0.12, 0.9, 0.02]   # noon, sunrise, sunset, midnight as game-clock progress
var cells: Array = []
func _process(_d) -> bool:
	n += 1
	if n == 1:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("out="): out = a.substr(4)
		dome = SkyDome.new()
		var env := Environment.new()
		env.sky = dome.sky
		env.background_mode = Environment.BG_SKY
		var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
		cam = Camera3D.new(); root.add_child(cam)
		cam.fov = 70
	var step: int = (n - 2) / 6
	if n >= 2 and n % 6 == 2 and step < times.size():
		var phase: float = _solar(times[step])
		var elevation: float = sin((phase - 0.25) * TAU)
		var night: float = 1.0 - smoothstep(-0.1, 0.3, elevation)
		var heading: float = deg_to_rad(-38.0 + cos(phase * TAU) * 55.0)
		dome.update(elevation, Vector2(sin(heading), cos(heading)), night, 0.45, 10.0, Color.WHITE)
		# Looking towards the sun's side, a little above the horizon.
		cam.position = Vector3.ZERO
		cam.rotation = Vector3(deg_to_rad(14.0), deg_to_rad(-38.0 + 180.0 + cos(phase * TAU) * 55.0), 0)
	if n >= 2 and (n - 2) % 6 == 5 and step < times.size():
		var img: Image = root.get_texture().get_image()
		cells.append(img)
	if cells.size() == times.size():
		var w: int = cells[0].get_width() / 2
		var h: int = cells[0].get_height() / 2
		var sheet := Image.create(w * 2, h * 2, false, Image.FORMAT_RGB8)
		for i in range(cells.size()):
			var c: Image = cells[i]; c.convert(Image.FORMAT_RGB8); c.resize(w, h)
			sheet.blit_rect(c, Rect2i(0, 0, w, h), Vector2i((i % 2) * w, (i / 2) * h))
		sheet.save_png(out)
		quit(); return true
	return false

func _solar(progress: float) -> float:
	var rise := 0.105
	var set_at := 0.895
	var p: float = fposmod(progress, 1.0)
	if p >= rise and p <= set_at:
		return 0.25 + (p - rise) / (set_at - rise) * 0.5
	return fposmod(0.75 + fposmod(p - set_at, 1.0) / (1.0 - (set_at - rise)) * 0.5, 1.0)
