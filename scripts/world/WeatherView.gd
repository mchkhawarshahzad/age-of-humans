class_name WeatherView
extends CanvasLayer

## Screen-space rain, snow and storm streaks. Presentation only.

const DROPS: int = 140

var weather: WeatherSystem = null
var _canvas: Control = null
var _drops: Array[Vector2] = []
var _time: float = 0.0


func setup(weather_system: WeatherSystem) -> void:
	weather = weather_system
	layer = 1
	_canvas = Control.new()
	_canvas.name = "WeatherCanvas"
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw_weather)
	add_child(_canvas)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for _i: int in range(DROPS):
		_drops.append(Vector2(rng.randf(), rng.randf()))
	set_process(true)


func _process(delta: float) -> void:
	if weather == null or _canvas == null:
		return
	if not weather.is_precipitating():
		if _canvas.visible:
			_canvas.visible = false
		return
	_canvas.visible = true
	_time += delta
	_canvas.queue_redraw()


func _draw_weather() -> void:
	if weather == null:
		return
	var size: Vector2 = _canvas.size
	var snow: bool = weather.state_id == "snow"
	var fall_speed: float = 0.35 if snow else (1.6 if weather.state_id == "storm" else 1.1)
	for i: int in range(_drops.size()):
		var seed_pos: Vector2 = _drops[i]
		var x: float = fposmod(seed_pos.x + _time * (0.02 if snow else 0.12), 1.0) * size.x
		var y: float = fposmod(seed_pos.y + _time * fall_speed * (0.6 + 0.4 * float(i % 3) / 2.0), 1.0) * size.y
		if snow:
			_canvas.draw_circle(Vector2(x, y), 2.0, Color(1, 1, 1, 0.8))
		else:
			_canvas.draw_line(Vector2(x, y), Vector2(x - 5.0, y + 14.0), Color(0.75, 0.85, 1.0, 0.55), 1.2)
