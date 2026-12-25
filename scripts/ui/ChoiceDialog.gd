class_name ChoiceDialog
extends ModalDialog

## A decision with two to four buttons: a lord's offer, a stranger at the gate, a rumour of fever.
## Requests queue up; Escape (or closing) picks the request's default option.
##
## A request is {title, body, options: [{label, tip}], on_choice: Callable(index), default: int}.

var body_label: Label = null
var option_box: VBoxContainer = null
var queue: Array[Dictionary] = []
var current: Dictionary = {}
var answered_count: int = 0


func setup_dialog(theme: Theme) -> void:
	setup_modal("", Vector2(560, 260), theme)
	name = "ChoiceDialog"
	body_label = Label.new()
	body_label.name = "ChoiceBody"
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.custom_minimum_size = Vector2(500, 90)
	body_label.add_theme_font_size_override("font_size", 16)
	content.add_child(body_label)
	option_box = VBoxContainer.new()
	option_box.name = "ChoiceOptions"
	option_box.add_theme_constant_override("separation", 6)
	content.add_child(option_box)


## Shows `request` now, or after the ones already waiting.
func present(request: Dictionary) -> void:
	queue.append(request)
	if current.is_empty():
		_next()


func pending_count() -> int:
	return queue.size() + (0 if current.is_empty() else 1)


func _next() -> void:
	if queue.is_empty():
		current = {}
		visible = false
		return
	current = queue.pop_front()
	title_label.text = String(current.get("title", ""))
	body_label.text = String(current.get("body", ""))
	open_modal()


func refresh() -> void:
	if option_box == null:
		return
	for child: Node in option_box.get_children():
		option_box.remove_child(child)
		child.queue_free()
	if current.is_empty():
		return
	var options: Array = current.get("options", []) as Array
	for i: int in range(options.size()):
		var option: Dictionary = options[i]
		var button: Button = make_button(String(option.get("label", "?")))
		button.custom_minimum_size = Vector2(0, 34)
		button.tooltip_text = String(option.get("tip", ""))
		button.pressed.connect(choose.bind(i))
		option_box.add_child(button)


## Picks option `index` of the request on screen.
func choose(index: int) -> void:
	if current.is_empty():
		return
	var done: Dictionary = current
	current = {}
	answered_count += 1
	var callback: Callable = done.get("on_choice", Callable()) as Callable
	if callback.is_valid():
		callback.call(index)
	_next()


func close_modal() -> void:
	if current.is_empty():
		visible = false
		return
	choose(int(current.get("default", 0)))
