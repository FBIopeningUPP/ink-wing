extends Control

const BATTLE_SCENE: String = "res://scenes/ui/campaign_map.tscn"
const SKIRMISH_SCENE: String = "res://scenes/main/main.tscn"

@onready var play_button: Button = $Center/Box/PlayButton
@onready var skirmish_button: Button = $Center/Box/SkirmishButton
@onready var mute_label: Label = $MuteLabel

func _ready() -> void:
	var crosshair: Texture2D = load("res://assets/crosshairs/PNG/Dark/crosshair-001.png")
	if crosshair != null:
		Input.set_custom_mouse_cursor(crosshair, Input.CURSOR_ARROW, crosshair.get_size() * 0.5)
	play_button.pressed.connect(_on_play_pressed)
	AudioManager.mute_changed.connect(_on_mute_changed)
	_on_mute_changed(AudioManager.is_muted())
	skirmish_button.pressed.connect(_on_skirmish_pressed)

func _exit_tree() -> void:
	if AudioManager.mute_changed.is_connected(_on_mute_changed):
		AudioManager.mute_changed.disconnect(_on_mute_changed)
	
func _on_mute_changed(muted: bool) -> void:
	mute_label.text = "Sound muted - M to unmute" if muted else "Sound on - M to mute"

func _on_play_pressed() -> void:
	AudioManager.play_click()
	get_tree().change_scene_to_file(BATTLE_SCENE)

func _on_skirmish_pressed() -> void:
	CampaignManager.selected_island_id = ""
	AudioManager.play_click()
	get_tree().change_scene_to_file(SKIRMISH_SCENE)
