extends Control

const BATTLE_SCENE: String = "res://scenes/ui/campaign_map.tscn"
const SKIRMISH_SCENE: String = "res://scenes/main/main.tscn"

@onready var play_button: Button = $Center/Box/PlayButton
@onready var skirmish_button: Button = $Center/Box/SkirmishButton

func _ready() -> void:
	var crosshair: Texture2D = load("res://assets/crosshairs/PNG/Dark/crosshair-001.png")
	if crosshair != null:
		Input.set_custom_mouse_cursor(crosshair, Input.CURSOR_ARROW, crosshair.get_size() * 0.5)
	play_button.pressed.connect(_on_play_pressed)
	skirmish_button.pressed.connect(_on_skirmish_pressed)

func _on_play_pressed() -> void:
	AudioManager.play_click()
	get_tree().change_scene_to_file(BATTLE_SCENE)

func _on_skirmish_pressed() -> void:
	CampaignManager.selected_island_id = ""
	AudioManager.play_click()
	get_tree().change_scene_to_file(SKIRMISH_SCENE)
