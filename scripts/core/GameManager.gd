extends Node

## Autoload: application-level session lifecycle.
## It owns no simulation state; the active GameSession owns all gameplay state.

var session: Node = null
var current_seed: int = 0


func _ready() -> void:
	current_seed = GameSettings.get_default_seed()


func register_session(game_session: Node) -> void:
	session = game_session


func unregister_session(game_session: Node) -> void:
	if session == game_session:
		session = null


func start_new_game(seed_value: int = -1) -> bool:
	if seed_value < 0:
		seed_value = GameSettings.get_default_seed()
	if session == null or not session.has_method("start_new_game"):
		EventBus.notify("No active game session.", GameEnums.NotificationKind.ERROR)
		return false
	var ok: bool = bool(session.call("start_new_game", seed_value))
	if ok:
		current_seed = seed_value
		EventBus.notify(
			Tx.t("New settlement founded. Seed: %d") % seed_value, GameEnums.NotificationKind.SUCCESS
		)
	return ok


func save_game() -> bool:
	if session == null or not session.has_method("serialize"):
		EventBus.notify("No active game session to save.", GameEnums.NotificationKind.ERROR)
		return false
	var state: Dictionary = session.call("serialize")
	var result: Dictionary = SaveManager.save_state(state)
	if bool(result.get("ok", false)):
		EventBus.notify("Game saved.", GameEnums.NotificationKind.SUCCESS)
		return true
	EventBus.notify(String(result.get("error", Tx.t("Save failed."))), GameEnums.NotificationKind.ERROR)
	return false


## Quiet periodic save into the dedicated autosave slot.
func autosave() -> bool:
	if session == null or not session.has_method("serialize"):
		return false
	var result: Dictionary = SaveManager.save_state(session.call("serialize"), "autosave")
	if bool(result.get("ok", false)):
		EventBus.notify("Autosaved.", GameEnums.NotificationKind.INFO)
		return true
	return false


## True while a saved game is being restored: a second Continue/Load click is ignored.
var loading: bool = false


## Continue / Load Game as the player sees it: a loading screen with a real progress bar goes up
## at once, the world is restored behind it stage by stage, and it fades out when the 3D view has
## caught up. Returns false (and does nothing) when a load is already running or fails.
func load_game_with_screen(slot: String = "", on_loaded: Callable = Callable()) -> bool:
	if loading or session == null:
		return false
	if slot != "":
		SaveManager.current_slot = slot
	loading = true
	var screen: LoadingScreen = null
	if DisplayServer.get_name() != "headless":
		screen = LoadingScreen.new()
		screen.title_text = "Loading saved game"
		session.add_child(screen)
		# The screen is opaque, so the world underneath need not be drawn on every progress update.
		get_viewport().disable_3d = true
		screen.set_progress(0.0, Tx.t("Loading saved game…"))
		session.load_progress = screen.set_progress
		# Let the screen appear before the blocking restore starts.
		await get_tree().process_frame
		await get_tree().process_frame
	var started: int = Time.get_ticks_msec()
	var ok: bool = load_game()
	var logic_ms: int = Time.get_ticks_msec() - started
	if ok and on_loaded.is_valid():
		on_loaded.call()
	if screen != null:
		session.load_progress = Callable()
		if ok:
			screen.set_progress(0.96, Tx.t("Building the view…"))
			await get_tree().process_frame
			await get_tree().process_frame
		get_viewport().disable_3d = false
		screen.finish()
	# One line a player can send along when a load feels slow: where the time went.
	print("[load] logic %d ms, view %d ms, total %d ms" % [logic_ms, Time.get_ticks_msec() - started - logic_ms, Time.get_ticks_msec() - started])
	loading = false
	return ok


func load_game() -> bool:
	if session != null and session.has_method("_report_progress"):
		session.call("_report_progress", 0.02, Tx.t("Loading saved game…"))
	var result: Dictionary = SaveManager.load_state()
	if not bool(result.get("ok", false)):
		EventBus.notify(
			String(result.get("error", Tx.t("Load failed."))), GameEnums.NotificationKind.ERROR
		)
		return false
	if session == null or not session.has_method("restore_state"):
		EventBus.notify("No active game session to restore into.", GameEnums.NotificationKind.ERROR)
		return false
	var state: Dictionary = result["state"]
	var ok: bool = bool(session.call("restore_state", state))
	if not ok:
		EventBus.notify(
			Tx.t("Save could not be applied to the active session."), GameEnums.NotificationKind.ERROR
		)
		return false
	current_seed = int(state.get("map_seed", current_seed))
	EventBus.notify("Game loaded.", GameEnums.NotificationKind.SUCCESS)
	return true


func get_session() -> Node:
	return session
