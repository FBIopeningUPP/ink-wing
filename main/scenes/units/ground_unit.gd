class_name GroundUnit
extends Area2D

signal destroyed(unit: GroundUnit)

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/weapons/projectile.tscn")
const EXPLOSION_SCENE: PackedScene = preload("res://scenes/weapons/explosion.tscn")

@export var data: UnitData
@export var team: GameManager.Team = GameManager.Team.ENEMY
@export var click_radius: float = 36

@onready var sprite: Sprite2D = $Sprite2D
@onready var health_bar: Node2D = $HealthBar
@onready var health_fill: ColorRect = $HealthBar/Fill

var hp: float = 100
var max_hp: float = 100
var _fire_cooldown: float = 0
var _fill_max_width: float = 46
var _base_modulate: Color = Color.WHITE
var _hit_flash_timer: float = 0

func _ready() -> void:
	_fill_max_width = health_fill.size.x
	health_bar.top_level = true
	health_bar.global_rotation = 0.0
	health_bar.global_position = global_position
	
	_apply_data()
	
	if team == GameManager.Team.PLAYER:
		add_to_group("player_units")
		add_to_group("player_ground")
		health_fill.color = Color("#2a9d8f")
	else:
		add_to_group("enemy_units")
		add_to_group("enemy_ground")
		health_fill.color = Color("#e63946")
		sprite.modulate = Color("#f4a261")
	
	_base_modulate = sprite.modulate
	
	if data != null and data.kind == UnitData.UnitKind.HQ:
		add_to_group("player_hq" if team == GameManager.Team.PLAYER else "enemy_hq")
	elif data != null and data.kind == UnitData.UnitKind.FACTORY:
		add_to_group("player_factories" if team == GameManager.Team.PLAYER else "enemy_factories")

func _physics_process(delta: float) -> void:
	health_bar.global_position = global_position
	_process_weapons(delta)
	
	if _hit_flash_timer > 0:
		_hit_flash_timer -= delta
		if _hit_flash_timer <= 0:
			sprite.modulate = _base_modulate

func get_team() -> GameManager.Team:
	return team

func is_ground_unit() -> bool:
	return true

func get_click_radius() -> float:
	return click_radius

func take_damage(amount: float) -> void:
	if hp <= 0:
		return
	hp = maxf(hp - amount, 0)
	_hit_flash_timer = 0.07
	sprite.modulate = Color(2, 2, 2, 1)
	_update_health_bar()
	if hp <= 0:
		_die()

func _apply_data() -> void:
	if data == null:
		return
	max_hp = data.max_hp
	hp = max_hp
	if data.texture != null:
		sprite.texture = data.texture
	_update_health_bar()

func _process_weapons(delta: float) -> void:
	if _fire_cooldown > 0:
		_fire_cooldown -= delta
	if data == null or data.damage_vs_air <= 0 or _fire_cooldown > 0:
		return
	
	var target: Area2D = _find_nearest_enemy_plane()
	if target == null:
		return
	
	var shot: Projectile = PROJECTILE_SCENE.instantiate() as Projectile
	shot.global_position = global_position
	shot.rotation = (target.global_position - global_position).angle()
	shot.team = team
	shot.speed = data.projectile_speed
	shot.damage_vs_air = data.damage_vs_air
	shot.damage_vs_ground = 0
	get_tree().current_scene.add_child(shot)
	
	_fire_cooldown = 1 / maxf(data.fire_rate, 0.1)

func _find_nearest_enemy_plane() -> Area2D:
	var enemy_group : StringName = &"enemy_planes" if team == GameManager.Team.PLAYER else &"player_planes"
	var best_target: Area2D = null
	var best_distance: float = data.fire_range
	
	for node: Node in get_tree().get_nodes_in_group(enemy_group):
		var candidate: Area2D = node as Area2D
		if candidate == null or not is_instance_valid(candidate):
			continue
		var dist: float = global_position.distance_to(candidate.global_position)
		if dist <= best_distance:
			best_distance = dist
			best_target = candidate
	return best_target

func _update_health_bar() -> void:
	var ratio: float = clampf(hp / maxf(max_hp, 1), 0, 1)
	health_fill.size.x = _fill_max_width * ratio

func _die() -> void:
	if team == GameManager.Team.ENEMY and data != null:
		GameManager.add_money(data.bounty)
	if data != null and data.kind == UnitData.UnitKind.HQ:
		GameManager.end_battle(team == GameManager.Team.ENEMY)
	
	destroyed.emit(self)
	var boom: Explosion = EXPLOSION_SCENE.instantiate() as Explosion
	boom.global_position = global_position
	boom.target_scale = 2.6 if (data != null and data.kind == UnitData.UnitKind.HQ) else 1.9
	get_tree().current_scene.add_child(boom)
	AudioManager.play_explosion(true)
	queue_free()
