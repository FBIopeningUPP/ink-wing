class_name PlaneUnit
extends Area2D

@export var speed: float = 130
@export var turn_speed: float = 4.5
@export var waypoint_reach_distance: float = 20
@export var orbit_radius: float = 48
@export var team: GameManager.Team = GameManager.Team.PLAYER

@onready var sprite: Sprite2D = $Sprite2D
@onready var shadow: Sprite2D = $Shadow
@onready var path_line: Line2D = $PathLine

var _waypoints: Array[Vector2] = []
var _orbit_center: Vector2 = Vector2.ZERO
var _is_orbiting: bool = true
var _shadow_offset: Vector2 = Vector2(8, 12)

func _ready() -> void:
	_orbit_center = global_position
	_shadow_offset = shadow.position
	shadow.top_level = true
	path_line.top_level = true
	path_line.global_position = Vector2.ZERO
	path_line.global_rotation = 0
	_update_shadow()
	_refresh_path_line()

func _physics_process(delta: float) -> void:
	var target: Vector2 = _get_steer_target()
	var desired_angle: float = (target - global_position).angle()
	rotation = rotate_toward(rotation, desired_angle, turn_speed * delta)
	global_position += Vector2.from_angle(rotation) * speed * delta
	
	_update_shadow()
	_refresh_path_line()
	
func set_path(points: PackedVector2Array) -> void:
	_waypoints.clear()
	for point: Vector2 in points:
		_waypoints.append(point)
	
	if _waypoints.is_empty():
		clear_path()
		return
	
	_is_orbiting = false
	_orbit_center = _waypoints[_waypoints.size() - 1]
	_refresh_path_line()

func clear_path() -> void:
	_waypoints.clear()
	_orbit_center = global_position
	_is_orbiting = true
	_refresh_path_line()

func get_click_radius() -> float:
	return 28

func _get_steer_target() -> Vector2:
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

func _update_shadow() -> void:
	shadow.global_position = global_position + _shadow_offset
	shadow.global_rotation = rotation + PI * 0.5

func _refresh_path_line() -> void:
	if _waypoints.is_empty():
		path_line.clear_points()
		return
	
	var line_points: PackedVector2Array = PackedVector2Array()
	line_points.append(global_position)
	for point: Vector2 in _waypoints:
		line_points.append(point)
	path_line.points = line_points
	
