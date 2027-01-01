class_name QueueStrip
extends HBoxContainer
## Production queue of one building: a framed portrait per queued unit, the seconds left on the
## one in training (gold frame, progress bar) and a dimmed slot for every free place. Click a
## unit to cancel it. It only reads the queue through `provider` and asks for cancels by signal.

signal cancel_requested(index: int)

const SLOT: Vector2 = Vector2(42, 50)

## `provider.call(building_id) -> Array[Dictionary]` of {"kind", "total", "left"}.
var provider: Callable = Callable()
var building_id: int = -1
## Slots drawn at once (the queue itself can hold more; the counter shows the total).
var capacity: int = 5
var max_queue: int = TrainingQueue.MAX_PER_BUILDING
var slots: Array[Control] = []
var count_label: Label = null
var _elapsed: float = 0.0


func _init() -> void:
	name = "QueueStrip"
	add_theme_constant_override("separation", 4)
	mouse_filter = Control.MOUSE_FILTER_PASS
	for i: int in range(capacity):
		var slot: Control = _make_slot(i)
		slots.append(slot)
		add_child(slot)
	count_label = Label.new()
	count_label.name = "QueueCount"
	count_label.add_theme_font_size_override("font_size", 12)
	count_label.add_theme_color_override("font_color", ThemeFactory.GOLD)
	count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(count_label)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= 0.2 and is_visible_in_tree():
		_elapsed = 0.0
		refresh()


## Portrait for a unit kind: the project's portrait art, a green cast for archers.
static func portrait_for(kind: String) -> Texture2D:
	var id: String = "villager" if kind == "villager" else "soldier"
	return AssetTextures.load_optional("res://assets/portraits/%s.png" % id)


static func label_for(kind: String) -> String:
	match kind:
		"archer":
			return "Archer"
		"horseman":
			return "Horseman"
		"ram":
			return "Battering ram"
		"catapult":
			return "Catapult"
		"spearman":
			return "Spearman"
		"swordsman":
			return "Swordsman"
		"crossbow":
			return "Crossbowman"
		"scout":
			return "Scout"
		_:
			return "Villager"


func _make_slot(index: int) -> Control:
	var slot := Button.new()
	slot.name = "QueueSlot%d" % index
	slot.custom_minimum_size = SLOT
	slot.focus_mode = Control.FOCUS_NONE
	slot.flat = true
	slot.pressed.connect(func() -> void: cancel_requested.emit(index))
	var frame := Panel.new()
	frame.name = "Frame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	slot.add_child(frame)
	var art := TextureRect.new()
	art.name = "Portrait"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.offset_left = 3.0
	art.offset_top = 3.0
	art.offset_right = -3.0
	art.offset_bottom = -10.0
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	slot.add_child(art)
	var time := Label.new()
	time.name = "Seconds"
	time.mouse_filter = Control.MOUSE_FILTER_IGNORE
	time.set_anchors_preset(Control.PRESET_FULL_RECT)
	time.offset_bottom = -10.0
	time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	time.add_theme_font_size_override("font_size", 17)
	time.add_theme_color_override("font_color", Color("#fff6dc"))
	time.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	time.add_theme_constant_override("outline_size", 5)
	slot.add_child(time)
	var bar := ProgressBar.new()
	bar.name = "Progress"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 3.0
	bar.offset_right = -3.0
	bar.offset_top = -9.0
	bar.offset_bottom = -3.0
	bar.max_value = 1.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = ThemeFactory.SUCCESS
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", ThemeFactory.inset_style())
	slot.add_child(bar)
	return slot


func _frame_style(active: bool, filled: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#120c07") if filled else Color(0.08, 0.06, 0.04, 0.55)
	style.border_color = ThemeFactory.GOLD if active else (ThemeFactory.BORDER.darkened(0.15) if filled else ThemeFactory.BORDER.darkened(0.6))
	style.set_border_width_all(3 if active else 2)
	return style


## Re-reads the queue and updates every slot.
func refresh() -> void:
	var jobs: Array = provider.call(building_id) if provider.is_valid() and building_id >= 0 else []
	for i: int in range(slots.size()):
		var slot: Button = slots[i] as Button
		var frame: Panel = slot.get_node("Frame") as Panel
		var art: TextureRect = slot.get_node("Portrait") as TextureRect
		var seconds: Label = slot.get_node("Seconds") as Label
		var bar: ProgressBar = slot.get_node("Progress") as ProgressBar
		if i >= jobs.size():
			frame.add_theme_stylebox_override("panel", _frame_style(false, false))
			art.texture = null
			seconds.text = ""
			bar.visible = false
			slot.disabled = true
			slot.tooltip_text = Tx.t("Empty queue slot. Train units to fill it.")
			continue
		var job: Dictionary = jobs[i] as Dictionary
		var kind: String = String(job["kind"])
		var active: bool = i == 0
		var total: float = maxf(0.01, float(job["total"]))
		var left: float = maxf(0.0, float(job["left"]))
		slot.disabled = false
		frame.add_theme_stylebox_override("panel", _frame_style(active, true))
		art.texture = portrait_for(kind)
		art.modulate = Color(0.78, 1.0, 0.78) if kind == "archer" else (Color.WHITE if active else Color(0.62, 0.62, 0.62))
		# the unit in training shows its countdown; waiting units show how long they will take
		seconds.text = "%ds" % int(ceil(left)) if active else ""
		bar.visible = true
		bar.value = 1.0 - left / total if active else 0.0
		slot.tooltip_text = Tx.t("%s: %s\nClick to cancel.") % [
			label_for(kind),
			("%d s left" % int(ceil(left))) if active else ("waiting, %d s to train" % int(ceil(total)))
		]
		slot.tooltip_text = slot.tooltip_text.replace("\\n", "\n")
	count_label.text = "%d/%d" % [jobs.size(), max_queue]
