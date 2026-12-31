extends Node

enum Team {PLAYER, ENEMY}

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
	if battle_active and not get_tree().paused:
		battle_time += delta
	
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

func end_battle(player_won: bool) -> void:
	if not battle_active:
		return
	battle_active = false
	set_paused(false)
	battle_ended.emit(player_won)
