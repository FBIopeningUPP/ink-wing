extends Node

const SFX_SHOOT: AudioStream = preload("res://assets/audio/sfx/impactPunch_medium_000.ogg")
const SFX_EXPLOSION: Array[AudioStream] = [
	preload("res://assets/audio/sfx/explosionCrunch_000.ogg"),
	preload("res://assets/audio/sfx/explosionCrunch_001.ogg"),
	preload("res://assets/audio/sfx/explosionCrunch_002.ogg"),
]
const SFX_CLICK: AudioStream = preload("res://assets/audio/sfx/click_002.ogg")
const SFX_CONFIRM: AudioStream = preload("res://assets/audio/sfx/confirmation_001.ogg")
const JINGLE_WIN: AudioStream = preload("res://assets/audio/music/Pizzicato jingles/jingles_PIZZI00.ogg")
const JINGLE_LOSE: AudioStream = preload("res://assets/audio/music/Pizzicato jingles/jingles_PIZZI02.ogg")

const POOL_SIZE: int = 12
const SETTINGS_PATH: String = "user://settings.cfg"

signal mute_changed(muted: bool)

var _players: Array[AudioStreamPlayer] = []
var _next_index: int = 0
var _muted: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i: int in POOL_SIZE:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	_load_settings()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		toggle_mute()
		get_viewport().set_input_as_handled()

func play_shoot() -> void:
	_play(SFX_SHOOT, -14, randf_range(0.95, 1.18))

func play_explosion(big: bool = false) -> void:
	var stream: AudioStream = SFX_EXPLOSION[randi() % SFX_EXPLOSION.size()]
	var vol: float = -3 if big else -8
	var pitch: float = randf_range(0.75, 0.9) if big else randf_range(0.95, 1.15)
	_play(stream, vol, pitch)

func play_click() -> void:
	_play(SFX_CLICK, -8, 1)

func play_confirm() -> void:
	_play(SFX_CONFIRM, -8, 1)
	
func play_battle_end(player_won: bool) -> void:
	_play(JINGLE_WIN if player_won else JINGLE_LOSE, -4, 1)

func _play(stream: AudioStream, volume_db: float, pitch_scale: float) -> void:
	if stream == null:
		return
	var player: AudioStreamPlayer = _players[_next_index]
	_next_index = (_next_index + 1) % POOL_SIZE
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.play()

func toggle_mute() -> void:
	set_muted(not _muted)

func set_muted(muted: bool) -> void:
	if _muted == muted:
		return
	_muted = muted
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), _muted)
	_save_settings()
	mute_changed.emit(_muted)
	if not _muted:
		play_click()

func is_muted() -> bool:
	return _muted

func _load_settings() -> void:
	var config: ConfigFile = ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	_muted = bool(config.get_value("audio", "muted", false))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), _muted)

func _save_settings() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("audio", "muted", _muted)
	config.save(SETTINGS_PATH)
