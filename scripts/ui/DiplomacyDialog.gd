class_name DiplomacyDialog
extends ModalDialog

## One row per rival lord: mood, treaty, and the things you can do about it.

var diplomacy: DiplomacySystem = null
var rows_box: VBoxContainer = null
var message_label: Label = null
var log_label: Label = null
var last_message: String = ""


func setup_dialog(theme: Theme) -> void:
	setup_modal(Tx.t("Diplomacy"), Vector2(720, 460), theme)
	name = "DiplomacyDialog"
	rows_box = VBoxContainer.new()
	rows_box.name = "DiplomacyRows"
	rows_box.add_theme_constant_override("separation", 10)
	content.add_child(rows_box)
	message_label = Label.new()
	message_label.name = "DiplomacyMessage"
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.add_theme_color_override("font_color", ThemeFactory.GOLD)
	content.add_child(message_label)
	log_label = Label.new()
	log_label.name = "DiplomacyLog"
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_label.custom_minimum_size = Vector2(660, 70)
	log_label.add_theme_font_size_override("font_size", 13)
	content.add_child(log_label)
	var close_button: Button = make_button(Tx.t("Close"))
	close_button.pressed.connect(close_modal)
	content.add_child(close_button)


func bind(system: DiplomacySystem) -> void:
	diplomacy = system


func _attitude_word(value: float) -> String:
	if value >= 60.0:
		return Tx.t("devoted")
	if value >= 25.0:
		return Tx.t("friendly")
	if value >= -10.0:
		return Tx.t("neutral")
	if value >= -45.0:
		return Tx.t("wary")
	return Tx.t("hostile")


func refresh() -> void:
	if rows_box == null:
		return
	for child: Node in rows_box.get_children():
		rows_box.remove_child(child)
		child.queue_free()
	message_label.text = last_message
	if diplomacy == null or diplomacy.council == null or diplomacy.council.started_count() == 0:
		var none := Label.new()
		none.text = Tx.t("There are no rival lords in this game.")
		rows_box.add_child(none)
		log_label.text = ""
		return
	for lord: RivalLord in diplomacy.council.lords:
		if lord.started:
			rows_box.add_child(_row(lord))
	log_label.text = "\n".join(diplomacy.log.slice(maxi(0, diplomacy.log.size() - 4)))


func _personality_text(lord: RivalLord) -> String:
	return Tx.repo.translate("personality." + lord.personality_id, lord.personality_label()) if Tx.repo != null else lord.personality_label()


func _level_text(level: int) -> String:
	return Tx.repo.translate("menu.level.%d" % level, AiProfile.level_name(level)) if Tx.repo != null else AiProfile.level_name(level)


func _row(lord: RivalLord) -> Control:
	var i: int = lord.index
	var box := PanelContainer.new()
	box.name = "LordRow%d" % i
	var column := VBoxContainer.new()
	box.add_child(column)
	var title := Label.new()
	title.add_theme_font_size_override("font_size", 17)
	if not diplomacy.is_lord_live(i):
		title.text = Tx.t("%s - fallen") % lord.lord_name()
		column.add_child(title)
		return box
	title.text = "%s (%s, %s) - %s - %s (%+d)" % [lord.lord_name(), _personality_text(lord), _level_text(lord.ai_level), diplomacy.status_text(i),
		_attitude_word(diplomacy.attitude_of(i)), int(diplomacy.attitude_of(i))]
	column.add_child(title)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	column.add_child(buttons)
	_add(buttons, Tx.t("Gift %d gold") % DiplomacySystem.GIFT_STEP, Tx.t("Raises their attitude."), func() -> void: _report(diplomacy.gift(i)), "gift")
	var next_kind: String = ""
	match diplomacy.status_of(i):
		DiplomacySystem.WAR:
			next_kind = DiplomacySystem.CEASEFIRE
		DiplomacySystem.CEASEFIRE:
			next_kind = DiplomacySystem.PEACE
		DiplomacySystem.PEACE:
			next_kind = DiplomacySystem.ALLIANCE
	if next_kind != "":
		var why: String = diplomacy.blocker(i, next_kind)
		var label: String = Tx.t("Propose %s (%s)") % [Tx.t(next_kind), Tx.t(diplomacy.mood(i, next_kind))]
		var button: Button = _add(buttons, label, why if why != "" else Tx.t("Likelihood: %s") % Tx.t(diplomacy.mood(i, next_kind)), func() -> void: _report(diplomacy.propose(i, next_kind)), String(next_kind))
		button.disabled = why != ""
	if diplomacy.at_war(i):
		_add(buttons, Tx.t("Demand tribute"), Tx.t("Works only if you are clearly stronger."), func() -> void: _report(diplomacy.demand_tribute(i)), "tribute")
	else:
		_add(buttons, Tx.t("Declare war"), Tx.t("Breaks the treaty; every lord will remember."), func() -> void: _report(diplomacy.declare_war(i)), "war")
	for other: RivalLord in diplomacy.council.lords:
		if other.index > i and other.started and diplomacy.is_lord_live(other.index) and not diplomacy.lords_at_war(i, other.index):
			var target: int = other.index
			_add(buttons, Tx.t("Incite vs %s (%dg)") % [other.lord_name(), DiplomacySystem.INCITE_COST], Tx.t("They stop trading and sharing maps and raid each other."), func() -> void: _report(diplomacy.incite(i, target)), "incite")
	return box


func _add(parent: Control, text: String, tip: String, action: Callable, icon_id: String = "") -> Button:
	var button: Button = make_button(text)
	if icon_id != "":
		button.icon = TechIcons.make(icon_id)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 22)
	button.tooltip_text = tip
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _report(result: Dictionary) -> void:
	last_message = String(result.get("message", ""))
	refresh()
