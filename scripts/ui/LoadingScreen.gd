class_name LoadingScreen
extends CanvasLayer

## Full-screen loading screen with a progress bar, percentage, current stage and a spinning
## indicator, shown while a new game is generated or a saved game is restored. It swallows all
## clicks, so nothing can be pressed twice while it is up. `set_progress` redraws immediately so
## the bar moves during the blocking work; every call comes from a real stage of that work.

const TIPS: Array[String] = [
	"Build a granary near the keep so workers have somewhere to carry food.",
	"Villagers need housing; a Woodcutter's Camp keeps the wood coming.",
	"Walls and towers can be upgraded for stronger designs.",
	"Ring the bell (K) when raiders approach and villagers take shelter.",
	"Farmers plough, sow and harvest wheat; bakers turn flour into bread.",
]

var title_text: String = "Founding your settlement"
var bar: ProgressBar = null
var status: Label = null
var percent_label: Label = null
var spinner: Control = null
var _back: ColorRect = null
var value: float = 0.0
var _fill: StyleBoxFlat = null


func _ready() -> void:
	layer = 180
	name = "LoadingScreen"
	var back := ColorRect.new()
	_back = back
	back.color = Color("#0c0a07")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(back)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_child(centre)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.custom_minimum_size = Vector2(560, 0)
	centre.add_child(column)
	var emblem := EmblemArt.new()
	emblem.custom_minimum_size = Vector2(150, 150)
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(emblem)
	column.add_child(_label(Tx.t(title_text), 30, Color("#f2c24e")))
	spinner = Spinner.new()
	spinner.custom_minimum_size = Vector2(44, 44)
	spinner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(spinner)
	bar = ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.step = 0.001
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 22)
	var trough := StyleBoxFlat.new()
	trough.bg_color = Color("#1a140c")
	trough.border_color = Color("#b8923c")
	trough.set_border_width_all(2)
	_fill = StyleBoxFlat.new()
	_fill.bg_color = Color("#e8b94a")
	bar.add_theme_stylebox_override("background", trough)
	bar.add_theme_stylebox_override("fill", _fill)
	column.add_child(bar)
	percent_label = _label("0%", 20, Color("#f2c24e"))
	column.add_child(percent_label)
	status = _label(Tx.t("Preparing…"), 16, Color("#cfc2a0"))
	column.add_child(status)
	var tip := _label(TIPS[randi() % TIPS.size()], 14, Color("#9d927a"))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(tip)
	set_progress(value, status.text)


func _label(text: String, size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", ThemeFactory.serif_font())
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	return label


## Moves the bar and text, then draws a frame right away (work on the main thread would
## otherwise hold the picture back until it was all done).
func set_progress(amount: float, text: String = "") -> void:
	value = clampf(amount, 0.0, 1.0)
	if bar != null:
		bar.value = value
	if percent_label != null:
		percent_label.text = "%d%%" % roundi(value * 100.0)
	if spinner != null:
		spinner.queue_redraw()
	if status != null and not text.is_empty():
		status.text = text
	if DisplayServer.get_name() != "headless" and is_inside_tree():
		RenderingServer.force_draw(false)


## Fades out and removes the screen once the world underneath is ready.
func finish() -> void:
	set_progress(1.0, Tx.t("Ready"))
	if _back == null or not is_inside_tree() or DisplayServer.get_name() == "headless":
		queue_free()
		return
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween: Tween = create_tween()
	tween.tween_property(_back, "modulate:a", 0.0, 0.4)
	await tween.finished
	queue_free()


## A ring with a bright arc that turns every time it is redrawn (the screen redraws at each
## stage and at frame rate whenever the main loop runs).
class Spinner:
	extends Control

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var centre: Vector2 = size * 0.5
		var radius: float = minf(size.x, size.y) * 0.45
		draw_arc(centre, radius, 0.0, TAU, 48, Color("#3a2c14"), 4.0, true)
		var start: float = float(Time.get_ticks_msec()) / 1000.0 * 4.0
		draw_arc(centre, radius, start, start + 1.6, 24, Color("#f2c24e"), 4.0, true)
