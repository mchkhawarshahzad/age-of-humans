class_name SfxPlayer
extends Node

## Plays SfxBank sounds from a small pool of players. Sounds are triggered by
## game events; each sound has a minimum gap so busy fights do not clip.
## Press M to mute.

const POOL_SIZE: int = 10
const MIN_GAP: Dictionary = {"swing": 0.12, "hit": 0.1, "arrow": 0.1, "thud": 0.15, "kill": 0.15, "clash": 0.12, "stab": 0.12, "shield": 0.2, "twang": 0.12, "grunt": 0.35, "cry": 0.3, "warcry": 2.0, "splash": 0.3, "treefall": 0.4, "creak": 2.0, "hammer": 0.2, "crackle": 3.0, "clink": 0.3, "door": 0.25, "munch": 0.6, "gulp": 0.6, "snore": 2.5, "bucket": 0.5, "fanfare": 4.0, "gong": 1.5, "cannon": 0.4, "thunder": 3.0}

var muted: bool = false
var volume_db: float = -9.0
var played: int = 0
var music_player: AudioStreamPlayer = null
var music_db: float = -20.0
var music_level: float = 1.0
var effects_level: float = 1.0
## Voices (grunts, cries, war cries) have their own level on top of the effects level.
var speech_level: float = 1.0
const SPEECH_SOUNDS: Array[String] = ["grunt", "cry", "warcry"]
const BASE_MUSIC_DB: float = -20.0
const BASE_EFFECTS_DB: float = -9.0
var _players: Array[AudioStreamPlayer] = []
var _last_played: Dictionary = {}
var _clock: float = 0.0


func set_levels(music: float, effects: float) -> void:
	music_level = clampf(music, 0.0, 1.0)
	effects_level = clampf(effects, 0.0, 1.0)
	music_db = BASE_MUSIC_DB + _to_db(music_level)
	volume_db = BASE_EFFECTS_DB + _to_db(effects_level)
	if music_player != null:
		music_player.volume_db = music_db


static func _to_db(level: float) -> float:
	return -60.0 if level <= 0.001 else 20.0 * log(level) / log(10.0)


func _ready() -> void:
	speech_level = GameSettings.preferences.get_float("speech_level", 1.0)
	set_levels(
		GameSettings.preferences.get_float("music_level", 1.0),
		GameSettings.preferences.get_float("effects_level", 1.0)
	)
	for _i: int in range(POOL_SIZE):
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	for bed_name: String in ["wind", "water", "rain", "downpour", "leaves"]:
		var bed := AudioStreamPlayer.new()
		bed.stream = SfxBank.bed(bed_name)
		bed.volume_db = -80.0
		add_child(bed)
		bed.play()
		# Rain is only a stream that exists while it rains: parked silently until then.
		bed.stream_paused = bed_name == "rain" or bed_name == "downpour"
		_beds[bed_name] = bed
	music_player = AudioStreamPlayer.new()
	music_player.volume_db = music_db
	add_child(music_player)
	# Building the tune takes a moment, so wait until the first frame is drawn.
	_start_music.call_deferred()
	set_process(true)
	set_process_unhandled_input(true)


func _start_music() -> void:
	music_player.stream = SfxBank.music()
	if not muted:
		music_player.play()


var _beds: Dictionary = {}
var _bed_clock: float = 0.0
var _next_bird: float = 8.0
## Optional Callable returning how much water is near the camera (0..1).
var water_probe: Callable = Callable()
var _next_wave: float = 5.0
## Optional Callable returning how many working forges / mills are near the camera: {"forge": n, "mill": n}.
var workshop_probe: Callable = Callable()
var _next_shop: float = 3.0
var _next_wind: float = 12.0
var _next_night: float = 6.0
## Optional Callable returning how much forest is near the camera (0..1).
var forest_probe: Callable = Callable()


func _process(delta: float) -> void:
	_clock += delta
	if _alarm_source != null and _alarm_source.bell_active and _clock >= _next_alarm:
		_next_alarm = _clock + ALARM_INTERVAL
		play("bell", -2.0)
	_fade_rain(delta)
	_bed_clock += delta
	if _bed_clock >= 0.5:
		_bed_clock = 0.0
		_update_beds()
	# Birdsong by day, and only when it is not pouring; crickets, owls and frogs after dark.
	var night_now: float = float(night_probe.call()) if night_probe.is_valid() else 0.0
	var wet_now: float = float(weather_probe.call()) if weather_probe.is_valid() else 0.0
	if _clock >= _next_bird:
		_next_bird = _clock + randf_range(7.0, 20.0)
		if randf() < bird_chance(night_now, wet_now):
			play("bird" if randf() < 0.5 else "bird2", -8.0)
	if _clock >= _next_night:
		_next_night = _clock + randf_range(3.0, 8.0)
		var voice: String = night_voice(night_now, wet_now, float(water_probe.call()) if water_probe.is_valid() else 0.0, randf())
		if voice != "":
			play(voice, -17.0 if voice == "cricket" else -13.0)
	if _clock >= _next_wave:
		_next_wave = _clock + randf_range(4.0, 8.0)
		# Shore waves only when water is near the camera (probe returns 0..1).
		var nearby: float = 1.0
		if water_probe.is_valid():
			nearby = float(water_probe.call())
		if nearby > 0.0:
			play("wave", -26.0 + 12.0 * nearby)
	if _clock >= _next_shop:
		_next_shop = _clock + randf_range(1.2, 2.6)
		if workshop_probe.is_valid():
			var shops: Dictionary = workshop_probe.call()
			if int(shops.get("forge", 0)) > 0:
				play("clink" if randf() < 0.6 else "crackle", -12.0)
			if int(shops.get("mill", 0)) > 0 and randf() < 0.5:
				play("creak", -16.0)
	if _clock >= _next_wind:
		_next_wind = _clock + randf_range(14.0, 30.0)
		var gust_forest: float = float(forest_probe.call()) if forest_probe.is_valid() else 0.0
		play("leaves_gust" if gust_forest > 0.3 and randf() < 0.6 else "wind", -16.0 + 6.0 * wet_now)


## Optional Callables: rain wetness 0..1, danger 0..1 (raiders near the settlement), night 0..1.
var weather_probe: Callable = Callable()
var danger_probe: Callable = Callable()
var night_probe: Callable = Callable()
var _music_adapt_db: float = 0.0
## Rain bed level for a wetness: silent when dry, rising as it pours.
static func rain_bed_db(base_db: float, wet: float) -> float:
	return -80.0 if wet <= 0.02 else base_db - 36.0 + 12.0 * clampf(wet, 0.0, 1.0)


## Light rain and a downpour are two different sounds (a thin patter and a dark roar) that trade places as
## the wetness rises: {"rain": dB, "downpour": dB}, -80 for the one that is not heard.
static func rain_levels(base_db: float, wet: float) -> Dictionary:
	var level: float = rain_bed_db(base_db, wet)
	if level <= -79.0:
		return {"rain": -80.0, "downpour": -80.0}
	var heavy: float = smoothstep(0.7, 1.0, wet)
	return {
		"rain": -80.0 if heavy >= 0.99 else level + linear_to_db(1.0 - heavy),
		"downpour": -80.0 if heavy <= 0.01 else level + 2.0 + linear_to_db(heavy),
	}


## How fast a rain bed fades in or out (decibels a second): about three seconds from silence.
const RAIN_FADE_DB_PER_SECOND: float = 14.0
var _rain_targets: Dictionary = {"rain": -80.0, "downpour": -80.0}
var _rain_now: Dictionary = {"rain": -80.0, "downpour": -80.0}
## Optional `() -> bool`: false while the game is not being played (main menu), which silences the rain.
var rain_gate: Callable = Callable()


## Moves each rain bed towards its target level a little every frame, and parks the stream when silent.
func _fade_rain(delta: float) -> void:
	for bed_name: String in ["rain", "downpour"]:
		if not _beds.has(bed_name):
			continue
		var bed: AudioStreamPlayer = _beds[bed_name] as AudioStreamPlayer
		var target: float = float(_rain_targets[bed_name])
		var now: float = move_toward(float(_rain_now[bed_name]), target, RAIN_FADE_DB_PER_SECOND * delta)
		_rain_now[bed_name] = now
		bed.volume_db = now
		var silent: bool = now <= -79.0 and target <= -79.0
		if silent != bed.stream_paused:
			bed.stream_paused = silent


## How far the music is turned down: under threat it drops so alarms and fighting read clearly,
## at night it softens, in a storm it steps back from the weather.
static func music_adapt_db(danger: float, night: float, wet: float) -> float:
	return -9.0 * clampf(danger, 0.0, 1.0) - 3.0 * clampf(night, 0.0, 1.0) - 2.0 * clampf(wet, 0.0, 1.0)


## How likely a birdsong is right now: full by day, none at night, thinning out in heavy rain.
static func bird_chance(night: float, wet: float) -> float:
	return clampf(1.0 - 1.4 * clampf(night, 0.0, 1.0), 0.0, 1.0) * clampf(1.0 - 0.9 * clampf(wet, 0.0, 1.0), 0.0, 1.0)


## The night animal to call, if any: nothing by day or in the rain, owls and crickets in the dark,
## frogs when water is close. `roll` is a random 0..1.
static func night_voice(night: float, wet: float, water: float, roll: float) -> String:
	if night < 0.5 or wet > 0.35:
		return ""
	if water > 0.2 and roll < 0.3:
		return "frog"
	if roll < 0.55:
		return "cricket"
	if roll < 0.7:
		return "owl"
	return ""


## Thunder lags the flash by distance (about 1 s per 340 m) and gets quieter and duller with it.
static func thunder_delay(distance_m: float) -> float:
	return clampf(distance_m / 340.0, 0.3, 6.0)


## A strike was seen: the thunder arrives after a delay that grows with distance (here random).
func on_lightning() -> void:
	var distance: float = randf_range(140.0, 800.0)
	var delay: float = thunder_delay(distance)
	get_tree().create_timer(delay).timeout.connect(func() -> void: play("thunder", -3.0 - distance / 110.0))


## Ambient beds: a soft wind always, lapping water when the camera is near a shore or river.
func _update_beds() -> void:
	var nearby: float = float(water_probe.call()) if water_probe.is_valid() else 0.0
	var quiet: bool = muted or effects_level <= 0.001
	var wet: float = float(weather_probe.call()) if weather_probe.is_valid() else 0.0
	if _beds.has("wind"):
		# Wind picks up in rain and storms.
		(_beds["wind"] as AudioStreamPlayer).volume_db = -80.0 if quiet else volume_db - 17.0 + 7.0 * wet
	if _beds.has("leaves"):
		var forest: float = float(forest_probe.call()) if forest_probe.is_valid() else 0.0
		(_beds["leaves"] as AudioStreamPlayer).volume_db = -80.0 if (quiet or forest <= 0.02) else volume_db - 27.0 + 11.0 * forest + 4.0 * wet
	var playing: bool = not rain_gate.is_valid() or bool(rain_gate.call())
	_rain_targets = {"rain": -80.0, "downpour": -80.0} if (quiet or not playing) else rain_levels(volume_db, wet)
	if music_player != null:
		var danger: float = float(danger_probe.call()) if danger_probe.is_valid() else 0.0
		var night: float = float(night_probe.call()) if night_probe.is_valid() else 0.0
		_music_adapt_db = lerpf(_music_adapt_db, music_adapt_db(danger, night, wet), 0.35)
		music_player.volume_db = -80.0 if (muted or music_level <= 0.001) else music_db + _music_adapt_db
	if _beds.has("water"):
		(_beds["water"] as AudioStreamPlayer).volume_db = -80.0 if (quiet or nearby <= 0.0) else volume_db - 24.0 + 12.0 * nearby


var _alarm_source: GarrisonSystem = null
var _next_alarm: float = 0.0


func connect_garrison(garrison: GarrisonSystem) -> void:
	_alarm_source = garrison
	garrison.bell_rung.connect(func() -> void:
		play("bell", -2.0)
		_next_alarm = _clock + ALARM_INTERVAL)


## The bell keeps tolling until the player stops it.
const ALARM_INTERVAL: float = 2.4


## Naval gunfire, treaties and decisions have their own sounds.
func connect_diplomacy(naval: NavalAi, diplomacy: DiplomacySystem, decisions: DecisionEvents) -> void:
	naval.shot_fired.connect(func(at: Variant) -> void:
		var db: float = distance_db(at)
		if db > SILENT_DB:
			play("cannon", db))
	diplomacy.treaty_changed.connect(func(_lord: Variant, _status: Variant) -> void: play("gong", -3.0))
	decisions.event_raised.connect(func(_id: Variant) -> void: play("chime", -4.0))


func connect_game(military: MilitarySystem, projectiles: ProjectileSystem) -> void:
	EventBus.building_completed.connect(func(_id: Variant) -> void: play("thud"))
	EventBus.resource_gained.connect(func(id: Variant, _amount: Variant, _reason: Variant) -> void:
		if String(id) == "gold":
			play("coin")
		elif String(id) == "wood":
			play("chop"))
	EventBus.research_completed.connect(func(_tech: Variant) -> void: play("chime", -2.0))
	EventBus.notification.connect(_on_notification)
	EventBus.game_ended.connect(func(won: bool, _progress: Variant) -> void: play("win" if won else "lose"))
	EventBus.command_save_game.connect(func() -> void: play("click"))
	military.attack_performed.connect(func(kind: String, _id: Variant, target: Variant) -> void:
		var near_db: float = distance_db(target)
		if near_db <= SILENT_DB:
			return
		for sound: String in fight_sounds(kind, randf()):
			play(sound, near_db))
	military.unit_routed.connect(func(at: Variant) -> void:
		var rout_db: float = distance_db(at)
		if rout_db > SILENT_DB:
			play("cry", rout_db))
	military.enemy_killed.connect(func(_id: Variant) -> void:
		var near_db: float = distance_db(military.last_death_position)
		if near_db > SILENT_DB:
			play("kill", near_db)
			play("cry", near_db - 3.0))
	military.villager_killed.connect(func(_id: Variant) -> void:
		var near_db: float = distance_db(military.last_death_position)
		if near_db > SILENT_DB:
			play("kill", near_db)
			play("cry", near_db - 6.0))
	projectiles.arrow_fired.connect(func() -> void:
		var near_db: float = distance_db(projectiles.last_shot_position)
		if near_db > SILENT_DB:
			play("arrow", near_db)
			play("twang", near_db - 4.0))


const SILENT_DB: float = -30.0
## Callable returning the listener: a Vector3 (world x, y, camera zoom), or unset.
var listener_probe: Callable = Callable()


## Volume offset for a sound at a world position, from the camera. Full volume
## within the view (about 480 px / zoom), then -6 dB per doubling of distance,
## and silent past SILENT_DB. No listener or an unknown position means full volume.
func distance_db(position: Variant) -> float:
	if not listener_probe.is_valid() or not position is Vector2 or (position as Vector2).x == INF:
		return 0.0
	var listener: Vector3 = listener_probe.call()
	return attenuation_db((position as Vector2).distance_to(Vector2(listener.x, listener.y)), 480.0 / maxf(0.2, listener.z))


static func attenuation_db(distance: float, reference: float) -> float:
	if distance <= reference:
		return 0.0
	return -6.0 * log(distance / reference) / log(2.0)


## Which sounds a blow makes, by attacker kind; roll (0..1) picks the variant.
## Soldiers alternate sword clashes and spear thrusts, sometimes against a
## shield or with a grunt; raiders hit harder; villagers just thump.
static func fight_sounds(kind: String, roll: float) -> Array[String]:
	var sounds: Array[String] = []
	if kind == "soldier":
		sounds.append("clash" if roll < 0.45 else "stab")
		if roll > 0.85:
			sounds.append("shield")
		if fmod(roll * 7.0, 1.0) < 0.3:
			sounds.append("grunt")
	elif kind == "ram" or kind == "catapult":
		sounds.append("thud")
		sounds.append("hit" if kind == "ram" else "swing")
	elif kind == "raider":
		sounds.append("hit")
		sounds.append("shield" if roll < 0.3 else "swing")
		if fmod(roll * 5.0, 1.0) < 0.25:
			sounds.append("warcry")
	else:
		sounds.append("hit")
	return sounds


func _on_notification(text: Variant, kind: Variant) -> void:
	if int(kind) == GameEnums.NotificationKind.ERROR:
		play("horn")
	elif int(kind) == GameEnums.NotificationKind.SUCCESS and is_celebration(String(text)):
		play("win", -9.0)


## Milestones, rank-ups, scenario wins and festivals get a short fanfare.
static func is_celebration(text: String) -> bool:
	for prefix: String in ["Milestone", "Your settlement is now", "Scenario complete", "The villagers celebrate", "The rival stronghold has fallen", "Hito:", "¡Tu asentamiento alcanza", "¡Escenario completado", "¡Los aldeanos celebran", "¡La fortaleza rival ha caído"]:
		if text.begins_with(prefix):
			return true
	return false


func play(name: String, offset_db: float = 0.0) -> void:
	if muted or _players.is_empty():
		return
	var gap: float = float(MIN_GAP.get(name, 0.05))
	if _clock - float(_last_played.get(name, -10.0)) < gap:
		return
	_last_played[name] = _clock
	for player: AudioStreamPlayer in _players:
		if not player.playing:
			player.stream = SfxBank.get_stream(name)
			var voice_db: float = _to_db(speech_level) if SPEECH_SOUNDS.has(name) else 0.0
			player.volume_db = volume_db + offset_db + voice_db + randf_range(-1.5, 1.0)
			player.pitch_scale = randf_range(0.92, 1.08)
			player.play()
			played += 1
			return


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.keycode == KEY_M and not key_event.ctrl_pressed:
			muted = not muted
			if muted:
				music_player.stop()
			else:
				music_player.play()
			EventBus.notify("Sound off." if muted else Tx.t("Sound on."), GameEnums.NotificationKind.INFO)
