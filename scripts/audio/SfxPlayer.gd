class_name SfxPlayer
extends Node

## Plays SfxBank sounds from a small pool of players. Sounds are triggered by
## game events; each sound has a minimum gap so busy fights do not clip.
## Press M to mute.

const POOL_SIZE: int = 10
const MIN_GAP: Dictionary = {"swing": 0.12, "hit": 0.1, "arrow": 0.1, "thud": 0.15, "kill": 0.15}

var muted: bool = false
var volume_db: float = -9.0
var played: int = 0
var music_player: AudioStreamPlayer = null
var music_db: float = -20.0
var _players: Array[AudioStreamPlayer] = []
var _last_played: Dictionary = {}
var _clock: float = 0.0


func _ready() -> void:
	for _i: int in range(POOL_SIZE):
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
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


func _process(delta: float) -> void:
	_clock += delta


func connect_game(military: MilitarySystem, projectiles: ProjectileSystem) -> void:
	EventBus.building_completed.connect(func(_id: Variant) -> void: play("thud"))
	EventBus.resource_gained.connect(func(id: Variant, _amount: Variant, _reason: Variant) -> void:
		if String(id) == "gold":
			play("coin")
		elif String(id) == "wood":
			play("chop"))
	EventBus.notification.connect(_on_notification)
	EventBus.game_ended.connect(func(won: bool, _progress: Variant) -> void: play("win" if won else "lose"))
	EventBus.command_save_game.connect(func() -> void: play("click"))
	military.attack_performed.connect(func(kind: String, _id: Variant, _target: Variant) -> void:
		play("hit" if kind == "raider" else "swing"))
	military.enemy_killed.connect(func(_id: Variant) -> void: play("kill"))
	military.villager_killed.connect(func(_id: Variant) -> void: play("kill"))
	projectiles.arrow_fired.connect(func() -> void: play("arrow"))


func _on_notification(_text: Variant, kind: Variant) -> void:
	if int(kind) == GameEnums.NotificationKind.ERROR:
		play("horn")


func play(name: String) -> void:
	if muted or _players.is_empty():
		return
	var gap: float = float(MIN_GAP.get(name, 0.05))
	if _clock - float(_last_played.get(name, -10.0)) < gap:
		return
	_last_played[name] = _clock
	for player: AudioStreamPlayer in _players:
		if not player.playing:
			player.stream = SfxBank.get_stream(name)
			player.volume_db = volume_db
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
			EventBus.notify("Sound off." if muted else "Sound on.", GameEnums.NotificationKind.INFO)
