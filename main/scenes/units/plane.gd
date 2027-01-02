class_name PlaneUnit
extends Area2D

signal destroyed(plane: PlaneUnit)
signal stats_changed(plane: PlaneUnit)

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/weapons/projectile.tscn")
const EXPLOSION_SCENE: PackedScene = preload("res://scenes/weapons/explosion.tscn")
const SMOKE_TEXTURE: Texture2D = preload("res://assets/planes/Vector/effect_smoke_trail_0.svg")

@export var data: UnitData
@export var waypoint_reach_distance: float = 20
@export var team: GameManager.Team = GameManager.Team.PLAYER

@onready var sprite: Sprite2D = $Sprite2D
@onready var shadow: Sprite2D = $Shadow
@onready var path_line: Line2D = $PathLine
@onready var health_bar: Node2D = $HealthBar
@onready var health_fill: ColorRect = $HealthBar/Fill

var hp: float = 100
var max_hp: float = 100
var ammo: int = 20
var max_ammo: int = 20
var speed: float = 130
var turn_speed: float = 4.5
var orbit_radius: float = 48
var pilot_name: String = ""
var selected: bool = false
var _waypoints: Array[Vector2] = []
var _orbit_center: Vector2 = Vector2.ZERO
var _is_orbiting: bool = true
var _shadow_offset: Vector2 = Vector2(8, 12)
var _fire_cooldown: float = 0
var _fill_max_width: float = 34
var _chase_target: Area2D = null
var _base_modulate: Color = Color.WHITE
var _hit_flash_timer: float = 0
var _smoke_timer: float = 0

func _ready() -> void:
	_orbit_center = global_position
	_shadow_offset = shadow.position
	_fill_max_width = health_fill.size.x
	
	shadow.top_level = true
	path_line.top_level = true
	path_line.global_position = Vector2.ZERO
	path_line.global_rotation = 0
	health_bar.top_level = true
	health_bar.global_rotation = 0
	
	_apply_data()
	_update_visuals()
	
	if team == GameManager.Team.PLAYER:
		add_to_group("player_planes")
		add_to_group("player_units")
		health_fill.color = Color("#2a9d8f")
		if not CampaignManager.selected_island_id.is_empty():
			var taken: Array[String] = []
			for n: Node in get_tree().get_nodes_in_group("player_planes"):
				var p: PlaneUnit = n as PlaneUnit
				if p != null and p != self and not p.pilot_name.is_empty():
					taken.append(p.pilot_name)
			pilot_name = CampaignManager.pick_free_ace(taken)
	else:
		add_to_group("enemy_planes")
		add_to_group("enemy_units")
		health_fill.color = Color("#e63946")
		sprite.modulate = Color("#f4a261")
		_base_modulate = sprite.modulate

func _physics_process(delta: float) -> void:
	var target: Vector2 = _get_steer_target()
	var desired_angle: float = (target - global_position).angle()
	rotation = rotate_toward(rotation, desired_angle, turn_speed * delta)
	global_position += Vector2.from_angle(rotation) * speed * delta
	
	_update_visuals()
	_process_weapons(delta)
	_update_hit_flash(delta)
	_update_damage_smoke(delta)

func set_selected(value: bool) -> void:
	if selected == value:
		return
	selected = value
	queue_redraw()

func _draw() -> void:
	if not selected:
		return
	draw_arc(Vector2.ZERO, 31.0, 0.0, TAU, 36, Color("#2a9d8f", 0.25), 6.0, true)
	draw_arc(Vector2.ZERO, 31.0, 0.0, TAU, 36, Color("#2a9d8f"), 2.0, true)
	if data == null:
		return
	var cone: float = deg_to_rad(data.fire_cone_degrees)
	draw_line(Vector2.ZERO, Vector2.from_angle(-cone) * data.fire_range, Color("#2a9d8f", 0.22), 1.5)
	draw_line(Vector2.ZERO, Vector2.from_angle(cone) * data.fire_range, Color("#2a9d8f", 0.22), 1.5)
	draw_arc(Vector2.ZERO, data.fire_range, -cone, cone, 28, Color("2a9d8f", 0.35), 1.5, true)
	
func get_team() -> GameManager.Team:
	return team

func is_ground_unit() -> bool:
	return false

func take_damage(amount: float) -> void:
	if hp <= 0:
		return
	hp = maxf(hp - amount, 0)
	_update_health_bar()
	stats_changed.emit(self)
	
	if hp <= 0:
		_die()
	
	_hit_flash_timer = 0.07
	sprite.modulate = Color(2, 2, 2, 1)

func refill_ammo_and_repair(repair_amount: float) -> void:
	var changed: bool = false
	if ammo < max_ammo:
		ammo = max_ammo
		changed = true
	if hp < max_hp:
		hp = minf(hp + repair_amount, max_hp)
		_update_health_bar()
		changed = true
	if changed:
		stats_changed.emit(self)

func _fly_home() -> void:
	var group_name: StringName = &"player_airfields" if team == GameManager.Team.PLAYER else &"enemy_airfields"
	var nearest: Node2D = null
	var nearest_dist: float = INF
	for node: Node in get_tree().get_nodes_in_group(group_name):
		var field: Node2D = node as Node2D
		if field == null:
			continue
		var dist: float = global_position.distance_to(field.global_position)
		if dist < nearest_dist:
			nearest_dist = dist
			nearest = field
	if nearest != null:
		set_path(PackedVector2Array([nearest.global_position]))

func set_path(points: PackedVector2Array) -> void:
	_waypoints.clear()
	_chase_target = null
	for point: Vector2 in points:
		_waypoints.append(point)
	
	if _waypoints.is_empty():
		clear_path()
		return
	
	_is_orbiting = false
	_orbit_center = _waypoints[_waypoints.size() - 1]
	_refresh_path_line()

func queue_waypoint(point: Vector2) -> void:
	if _waypoints.is_empty():
		set_path(PackedVector2Array([point]))
		return
	_waypoints.append(point)
	_orbit_center = point
	_is_orbiting = false
	_refresh_path_line()

func get_last_waypoint() -> Vector2:
	if _waypoints.is_empty():
		return global_position
	return _waypoints[_waypoints.size() - 1]

func set_chase_target(target: Area2D) -> void:
	if target == null or not is_instance_valid(target):
		clear_path()
		return
	_waypoints.clear()
	_chase_target = target
	_is_orbiting = false
	_orbit_center = target.global_position
	_refresh_path_line()

func clear_path() -> void:
	_waypoints.clear()
	_chase_target = null
	_orbit_center = global_position
	_is_orbiting = true
	_refresh_path_line()

func get_click_radius() -> float:
	return 28

func _apply_data() -> void:
	if data == null:
		return
	max_hp = data.max_hp
	hp = max_hp
	max_ammo = data.max_ammo
	ammo = max_ammo
	speed = data.speed
	turn_speed = data.turn_speed
	orbit_radius = data.orbit_radius
	if team == GameManager.Team.PLAYER:
		max_hp *= CampaignManager.get_hp_multiplier()
		hp = max_hp
		speed *= CampaignManager.get_speed_multiplier()
	if data.texture != null:
		sprite.texture = data.texture
		shadow.texture = data.texture
	_update_health_bar()

func _process_weapons(delta: float) -> void:
	if _fire_cooldown > 0:
		_fire_cooldown -= delta
	if data == null or ammo <= 0 or _fire_cooldown > 0:
		return
	
	var target: Area2D = _find_target_in_cone()
	if target == null:
		return
	
	_fire_at(target)

func _find_target_in_cone() -> Area2D:
	var enemy_group: StringName = &"enemy_units" if team == GameManager.Team.PLAYER else &"player_units"
	var best_target: Area2D = null
	var best_distance: float = data.fire_range
	var max_angle: float = deg_to_rad(data.fire_cone_degrees)
	var forward: Vector2 = Vector2.from_angle(rotation)
	
	for node: Node in get_tree().get_nodes_in_group(enemy_group):
		var candidate: Area2D = node as Area2D
		if candidate == null or not is_instance_valid(candidate):
			continue
		
		var is_ground: bool = candidate.has_method("is_ground_unit") and candidate.is_ground_unit()
		var potential_dmg: float = data.damage_vs_ground if is_ground else data.damage_vs_air
		if potential_dmg <= 0:
			continue
		
		var to_target: Vector2 = candidate.global_position - global_position
		var dist: float = to_target.length()
		if dist > best_distance:
			continue
		
		var angle_diff: float = absf(forward.angle_to(to_target))
		if angle_diff <= max_angle:
			best_distance = dist
			best_target = candidate
	
	return best_target

func _fire_at(target: Area2D) -> void:
	var shot: Projectile = PROJECTILE_SCENE.instantiate() as Projectile
	shot.global_position = global_position + Vector2.from_angle(rotation) * 20
	shot.rotation = (target.global_position - global_position).angle()
	shot.team = team
	shot.owner_pilot = pilot_name
	shot.speed = data.projectile_speed
	var dmg_mult: float = 1
	if team == GameManager.Team.PLAYER:
		dmg_mult = CampaignManager.get_damage_multiplier() * CampaignManager.get_ace_damage_mult(pilot_name)
	shot.damage_vs_air = data.damage_vs_air * dmg_mult
	shot.damage_vs_ground = data.damage_vs_ground * dmg_mult
	
	if data.kind == UnitData.UnitKind.BOMBER:
		shot.splash_radius = 64.0
		shot.max_lifetime = data.fire_range / maxf(data.projectile_speed, 1) + 0.15
	
	get_tree().current_scene.add_child(shot)
	
	ammo -= 1
	_fire_cooldown = 1 / maxf(data.fire_rate, 0.1)
	if ammo <= 0:
		_fly_home()
	stats_changed.emit(self)
	AudioManager.play_shoot()

func _die() -> void:
	if team == GameManager.Team.ENEMY and data != null:
		GameManager.add_money(data.bounty)
	elif not pilot_name.is_empty():
		CampaignManager.lose_ace(pilot_name)
	destroyed.emit(self)
	var boom: Explosion = EXPLOSION_SCENE.instantiate() as Explosion
	boom.global_position = global_position
	get_tree().current_scene.add_child(boom)
	AudioManager.play_explosion(false)
	queue_free()

func _get_steer_target() -> Vector2:
	if _chase_target != null:
		if is_instance_valid(_chase_target):
			_orbit_center = _chase_target.global_position
			return _chase_target.global_position
		_chase_target = null
		_orbit_center = global_position
		_is_orbiting = true
	while not _waypoints.is_empty():
		if global_position.distance_to(_waypoints[0]) <= waypoint_reach_distance:
			_waypoints.remove_at(0)
		else:
			return _waypoints[0]
	if not _is_orbiting:
		_is_orbiting = true
	var from_center: Vector2 = global_position - _orbit_center
	var angle: float = from_center.angle() if from_center.length() > 1.0 else rotation
	var tangent_angle: float = angle + 0.6
	return _orbit_center + Vector2.from_angle(tangent_angle) * orbit_radius
	
func _update_visuals() -> void:
	shadow.global_position = global_position + _shadow_offset
	shadow.global_rotation = rotation + PI * 0.5
	health_bar.global_position = global_position
	_refresh_path_line()

func _update_health_bar() -> void:
	var ratio: float = clampf(hp / maxf(max_hp, 1), 0, 1)
	health_fill.size.x = _fill_max_width * ratio

func _refresh_path_line() -> void:
	if _chase_target != null and is_instance_valid(_chase_target):
		path_line.default_color = Color(0.85, 0.15, 0.18, 0.78)
		path_line.points = PackedVector2Array([global_position, _chase_target.global_position])
		return
	path_line.default_color = Color(0.168627, 0.176471, 0.258824, 0.705882)
	if _waypoints.is_empty():
		path_line.clear_points()
		return
	
	var line_points: PackedVector2Array = PackedVector2Array()
	line_points.append(global_position)
	for point: Vector2 in _waypoints:
		line_points.append(point)
	path_line.points = line_points
	
func _update_hit_flash(delta: float) -> void:
	if _hit_flash_timer > 0:
		_hit_flash_timer -= delta
		if _hit_flash_timer <= 0:
			sprite.modulate = _base_modulate
	if team == GameManager.Team.PLAYER:
		health_fill.color = Color("#e9c46a") if ammo <= 0 else Color("#2a9d8f")
	
func _update_damage_smoke(delta: float) -> void:
	if max_hp <= 0 or hp > max_hp * 0.4:
		return
	_smoke_timer -= delta
	if _smoke_timer >0:
		return
	_smoke_timer = 0.18
	
	var puff: Sprite2D = Sprite2D.new()
	puff.texture = SMOKE_TEXTURE
	puff.global_position = global_position - Vector2.from_angle(rotation) * 16
	puff.scale = Vector2.ONE * 0.55
	puff.modulate = Color(1, 1, 1, 0.55)
	get_tree().current_scene.add_child(puff)
	
	var tween: Tween = puff.create_tween()
	tween.set_parallel(true)
	tween.tween_property(puff, "scale", Vector2.ONE * 1.15, 0.45)
	tween.tween_property(puff, "modulate:a", 0, 0.45)
	tween.chain().tween_callback(puff.queue_free)
