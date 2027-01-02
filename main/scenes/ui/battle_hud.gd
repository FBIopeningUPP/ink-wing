class_name BattleHUD
extends CanvasLayer

const PLANE_SCENE: PackedScene = preload("res://scenes/units/plane.tscn")
const FIGHTER_DATA: UnitData = preload("res://resources/units/fighter.tres")
const BOMBER_DATA: UnitData = preload("res://resources/units/bomber.tres")
const GUNSHIP_DATA: UnitData = preload("res://resources/units/gunship.tres")
const BATTLE_SCENE: String = "res://scenes/main/main.tscn"
const CAMPAIGN_SCENE: String = "res://scenes/ui/campaign_map.tscn"
const TITLE_SCENE: String = "res://scenes/ui/title_screen.tscn"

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
@onready var event_log: VBoxContainer = $EventLog

@onready var menu_button: Button = $MenuButton
@onready var pause_overlay: Control = $PauseOverlay
@onready var resume_button: Button = $PauseOverlay/Center/Box/ResumeButton
@onready var pause_restart_button: Button = $PauseOverlay/Center/Box/RestartButton
@onready var leave_button: Button = $PauseOverlay/Center/Box/LeaveButton

@onready var boss_bar: VBoxContainer = $BossBar
@onready var boss_name_label: Label = $BossBar/BossName
@onready var boss_health: ProgressBar = $BossBar/BossHealth

@onready var ally_hq_health: ProgressBar = $HQBar/AllyHealth
@onready var enemy_hq_health: ProgressBar = $HQBar/EnemyHealth

@onready var summary_label: Label = $EndOverlay/Box/SummaryLabel

@onready var muted_label: Label = $TopBar/MutedLabel

var _selected_plane: PlaneUnit = null
var _boss: PlaneUnit = null
var _kills: int = 0
var _losses: int = 0
var _earned: int = 0

const MAX_LOG_LINES: int = 5
const LOG_LIFETIME: float = 4.5
const LOG_INK: Color = Color("#2f3342")
const LOG_GOOD: Color = Color("#2a9d8f")
const LOG_BAD: Color = Color("#e63946")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	GameManager.money_changed.connect(_on_money_changed)
	GameManager.pause_changed.connect(_on_pause_changed)
	GameManager.battle_ended.connect(_on_battle_ended)
	CampaignManager.ace_leveled_up.connect(_on_ace_leveled_up)
	AudioManager.mute_changed.connect(_on_mute_changed)
	
	buy_fighter_button.pressed.connect(func() -> void: _buy_plane(FIGHTER_DATA))
	buy_bomber_button.pressed.connect(func() -> void: _buy_plane(BOMBER_DATA))
	buy_gunship_button.pressed.connect(func() -> void: _buy_plane(GUNSHIP_DATA))
	restart_button.pressed.connect(_on_restart_pressed)
	
	menu_button.pressed.connect(_on_menu_pressed)
	for button: Button in [buy_fighter_button, buy_bomber_button, buy_gunship_button, menu_button]:
		button.focus_mode = Control.FOCUS_NONE
	resume_button.pressed.connect(_on_resume_pressed)
	pause_restart_button.pressed.connect(_on_pause_restart_pressed)
	leave_button.pressed.connect(_on_leave_pressed)
	
	var path_controller: PathController = get_parent().get_node_or_null("PathController") as PathController
	if path_controller != null:
		path_controller.plane_selected.connect(_on_plane_selected)
	
	var region_director: RegionDirector = get_parent().get_node_or_null("RegionDirector") as RegionDirector
	if region_director != null:
		region_director.boss_spawned.connect(_on_boss_spawned)
	
	_on_mute_changed(AudioManager.is_muted())
	_on_money_changed(GameManager.money)
	_on_pause_changed(get_tree().paused)
	plane_panel.visible = false
	end_overlay.visible = false
	pause_overlay.visible = false
	boss_bar.visible = false
	get_tree().node_added.connect(_on_node_added)
	_watch_existing_units()
	if CampaignManager.selected_island_id.is_empty():
		_log_event("Skirmish - destroy the enemy HQ")
	else:
		_log_event("Destroy the enemy HQ to take the island")

func _exit_tree() -> void:
	if GameManager.money_changed.is_connected(_on_money_changed):
		GameManager.money_changed.disconnect(_on_money_changed)
	if GameManager.pause_changed.is_connected(_on_pause_changed):
		GameManager.pause_changed.disconnect(_on_pause_changed)
	if GameManager.battle_ended.is_connected(_on_battle_ended):
		GameManager.battle_ended.disconnect(_on_battle_ended)
	if CampaignManager.ace_leveled_up.is_connected(_on_ace_leveled_up):
		CampaignManager.ace_leveled_up.disconnect(_on_ace_leveled_up)
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	if AudioManager.mute_changed.is_connected(_on_mute_changed):
		AudioManager.mute_changed.disconnect(_on_mute_changed)
	_disconnect_selected_plane()

func _process(_delta: float) -> void:
	var remaining_seconds: int = maxi(0, int(ceilf(GameManager.BATTLE_DURATION - GameManager.battle_time)))
	var minutes: int = remaining_seconds / 60
	var seconds: int = remaining_seconds % 60
	time_label.text = "%02d:%02d" % [minutes, seconds]
	time_label.modulate = Color("#e63946") if remaining_seconds <= 30 else Color.WHITE
	
	if _boss != null:
		if is_instance_valid(_boss):
			boss_health.value = clampf(_boss.hp / maxf(_boss.max_hp, 1), 0, 1)
		else:
			_boss = null
			boss_bar.visible = false
	ally_hq_health.value = _get_hq_ratio(&"player_hq")
	enemy_hq_health.value = _get_hq_ratio(&"enemy_hq")

func _get_hq_ratio(group_name: StringName) -> float:
	var hqs: Array[Node] = get_tree().get_nodes_in_group(group_name)
	if hqs.is_empty():
		return 0
	var hq: GroundUnit = hqs[0] as GroundUnit
	if hq == null:
		return 0
	return clampf(hq.hp / maxf(hq.max_hp, 1), 0, 1)

func _on_boss_spawned(boss: PlaneUnit) -> void:
	if boss == null or boss.data == null:
		return
	_boss = boss
	boss_name_label.text = boss.data.display_name
	boss_health.value = 1
	boss_bar.visible = true
	_log_event("%s incoming!" % boss.data.display_name, LOG_BAD)

func _on_money_changed(new_amount: int) -> void:
	money_label.text = "$ %d" % new_amount
	buy_fighter_button.disabled = new_amount < FIGHTER_DATA.cost
	buy_bomber_button.disabled = new_amount < BOMBER_DATA.cost
	buy_gunship_button.disabled = new_amount < GUNSHIP_DATA.cost

func _unhandled_input(event: InputEvent) -> void:
	if not GameManager.battle_active:
		return
	if event.is_action_pressed("ui_cancel"):
		_toggle_pause_menu()
		get_viewport().set_input_as_handled()

func _on_pause_changed(paused: bool) -> void:
	paused_label.visible = paused
	if not paused:
		pause_overlay.visible = false
		resume_button.release_focus()

func _on_mute_changed(muted: bool) -> void:
	muted_label.visible = muted

func _on_ace_leveled_up(pilot_name: String, level: int) -> void:
	_log_event("%s reached Lv.%d!" % [pilot_name, level], LOG_GOOD)
	if _selected_plane != null and is_instance_valid(_selected_plane) and _selected_plane.pilot_name == pilot_name:
		_on_selected_plane_stats_changed(_selected_plane)

func _on_menu_pressed() -> void:
	AudioManager.play_click()
	_open_pause_menu()

func _toggle_pause_menu() -> void:
	AudioManager.play_click()
	if pause_overlay.visible:
		_close_pause_menu()
	else:
		_open_pause_menu()

func _open_pause_menu() -> void:
	if not GameManager.battle_active:
		return
	pause_overlay.visible = true
	GameManager.set_paused(true)
	resume_button.grab_focus()

func _close_pause_menu() -> void:
	pause_overlay.visible = false
	resume_button.release_focus()
	GameManager.set_paused(false)

func _on_resume_pressed() -> void:
	AudioManager.play_click()
	_close_pause_menu()

func _on_pause_restart_pressed() -> void:
	AudioManager.play_confirm()
	GameManager.abandon_battle()
	get_tree().change_scene_to_file(BATTLE_SCENE)

func _on_leave_pressed() -> void:
	AudioManager.play_click()
	var target_scene: String = CAMPAIGN_SCENE if not CampaignManager.selected_island_id.is_empty() else TITLE_SCENE
	GameManager.abandon_battle()
	get_tree().change_scene_to_file(target_scene)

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
	if plane.ammo <= 0:
		plane_ammo_label.text += " - Returning"
	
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

func _log_event(text: String, color: Color = LOG_INK) -> void:
	var line: Label = Label.new()
	line.text = text
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_theme_color_override("font_color", color)
	line.add_theme_font_size_override("font_size", 14)
	line.modulate.a = 0.0
	event_log.add_child(line)
	while event_log.get_child_count() > MAX_LOG_LINES:
		var oldest: Node = event_log.get_child(0)
		event_log.remove_child(oldest)
		oldest.queue_free()
	
	var tween: Tween = line.create_tween()
	tween.tween_property(line, "modulate:a", 1.0, 0.18)
	tween.tween_interval(LOG_LIFETIME)
	tween.tween_property(line, "modulate:a", 0.0, 0.5)
	tween.tween_callback(line.queue_free)

func _watch_existing_units() -> void:
	for group_name: StringName in [&"player_planes", &"enemy_planes", &"player_ground", &"enemy_ground"]:
		for node: Node in get_tree().get_nodes_in_group(group_name):
			_watch_unit(node)

func _on_node_added(node: Node) -> void:
	_watch_unit(node)

func _watch_unit(node: Node) -> void:
	if node is PlaneUnit:
		var plane: PlaneUnit = node as PlaneUnit
		if not plane.destroyed.is_connected(_on_unit_destroyed):
			plane.destroyed.connect(_on_unit_destroyed)
	elif node is GroundUnit:
		var ground: GroundUnit = node as GroundUnit
		if not ground.destroyed.is_connected(_on_unit_destroyed):
			ground.destroyed.connect(_on_unit_destroyed)

func _on_unit_destroyed(unit: Area2D) -> void:
	if unit == _boss:
		_boss = null
		boss_bar.visible = false
	var is_player: bool = unit.get_team() == GameManager.Team.PLAYER
	var data: UnitData = unit.get("data") as UnitData
	var bounty: int = data.bounty if data != null else 0
	var unit_name: String = data.display_name if data != null else "Unit"
	
	if is_player:
		_losses += 1
	else:
		_kills += 1
		_earned += bounty
	_refresh_summary()
	
	if unit is PlaneUnit:
		var plane: PlaneUnit = unit as PlaneUnit
		if not plane.pilot_name.is_empty():
			unit_name = "%s (%s)" % [unit_name, plane.pilot_name]
		if is_player:
			_log_event("%s lost" % unit_name, LOG_BAD)
		else:
			_log_event("%s down  +$%d" % [unit_name, bounty], LOG_GOOD)
	elif is_player:
		_log_event("%s destroyed" % unit_name, LOG_BAD)
	else:
		_log_event("%s destroyed  +$%d" % [unit_name, bounty], LOG_GOOD)

func _refresh_summary() -> void:
	summary_label.text = "Kills: %d Losses: %d Bounty: +$%d" % [_kills, _losses, _earned] 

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
	_log_event("%s launched" % data.display_name)

func _on_battle_ended(player_won: bool) -> void:
	if not CampaignManager.selected_island_id.is_empty():
		CampaignManager.last_event = ""
	var result_text: String = "VICTORY" if player_won else "DEFEAT"
	if GameManager.battle_time >= GameManager.BATTLE_DURATION:
		result_text = "TIME UP - %s" % result_text
	result_label.text = result_text
	result_label.modulate = Color("#2a9d8f") if player_won else Color("#e63946")
	_refresh_summary()
	end_overlay.visible = true
	AudioManager.play_battle_end(player_won)
	pause_overlay.visible = false
	plane_panel.visible = false
	restart_button.text = "Back to Map" if not CampaignManager.selected_island_id.is_empty() else "Play Again"
	menu_button.visible = false
	boss_bar.visible = false
	if not CampaignManager.selected_island_id.is_empty():
		var island_text: String = "Island Secured" if player_won else "Island holds"
		_log_event(island_text, LOG_GOOD if player_won else LOG_BAD)

	if player_won and not CampaignManager.selected_island_id.is_empty():
		var island_id: String = CampaignManager.selected_island_id
		var was_captured: bool = CampaignManager.is_captured(island_id)
		CampaignManager.capture_island(island_id)
		if not was_captured:
			CampaignManager.try_counter_attack(0.35, island_id)
			if not CampaignManager.last_event.is_empty():
				_log_event(CampaignManager.last_event, LOG_BAD)
		if CampaignManager.is_campaign_complete():
			result_label.text = "CAMPAIGN COMPLETE"
			_log_event("All islands secured!", LOG_GOOD)
	elif not player_won and not CampaignManager.selected_island_id.is_empty():
		CampaignManager.try_counter_attack(1)
		if not CampaignManager.last_event.is_empty():
			_log_event(CampaignManager.last_event, LOG_BAD)

func _on_restart_pressed() -> void:
	get_tree().paused = false
	var target_scene: String = BATTLE_SCENE if CampaignManager.selected_island_id.is_empty() else CAMPAIGN_SCENE
	get_tree().change_scene_to_file(target_scene)
