class_name  RegionDirector
extends Node

const PLANE_SCENE: PackedScene = preload("res://scenes/units/plane.tscn")
const BOSS_AIRSHIP: UnitData = preload("res://resources/units/boss_airship.tres")
const BOSS_STEALTH: UnitData = preload("res://resources/units/boss_stealth.tres")
const BOSS_BATTLESHIP: UnitData = preload("res://resources/units/boss_battleship.tres")
const BOSS_FORTRESS: UnitData = preload("res://resources/units/boss_fortress.tres")

signal boss_spawned(boss: PlaneUnit)

@export var boss_spawn_delay: float = 105

var _boss_spawned: bool = false
var _boss_timer: float = 18
var _active_region: Dictionary = {}

func _ready() -> void:
	_boss_timer = boss_spawn_delay
	_active_region = _get_region_config(CampaignManager.selected_island_id)
	# Skirmish has no region and no boss.
	_boss_spawned = CampaignManager.selected_island_id.is_empty()
	
	var bg: ColorRect = get_parent().get_node_or_null("PaperBackground") as ColorRect
	if bg != null:
		bg.color = _active_region["bg_color"] as Color
	
	var ai: EnemyAI = get_parent().get_node_or_null("EnemyAI") as EnemyAI
	if ai != null:
		ai.spawn_interval = float(_active_region["spawn_interval"])
		ai.max_enemy_planes = int(_active_region["max_enemy_planes"])

func _process(delta: float) -> void:
	if _boss_spawned or not GameManager.battle_active:
		return
	_boss_timer -= delta
	if _boss_timer <= 0:
		_boss_spawned = true
		_spawn_boss()

func _spawn_boss() -> void:
	var boss_data: UnitData = _active_region["boss_data"] as UnitData
	if boss_data == null:
		return
	
	var boss: PlaneUnit = PLANE_SCENE.instantiate() as PlaneUnit
	boss.data = boss_data
	boss.team = GameManager.Team.ENEMY
	boss.global_position = Vector2(1180, 180)
	boss.rotation = PI
	boss.scale = Vector2.ONE * 1.45
	get_tree().current_scene.add_child(boss)
	boss_spawned.emit(boss)
	AudioManager.play_explosion(true)

func _get_region_config(island_id: String) -> Dictionary:
	match island_id:
		"mist_bay":
			return {
				"bg_color": Color("#e5aeae"),
				"spawn_interval": 10,
				"max_enemy_planes": 7,
				"boss_data": BOSS_STEALTH,
			}
		"iron_reef":
			return {
				"bg_color": Color("#e8e0d5"),
				"spawn_interval": 9,
				"max_enemy_planes": 7,
				"boss_data": BOSS_BATTLESHIP,
			}
		"storm_citadel":
			return {
				"bg_color": Color("#cfd6df"),
				"spawn_interval": 8,
				"max_enemy_planes": 8,
				"boss_data": BOSS_FORTRESS,
			}
		_:
			return {
				"bg_color": Color("#f4efe1"),
				"spawn_interval": 11,
				"max_enemy_planes": 6,
				"boss_data": BOSS_AIRSHIP,
			}
