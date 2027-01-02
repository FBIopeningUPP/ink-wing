extends Node

const SAVE_PATH: String = "user://ink-wing.json"

const ISLANDS: Array[Dictionary] = [
	{"id": "coral_atoll", "name": "Coral Atoll", "reward": 120},
	{"id": "mist_bay", "name": "Mist Bay", "reward": 160},
	{"id": "iron_reef", "name": "Iron Reef", "reward": 200},
	{"id": "storm_citadel", "name": "Storm Citadel", "reward": 300},
]
const RECRUIT_COST: int = 80
const RECRUIT_NAMES: Array[String] = ["June", "Bram", "Sora", "Vale", "Nell", "Enzo", "Fia", "Dax", "Wren"]

signal campaign_changed
signal ace_leveled_up(pilot_name: String, level: int)

var campaign_money: int = 150
var captured_islands: Array[String] = []
var selected_island_id: String = ""
var last_event: String = ""
var unlocked_islands: int = 1
var upgrades: Dictionary = {
	"damage": 0,
	"armor": 0,
	"speed": 0,
}

var aces: Array[Dictionary] = [
	{"name": "Mina", "level": 1, "kills": 0, "alive": true},
	{"name": "Rook", "level": 1, "kills": 0, "alive": true},
	{"name": "Kaito", "level": 1, "kills": 0, "alive": true},
]

func _ready() -> void:
	load_game()
	
func reset_campaign() -> void:
	campaign_money = 150
	captured_islands.clear()
	selected_island_id = ""
	unlocked_islands = 1
	last_event = ""
	upgrades = {
		"damage": 0,
		"armor": 0,
		"speed": 0,
	}
	aces = [
		{"name": "Mina", "level": 1, "kills": 0, "alive": true},
		{"name": "Rook", "level": 1, "kills": 0, "alive": true},
		{"name": "Kaito", "level": 1, "kills": 0, "alive": true},
	]
	save_game()
	campaign_changed.emit()

func is_captured(island_id: String) -> bool:
	return captured_islands.has(island_id)

func get_island_reward(island_id: String) -> int:
	for island: Dictionary in ISLANDS:
		if str(island["id"]) == island_id:
			return int(island["reward"])
	return 150

func capture_island(island_id: String) -> void:
	if captured_islands.has(island_id):
		return
	for i: int in ISLANDS.size():
		if str(ISLANDS[i]["id"]) == island_id:
			unlocked_islands = clampi(maxi(unlocked_islands, i + 2), 1, ISLANDS.size())
			break
	captured_islands.append(island_id)
	campaign_money += get_island_reward(island_id)
	save_game()
	campaign_changed.emit()

func try_counter_attack(chance: float, protected_id: String = "") -> void:
	last_event = ""
	if captured_islands.size() >= ISLANDS.size():
		return
	
	var targets: Array[String] = []
	for id: String in captured_islands:
		if id != protected_id:
			targets.append(id)
	if targets.is_empty() or randf() > chance:
		return
	
	var lost_id: String = targets[randi() % targets.size()]
	captured_islands.erase(lost_id)
	last_event = "Enemy retook %s!" % lost_id.replace("_", " ").capitalize()
	save_game()
	campaign_changed.emit()

func get_upgrade_level(key: String) -> int:
	return int(upgrades.get(key, 0))

func get_upgrade_cost(key: String, base_cost: int = 100) -> int:
	return base_cost * (get_upgrade_level(key) + 1)

func buy_upgrade(key: String, max_level: int = 5, base_cost: int = 100) -> bool:
	var level: int = get_upgrade_level(key)
	if level >= max_level:
		return false
	var cost: int = get_upgrade_cost(key, base_cost)
	if campaign_money < cost:
		return false
	campaign_money -= cost
	upgrades[key] = level + 1
	save_game()
	campaign_changed.emit()
	return true

func get_damage_multiplier() -> float:
	if selected_island_id.is_empty():
		return 1
	return 1 + 0.15 * float(get_upgrade_level("damage"))

func get_hp_multiplier() -> float:
	if selected_island_id.is_empty():
		return 1
	return 1 + 0.15 * float(get_upgrade_level("armor"))

func get_speed_multiplier() -> float:
	if selected_island_id.is_empty():
		return 1
	return 1 + 0.08 * float(get_upgrade_level("speed"))

func get_ace(pilot_name: String) -> Dictionary:
	for ace: Dictionary in aces:
		if str(ace["name"]) == pilot_name:
			return ace
	return {}

func pick_free_ace(taken: Array[String]) -> String:
	for ace: Dictionary in aces:
		var name_str: String = str(ace["name"])
		if bool(ace["alive"]) and not taken.has(name_str):
			return name_str
	return ""
	
func add_ace_kill(pilot_name: String) -> void:
	if selected_island_id.is_empty():
		return
	var ace: Dictionary = get_ace(pilot_name)
	if ace.is_empty() or not bool(ace["alive"]):
		return
	var kills: int = int(ace["kills"]) + 1
	var new_level: int = 1 + kills / 2
	var leveled_up: bool = new_level > int(ace["level"])
	ace["kills"] = kills
	ace["level"] = new_level
	save_game()
	campaign_changed.emit()
	if leveled_up:
		ace_leveled_up.emit(pilot_name, new_level)

func lose_ace(pilot_name: String) -> void:
	if selected_island_id.is_empty():
		return
	var ace: Dictionary = get_ace(pilot_name)
	if ace.is_empty() or not bool(ace["alive"]):
		return
	ace["alive"] = false
	save_game()
	campaign_changed.emit()

func get_ace_damage_mult(pilot_name: String) -> float:
	if selected_island_id.is_empty():
		return 1
	var ace: Dictionary = get_ace(pilot_name)
	if ace.is_empty():
		return 1
	return 1 + 0.1 * float(int(ace["level"]) - 1)

func is_campaign_complete() -> bool:
	for island: Dictionary in ISLANDS:
		if not captured_islands.has(str(island["id"])):
			return false
	return true

func can_recruit_ace() -> bool:
	if campaign_money < RECRUIT_COST:
		return false
	for ace: Dictionary in aces:
		if not bool(ace["alive"]):
			return true
	return false

func recruit_ace() -> bool:
	if not can_recruit_ace():
		return false
	var used_names: Array[String] = []
	for ace: Dictionary in aces:
		used_names.append(str(ace["name"]))
	var new_name: String = ""
	for candidate: String in RECRUIT_NAMES:
		if not used_names.has(candidate):
			new_name = candidate
			break
	if new_name.is_empty():
		return false
	for ace: Dictionary in aces:
		if not bool(ace["alive"]):
			ace["name"] = new_name
			ace["level"] = 1
			ace["kills"] = 0
			ace["alive"] = true
			break
	campaign_money -= RECRUIT_COST
	save_game()
	campaign_changed.emit()
	return true
func save_game() -> void:
	var payload: Dictionary = {
		"campaign_money": campaign_money,
		"captured_islands": captured_islands,
		"unlocked_islands": unlocked_islands,
		"upgrades": upgrades,
		"aces": aces,
	}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(payload, "\t"))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary):
		return
	
	var data: Dictionary = parsed as Dictionary
	campaign_money = int(data.get("campaign_money", 150))
	
	captured_islands.clear()
	var saved_islands: Variant = data.get("captured_islands", [])
	if saved_islands is Array:
		for item: Variant in saved_islands as Array:
			captured_islands.append(str(item))
	
	unlocked_islands = clampi(int(data.get("unlocked_islands", 1)), 1, ISLANDS.size())
	for i: int in ISLANDS.size():
		if captured_islands.has(str(ISLANDS[i]["id"])):
			unlocked_islands = maxi(unlocked_islands, i + 2)
	unlocked_islands = clampi(unlocked_islands, 1, ISLANDS.size())
	var saved_upgrades: Variant = data.get("upgrades", {})
	if saved_upgrades is Dictionary:
		var u: Dictionary = saved_upgrades as Dictionary
		upgrades["damage"] = int(u.get("damage", 0))
		upgrades["armor"] = int(u.get("armor", 0))
		upgrades["speed"] = int(u.get("speed", 0))
	
	var saved_aces: Variant = data.get("aces", [])
	if saved_aces is Array and not (saved_aces as Array).is_empty():
		aces.clear()
		for item: Variant in saved_aces as Array:
			if item is Dictionary:
				aces.append(item as Dictionary)
	
	campaign_changed.emit()
