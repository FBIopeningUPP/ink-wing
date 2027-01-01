class_name PathController
extends Node2D

signal plane_selected(plane: PlaneUnit)

@export var min_drag_distance: float = 16

@onready var preview_line: Line2D = $PreviewLine

var _active_plane: PlaneUnit = null
var _selected_plane: PlaneUnit = null
var _is_dragging: bool = false
var _queue_mode: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	preview_line.top_level = true
	preview_line.global_position = Vector2.ZERO
	preview_line.global_rotation = 0
	preview_line.clear_points()

func _process(delta: float) -> void:
	if _selected_plane != null and not is_instance_valid(_selected_plane):
		_selected_plane = null
	if _active_plane == null:
		return
	if not is_instance_valid(_active_plane):
		_reset_drag()
		return
	if not _is_dragging:
		return
	
	_update_preview(get_global_mouse_position())

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cancel_order"):
		_handle_cancel(get_global_mouse_position())
		return
	
	if event.is_action_pressed("select_drag"):
		_handle_press(get_global_mouse_position())
		return
	
	if event.is_action_released("select_drag") and _active_plane != null:
		_handle_release(get_global_mouse_position())
		return
	
	if event is InputEventMouseMotion and _active_plane != null:
		_handle_drag(get_global_mouse_position())
	
func _handle_press(mouse_pos: Vector2) -> void:
	var plane: PlaneUnit = _find_player_plane_at(mouse_pos)
	if plane == null:
		_clear_selection(true)
		return
	_select_plane(plane)
	_active_plane = plane
	_is_dragging = false
	_queue_mode = Input.is_key_pressed(KEY_SHIFT)
	preview_line.clear_points()

func _select_plane(plane: PlaneUnit) -> void:
	if _selected_plane == plane:
		return
	_clear_selection()
	_selected_plane = plane
	plane.set_selected(true)
	plane_selected.emit(plane)

func _clear_selection(notify: bool = false) -> void:
	if _selected_plane != null and is_instance_valid(_selected_plane):
		_selected_plane.set_selected(false)
	_selected_plane = null
	if notify:
		plane_selected.emit(null)

func _handle_drag(mouse_pos: Vector2) -> void:
	if not is_instance_valid(_active_plane):
		_reset_drag()
		return
	
	if not _is_dragging and _active_plane.global_position.distance_to(mouse_pos) >= min_drag_distance:
		_is_dragging = true
	
	if _is_dragging:
		_update_preview(mouse_pos)

func _update_preview(mouse_pos: Vector2) -> void:
	if _queue_mode:
		preview_line.points = PackedVector2Array([_active_plane.get_last_waypoint(), mouse_pos])
		return
	_active_plane.set_path(PackedVector2Array([mouse_pos]))
	preview_line.points = PackedVector2Array([_active_plane.global_position, mouse_pos])

func _handle_release(mouse_pos: Vector2) -> void:
	var plane: PlaneUnit = _active_plane
	var was_dragging: bool = _is_dragging
	var queue_mode: bool = _queue_mode
	
	_reset_drag()
	
	if not is_instance_valid(plane):
		return
	
	if not was_dragging:
		return
	
	if queue_mode:
		plane.queue_waypoint(mouse_pos)
		return
	
	var enemy: Area2D = _find_enemy_unit_at(mouse_pos)
	if enemy != null:
		plane.set_chase_target(enemy)
	else:
		plane.set_path(PackedVector2Array([mouse_pos]))

func _handle_cancel(mouse_pos: Vector2) -> void:
	if _active_plane != null:
		var plane: PlaneUnit = _active_plane
		_reset_drag()
		if is_instance_valid(plane):
			plane.clear_path()
		return
	
	var plane: PlaneUnit = _find_player_plane_at(mouse_pos)
	if plane != null:
		plane.clear_path()

func _reset_drag() -> void: 
	_active_plane = null
	_is_dragging = false
	_queue_mode = false
	preview_line.clear_points()

func _find_player_plane_at(world_pos: Vector2) -> PlaneUnit:
	var best_plane: PlaneUnit = null
	var best_distance: float = INF
	
	for node: Node in get_tree().get_nodes_in_group("player_planes"):
		var plane: PlaneUnit = node as PlaneUnit
		if plane == null:
			continue
		var distance: float = plane.global_position.distance_to(world_pos)
		if distance <= plane.get_click_radius() and distance < best_distance:
			best_distance = distance
			best_plane = plane
		
	return best_plane

func _find_enemy_unit_at(world_pos: Vector2) -> Area2D:
	var best_enemy: Area2D = null
	var best_distance: float = INF
	
	for node: Node in get_tree().get_nodes_in_group("enemy_units"):
		var enemy: Area2D = node as Area2D
		if enemy == null or not is_instance_valid(enemy):
			continue
		var radius: float = 34
		if enemy.has_method("get_click_radius"):
			radius = enemy.get_click_radius()
		var distance: float = enemy.global_position.distance_to(world_pos)
		if distance <= radius and distance < best_distance:
			best_distance = distance
			best_enemy = enemy
	
	return best_enemy
