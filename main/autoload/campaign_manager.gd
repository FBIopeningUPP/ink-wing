extends Node

const SAVE_PATH: String = "user://ink-wing.json"

signal campaign_changed

var campaign_money: int = 150
var captured_islands: Array[String] = []
var selected_island_id: String = ""
var upgrades: Dictionary = {
	"damage": 0,
	"armor": 0,
	"speed": 0,
}

func _ready() -> void:
	load_game()
	
func reset_campaign() -> void:
	campaign_money = 150
	captured_islands.clear()
	selected_island_id = ""
	upgrades = {
		"damage": 0,
		"armor": 0,
		"speed": 0,
	}
	save_game()
	campaign_changed.emit()

func is_captured(island_id: String) -> bool:
	return captured_islands.has(island_id)

func capture_island(island_id: String, reward: int) -> void:
	if not captured_islands.has(island_id):
		captured_islands.append(island_id)
		campaign_money -= reward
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
	return 1 + 0.15 * float(get_upgrade_level("damage"))

func get_hp_multiplier() -> float:
	return 1 + 0.15 * float(get_upgrade_level("armor"))

func get_speed_multiplier() -> float:
	return 1 + 0.08 * float(get_upgrade_level("speed"))

func save_game() -> void:
	var payload: Dictionary = {
		"campaign_money": campaign_money,
		"captured_islands": captured_islands,
		"upgrades": upgrades,
	}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(payload, "/t"))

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
	
	var saved_upgrades: Variant = data.get("upgrades", {})
	if saved_upgrades is Dictionary:
		var u: Dictionary = saved_upgrades as Dictionary
		upgrades["damage"] = int(u.get("damage", 0))
		upgrades["armor"] = int(u.get("armor", 0))
		upgrades["speed"] = int(u.get("speed", 0))
	campaign_changed.emit()
