class_name SplashScreen
extends CanvasLayer

## The first thing shown when the game opens: the Age of Humans logo on black, fading in
## and out. Any key or click skips it.

const FADE_IN: float = 0.9
const HOLD: float = 1.8
const FADE_OUT: float = 0.8

var _root: ColorRect = null
var _logo: Control = null
var _time: float = 0.0
var _finished: bool = false
signal finished


func _ready() -> void:
	layer = 200
	name = "SplashScreen"
	_root = ColorRect.new()
	_root.color = Color.BLACK
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(centre)
	_logo = VBoxContainer.new()
	_logo.add_theme_constant_override("separation", 10)
	centre.add_child(_logo)
	var emblem := EmblemArt.new()
	emblem.custom_minimum_size = Vector2(210, 210)
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_logo.add_child(emblem)
	_logo.add_child(_label(_spaced("AGE OF HUMANS"), 44, Color("#f2c24e")))
	var rule := ColorRect.new()
	rule.color = Color("#b86a1c")
	rule.custom_minimum_size = Vector2(0, 2)
	_logo.add_child(rule)
	_logo.add_child(_label(_spaced("medieval colony and defence").to_lower(), 16, Color("#e08a2e")))
	_logo.modulate.a = 0.0


func _spaced(text: String) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for i: int in range(text.length()):
		parts.append(text[i])
	return "\u2009".join(parts) if text.length() > 0 else text


func _label(text: String, size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", ThemeFactory.serif_font())
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_color_override("font_outline_color", Color("#5a2e08"))
	label.add_theme_constant_override("outline_size", 3)
	return label


func _process(delta: float) -> void:
	if _finished:
		return
	_time += delta
	var total: float = FADE_IN + HOLD + FADE_OUT
	var alpha: float = 1.0
	if _time < FADE_IN:
		alpha = _time / FADE_IN
	elif _time > FADE_IN + HOLD:
		alpha = 1.0 - (_time - FADE_IN - HOLD) / FADE_OUT
	_logo.modulate.a = clampf(alpha, 0.0, 1.0)
	# The black screen itself fades away at the end so the menu appears underneath.
	_root.color.a = 1.0 if _time < FADE_IN + HOLD else clampf(1.0 - (_time - FADE_IN - HOLD) / FADE_OUT, 0.0, 1.0)
	if _time >= total:
		_finish()


func _input(event: InputEvent) -> void:
	if _finished:
		return
	var key: InputEventKey = event as InputEventKey
	var click: InputEventMouseButton = event as InputEventMouseButton
	if (key != null and key.pressed and not key.echo) or (click != null and click.pressed):
		if _time < FADE_IN + HOLD:
			_time = FADE_IN + HOLD
		get_viewport().set_input_as_handled()


func _finish() -> void:
	_finished = true
	finished.emit()
	queue_free()
