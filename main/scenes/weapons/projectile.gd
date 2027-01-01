class_name Projectile
extends Area2D

const EXPLOSION_SCENE: PackedScene = preload("res://scenes/weapons/explosion.tscn")

var team: GameManager.Team = GameManager.Team.PLAYER
var speed: float = 520
var damage_vs_air: float = 10
var damage_vs_ground: float = 10
var max_lifetime: float = 2
var owner_pilot: String = ""
var splash_radius: float = 0.0
var _life: float = 0
var _exploded: bool = false

func _ready() -> void:
	area_entered.connect(_on_area_entered)

func _physics_process(delta: float) -> void:
	if _exploded:
		return
	global_position += Vector2.from_angle(rotation) * speed * delta
	_life += delta
	if _life >= max_lifetime:
		if splash_radius > 0:
			_explode_ground()
		else:
			queue_free()

func _on_area_entered(area: Area2D) -> void:
	if _exploded or not area.has_method("take_damage") or not area.has_method("get_team"):
		return
	if area.get_team() == team:
		return
		
	var target_is_ground: bool = area.has_method("is_ground_unit") and area.is_ground_unit()
	var dmg: float = damage_vs_ground if target_is_ground else damage_vs_air
	if dmg <= 0:
		return
	if splash_radius > 0:
		if target_is_ground:
			_explode_ground()
		return
	_hit(area, dmg)
	queue_free()

func _explode_ground() -> void:
	if _exploded:
		return
	_exploded = true
	var group_name: StringName = &"enemy_ground" if team == GameManager.Team.PLAYER else &"player_ground"
	for node: Node in get_tree().get_nodes_in_group(group_name):
		var unit: Area2D = node as Area2D
		if unit == null or not is_instance_valid(unit):
			continue
		if global_position.distance_to(unit.global_position) > splash_radius:
			continue
		_hit(unit, damage_vs_ground)
	
	var boom: Explosion = EXPLOSION_SCENE.instantiate() as Explosion
	boom.global_position = global_position
	boom.target_scale = 1.5
	get_tree().current_scene.add_child(boom)
	AudioManager.play_explosion(false)
	queue_free()

func _hit(target: Area2D, dmg: float) -> void:
	var was_alive: bool = target.get("hp") != null and float(target.get("hp")) > 0
	target.take_damage(dmg)
	if was_alive and float(target.get("hp")) <= 0 and not owner_pilot.is_empty():
		CampaignManager.add_ace_kill(owner_pilot)
