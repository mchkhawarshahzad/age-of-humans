class_name TutorialDialog
extends ModalDialog

## A short first-run walkthrough: seven pages, Back / Next / Skip. Shown once per player
## (preference `tutorial_seen`) when the first game begins, and again from the Help window.

const PAGES: Array[Array] = [
	["Welcome, Lord", "You rule a small medieval settlement. Grow it, feed it, and keep it safe from raiders.\n\nThe keep in the middle is your seat. Villagers are people with names, families and jobs: click one to see them, drag a box to select several, right-click to give an order."],
	["Wood first", "Open the Build panel (bottom left), choose Industry and place a Woodcutter Camp beside some trees. Idle villagers take the job automatically.\n\nLogs are hauled to a storehouse or the keep. Build a Storehouse (Industry) when stores fill."],
	["Homes and food", "Houses (Casas) let your people grow. Build Farms, a Mill and a Bakery, or Orchards, Fishing huts and Hunting lodges, to feed everyone.\n\nPopularity falls when people go hungry or are taxed hard; the settlement only grows while folk are content."],
	["Defence", "Raiders come in waves and wolves in winter. Drag a row of Walls, add a Gate, Watch Towers and a Barracks. Select villagers and right-click the barracks to train soldiers; man towers and walls with archers.\n\nMoats slow raiders, platforms and guard posts add archers' fire."],
	["Trade and research", "A Market lets you trade goods for gold (B). A Technology Center unlocks the research tree (T), including Society, which raises popularity and taxes."],
	["Ages", "Your settlement starts in the Tribal Age. Open the Technology window (T) to see what the next age needs: villagers, buildings and technologies. Each age unlocks new buildings (warehouse, trading post, armory, stable, merchant house, siege workshop...) and technologies."],
	["Controls", "WASD or screen edges pan, the wheel zooms, hold Q/E to turn the camera smoothly (middle-mouse drag does too), Page Up/Down tilts it.\n\nSpace pauses, C cycles formations, M mutes, H opens Help, T research, Esc the menu. The Objectives panel (top right) guides your first steps."],
]

var page: int = 0
var body_label: Label = null
var back_button: Button = null
var next_button: Button = null
var skip_button: Button = null
var page_label: Label = null
var localization: LocalizationRepository = null


func setup_dialog(theme: Theme, texts: LocalizationRepository) -> void:
	localization = texts
	setup_modal(_t("tutorial.title", "How to play"), Vector2(620, 380), theme)
	name = "TutorialDialog"
	body_label = Label.new()
	body_label.name = "TutorialBody"
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.custom_minimum_size = Vector2(560, 220)
	body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_label.add_theme_font_size_override("font_size", 16)
	content.add_child(body_label)
	page_label = Label.new()
	page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(page_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	content.add_child(row)
	back_button = make_button(_t("tutorial.back", "Back"))
	back_button.name = "TutorialBack"
	back_button.pressed.connect(func() -> void: go_to(page - 1))
	row.add_child(back_button)
	next_button = make_button(_t("tutorial.next", "Next"))
	next_button.name = "TutorialNext"
	next_button.pressed.connect(func() -> void:
		if page >= PAGES.size() - 1:
			finish()
		else:
			go_to(page + 1))
	row.add_child(next_button)
	skip_button = make_button(_t("tutorial.skip", "Skip"))
	skip_button.name = "TutorialSkip"
	skip_button.pressed.connect(finish)
	row.add_child(skip_button)


func _t(key: String, fallback: String) -> String:
	return localization.translate(key, fallback) if localization != null else fallback


func page_title(index: int) -> String:
	return _t("tutorial.%d.title" % index, String(PAGES[index][0]))


func page_text(index: int) -> String:
	return _t("tutorial.%d.body" % index, String(PAGES[index][1]))


func go_to(index: int) -> void:
	page = clampi(index, 0, PAGES.size() - 1)
	refresh()


func refresh() -> void:
	if body_label == null:
		return
	title_label.text = page_title(page)
	body_label.text = page_text(page)
	page_label.text = "%d / %d" % [page + 1, PAGES.size()]
	back_button.disabled = page == 0
	next_button.text = _t("tutorial.done", "Start playing") if page >= PAGES.size() - 1 else _t("tutorial.next", "Next")


## Closes the walkthrough and remembers that it has been seen.
func finish() -> void:
	GameSettings.preferences.set_value("tutorial_seen", true)
	close_modal()


func open_from_start() -> void:
	page = 0
	open_modal()
