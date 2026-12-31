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

var _players: Array[AudioStreamPlayer] = []
var _next_index: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i: int in POOL_SIZE:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)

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
