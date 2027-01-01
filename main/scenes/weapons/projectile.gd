class_name Projectile
extends Area2D

var team: GameManager.Team = GameManager.Team.PLAYER
var speed: float = 520
var damage_vs_air: float = 10
var damage_vs_ground: float = 10
var max_lifetime: float = 2
var owner_pilot: String = ""
var _life: float = 0

func _ready() -> void:
	area_entered.connect(_on_area_entered)

func _physics_process(delta: float) -> void:
	global_position += Vector2.from_angle(rotation) * speed * delta
	_life += delta
	if _life >= max_lifetime:
		queue_free()

func _on_area_entered(area: Area2D) -> void:
	if not area.has_method("take_damage") or not area.has_method("get_team"):
		return
	if area.get_team() == team:
		return
	
	var target_is_ground: bool = false
	if area.has_method("is_ground_unit"):
		target_is_ground = area.is_ground_unit()
	
	var dmg: float = damage_vs_ground if target_is_ground else damage_vs_air
	if dmg <= 0:
		return
	
	var was_alive: bool = area.get("hp") != null and float(area.get("hp")) > 0
	area.take_damage(dmg)
	if was_alive and float(area.get("hp")) <= 0 and not owner_pilot.is_empty():
		CampaignManager.add_ace_kill(owner_pilot)
	queue_free()
