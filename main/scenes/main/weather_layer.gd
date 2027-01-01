class_name WeatherLayer
extends Node2D

const MAP_WIDTH: float = 1280
const MAP_HEIGHT: float = 720

var _clouds: Array[Dictionary] = []
var _rain_drops: Array[Vector2] = []
var _is_storm: bool = false
var _cloud_color: Color = Color(1, 1, 1, 0.28)
var _cloud_speed_mult: float = 1

func _ready() -> void:
	var island_id: String = CampaignManager.selected_island_id
	var cloud_count: int = 5
	
	match island_id:
		"mist_bay":
			cloud_count = 9
			_cloud_color = Color(0.95, 0.97, 0.99, 0.42)
			_cloud_speed_mult = 0.7
		"iron_reef":
			cloud_count = 4
			_cloud_color = Color(0.96, 0.93, 0.88, 0.24)
			_cloud_speed_mult = 1.1
		"storm_citadel":
			cloud_count = 0
			_cloud_color = Color(0.45, 0.50, 0.58, 0.35)
			_cloud_speed_mult = 1
			_is_storm = true
		_:
			cloud_count = 5
			_cloud_color = Color(1, 1, 1, 0.26)
			_cloud_speed_mult = 1
	
	for i: int in cloud_count:
		_clouds.append({
			"pos": Vector2(randf_range(0, MAP_WIDTH), randf_range(40, MAP_HEIGHT - 40)),
			"radius": randf_range(38, 72),
			"speed": randf_range(14, 28) * _cloud_speed_mult
		})
	
	if _is_storm:
		for i: int in 90:
			_rain_drops.append(Vector2(randf_range(0, MAP_WIDTH), randf_range(0, MAP_HEIGHT)))

func _process(delta: float) -> void:
	for cloud: Dictionary in _clouds:
		var pos: Vector2 = cloud["pos"] as Vector2
		var speed: float = float(cloud["speed"])
		var radius: float = float(cloud["radius"])
		pos.x += speed * delta
		if pos.x - radius * 2 > MAP_WIDTH:
			pos.x = -radius * 2
			pos.y = randf_range(40, MAP_HEIGHT - 40)
		cloud["pos"] = pos
	
	if _is_storm:
		var wind: Vector2 = Vector2(-140, 520) * delta
		for i: int in _rain_drops.size():
			var drop: Vector2 = _rain_drops[i] + wind
			if drop.y > MAP_HEIGHT:
				drop.y = -12
				drop.x = randf_range(0, MAP_WIDTH + 180)
			if drop.x < -20:
				drop.x = MAP_WIDTH + 20
			_rain_drops[i] = drop
	
	queue_redraw()

func _draw() -> void:
	for cloud: Dictionary in _clouds:
		var p: Vector2 = cloud["pos"] as Vector2
		var r: float = float(cloud["radius"])
		draw_circle(p, r, _cloud_color)
		draw_circle(p + Vector2(r * 0.65, r * 0.12), r * 0.72, _cloud_color)
		draw_circle(p + Vector2(-r * 0.65, r * 0.18), r * 0.65, _cloud_color)
	
	if _is_storm:
		var rain_color: Color = Color(0.18, 0.24, 0.34, 0.35)
		for drop: Vector2 in _rain_drops:
			draw_line(drop, drop + Vector2(-6, 22), rain_color, 1.5)
