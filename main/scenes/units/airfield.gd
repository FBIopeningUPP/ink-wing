class_name Airfield
extends Area2D

@export var team: GameManager.Team = GameManager.Team.PLAYER
@export var repair_per_second: float = 28
@export var zone_radius: float = 68

func _ready() -> void:
	if team == GameManager.Team.PLAYER:
		add_to_group("player_airfields")
	else:
		add_to_group("enemy_airfields")
	queue_redraw()

func _draw() -> void:
	var ring_color: Color = Color("#2a9d8f", 0.35) if team == GameManager.Team.PLAYER else Color("#e63946", 0.35)
	draw_arc(Vector2.ZERO, zone_radius, 0, TAU, 48, ring_color, 2.5, true)

func _physics_process(delta: float) -> void:
	for area: Area2D in get_overlapping_areas():
		var plane: PlaneUnit = area as PlaneUnit
		if plane == null or not is_instance_valid(plane):
			continue
		if plane.get_team() != team:
			continue
		plane.refill_ammo_and_repair(repair_per_second * delta)

func get_team() -> GameManager.Team:
	return team

func is_ground_unit() -> bool:
	return true

func get_click_radius() -> float:
	return 42
