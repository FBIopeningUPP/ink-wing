extends Node2D

func _ready() -> void:
	GameManager.start_battle(200)
	var crosshair: Texture2D = load("res://assets/crosshairs/PNG/Dark/crosshair-001.png")
	if crosshair != null:
		Input.set_custom_mouse_cursor(crosshair, Input.CURSOR_ARROW, crosshair.get_size() * 0.5)
