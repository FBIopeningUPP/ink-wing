extends Node

enum Team {PLAYER, ENEMY}
const BATTLE_DURATION: float = 240
signal money_changed(new_amount: int)
signal pause_changed(paused: bool)
signal battle_ended(player_won: bool)

var money: int = 0:
	set(value):
		money = maxi(value, 0)
		money_changed.emit(money)

var battle_time: float = 0
var battle_active: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
	if not battle_active or get_tree().paused:
		return
	battle_time += delta
	if battle_time >= BATTLE_DURATION:
		_finish_by_timeout()
	
func _unhandled_input(event: InputEvent) -> void:
	if battle_active and event.is_action_pressed("toggle_pause"):
		toggle_pause()

func start_battle(starting_money: int) -> void:
	get_tree().paused = false
	battle_time = 0
	money = starting_money
	battle_active = true
	pause_changed.emit(false)

func toggle_pause() -> void:
	set_paused(not get_tree().paused)

func set_paused(paused: bool) -> void:
	if get_tree().paused == paused:
		return
	get_tree().paused = paused
	pause_changed.emit(paused)

func add_money(amount: int) -> void:
	money += amount

func spend_money(amount: int) -> bool:
	if money < amount:
		return false
	money -= amount
	return true

func _finish_by_timeout() -> void:
	var player_ratio: float = _get_hq_health_ratio(&"player_hq")
	var enemy_ratio: float = _get_hq_health_ratio(&"enemy_hq")
	end_battle(player_ratio > enemy_ratio)

func _get_hq_health_ratio(group_name: StringName) -> float:
	var hqs: Array[Node] = get_tree().get_nodes_in_group(group_name)
	if hqs.is_empty():
		return -1.0
	var hq: GroundUnit = hqs[0] as GroundUnit
	if hq == null:
		return -1.0
	return clampf(hq.hp / maxf(hq.max_hp, 1.0), 0.0, 1.0)

func end_battle(player_won: bool) -> void:
	if not battle_active:
		return
	battle_active = false
	get_tree().paused = true
	battle_ended.emit(player_won)

func abandon_battle() -> void:
	battle_active = false
	set_paused(false)
