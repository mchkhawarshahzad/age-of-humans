class_name SaveLoadDialog
extends ModalDialog

## Save: type a name (or pick an existing save to overwrite, after a confirmation) and press
## Save. Load: every saved game is a row; clicking a row loads it.

var mode: String = "save"
var name_edit: LineEdit = null
var list_box: VBoxContainer = null
var message_label: Label = null
var save_button: Button = null
var default_name: String = "My settlement"
var _list_scroll: ScrollContainer = null
var _confirming: String = ""


func setup_dialog(theme: Theme) -> void:
	setup_modal("Save Game", Vector2(560, 470), theme)
	name = "SaveLoadDialog"
	var name_row := HBoxContainer.new()
	name_row.name = "NameRow"
	var name_caption := Label.new()
	name_caption.text = Tx.t("Name")
	name_caption.custom_minimum_size = Vector2(60, 0)
	name_row.add_child(name_caption)
	name_edit = LineEdit.new()
	name_edit.name = "SaveNameEdit"
	name_edit.max_length = SaveManager.MAX_NAME_LENGTH
	name_edit.placeholder_text = Tx.t("Name of this saved game")
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text_submitted.connect(func(_text: String) -> void: _on_save_pressed())
	name_row.add_child(name_edit)
	content.add_child(name_row)
	message_label = Label.new()
	message_label.name = "SaveMessage"
	message_label.add_theme_font_size_override("font_size", 13)
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(message_label)
	_list_scroll = ScrollContainer.new()
	_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(_list_scroll)
	list_box = VBoxContainer.new()
	list_box.name = "SaveList"
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 4)
	_list_scroll.add_child(list_box)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 10)
	save_button = make_button(Tx.t("Save"))
	save_button.name = "SaveConfirmButton"
	save_button.pressed.connect(_on_save_pressed)
	buttons.add_child(save_button)
	var cancel := make_button(Tx.t("Cancel"))
	cancel.name = "SaveCancelButton"
	cancel.pressed.connect(close_modal)
	buttons.add_child(cancel)
	content.add_child(buttons)


func open_for(new_mode: String, suggested_name: String = "") -> void:
	mode = new_mode
	_confirming = ""
	if not suggested_name.is_empty():
		default_name = suggested_name
	title_label.text = Tx.t("Save Game") if mode == "save" else Tx.t("Load Game")
	name_edit.get_parent().visible = mode == "save"
	save_button.visible = mode == "save"
	if mode == "save":
		name_edit.text = default_name
	message_label.text = ""
	open_modal()
	if mode == "save":
		name_edit.grab_focus()
		name_edit.select_all()


func refresh() -> void:
	for child: Node in list_box.get_children():
		child.queue_free()
	var saves: Array[Dictionary] = SaveManager.list_saves()
	if saves.is_empty():
		var empty := Label.new()
		empty.text = Tx.t("No saved games yet.")
		list_box.add_child(empty)
	for entry: Dictionary in saves:
		var row := Button.new()
		row.theme = ui_theme
		row.focus_mode = Control.FOCUS_NONE
		row.name = "SaveRow_" + String(entry["slot"]).replace(":", "_").replace(" ", "_")
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size = Vector2(0, 44)
		row.text = "%s\n%s   ·   %s" % [String(entry["name"]), String(entry["stamp"]), String(entry["summary"])]
		row.add_theme_font_size_override("font_size", 13)
		row.pressed.connect(_on_row_pressed.bind(String(entry["slot"]), String(entry["name"])))
		list_box.add_child(row)


func _on_row_pressed(slot: String, display_name: String) -> void:
	if mode == "load":
		_load(slot)
		return
	# Saving: choosing an existing save puts its name in the box (the save then overwrites it).
	name_edit.text = display_name
	message_label.text = ""


func _load(slot: String) -> void:
	if GameManager.loading:
		return
	SaveManager.current_slot = slot
	close_modal()
	GameManager.load_game_with_screen()


func _on_save_pressed() -> void:
	var save_name: String = SaveManager.safe_name(name_edit.text)
	if save_name.is_empty():
		message_label.text = Tx.t("Please enter a name for the saved game.")
		return
	var slot: String = SaveManager.named_slot(save_name)
	if SaveManager.has_save(slot) and _confirming != slot:
		_confirming = slot
		message_label.text = Tx.t("A saved game called \"%s\" already exists. Press Save again to overwrite it.") % save_name
		save_button.text = Tx.t("Overwrite")
		return
	_confirming = ""
	save_button.text = Tx.t("Save")
	SaveManager.current_slot = slot
	if GameManager.save_game():
		default_name = save_name
		close_modal()
	else:
		message_label.text = Tx.t("The game could not be saved.")


func close_modal() -> void:
	super.close_modal()
	_confirming = ""
	if save_button != null:
		save_button.text = Tx.t("Save")
