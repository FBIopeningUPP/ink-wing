extends Control

const BATTLE_SCENE: String = "res://scenes/main/main.tscn"
const TITLE_SCENE: String = "res://scenes/ui/title_screen.tscn"

@onready var money_label: Label = $TopBar/MoneyLabel
@onready var progress_label: Label = $TopBar/ProgressLabel
@onready var aces_label: Label = $AcesLabel
@onready var island_button: Array[Button] = [
	$IslandsLayer/Island1Button,
	$IslandsLayer/Island2Button,
	$IslandsLayer/Island3Button,
	$IslandsLayer/Island4Button,
]
@onready var damage_button: Button = $UpgradeBar/DamageButton
@onready var armor_button: Button = $UpgradeBar/ArmorButton
@onready var speed_button: Button = $UpgradeBar/SpeedButton
@onready var reset_button: Button = $ResetButton
@onready var back_button: Button = $BackButton
@onready var recruit_button: Button = $RecruitButton

@onready var info_label: Label = $InfoLabel

var _reset_armed: bool = false

func _ready() -> void:
	CampaignManager.campaign_changed.connect(_refresh_ui)
	
	for i: int in island_button.size():
		var idx: int = i
		island_button[i].pressed.connect(func() -> void: _launch_island(idx))
		island_button[i].mouse_entered.connect(func() -> void: _on_island_hovered(idx))
		island_button[i].mouse_exited.connect(_on_island_unhovered)
	
	damage_button.pressed.connect(func() -> void: _buy_upgrade("damage"))
	armor_button.pressed.connect(func() -> void: _buy_upgrade("armor"))
	speed_button.pressed.connect(func() -> void: _buy_upgrade("speed"))
	reset_button.pressed.connect(_on_reset_pressed)
	back_button.pressed.connect(_on_back_pressed)
	recruit_button.pressed.connect(_on_recruit_pressed)
	
	_refresh_ui()
	queue_redraw()

func _exit_tree() -> void:
	if CampaignManager.campaign_changed.is_connected(_refresh_ui):
		CampaignManager.campaign_changed.disconnect(_refresh_ui)
	
func _draw() -> void:
	var line_color: Color = Color(0.17, 0.18, 0.27, 0.45)
	for i: int in island_button.size() - 1:
		var a: Vector2 = island_button[i].position + island_button[i].size * 0.5
		var b: Vector2 = island_button[i + 1].position + island_button[i + 1].size * 0.5
		draw_dashed_line(a, b, line_color, 3, 10)

func _refresh_ui() -> void:
	money_label.text = "$ %d" % CampaignManager.campaign_money
	
	var captured_count: int = 0
	for i: int in CampaignManager.ISLANDS.size():
		var island: Dictionary = CampaignManager.ISLANDS[i]
		var id: String = str(island["id"])
		var label: String = str(island["name"])
		var captured: bool = CampaignManager.is_captured(id)
		var unlocked: bool = i < CampaignManager.unlocked_islands
		if captured:
			captured_count += 1
			island_button[i].text = "%s (captured)" % label
			island_button[i].modulate = Color("#2a9d8f")
			island_button[i].disabled = false
		elif unlocked:
			island_button[i].text = label
			island_button[i].modulate = Color.WHITE
			island_button[i].disabled = false
		else:
			island_button[i].text = "Locked - %s" % label
			island_button[i].modulate = Color(1, 1, 1, 0.45)
			island_button[i].disabled = true
	
	if CampaignManager.is_campaign_complete():
		progress_label.text = "Campaign complete - all islands secured!"
	elif CampaignManager.last_event.is_empty():
		progress_label.text = "Islands: %d / %d" % [captured_count, CampaignManager.ISLANDS.size()]
	else:
		progress_label.text = CampaignManager.last_event
	
	_refresh_upgrade_button(damage_button, "Damage", "damage")
	_refresh_upgrade_button(armor_button, "Armor", "armor")
	_refresh_upgrade_button(speed_button, "Speed", "speed")
	_refresh_aces()

func _refresh_aces() -> void:
	var roster: PackedStringArray = PackedStringArray()
	var has_fallen_ace: bool = false
	for ace: Dictionary in CampaignManager.aces:
		var ace_name: String = str(ace.get("name", "?"))
		if not bool(ace.get("alive", true)):
			roster.append("%s - lost" % ace_name)
			has_fallen_ace = true
			continue
		var level: int = int(ace.get("level", 1))
		var kills: int = int(ace.get("kills", 0))
		roster.append("%s Lv.%d - %d kills" % [ace_name, level, kills])
	aces_label.text = "Aces\n" + "  ".join(roster)
	
	if not has_fallen_ace:
		recruit_button.text = "Aces Full"
		recruit_button.disabled = true
	else:
		recruit_button.text = "Recruit Ace ($%d)" % CampaignManager.RECRUIT_COST
		recruit_button.disabled = CampaignManager.campaign_money < CampaignManager.RECRUIT_COST
	
func _refresh_upgrade_button(button: Button, title: String, key: String) -> void:
	var level: int = CampaignManager.get_upgrade_level(key)
	if level >= 5:
		button.text = "%s MAX" % title
		button.disabled = true
		return
	var cost: int = CampaignManager.get_upgrade_cost(key)
	button.text = "%s Lv.%d ($%d)" % [title, level, cost]
	button.disabled = CampaignManager.campaign_money < cost
	
func _buy_upgrade(key: String) -> void:
	if CampaignManager.buy_upgrade(key):
		AudioManager.play_confirm()

func _on_island_hovered(index: int) -> void:
	var island: Dictionary = CampaignManager.ISLANDS[index]
	var island_name: String = str(island["name"])
	if index >= CampaignManager.unlocked_islands:
		info_label.text = "%s - locked" % island_name
		return
	var island_id: String = str(island["id"])
	var region: Dictionary = RegionDirector.get_region_config(island_id)
	var boss: UnitData = region["boss_data"] as UnitData
	var boss_name: String = boss.display_name if boss != null else "?"
	if CampaignManager.is_captured(island_id):
		info_label.text = "%s - captured  - boss: %s" % [island_name, boss_name]
	else:
		info_label.text = "%s - reward $%d - boss: %s" % [island_name, int(island["reward"]), boss_name]

func _on_island_unhovered() -> void:
	info_label.text = ""

func _launch_island(index: int) -> void:
	if index >= CampaignManager.unlocked_islands:
		return
	var island: Dictionary = CampaignManager.ISLANDS[index]
	CampaignManager.selected_island_id = str(island["id"])
	AudioManager.play_click()
	get_tree().change_scene_to_file(BATTLE_SCENE)

func _on_reset_pressed() -> void:
	if not _reset_armed:
		_reset_armed = true
		reset_button.text = "Confirm?"
		AudioManager.play_click()
		get_tree().create_timer(3.0).timeout.connect(_disarm_reset)
		return
	AudioManager.play_click()
	_reset_armed = false
	reset_button.text = "Reset"
	CampaignManager.reset_campaign()

func _disarm_reset() -> void:
	if not is_inside_tree():
		return
	_reset_armed = false
	reset_button.text = "Reset"

func _on_recruit_pressed() -> void:
	if CampaignManager.recruit_ace():
		AudioManager.play_confirm()

func _on_back_pressed() -> void:
	AudioManager.play_click()
	CampaignManager.selected_island_id = ""
	get_tree().change_scene_to_file(TITLE_SCENE)
