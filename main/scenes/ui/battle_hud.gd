class_name BattleHUD
extends CanvasLayer

const PLANE_SCENE: PackedScene = preload("res://scenes/units/plane.tscn")
const FIGHTER_DATA: UnitData = preload("res://resources/units/fighter.tres")
const BOMBER_DATA: UnitData = preload("res://resources/units/bomber.tres")
const GUNSHIP_DATA: UnitData = preload("res://resources/units/gunship.tres")
const BATTLE_SCENE: String = "res://scenes/main/main.tscn"
const CAMPAIGN_SCENE: String = "res://scenes/ui/campaign_map.tscn"

@onready var money_label: Label = $TopBar/MoneyLabel
@onready var time_label: Label = $TopBar/TimeLabel
@onready var paused_label: Label = $TopBar/PausedLabel

@onready var buy_fighter_button: Button = $BuyBar/BuyFighterButton
@onready var buy_bomber_button: Button = $BuyBar/BuyBomberButton
@onready var buy_gunship_button: Button = $BuyBar/BuyGunshipButton

@onready var plane_panel: PanelContainer = $PlanePanel
@onready var plane_name_label: Label = $PlanePanel/VBox/NameLabel
@onready var plane_hp_label: Label = $PlanePanel/VBox/HpLabel
@onready var plane_ammo_label: Label = $PlanePanel/VBox/AmmoLabel

@onready var end_overlay: CenterContainer = $EndOverlay
@onready var result_label: Label = $EndOverlay/Box/ResultLabel
@onready var restart_button: Button = $EndOverlay/Box/RestartButton

var _selected_plane: PlaneUnit = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	GameManager.money_changed.connect(_on_money_changed)
	GameManager.pause_changed.connect(_on_pause_changed)
	GameManager.battle_ended.connect(_on_battle_ended)
	
	buy_fighter_button.pressed.connect(func() -> void: _buy_plane(FIGHTER_DATA))
	buy_bomber_button.pressed.connect(func() -> void: _buy_plane(BOMBER_DATA))
	buy_gunship_button.pressed.connect(func() -> void: _buy_plane(GUNSHIP_DATA))
	restart_button.pressed.connect(_on_restart_pressed)
	
	var path_controller: PathController = get_parent().get_node_or_null("PathController") as PathController
	if path_controller != null:
		path_controller.plane_selected.connect(_on_plane_selected)
	
	_on_money_changed(GameManager.money)
	_on_pause_changed(get_tree().paused)
	plane_panel.visible = false
	end_overlay.visible = false

func _exit_tree() -> void:
	if GameManager.money_changed.is_connected(_on_money_changed):
		GameManager.money_changed.disconnect(_on_money_changed)
	if GameManager.pause_changed.is_connected(_on_pause_changed):
		GameManager.pause_changed.disconnect(_on_pause_changed)
	if GameManager.battle_ended.is_connected(_on_battle_ended):
		GameManager.battle_ended.disconnect(_on_battle_ended)
	_disconnect_selected_plane()

func _process(delta: float) -> void:
	var remaining_seconds: int = max(0, int(ceilf(GameManager.BATTLE_DURATION - GameManager.battle_time)))
	var minutes: int = remaining_seconds / 60
	var seconds: int = remaining_seconds % 60
	time_label.text = "%02d:%02d" % [minutes, seconds]
	time_label.modulate = Color("#e63496")

func _on_money_changed(new_amount: int) -> void:
	money_label.text = "$ %d" % new_amount
	buy_fighter_button.disabled = new_amount < FIGHTER_DATA.cost
	buy_bomber_button.disabled = new_amount < BOMBER_DATA.cost
	buy_gunship_button.disabled = new_amount < GUNSHIP_DATA.cost

func _on_pause_changed(paused: bool) -> void:
	paused_label.visible = paused

func _on_plane_selected(plane: PlaneUnit) -> void:
	_disconnect_selected_plane()
	if plane == null or not is_instance_valid(plane):
		plane_panel.visible = false
		return
	
	_selected_plane = plane
	_selected_plane.stats_changed.connect(_on_selected_plane_stats_changed)
	_selected_plane.destroyed.connect(_on_selected_plane_destroyed)
	_on_selected_plane_stats_changed(_selected_plane)
	plane_panel.visible = true

func _on_selected_plane_stats_changed(plane: PlaneUnit) -> void:
	if plane != _selected_plane or not is_instance_valid(plane):
		return
	var title: String = plane.data.display_name if plane.data != null else "Plane"
	if not plane.pilot_name.is_empty():
		var ace: Dictionary = CampaignManager.get_ace(plane.pilot_name)
		var lvl: int = int(ace.get("level",1))
		title = "%s - %s Lv.%d" % [title, plane.pilot_name, lvl]
	plane_name_label.text = title
	plane_hp_label.text = "HP: %d / %d" % [int(ceilf(plane.hp)), int(plane.max_hp)]
	plane_ammo_label.text = "Ammo: %d / %d" % [plane.ammo, plane.max_ammo]
	
func _on_selected_plane_destroyed(_plane: PlaneUnit) -> void:
	_disconnect_selected_plane()
	plane_panel.visible = false

func _disconnect_selected_plane() -> void:
	if _selected_plane != null and is_instance_valid(_selected_plane):
		if _selected_plane.stats_changed.is_connected(_on_selected_plane_stats_changed):
			_selected_plane.stats_changed.disconnect(_on_selected_plane_stats_changed)
		if _selected_plane.destroyed.is_connected(_on_selected_plane_destroyed):
			_selected_plane.destroyed.disconnect(_on_selected_plane_destroyed)
	_selected_plane = null

func _buy_plane(data: UnitData) -> void:
	if not GameManager.battle_active:
		return
	var airfields: Array[Node] = get_tree().get_nodes_in_group("player_airfields")
	if airfields.is_empty():
		return
	var airfield: Node2D = airfields[0] as Node2D
	if airfield == null or not is_instance_valid(airfield):
		return
	if not GameManager.spend_money(data.cost):
		return
	AudioManager.play_confirm()
	var plane: PlaneUnit = PLANE_SCENE.instantiate() as PlaneUnit
	plane.data = data
	plane.team = GameManager.Team.PLAYER
	plane.global_position = airfield.global_position + Vector2(36.0, -24.0)
	plane.rotation = 0
	get_tree().current_scene.add_child(plane)

func _on_battle_ended(player_won: bool) -> void:
	var result_text: String = "VICTORY" if player_won else "DEFEAT"
	if GameManager.battle_time >= GameManager.BATTLE_DURATION:
		result_text = "TIME UP - %s" % result_text
	result_label.text = result_text
	result_label.modulate = Color("#2a9d8f") if player_won else Color("#e63946")
	end_overlay.visible = true
	AudioManager.play_battle_end(player_won)
	if player_won and not CampaignManager.selected_island_id.is_empty():
		var reward: int = CampaignManager.get_island_reward(CampaignManager.selected_island_id)
		CampaignManager.capture_island(CampaignManager.selected_island_id, reward)
		CampaignManager.try_counter_attack(0.35)
	elif not player_won and not CampaignManager.selected_island_id.is_empty():
		CampaignManager.try_counter_attack(1)

func _on_restart_pressed() -> void:
	get_tree().paused = false
	var target_scene: String = BATTLE_SCENE if CampaignManager.selected_island_id.is_empty() else CAMPAIGN_SCENE
	get_tree().change_scene_to_file(target_scene)
