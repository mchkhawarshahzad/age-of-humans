class_name TestMenus
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Save, load and settings dialogs")
	var hud: HUD = session.hud
	# Named saves
	var slot: String = SaveManager.named_slot("Test Save / One?")
	a.check(slot == "named:Test Save  One", "save names are made file-safe: " + slot)
	SaveManager.current_slot = slot
	a.check(GameManager.save_game(), "a named save is written")
	# Continue / Load restores the saved world, not the current one.
	var wood_saved: int = session.resource_manager.get_quantity("wood")
	var civ_saved: String = session.player_civ
	var load_slot: String = SaveManager.named_slot("Continue Check")
	SaveManager.current_slot = load_slot
	a.check(GameManager.save_game(), "a save to continue from is written")
	var menu_slot: String = session.main_menu.latest_save_slot()
	a.check(menu_slot != "" and session.main_menu.has_any_save(), "the menu offers Continue once a save exists (%s)" % menu_slot)
	session.resource_manager.debit_rations(0, "test")
	var transaction := ResourceTransaction.create("test_change", "test")
	transaction.add_credit("wood", 25)
	session.resource_manager.try_apply(transaction)
	a.check(session.resource_manager.get_quantity("wood") != wood_saved, "the world changes after the save")
	SaveManager.current_slot = load_slot
	a.check(GameManager.load_game(), "loading the saved slot succeeds")
	a.equal(session.resource_manager.get_quantity("wood"), wood_saved, "Continue restores the saved stockpile")
	a.equal(session.player_civ, civ_saved, "and the saved civilization")
	SaveManager.current_slot = slot
	var found: bool = false
	for entry: Dictionary in SaveManager.list_saves():
		if String(entry["slot"]) == slot and not String(entry["stamp"]).is_empty():
			found = true
	a.check(found, "the save appears in the list with a date and time")
	# Dialog flow: saving over an existing name needs a second confirmation
	var dialog: SaveLoadDialog = hud.save_dialog
	dialog.open_for("save", "Test Save  One")
	a.check(dialog.visible and dialog.save_button.visible, "save dialog opens")
	dialog._on_save_pressed()
	a.check(dialog.visible and dialog.save_button.text == "Overwrite" and dialog.message_label.text.contains("already exists"), "existing name asks before overwriting")
	dialog._on_save_pressed()
	a.check(not dialog.visible, "confirming overwrites and closes the dialog")
	dialog.open_for("save", "")
	dialog.name_edit.text = "   "
	dialog._on_save_pressed()
	a.check(dialog.visible and dialog.message_label.text != "", "an empty name is refused")
	dialog.close_modal()
	dialog.open_for("load")
	a.check(not dialog.save_button.visible and dialog.list_box.get_child_count() >= 1, "load dialog lists saved games")
	dialog.close_modal()
	DirAccess.remove_absolute(SaveManager.path_for(slot))
	SaveManager.current_slot = "slot1"
	# Settings
	var settings: SettingsDialog = hud.settings_dialog
	settings.open_modal()
	a.check(settings.visible and settings.sliders.size() == 3, "settings has effects, music and speech sliders")
	a.check(settings.speed_selector != null and settings.cursor_selector != null, "settings has speed and cursor controls")
	a.check(settings.name_edit != null and settings.color_selector.item_count == Models3D.PLAYER_COLORS.size(), "settings has player name and colour")
	a.check(settings.key_buttons.size() == KeyBindings.ACTIONS.size(), "every shortcut can be rebound")
	a.check(settings.custom_controls.size() == 5 and settings.graphics_selector.item_count == GraphicsQuality.NAMES.size(), "settings has the custom graphics controls and every quality level")
	settings.close_modal()
	# Key bindings
	KeyBindings.reset_all()
	a.check(KeyBindings.resolve(KEY_H) == KEY_H, "default keys are unchanged")
	a.check(KeyBindings.rebind("help", KEY_COMMA) == "", "help can move to comma")
	a.check(KeyBindings.resolve(KEY_COMMA) == KEY_H and KeyBindings.resolve(KEY_H) == -1, "comma now acts as help and H does nothing")
	a.check(KeyBindings.rebind("research", KEY_COMMA) != "", "a key in use cannot be given twice")
	a.check(KeyBindings.rebind("research", KEY_W) != "", "reserved keys are refused")
	KeyBindings.reset_all()
	a.check(KeyBindings.resolve(KEY_H) == KEY_H, "keys reset to default")
	# Cursors
	for style: String in CursorStyles.STYLES:
		if style != "default":
			a.check(CursorStyles.texture(style) != null, "cursor '%s' is drawn" % style)
