class_name EnemyAI
extends Node

const PLANE_SCENE: PackedScene = preload("res://scenes/units/plane.tscn")
const FIGHTER_DATA: UnitData = preload("res://resources/units/fighter.tres")
const BOMBER_DATA: UnitData = preload("res://resources/units/bomber.tres")
const GUNSHIP_DATA: UnitData = preload("res://resources/units/gunship.tres")

@export var spawn_interval: float = 11
@export var think_interval: float = 0.6
@export var max_enemy_planes: int = 6

var _spawn_timer: float = 3
var _think_timer: float = 0
var _spawn_index: int = 0

func _process(delta: float) -> void:
	if not GameManager.battle_active:
		return
	
	_spawn_timer -= delta
	if _spawn_timer <= 0:
		_spawn_timer = spawn_interval
		_try_spawn_plane()
	
	_think_timer -= delta
	if _think_timer <= 0:
		_think_timer = think_interval
		_update_orders()

func _try_spawn_plane() -> void:
	var factories: Array[Node] = get_tree().get_nodes_in_group("enemy_factories")
	if factories.is_empty():
		return
	
	var current_plans: Array[Node] = get_tree().get_nodes_in_group("enemy_planes")
	if current_plans.size() >= max_enemy_planes:
		return
	
	var factory: Node2D = factories[0] as Node2D
	if factory == null or not is_instance_valid(factory):
		return
	
	var cycle: Array[UnitData] = [FIGHTER_DATA, BOMBER_DATA, FIGHTER_DATA, GUNSHIP_DATA]
	var data: UnitData = cycle[_spawn_index % cycle.size()]
	_spawn_index += 1
	
	var plane: PlaneUnit = PLANE_SCENE.instantiate() as PlaneUnit
	plane.data = data
	plane.team = GameManager.Team.ENEMY
	plane.global_position = factory.global_position + Vector2(-40, 20)
	plane.rotation = PI
	get_tree().current_scene.add_child(plane)

func _update_orders() -> void:
	var player_hq: Area2D = _get_first_in_group(&"player_hq")
	var enemy_hq: Area2D = _get_first_in_group(&"enemy_hq")
	
	for node: Node in get_tree().get_nodes_in_group("enemy_planes"):
		var plane: PlaneUnit = node as PlaneUnit
		if plane == null or not is_instance_valid(plane) or plane.data == null:
			continue
		
		if plane.ammo <= 0:
			var enemy_airfield: Area2D = _get_first_in_group(&"enemy_airfields")
			if enemy_airfield != null:
				plane.set_path(PackedVector2Array([enemy_airfield.global_position]))
			elif enemy_hq != null:
				plane.set_path(PackedVector2Array([enemy_hq.global_position]))
			continue
		
		match plane.data.kind:
			UnitData.UnitKind.FIGHTER:
				_order_fighter(plane, enemy_hq)
			UnitData.UnitKind.BOMBER:
				if player_hq != null:
					plane.set_chase_target(player_hq)
			UnitData.UnitKind.GUNSHIP:
				_order_gunship(plane, player_hq, enemy_hq)

func _order_fighter(plane: PlaneUnit, enemy_hq: Area2D) -> void:
	var target: Area2D = _find_player_plane(plane.global_position, true)
	if target == null:
		target = _find_player_plane(plane.global_position, false)
	
	if target != null:
		plane.set_chase_target(target)
	elif enemy_hq != null:
		plane.set_path(PackedVector2Array([enemy_hq.global_position]))

func _order_gunship(plane: PlaneUnit, player_hq: Area2D, enemy_hq: Area2D) -> void:
	var nearby: Area2D = _find_player_plane(plane.global_position, false)
	if nearby != null and plane.global_position.distance_to(nearby.global_position) <= 320:
		plane.set_chase_target(nearby)
	elif player_hq != null:
		plane.set_chase_target(player_hq)
	elif enemy_hq != null:
		plane.set_path(PackedVector2Array([enemy_hq.global_position]))

func _find_player_plane(from_pos: Vector2, bombers_only: bool) -> Area2D:
	var best: Area2D = null
	var best_dist: float = INF
	
	for node: Node in get_tree().get_nodes_in_group("player_planes"):
		var candidate: PlaneUnit = node as PlaneUnit
		if candidate == null or not is_instance_valid(candidate):
			continue
		if bombers_only and (candidate.data == null or candidate.data.kind != UnitData.UnitKind.BOMBER):
			continue
		var dist: float = from_pos.distance_to(candidate.global_position)
		if dist < best_dist:
			best_dist = dist
			best = candidate
		
	return best

func _get_first_in_group(group_name: StringName) -> Area2D:
	var nodes: Array[Node] = get_tree().get_nodes_in_group(group_name)
	if nodes.is_empty():
		return null
	return nodes[0] as Area2D
