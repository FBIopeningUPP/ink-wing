extends Control

const BATTLE_SCENE: String = "res://scenes/ui/campaign_map.tscn"

@onready var play_button: Button = $Center/Box/PlayButton

func _ready() -> void:
	var crosshair: Texture2D = load("res://assets/crosshairs/PNG/Dark/crosshair-001.png")
	if crosshair != null:
		Input.set_custom_mouse_cursor(crosshair, Input.CURSOR_ARROW, crosshair.get_size() * 0.5)
	play_button.pressed.connect(_on_play_pressed)

func _on_play_pressed() -> void:
	AudioManager.play_click()
	get_tree().change_scene_to_file(BATTLE_SCENE)
