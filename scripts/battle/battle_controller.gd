extends Node2D
## RTS lane field: select/orders, captures, buildings, pathing, economy.

const BrainScript = preload("res://scripts/battle/lane_brain.gd")
const MatchResearchScript = preload("res://scripts/battle/match_research.gd")

@onready var world: Node2D = $World
@onready var units_root: Node2D = $World/Units
@onready var projectiles_root: Node2D = $World/Projectiles
@onready var fx_root: Node2D = $World/Fx
@onready var camera: Camera2D = $World/Camera2D

@onready var money_label: Label = $UI/TopBar/Row/MoneyLabel
@onready var income_label: Label = $UI/TopBar/Row/IncomeLabel
@onready var wave_label: Label = $UI/TopBar/Row/WaveLabel
@onready var player_base_hp: ProgressBar = $UI/TopBar/Row/PlayerBaseBox/PlayerBaseHP
@onready var enemy_base_hp: ProgressBar = $UI/TopBar/Row/EnemyBaseBox/EnemyBaseHP
@onready var pause_btn: Button = $UI/TopBar/Row/PauseButton
@onready var help_btn: Button = $UI/TopBar/Row/HelpButton
@onready var bottom_panel: PanelContainer = $UI/BottomPanel
@onready var units_tab: Button = $UI/BottomPanel/VBox/Tabs/UnitsTab
@onready var buildings_tab: Button = $UI/BottomPanel/VBox/Tabs/BuildingsTab
@onready var upgrades_tab: Button = $UI/BottomPanel/VBox/Tabs/UpgradesTab
@onready var status_label: Label = $UI/BottomPanel/VBox/Tabs/StatusLabel
@onready var deploy_row: HBoxContainer = $UI/BottomPanel/VBox/UnitsRow
@onready var build_row: HBoxContainer = $UI/BottomPanel/VBox/BuildingsRow
@onready var upgrades_row: HBoxContainer = $UI/BottomPanel/VBox/UpgradesRow
@onready var items_tab: Button = get_node_or_null("UI/BottomPanel/VBox/Tabs/ItemsTab")
@onready var items_row: HBoxContainer = get_node_or_null("UI/BottomPanel/VBox/ItemsRow")
@onready var help_panel: PanelContainer = $UI/HelpPanel
@onready var building_info: PanelContainer = $UI/BuildingInfo
@onready var building_info_title: Label = $UI/BuildingInfo/VBox/Title
@onready var building_info_stats: Label = $UI/BuildingInfo/VBox/Stats
@onready var building_info_progress: ProgressBar = $UI/BuildingInfo/VBox/UpgradeProgress
@onready var building_upgrade_btn: Button = $UI/BuildingInfo/VBox/UpgradeButton
@onready var minimap_panel: PanelContainer = $UI/Minimap
@onready var minimap_draw: ColorRect = $UI/Minimap/MinimapDraw
@onready var select_box: ColorRect = $UI/SelectBox
@onready var enemy_gold_label: Label = $UI/TopBar/Row/EnemyGoldLabel

@onready var result_layer: CanvasLayer = $ResultLayer
@onready var result_title: Label = $ResultLayer/Panel/VBox/Title
@onready var result_sub: Label = $ResultLayer/Panel/VBox/Subtitle
@onready var restart_btn: Button = $ResultLayer/Panel/VBox/Buttons/Restart
@onready var menu_btn: Button = $ResultLayer/Panel/VBox/Buttons/Menu

var balance: BattleBalance
var player_base: BattleBase
var enemy_base: BattleBase
var map: BattleMap

var money: float = 0.0
var economy_level: int = 1
var match_time: float = 0.0
var wave_index: int = 1
var paused: bool = false
var match_over: bool = false

var _deploy_cds: Dictionary = {}
var _deploy_buttons: Dictionary = {}
var _loadout: PackedStringArray = PackedStringArray()
var _buildings_data: Array[BuildingData] = []
var _build_buttons: Dictionary = {}
var _place_data: BuildingData = null
var _ghost: Node2D = null

var enemy_spawn_cd: float = 2.0
var enemy_build_cd: float = 8.0
var enemy_money: float = 0.0 ## alias of team_money[1] for 1v1 HUD/debug
var _enemy_gold_log_cd: float = 0.0
var ffa_mode: bool = false
var team_count: int = 2
var team_money: Array[float] = [0.0, 0.0]
var team_bases: Array = [] ## BattleBase by team index
var _ai_states: Dictionary = {} ## team -> Dictionary
var _ai_commanders: Dictionary = {} ## team -> AiCommander
var item_table: MatchItemTable
var _item_levels: Dictionary = {0: {}, 1: {}, 2: {}, 3: {}}
var _item_buttons: Dictionary = {} ## item_id -> Button
var _item_stat_labels: Dictionary = {} ## item_id -> Label
var _extra_base_bars: Array = [] ## HUD ProgressBars for FFA teams 2/3

var rally_point: Vector2 = Vector2.ZERO
var _selected: Array[CharacterActor] = []
var _capture_points: Array = []

var _box_selecting: bool = false
var _box_start_screen: Vector2 = Vector2.ZERO
var _middle_dragging: bool = false
var _middle_last: Vector2 = Vector2.ZERO
var _right_pressing: bool = false
var _right_panning: bool = false
var _right_press_screen: Vector2 = Vector2.ZERO
var _right_last_screen: Vector2 = Vector2.ZERO
var _attack_move_armed: bool = false
var _pure_move_armed: bool = false
var _last_click_ms: int = 0
var _last_click_unit: CharacterActor = null
var _move_marker: Node2D
var _rally_marker: Node2D
var _focus_marker: Node2D
var _focus_target: Combatant = null
var _sim_mode: bool = false
var _minimap_dots: Node2D
var combat_pool: CombatPool = CombatPool.new()
var _supply_label: Label = null
var _hud_dirty: bool = true
var _hud_money_shown: int = -1
var _hud_supply_shown: String = ""
var _minimap_cd: float = 0.0
var _deploy_ui_cd: float = 0.0
var _income_cache: Dictionary = {} ## team -> float
var _income_cache_cd: float = 0.0
var _home_aura_cd: float = 0.0
var _grace_active: bool = false
var _bottom_tab: String = "units"
var _base_data: BuildingData
var _selected_building: BattleBuilding = null
var _base_selected: bool = false
var enemy_upgrade_cd: float = 12.0
var upgrade_table: UnitUpgradeTable
## team (0/1) -> unit_id -> track -> level
var _unit_upgrade_levels: Dictionary = {0: {}, 1: {}, 2: {}, 3: {}}
var _upgrade_buttons: Dictionary = {} ## "unit|track" -> Button
var _upgrade_stat_labels: Dictionary = {} ## unit_id -> Label
var _unlock_buttons: Dictionary = {} ## unit_id -> Button
var _team_research: Dictionary = {} ## team -> MatchResearch
var _train_queues: Dictionary = {} ## team -> Array[{unit_id, gear, lane, time_left}]
## team -> Array[{item_id, time_left, time_total, next_level}]
var _item_pending: Dictionary = {}
var _research_scroll: ScrollContainer = null
var _research_hud_label: Label = null
var _bottom_panel_open: bool = false
var _bottom_panel_tween: Tween
const BOTTOM_PANEL_OPEN_TOP := -248.0
const BOTTOM_PANEL_OPEN_BOTTOM := -6.0
const BOTTOM_PANEL_CLOSED_TOP := 20.0
const BOTTOM_PANEL_CLOSED_BOTTOM := 262.0
const MINIMAP_OPEN_TOP := -378.0
const MINIMAP_OPEN_BOTTOM := -258.0
const MINIMAP_CLOSED_TOP := -130.0
const MINIMAP_CLOSED_BOTTOM := -12.0
## When the bottom panel is closed, dock keep/building info bottom-left.
const BUILDING_INFO_CLOSED_TOP := -190.0
const BUILDING_INFO_CLOSED_BOTTOM := -18.0
## When the bottom panel is open, dock under the top bar so tabs stay free (1024×576+).
const BUILDING_INFO_TOPDOCK_TOP := 54.0
const BUILDING_INFO_TOPDOCK_BOTTOM := 232.0
const BUILDING_INFO_WIDTH := 220.0
## Opaque TopBar height — camera tucks world edges under this so no void band shows.
const CAMERA_HUD_TOP_PX := 52.0
## Mouse travel below this stays a click (deselect / pick / order); above becomes drag.
const CLICK_DRAG_THRESHOLD_PX := 8.0
const FORMATION_MIN_SPACING_MULT := 0.55
const FORMATION_DEPTH_MULT := 0.9
## Extra depth between frontline and backline ranks (px multiplier on spacing).
const FORMATION_RANK_GAP_MULT := 1.45


func _ready() -> void:
	balance = GameState.balance if GameState.balance else BattleBalance.new()
	TeamColors.apply_from_balance(balance)
	ffa_mode = GameState.is_ffa()
	team_count = 4 if ffa_mode else 2
	upgrade_table = load("res://data/battle/unit_upgrade_table.tres") as UnitUpgradeTable
	if upgrade_table == null:
		upgrade_table = UnitUpgradeTable.new()
	item_table = load("res://data/battle/match_item_table.tres") as MatchItemTable
	if item_table == null:
		item_table = MatchItemTable.new()
	_loadout = GameState.selected_unit_ids.duplicate()
	if _loadout.is_empty():
		_loadout = UnitRoster.DEFAULT_LOADOUT.duplicate()
	_buildings_data = BuildingCatalog.load_all()
	_base_data = BuildingCatalog.load_base()
	_sim_mode = OS.get_cmdline_user_args().has("--battle-sim")
	if not AbilityRunner.self_test_offense_routing():
		push_error("AbilityRunner offense routing self-test failed")
		if _sim_mode:
			get_tree().quit(11)
			return
	_setup_world()
	_setup_markers()
	_setup_ui()
	team_money.clear()
	for _t in team_count:
		team_money.append(float(balance.starting_money))
	money = team_money[0]
	enemy_money = team_money[1] if team_count > 1 else 0.0
	enemy_spawn_cd = balance.enemy_spawn_interval_start
	_init_team_research()
	_init_ai_commanders()
	if ffa_mode and map and map.base_positions.size() > 0:
		rally_point = map.nearest_walkable_world(map.base_positions[0].lerp(map.map_center(), 0.2))
	else:
		rally_point = Vector2(balance.player_base_x + balance.rally_offset_x, balance.field_mid_y())
	_update_rally_marker()
	result_layer.visible = false
	select_box.visible = false
	building_info.visible = false
	_refresh_hud()
	if _sim_mode:
		_run_sim()


func _init_team_research() -> void:
	_team_research.clear()
	_train_queues.clear()
	_item_pending.clear()
	for t in team_count:
		var research := MatchResearch.new()
		research.configure(t)
		_team_research[t] = research
		_train_queues[t] = []
		_item_pending[t] = []


func research_for(team: int) -> MatchResearch:
	if not _team_research.has(team):
		var research := MatchResearch.new()
		research.configure(team)
		_team_research[team] = research
	return _team_research[team] as MatchResearch


func _research_for(team: int) -> MatchResearch:
	return research_for(team)


func _base_level_for(team: int) -> int:
	if team >= 0 and team < team_bases.size():
		var keep: BattleBase = team_bases[team]
		if keep and is_instance_valid(keep) and not keep.is_dead:
			return keep.level
	return 1


func _init_ai_commanders() -> void:
	_ai_commanders.clear()
	_ai_states.clear()
	for t in range(1, team_count):
		var cmd := AiCommander.new()
		cmd.configure(self, t)
		_ai_commanders[t] = cmd
		_ai_states[t] = {
			"spawn_cd": 2.0 + float(t),
			"build_cd": 4.0 + float(t),
			"upgrade_cd": 10.0 + float(t) * 2.0,
			"research_cd": 3.0 + float(t),
			"order_cd": 1.5 + float(t) * 0.4,
			"mode": "gather",
		}


func _setup_world() -> void:
	for child in world.get_children():
		if child.name in ["Units", "Projectiles", "Fx", "Camera2D"]:
			continue
		child.queue_free()

	map = BattleMap.new()
	map.name = "BattleMap"
	world.add_child(map)
	world.move_child(map, 0)
	map.setup(balance, ffa_mode)

	team_bases.clear()
	var center := map.map_center() if map else Vector2(balance.lane_width * 0.5, balance.field_mid_y())
	if ffa_mode and map.base_positions.size() >= 4:
		for t in 4:
			var b := BattleBase.new()
			b.name = "Base_T%d" % t
			world.add_child(b)
			b.setup_team(t, map.base_positions[t], _base_data, center)
			b.base_destroyed.connect(_on_team_base_destroyed.bind(t))
			if t == 0:
				b.level_changed.connect(_on_player_base_level)
				player_base = b
			elif t == 1:
				enemy_base = b
			team_bases.append(b)
	else:
		player_base = BattleBase.new()
		player_base.name = "PlayerBase"
		world.add_child(player_base)
		player_base.setup_team(0, Vector2(balance.player_base_x, balance.field_mid_y()), _base_data, center)
		player_base.base_destroyed.connect(_on_player_base_destroyed)
		player_base.level_changed.connect(_on_player_base_level)

		enemy_base = BattleBase.new()
		enemy_base.name = "EnemyBase"
		world.add_child(enemy_base)
		enemy_base.setup_team(1, Vector2(balance.enemy_base_x, balance.field_mid_y()), _base_data, center)
		enemy_base.base_destroyed.connect(_on_enemy_base_destroyed)
		team_bases = [player_base, enemy_base]

	_spawn_capture_points()

	if ffa_mode and map and map.base_positions.size() > 0:
		camera.position = map.base_positions[0]
		camera.zoom = Vector2(0.7, 0.7)
	else:
		camera.position = Vector2(640, balance.field_mid_y())
		camera.zoom = Vector2(0.75, 0.75)
	camera.make_current()
	_clamp_camera()


func _spawn_capture_points() -> void:
	_capture_points.clear()
	var spots: Array[Vector2] = []
	if map:
		spots = map.clearing_points()
	if spots.is_empty():
		spots = [
			Vector2(balance.lane_width * 0.20, balance.lane_y(0)),
			Vector2(balance.lane_width * 0.50, balance.lane_y(0)),
			Vector2(balance.lane_width * 0.78, balance.lane_y(0)),
			Vector2(balance.lane_width * 0.28, balance.lane_y(1)),
			Vector2(balance.lane_width * 0.58, balance.lane_y(1)),
			Vector2(balance.lane_width * 0.82, balance.lane_y(1)),
			Vector2(balance.lane_width * 0.18, balance.lane_y(2)),
			Vector2(balance.lane_width * 0.45, balance.lane_y(2)),
			Vector2(balance.lane_width * 0.72, balance.lane_y(2)),
			Vector2(balance.lane_width * 0.26, balance.lane_y(3)),
			Vector2(balance.lane_width * 0.55, balance.lane_y(3)),
			Vector2(balance.lane_width * 0.22, balance.lane_y(4)),
			Vector2(balance.lane_width * 0.48, balance.lane_y(4)),
			Vector2(balance.lane_width * 0.75, balance.lane_y(4)),
		]
	for i in spots.size():
		var pos: Vector2 = spots[i]
		if map:
			pos = map.nearest_walkable_world(pos)
		var cp := CapturePoint.new()
		world.add_child(cp)
		# Meaningful capture income mid-game (leader penalty applied in team_income_per_sec).
		cp.setup("cp_%d" % i, pos, 52.0, 4.8, 2.5)
		_capture_points.append(cp)


func _setup_markers() -> void:
	_move_marker = _make_marker(TeamColors.with_alpha(TeamColors.selection, 0.85))
	_rally_marker = _make_marker(TeamColors.with_alpha(TeamColors.player, 0.75))
	_rally_marker.scale = Vector2(0.85, 0.85)
	_focus_marker = _make_focus_marker()


func _make_marker(color: Color) -> Node2D:
	var m := Node2D.new()
	fx_root.add_child(m)
	var ring := Polygon2D.new()
	ring.color = color
	ring.polygon = PackedVector2Array([
		Vector2(-10, 0), Vector2(-4, -4), Vector2(4, -4), Vector2(10, 0),
		Vector2(4, 4), Vector2(-4, 4),
	])
	m.add_child(ring)
	m.visible = false
	return m


func _make_focus_marker() -> Node2D:
	var m := Node2D.new()
	m.name = "FocusMarker"
	fx_root.add_child(m)
	var ring := Polygon2D.new()
	ring.color = Color(1.0, 0.35, 0.2, 0.55)
	ring.polygon = PackedVector2Array([
		Vector2(-18, -18), Vector2(-10, -22), Vector2(10, -22), Vector2(18, -18),
		Vector2(22, -10), Vector2(22, 10), Vector2(18, 18), Vector2(10, 22),
		Vector2(-10, 22), Vector2(-18, 18), Vector2(-22, 10), Vector2(-22, -10),
	])
	m.add_child(ring)
	var cross := Line2D.new()
	cross.width = 2.0
	cross.default_color = Color(1.0, 0.85, 0.35, 0.95)
	cross.points = PackedVector2Array([Vector2(-14, 0), Vector2(14, 0), Vector2(0, 0), Vector2(0, -14), Vector2(0, 14)])
	m.add_child(cross)
	m.visible = false
	return m


func _setup_ui() -> void:
	pause_btn.pressed.connect(_toggle_pause)
	help_btn.pressed.connect(_toggle_help)
	restart_btn.pressed.connect(_restart)
	menu_btn.pressed.connect(_to_menu)
	units_tab.pressed.connect(_show_units_tab)
	buildings_tab.pressed.connect(_show_buildings_tab)
	if upgrades_tab:
		upgrades_tab.text = "Research"
		upgrades_tab.pressed.connect(_show_upgrades_tab)
	if items_tab == null:
		items_tab = _ensure_tab_button("ItemsTab", "Items")
	if items_row == null:
		items_row = _ensure_items_row()
	if items_tab:
		items_tab.pressed.connect(_show_items_tab)
	building_upgrade_btn.pressed.connect(_try_upgrade_selected)
	_build_deploy_bar()
	_build_build_bar()
	_build_upgrades_bar()
	_build_items_bar()
	_ensure_ffa_base_hud()
	bottom_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	help_panel.visible = false
	building_info.visible = false
	var p_lab := get_node_or_null("UI/TopBar/Row/PlayerBaseBox/PlayerBaseLabel") as Label
	var e_lab := get_node_or_null("UI/TopBar/Row/EnemyBaseBox/EnemyBaseLabel") as Label
	if p_lab:
		p_lab.add_theme_color_override("font_color", TeamColors.player.lightened(0.25))
	if e_lab:
		e_lab.add_theme_color_override("font_color", TeamColors.enemy.lightened(0.2))
		e_lab.text = "Blue Base" if ffa_mode else "Enemy Base"
	_show_units_tab()
	_setup_minimap()
	# Hidden until the player selects their keep.
	_apply_bottom_panel_layout(false, true)
	_sync_chrome_for_selection()


func _ensure_tab_button(node_name: String, label: String) -> Button:
	var tabs := get_node_or_null("UI/BottomPanel/VBox/Tabs") as HBoxContainer
	if tabs == null:
		return null
	var existing := tabs.get_node_or_null(node_name) as Button
	if existing:
		return existing
	var btn := Button.new()
	btn.name = node_name
	btn.custom_minimum_size = Vector2(90, 26)
	btn.toggle_mode = true
	btn.text = label
	tabs.add_child(btn)
	tabs.move_child(btn, mini(3, tabs.get_child_count() - 1))
	return btn


func _ensure_items_row() -> HBoxContainer:
	var vbox := get_node_or_null("UI/BottomPanel/VBox") as VBoxContainer
	if vbox == null:
		return null
	var existing := vbox.get_node_or_null("ItemsRow") as HBoxContainer
	if existing:
		return existing
	var row := HBoxContainer.new()
	row.name = "ItemsRow"
	row.visible = false
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(row)
	return row


func _ensure_ffa_base_hud() -> void:
	if not ffa_mode:
		return
	var row := get_node_or_null("UI/TopBar/Row") as HBoxContainer
	if row == null:
		return
	for t in range(2, team_count):
		var box := VBoxContainer.new()
		box.name = "Team%dBaseBox" % t
		box.add_theme_constant_override("separation", 2)
		var lab := Label.new()
		lab.text = "%s Base" % TeamColors.team_label(t)
		lab.add_theme_font_size_override("font_size", 11)
		lab.add_theme_color_override("font_color", TeamColors.for_team(t).lightened(0.15))
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(lab)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(90, 12)
		bar.show_percentage = false
		bar.max_value = 1200
		bar.value = 1200
		box.add_child(bar)
		row.add_child(box)
		row.move_child(box, mini(row.get_child_count() - 1, 5 + t))
		_extra_base_bars.append(bar)
		_style_hp_bar(bar, TeamColors.for_team(t))


func _set_tab_visibility(show_units: bool, show_build: bool, show_up: bool, show_items: bool) -> void:
	deploy_row.visible = show_units
	build_row.visible = show_build
	if _research_scroll:
		_research_scroll.visible = show_up
	elif upgrades_row:
		upgrades_row.visible = show_up
	if items_row:
		items_row.visible = show_items
	units_tab.button_pressed = show_units
	buildings_tab.button_pressed = show_build
	if upgrades_tab:
		upgrades_tab.button_pressed = show_up
	if items_tab:
		items_tab.button_pressed = show_items


func _show_units_tab() -> void:
	_bottom_tab = "units"
	_set_tab_visibility(true, false, false, false)
	if _place_data:
		_cancel_build()


func _show_buildings_tab() -> void:
	_bottom_tab = "buildings"
	_set_tab_visibility(false, true, false, false)


func _show_upgrades_tab() -> void:
	_bottom_tab = "upgrades"
	_set_tab_visibility(false, false, true, false)
	if _place_data:
		_cancel_build()
	_refresh_upgrade_buttons()


func _show_items_tab() -> void:
	_bottom_tab = "items"
	_set_tab_visibility(false, false, false, true)
	if _place_data:
		_cancel_build()
	_refresh_item_buttons()


func _should_show_bottom_panel() -> bool:
	# Hide Units/Buildings panel while the placement ghost is active.
	if _place_data != null:
		return false
	return _base_selected or _selected_building != null


func _sync_chrome_for_selection() -> void:
	_set_bottom_panel_open(_should_show_bottom_panel())
	_layout_minimap_and_building_info()


func _set_bottom_panel_open(open: bool) -> void:
	if open == _bottom_panel_open and bottom_panel.visible == open:
		_layout_minimap_and_building_info()
		return
	_bottom_panel_open = open
	_apply_bottom_panel_layout(open, false)


func _apply_bottom_panel_layout(open: bool, instant: bool) -> void:
	if _bottom_panel_tween and _bottom_panel_tween.is_valid():
		_bottom_panel_tween.kill()
	var top := BOTTOM_PANEL_OPEN_TOP if open else BOTTOM_PANEL_CLOSED_TOP
	var bottom := BOTTOM_PANEL_OPEN_BOTTOM if open else BOTTOM_PANEL_CLOSED_BOTTOM
	if open:
		bottom_panel.visible = true
		bottom_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	if instant:
		bottom_panel.offset_top = top
		bottom_panel.offset_bottom = bottom
		if not open:
			bottom_panel.visible = false
			bottom_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layout_minimap_and_building_info()
		return
	_bottom_panel_tween = create_tween()
	_bottom_panel_tween.set_parallel(true)
	_bottom_panel_tween.set_ease(Tween.EASE_OUT)
	_bottom_panel_tween.set_trans(Tween.TRANS_CUBIC)
	_bottom_panel_tween.tween_property(bottom_panel, "offset_top", top, 0.18)
	_bottom_panel_tween.tween_property(bottom_panel, "offset_bottom", bottom, 0.18)
	_bottom_panel_tween.tween_callback(_layout_minimap_and_building_info)
	if not open:
		_bottom_panel_tween.chain().tween_callback(func() -> void:
			if not _bottom_panel_open:
				bottom_panel.visible = false
				bottom_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		)


func _layout_minimap_and_building_info() -> void:
	var panel_up := _bottom_panel_open
	if minimap_panel:
		minimap_panel.offset_top = MINIMAP_OPEN_TOP if panel_up else MINIMAP_CLOSED_TOP
		minimap_panel.offset_bottom = MINIMAP_OPEN_BOTTOM if panel_up else MINIMAP_CLOSED_BOTTOM
	if building_info:
		if _place_data != null:
			building_info.visible = false
		building_info.clip_contents = true
		building_info.custom_maximum_size = Vector2(BUILDING_INFO_WIDTH, 178.0)
		building_info.offset_left = 8.0
		building_info.offset_right = 8.0 + BUILDING_INFO_WIDTH
		if panel_up:
			# Top-left under the HUD — never covers Units/Buildings/Research tabs.
			building_info.anchor_top = 0.0
			building_info.anchor_bottom = 0.0
			building_info.offset_top = BUILDING_INFO_TOPDOCK_TOP
			building_info.offset_bottom = BUILDING_INFO_TOPDOCK_BOTTOM
		else:
			building_info.anchor_top = 1.0
			building_info.anchor_bottom = 1.0
			building_info.offset_top = BUILDING_INFO_CLOSED_TOP
			building_info.offset_bottom = BUILDING_INFO_CLOSED_BOTTOM


func _toggle_help() -> void:
	help_panel.visible = not help_panel.visible


func _style_hp_bar(bar: ProgressBar, fill: Color) -> void:
	if bar == null or bar.has_meta("_styled"):
		return
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.12, 0.14, 0.16, 0.95)
	bg.set_corner_radius_all(2)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	bar.set_meta("_styled", true)


func _setup_minimap() -> void:
	_minimap_dots = Node2D.new()
	_minimap_dots.name = "Dots"
	minimap_draw.add_child(_minimap_dots)
	minimap_draw.gui_input.connect(_on_minimap_input)


func _build_deploy_bar() -> void:
	for c in deploy_row.get_children():
		c.queue_free()
	_deploy_buttons.clear()
	var i := 0
	for unit_id in _loadout:
		var stats := UnitRoster.load_stats(unit_id)
		if stats == null:
			continue
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		cell.custom_minimum_size = Vector2(108, 0)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(108, 72)
		btn.clip_text = true
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.add_theme_font_size_override("font_size", 12)
		var portrait := UnitRoster.portrait_for(unit_id)
		if portrait:
			btn.icon = portrait
		btn.text = "%dg · %dsup [%d]" % [
			UnitRoster.deploy_cost(unit_id),
			UnitRoster.deploy_supply(unit_id),
			(i % 9) + 1,
		]
		btn.pressed.connect(_try_deploy.bind(unit_id))
		cell.add_child(btn)
		_deploy_buttons[unit_id] = btn
		_deploy_cds[unit_id] = 0.0
		_refresh_deploy_tooltip(unit_id)
		deploy_row.add_child(cell)
		i += 1


func _ensure_research_scroll() -> void:
	if upgrades_row == null:
		return
	if upgrades_row.get_parent() is ScrollContainer:
		_research_scroll = upgrades_row.get_parent() as ScrollContainer
		return
	var parent := upgrades_row.get_parent()
	if parent == null:
		return
	var idx := upgrades_row.get_index()
	_research_scroll = ScrollContainer.new()
	_research_scroll.name = "ResearchScroll"
	_research_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_research_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_research_scroll.custom_minimum_size = Vector2(0, 168)
	_research_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_research_scroll.visible = false
	parent.add_child(_research_scroll)
	parent.move_child(_research_scroll, idx)
	parent.remove_child(upgrades_row)
	_research_scroll.add_child(upgrades_row)
	upgrades_row.visible = true
	upgrades_row.size_flags_vertical = Control.SIZE_EXPAND_FILL


func _ensure_research_hud_label() -> void:
	if _research_hud_label != null and is_instance_valid(_research_hud_label):
		return
	var row := money_label.get_parent() if money_label else null
	if row == null:
		return
	_research_hud_label = Label.new()
	_research_hud_label.name = "ResearchLabel"
	_research_hud_label.add_theme_font_size_override("font_size", 12)
	_research_hud_label.add_theme_color_override("font_color", Color(0.72, 0.86, 0.78))
	_research_hud_label.text = ""
	row.add_child(_research_hud_label)
	if wave_label:
		row.move_child(_research_hud_label, wave_label.get_index())


func _build_upgrades_bar() -> void:
	if upgrades_row == null:
		return
	_ensure_research_scroll()
	for c in upgrades_row.get_children():
		c.queue_free()
	_upgrade_buttons.clear()
	_upgrade_stat_labels.clear()
	_unlock_buttons.clear()

	var note := Label.new()
	note.text = "Base upgrades: Keep (B)\nUnlock units below"
	note.add_theme_font_size_override("font_size", 11)
	note.add_theme_color_override("font_color", Color(0.72, 0.78, 0.84))
	note.custom_minimum_size = Vector2(148, 0)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	upgrades_row.add_child(note)

	for unit_id in UnitRoster.ALL_IDS:
		var stats := UnitRoster.load_stats(unit_id)
		if stats == null:
			continue
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		cell.custom_minimum_size = Vector2(148, 0)

		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 4)
		var portrait := UnitRoster.portrait_for(unit_id)
		if portrait:
			var icon := TextureRect.new()
			icon.texture = portrait
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.custom_minimum_size = Vector2(24, 24)
			head.add_child(icon)
		var title := Label.new()
		title.text = stats.display_name
		title.add_theme_font_size_override("font_size", 10)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(title)
		cell.add_child(head)

		var unlock_btn := Button.new()
		unlock_btn.custom_minimum_size = Vector2(148, 22)
		unlock_btn.add_theme_font_size_override("font_size", 10)
		unlock_btn.focus_mode = Control.FOCUS_NONE
		unlock_btn.pressed.connect(_try_start_unlock.bind(unit_id))
		cell.add_child(unlock_btn)
		_unlock_buttons[unit_id] = unlock_btn

		var connector := Label.new()
		connector.text = "│"
		connector.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		connector.add_theme_font_size_override("font_size", 9)
		connector.add_theme_color_override("font_color", Color(0.45, 0.55, 0.6))
		cell.add_child(connector)

		var stats_lbl := Label.new()
		stats_lbl.add_theme_font_size_override("font_size", 9)
		stats_lbl.add_theme_color_override("font_color", Color(0.78, 0.84, 0.9))
		stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cell.add_child(stats_lbl)
		_upgrade_stat_labels[unit_id] = stats_lbl

		var grid := VBoxContainer.new()
		grid.add_theme_constant_override("separation", 1)
		for track in UnitUpgradeTable.tracks_for(stats):
			var ub := Button.new()
			ub.custom_minimum_size = Vector2(148, 18)
			ub.add_theme_font_size_override("font_size", 10)
			ub.focus_mode = Control.FOCUS_NONE
			ub.alignment = HORIZONTAL_ALIGNMENT_LEFT
			ub.pressed.connect(_try_buy_unit_upgrade.bind(unit_id, track, 0))
			grid.add_child(ub)
			_upgrade_buttons["%s|%s" % [unit_id, track]] = ub
		cell.add_child(grid)
		upgrades_row.add_child(cell)
	_refresh_upgrade_buttons()


func _build_items_bar() -> void:
	if items_row == null or item_table == null:
		return
	for c in items_row.get_children():
		c.queue_free()
	_item_buttons.clear()
	_item_stat_labels.clear()
	for item_id in MatchItemTable.all_ids():
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		cell.custom_minimum_size = Vector2(148, 0)
		var title := Label.new()
		title.text = MatchItemTable.display_name(item_id)
		title.add_theme_font_size_override("font_size", 12)
		cell.add_child(title)
		var desc := Label.new()
		desc.text = MatchItemTable.description(item_id)
		desc.add_theme_font_size_override("font_size", 10)
		desc.add_theme_color_override("font_color", Color(0.75, 0.8, 0.86))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cell.add_child(desc)
		var stats_lbl := Label.new()
		stats_lbl.add_theme_font_size_override("font_size", 10)
		stats_lbl.add_theme_color_override("font_color", Color(0.85, 0.9, 0.7))
		cell.add_child(stats_lbl)
		_item_stat_labels[item_id] = stats_lbl
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(148, 28)
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(_try_buy_match_item.bind(item_id))
		cell.add_child(btn)
		_item_buttons[item_id] = btn
		items_row.add_child(cell)
	_refresh_item_buttons()


func _try_buy_match_item(item_id: String) -> void:
	if match_over or paused:
		return
	_buy_match_item(0, item_id, false)


func _buy_match_item(team: int, item_id: String, ai: bool) -> bool:
	if item_table == null:
		return false
	if not _item_levels.has(team):
		_item_levels[team] = {}
	if not _item_pending.has(team):
		_item_pending[team] = []
	var pending: Array = _item_pending[team]
	for job in pending:
		if str(job.get("item_id")) == item_id:
			return false
	var levels: Dictionary = _item_levels[team]
	var lv := int(levels.get(item_id, 0))
	var cost := item_table.cost_to_upgrade(lv)
	if cost < 0:
		return false
	if team_gold(team) < float(cost):
		return false
	spend_team_gold(team, float(cost))
	var t := 5.0 + float(lv) * 3.0
	pending.append({
		"item_id": item_id,
		"time_left": t,
		"time_total": t,
		"next_level": lv + 1,
	})
	_item_pending[team] = pending
	if team == 0:
		_refresh_item_buttons()
	_refresh_hud()
	return true


func _tick_item_pending(delta: float) -> void:
	for team in _item_pending.keys():
		var pending: Array = _item_pending[team]
		var i := 0
		var changed := false
		while i < pending.size():
			var job: Dictionary = pending[i]
			job["time_left"] = float(job.get("time_left", 0.0)) - delta
			if float(job["time_left"]) <= 0.0:
				var item_id := str(job.get("item_id"))
				var next_lv := int(job.get("next_level", 1))
				if not _item_levels.has(team):
					_item_levels[team] = {}
				var levels: Dictionary = _item_levels[team]
				levels[item_id] = next_lv
				_item_levels[team] = levels
				_apply_items_to_living(int(team))
				pending.remove_at(i)
				changed = true
				continue
			pending[i] = job
			i += 1
		_item_pending[team] = pending
		if changed and int(team) == 0:
			_refresh_item_buttons()


func _apply_items_to_living(team: int) -> void:
	for n in get_tree().get_nodes_in_group("battle_units"):
		if n is CharacterActor and not (n as CharacterActor).is_dead and (n as CharacterActor).team == team:
			_apply_match_items_to_actor(n, team)


func _item_pending_for(team: int, item_id: String) -> Dictionary:
	for job in _item_pending.get(team, []):
		if str(job.get("item_id")) == item_id:
			return job
	return {}


func _refresh_item_buttons() -> void:
	if item_table == null:
		return
	var levels: Dictionary = _item_levels.get(0, {})
	for item_id in _item_buttons.keys():
		var btn: Button = _item_buttons[item_id]
		var lv := int(levels.get(item_id, 0))
		var pending := _item_pending_for(0, item_id)
		if not pending.is_empty():
			var left := maxf(0.0, float(pending.get("time_left", 0.0)))
			btn.text = "Researching %.0fs" % ceilf(left)
			btn.disabled = true
			btn.modulate = Color(0.85, 0.9, 0.7)
		else:
			btn.modulate = Color.WHITE
			var cost := item_table.cost_to_upgrade(lv)
			if cost < 0:
				btn.text = "Lv%d · MAX" % lv
				btn.disabled = true
			else:
				btn.text = "Lv%d → %d · %dg" % [lv, lv + 1, cost]
				btn.disabled = money < float(cost) or match_over
		btn.tooltip_text = "%s\nNow: %s\nNext: %s" % [
			MatchItemTable.description(item_id),
			item_table.bonus_text(item_id, lv),
			item_table.next_bonus_text(item_id, lv),
		]
		if _item_stat_labels.has(item_id):
			var lbl: Label = _item_stat_labels[item_id]
			lbl.text = "Now %s\nNext %s" % [
				item_table.bonus_text(item_id, lv),
				item_table.next_bonus_text(item_id, lv),
			]


func _build_build_bar() -> void:
	for c in build_row.get_children():
		c.queue_free()
	_build_buttons.clear()
	for data in _buildings_data:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(96, 64)
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		var tex := data.get_texture(1)
		if tex:
			btn.icon = tex
		btn.text = "%d" % data.cost
		btn.tooltip_text = "%s — %s" % [data.display_name, data.description]
		btn.pressed.connect(_arm_build.bind(data))
		build_row.add_child(btn)
		_build_buttons[data.building_id] = btn


func _process(delta: float) -> void:
	_update_camera(delta)
	_update_ghost()
	_update_focus_marker()
	if match_over:
		return
	if paused:
		if _hud_dirty:
			_refresh_hud()
			_hud_dirty = false
		return

	match_time += delta
	wave_index = 1 + int(match_time / 30.0)

	_income_cache_cd -= delta
	if _income_cache_cd <= 0.0:
		_income_cache_cd = 0.35
		_income_cache.clear()

	# Flat keep income + mines/captures/items. No gold cap. Mirror across teams.
	# Difficulty multiplies ALL enemy income only (never the player).
	for t in team_count:
		if t >= team_bases.size():
			continue
		var base_n: BattleBase = team_bases[t]
		if base_n == null or not is_instance_valid(base_n) or base_n.is_dead:
			continue
		var inc := team_income_per_sec(t)
		team_money[t] = float(team_money[t]) + inc * delta
	money = team_money[0]
	if team_count > 1:
		enemy_money = team_money[1]

	for unit_id in _deploy_cds.keys():
		_deploy_cds[unit_id] = maxf(0.0, float(_deploy_cds[unit_id]) - delta)

	_tick_research(delta)
	_tick_train_queues(delta)
	_tick_item_pending(delta)
	_tick_all_ai(delta)
	_update_home_aura(delta)
	_update_early_grace()
	_refresh_hud()
	_deploy_ui_cd -= delta
	if _deploy_ui_cd <= 0.0:
		_deploy_ui_cd = 0.2
		_update_deploy_button_states()
	_minimap_cd -= delta
	if _minimap_cd <= 0.0:
		_minimap_cd = 0.12
		_update_minimap()
	_prune_selection()


func _update_home_aura(delta: float) -> void:
	_home_aura_cd -= delta
	if _home_aura_cd > 0.0:
		return
	_home_aura_cd = 0.45
	var radius := balance.home_aura_radius if balance else 320.0
	var atk := balance.home_aura_attack if balance else 6
	var deff := balance.home_aura_defence if balance else 8
	for u in get_tree().get_nodes_in_group("battle_units"):
		if not (u is CharacterActor) or (u as CharacterActor).is_dead:
			continue
		var actor: CharacterActor = u
		var t := int(actor.get("team"))
		if t < 0 or t >= team_bases.size():
			continue
		var keep: BattleBase = team_bases[t]
		if keep == null or not is_instance_valid(keep) or keep.is_dead:
			continue
		if actor.global_position.distance_to(keep.global_position) <= radius:
			actor.apply_attack_bonus(atk, 0.55)
			actor.apply_defence_bonus(deff, 0.55)


func _update_early_grace() -> void:
	var want := match_time < (balance.early_grace_sec if balance else 90.0)
	if want == _grace_active and match_time > 0.5:
		return
	_grace_active = want
	var mult := balance.early_grace_structure_damage_mult if (balance and want) else 1.0
	for b in team_bases:
		if b and is_instance_valid(b):
			b.set_meta("structure_damage_mult", mult)
	for n in get_tree().get_nodes_in_group("battle_buildings"):
		if n is BattleBuilding and is_instance_valid(n):
			n.set_meta("structure_damage_mult", mult)


func _mine_income(team: int) -> float:
	var total := 0.0
	for n in get_tree().get_nodes_in_group("battle_buildings"):
		if n is BattleBuilding:
			var b: BattleBuilding = n
			if (
				b.is_operational()
				and b.team == team
				and b.data
				and b.data.kind == BuildingData.Kind.MINE
			):
				var st := b.current_stats()
				if st:
					total += st.income_per_sec
	return total


func _capture_income_raw(team: int) -> float:
	var total := 0.0
	for cp in _capture_points:
		if cp is CapturePoint and (cp as CapturePoint).owner_team == team:
			total += (cp as CapturePoint).income_per_sec
	return total


func _owned_income(team: int) -> float:
	## Mines + captures (pre leader/catch-up). Cached briefly.
	if _income_cache.has(team):
		return float(_income_cache[team])
	var total := _mine_income(team) + _capture_income_raw(team)
	_income_cache[team] = total
	return total


func _team_army_value(team: int) -> float:
	var v := 0.0
	for u in get_tree().get_nodes_in_group("battle_units"):
		if u is CharacterActor and not (u as CharacterActor).is_dead and int(u.get("team")) == team:
			var a: CharacterActor = u
			if a.stats:
				v += float(a.stats.cost)
	return v


func _is_income_leader(team: int) -> bool:
	var my := _capture_income_raw(team) + _mine_income(team)
	for t in team_count:
		if t == team:
			continue
		if t >= team_bases.size():
			continue
		var b: BattleBase = team_bases[t]
		if b == null or not is_instance_valid(b) or b.is_dead:
			continue
		var other := _capture_income_raw(t) + _mine_income(t)
		if other > my + 0.05:
			return false
	# Tied or sole leader — treat as leader if anyone else is alive.
	var rivals := 0
	for t2 in team_count:
		if t2 == team:
			continue
		if t2 < team_bases.size() and team_bases[t2] and is_instance_valid(team_bases[t2]) and not team_bases[t2].is_dead:
			rivals += 1
	return rivals > 0 and my > 0.0


func _catch_up_mult(team: int) -> float:
	var my := _team_army_value(team)
	var best := my
	for t in team_count:
		if t == team:
			continue
		best = maxf(best, _team_army_value(t))
	if best <= 40.0:
		return 1.0
	if my / best <= balance.catch_up_threshold:
		return balance.catch_up_income_mult
	return 1.0


## Full gold/s: keep ramp + mines + captures (leader penalty) + tithe + catch-up; difficulty on AI.
func team_income_per_sec(team: int) -> float:
	var keep := balance.keep_income_at_time(match_time)
	var mines := _mine_income(team) * balance.mine_income_mult_at_time(match_time)
	var caps := _capture_income_raw(team) * balance.capture_income_mult_at_time(match_time)
	if _is_income_leader(team):
		caps *= balance.leader_capture_income_mult
	var raw := keep + mines + caps + _tithe_income(team)
	raw *= _catch_up_mult(team)
	if team > 0:
		raw *= GameState.enemy_income_multiplier()
	return raw


func _keep_cd_mult(team: int) -> float:
	## Keep upgrades can slightly shorten deploy CD (replaces removed Barracks).
	if team < 0 or team >= team_bases.size():
		return 1.0
	var keep: BattleBase = team_bases[team]
	if keep == null or not is_instance_valid(keep) or keep.is_dead:
		return 1.0
	var st := keep.current_stats()
	return st.deploy_cooldown_mult if st else 1.0


func _update_camera(delta: float) -> void:
	var move := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		move.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		move.y += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		move.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		move.x += 1.0
	if move != Vector2.ZERO:
		camera.position += move.normalized() * balance.cam_key_speed * delta / camera.zoom.x
	if not _box_selecting and not _mouse_over_ui() and _place_data == null:
		var mp := get_viewport().get_mouse_position()
		var vr := get_viewport().get_visible_rect().size
		var edge := balance.cam_edge_scroll_px
		var emove := Vector2.ZERO
		if mp.x <= edge:
			emove.x -= 1.0
		elif mp.x >= vr.x - edge:
			emove.x += 1.0
		if mp.y <= edge:
			emove.y -= 1.0
		elif mp.y >= vr.y - edge - 110.0:
			emove.y += 1.0
		if emove != Vector2.ZERO:
			camera.position += emove.normalized() * balance.cam_edge_speed * delta / camera.zoom.x
	_clamp_camera()


func _camera_cover_min_zoom() -> float:
	## Zoom floor so the world always covers the viewport (no empty bands past edges).
	var vp := get_viewport().get_visible_rect().size
	var world_w := maxf(1.0, balance.lane_width)
	var world_h := maxf(1.0, balance.field_bottom - balance.field_top)
	# 5% pad + HUD tuck avoids float error / dark void strip under the TopBar.
	return maxf(vp.x / world_w, vp.y / world_h) * 1.05


func _clamp_camera() -> void:
	var cover := _camera_cover_min_zoom()
	var z_min := maxf(balance.cam_min_zoom, cover)
	var z := clampf(camera.zoom.x, z_min, balance.cam_max_zoom)
	if not is_equal_approx(camera.zoom.x, z):
		camera.zoom = Vector2(z, z)
	var half := get_viewport().get_visible_rect().size * 0.5 / z
	# Tuck world edges under the opaque TopBar so the playfield below it is map, not void.
	var hud_world := CAMERA_HUD_TOP_PX / z
	# Inclusive world edges — never allow the view past field_top/bottom or 0/width.
	var min_x := half.x
	var max_x := balance.lane_width - half.x
	if min_x >= max_x:
		camera.position.x = balance.lane_width * 0.5
	else:
		camera.position.x = clampf(camera.position.x, min_x, max_x)
	var min_y := balance.field_top + half.y - hud_world
	var max_y := balance.field_bottom - half.y
	# Keep the raw world edge from leaving a clear-color strip above field_top
	# in the uncovered HUD gap: allow a small tuck only, never past mid-lock.
	min_y = maxf(min_y, balance.field_top + half.y - hud_world)
	if min_y >= max_y:
		camera.position.y = balance.field_mid_y()
	else:
		camera.position.y = clampf(camera.position.y, min_y, max_y)


func _tick_all_ai(delta: float) -> void:
	# Stagger AI teams across frames so FFA doesn't spike every tick.
	var frame := Engine.get_process_frames()
	var step := delta * 2.0
	for t in range(1, team_count):
		if ((frame + t) % 2) != 0:
			continue
		if t >= team_bases.size():
			continue
		var b: BattleBase = team_bases[t]
		if b == null or not is_instance_valid(b) or b.is_dead:
			continue
		var cmd: AiCommander = _ai_commanders.get(t)
		var st: Dictionary = _ai_states.get(t, {})
		if cmd:
			cmd.tick(step, st)
			_ai_states[t] = st
	if team_count > 1:
		enemy_money = team_money[1]
	money = team_money[0]


func team_gold(team: int) -> float:
	if team < 0 or team >= team_money.size():
		return 0.0
	return float(team_money[team])


## Deduct gold from a team. Positive amounts refuse if the team cannot afford them
## (gold never goes negative). Negative amounts credit gold (bounties).
func spend_team_gold(team: int, amount: float) -> bool:
	if team < 0 or team >= team_money.size():
		return false
	if amount > 0.0 and float(team_money[team]) + 0.0001 < amount:
		return false
	team_money[team] = maxf(0.0, float(team_money[team]) - amount)
	if team == 0:
		money = team_money[0]
	elif team == 1:
		enemy_money = team_money[1]
	return true


func _tithe_income(team: int) -> float:
	if item_table == null:
		return 0.0
	var levels: Dictionary = _item_levels.get(team, {})
	return item_table.tithe_income(levels)


func _item_levels_for(team: int) -> Dictionary:
	return (_item_levels.get(team, {}) as Dictionary).duplicate()


func _tick_research(delta: float) -> void:
	for team in _team_research.keys():
		var research: MatchResearch = _team_research[team]
		var done: Array = research.tick(delta)
		for job in done:
			_apply_completed_research(int(team), job)
	if _bottom_tab == "upgrades":
		_refresh_upgrade_buttons()


func _apply_completed_research(team: int, job: Dictionary) -> void:
	var kind := str(job.get("kind"))
	if kind == MatchResearch.KIND_UNLOCK:
		if team == 0:
			_refresh_upgrade_buttons()
			_update_deploy_button_states()
		return
	if kind == MatchResearch.KIND_UPGRADE:
		var unit_id := str(job.get("unit_id"))
		var track := str(job.get("track"))
		if not _unit_upgrade_levels.has(team):
			_unit_upgrade_levels[team] = {}
		var by_unit: Dictionary = _unit_upgrade_levels[team]
		if not by_unit.has(unit_id):
			by_unit[unit_id] = {}
		var levels: Dictionary = by_unit[unit_id]
		levels[track] = int(levels.get(track, 0)) + 1
		by_unit[unit_id] = levels
		_unit_upgrade_levels[team] = by_unit
		_apply_upgrades_to_living(team, unit_id)
		if team == 0:
			_refresh_upgrade_buttons()
			_refresh_hud()


func _tick_train_queues(delta: float) -> void:
	for team in _train_queues.keys():
		var queue: Array = _train_queues[team]
		var i := 0
		while i < queue.size():
			var job: Dictionary = queue[i]
			job["time_left"] = float(job.get("time_left", 0.0)) - delta
			if float(job["time_left"]) <= 0.0:
				var unit_id := str(job.get("unit_id"))
				var gear: Array = job.get("gear", [])
				var lane := int(job.get("lane", -1))
				var cost := float(UnitRoster.deploy_cost(unit_id))
				if not _spawn_unit(unit_id, int(team), gear, lane):
					# Refund if spawn somehow fails after training.
					spend_team_gold(int(team), -cost)
				queue.remove_at(i)
				continue
			queue[i] = job
			i += 1
		_train_queues[team] = queue


func _try_start_unlock(unit_id: String) -> void:
	if match_over or paused:
		return
	_start_unlock_research(0, unit_id)


func _start_unlock_research(team: int, unit_id: String) -> bool:
	var research := _research_for(team)
	var base_lv := _base_level_for(team)
	var gold := team_gold(team)
	if not research.can_start_unlock(unit_id, gold, base_lv):
		return false
	var cost := MatchResearch.unlock_cost(unit_id)
	if cost > 0 and not spend_team_gold(team, float(cost)):
		return false
	research.start_unlock(unit_id)
	if team == 0:
		_refresh_upgrade_buttons()
		_refresh_hud()
	return true


func _research_job_for(team: int, kind: String, unit_id: String, track: String = "") -> Dictionary:
	var research := _research_for(team)
	for job in research.queue:
		if str(job.get("kind")) != kind:
			continue
		if str(job.get("unit_id")) != unit_id:
			continue
		if kind == MatchResearch.KIND_UPGRADE and str(job.get("track")) != track:
			continue
		return job
	return {}


func ai_try_research(team: int) -> bool:
	var research := _research_for(team)
	var base_lv := _base_level_for(team)
	var gold := team_gold(team)
	if not research.has_free_slot(base_lv):
		return false
	# Prefer cheap unlocks for a balanced opener (shaman/cleric/bow before elites).
	var unlock_opts: Array[Dictionary] = []
	for id in UnitRoster.ALL_IDS:
		if research.is_unlocked(id):
			continue
		var cost := MatchResearch.unlock_cost(id)
		if research.can_start_unlock(id, gold, base_lv):
			unlock_opts.append({"id": id, "cost": cost})
	if not unlock_opts.is_empty():
		unlock_opts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.cost) < int(b.cost))
		var pick_u: Dictionary = unlock_opts[0]
		# Slight bias toward cheap support/ranged early.
		if unlock_opts.size() > 1 and randf() < 0.35:
			pick_u = unlock_opts[mini(1, unlock_opts.size() - 1)]
		return _start_unlock_research(team, str(pick_u.id))
	# Otherwise research a cheap upgrade on an unlocked unit we field.
	return ai_try_unit_upgrade(team)


func ai_try_spawn(team: int, minutes: float) -> bool:
	## AI unit purchase — same can_buy_unit / try_buy_unit path as the player.
	if team_supply_remaining(team) <= 0:
		return false
	var gold := team_gold(team)
	var supply_left := team_supply_remaining(team)
	var research := _research_for(team)
	var wolf_n := _count_unit_id(team, "goblin_wolf_rider")
	var mines := ai_building_count(team, "gold_mine")
	# Early opener: a few wolf riders only. Do not buy other units until the first mine is down.
	if mines < 1:
		if minutes < 1.3 and wolf_n < 3 and can_buy_unit(team, "goblin_wolf_rider"):
			var lane_w := randi() % maxi(1, balance.lane_count)
			return try_buy_unit(team, "goblin_wolf_rider", [], lane_w)
		return false
	var candidates: Array[Dictionary] = []
	for id in UnitRoster.all_ids():
		if not research.is_unlocked(id):
			continue
		var cost_i := UnitRoster.deploy_cost(id)
		var supply := UnitRoster.deploy_supply(id)
		if cost_i <= 0:
			continue
		if supply > supply_left:
			continue
		# After the scout phase, almost never buy more wolves.
		if id == "goblin_wolf_rider":
			continue
		# Steep price curve: unlock tiers gradually so AI saves into mid/late elites.
		if minutes < 1.8 and cost_i > 80:
			continue
		if minutes < 3.0 and cost_i > 220:
			continue
		if minutes < 5.0 and cost_i > 380:
			continue
		if minutes < 7.0 and cost_i > 550:
			continue
		if float(cost_i) <= gold and can_buy_unit(team, id):
			candidates.append({"id": id, "cost": cost_i, "supply": supply})
	if candidates.is_empty():
		return false
	# Quality bias once past the wolf opener — prefer the expensive end of the unlocked pool.
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.cost) > int(b.cost))
	var pool_n := 2 if minutes < 3.0 else (3 if minutes < 6.0 else 4)
	var pick: Dictionary = candidates[mini(candidates.size() - 1, randi() % mini(pool_n, candidates.size()))]
	var lane := randi() % maxi(1, balance.lane_count)
	return try_buy_unit(team, str(pick.id), [], lane)


func _count_unit_id(team: int, unit_id: String) -> int:
	var n := 0
	for u in get_tree().get_nodes_in_group("battle_units"):
		if u is CharacterActor and not (u as CharacterActor).is_dead and int(u.get("team")) == team:
			var actor: CharacterActor = u
			if actor.stats and actor.stats.unit_id == unit_id:
				n += 1
	return n


func ai_try_build(team: int, building_id: String) -> bool:
	if building_id == "barracks":
		return false # Barracks removed — supply comes from the keep.
	var data := BuildingCatalog.by_id(building_id)
	if data == null or team_gold(team) < float(data.cost):
		return false
	var pos := _ai_build_site(team, data)
	if pos == Vector2.INF:
		return false
	var cost := float(data.cost)
	if not spend_team_gold(team, cost):
		return false
	if _place_building(data, team, pos):
		return true
	spend_team_gold(team, -cost) # refund
	return false


func ai_try_structure_upgrade(team: int) -> bool:
	if team < team_bases.size():
		var base_n: BattleBase = team_bases[team]
		if base_n and base_n.can_upgrade():
			var cost := base_n.next_upgrade_cost()
			if cost > 0 and spend_team_gold(team, float(cost)):
				if base_n.start_upgrade():
					return true
				spend_team_gold(team, -float(cost))
	var candidates: Array[BattleBuilding] = []
	for n in get_tree().get_nodes_in_group("battle_buildings"):
		if n is BattleBuilding:
			var b: BattleBuilding = n
			if b.team == team and b.can_upgrade() and team_gold(team) >= float(b.next_upgrade_cost()):
				candidates.append(b)
	if candidates.is_empty():
		return false
	var pick: BattleBuilding = candidates[randi() % candidates.size()]
	var c := pick.next_upgrade_cost()
	if not spend_team_gold(team, float(c)):
		return false
	if pick.start_upgrade():
		return true
	spend_team_gold(team, -float(c))
	return false


func ai_try_unit_upgrade(team: int) -> bool:
	var research := _research_for(team)
	var base_lv := _base_level_for(team)
	var gold := team_gold(team)
	var options: Array[Dictionary] = []
	for id in UnitRoster.all_ids():
		if not research.is_unlocked(id):
			continue
		var stats := UnitRoster.load_stats(id)
		if stats == null:
			continue
		for track in UnitUpgradeTable.tracks_for(stats):
			var lv := _upgrade_level(team, id, track)
			if research.can_start_upgrade(id, track, lv, gold, base_lv, upgrade_table):
				var cost := upgrade_table.cost_to_upgrade(lv, track)
				options.append({"id": id, "track": track, "cost": cost})
	if options.is_empty():
		return false
	options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.cost) < int(b.cost))
	var pick: Dictionary = options[randi() % mini(4, options.size())]
	return _buy_unit_upgrade(team, str(pick.id), str(pick.track), true)


func ai_try_item_upgrade(team: int) -> bool:
	if item_table == null:
		return false
	var levels: Dictionary = _item_levels.get(team, {})
	var options: Array[Dictionary] = []
	for id in MatchItemTable.all_ids():
		var lv := int(levels.get(id, 0))
		var cost := item_table.cost_to_upgrade(lv)
		if cost > 0 and team_gold(team) >= float(cost):
			options.append({"id": id, "cost": cost, "lv": lv})
	if options.is_empty():
		return false
	options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.cost) < int(b.cost))
	var pick: Dictionary = options[randi() % mini(3, options.size())]
	return _buy_match_item(team, str(pick.id), true)


func _ai_build_site(team: int, data: BuildingData) -> Vector2:
	var anchors: Array[Vector2] = []
	if team < team_bases.size() and team_bases[team]:
		anchors.append((team_bases[team] as BattleBase).global_position)
	for cp in _capture_points:
		if cp is CapturePoint and (cp as CapturePoint).owner_team == team:
			anchors.append((cp as CapturePoint).global_position)
	anchors.shuffle()
	for a in anchors:
		for _try in 14:
			var outward := Vector2.RIGHT
			if map:
				outward = (map.map_center() - a).normalized()
			var side := Vector2(-outward.y, outward.x)
			var p := a + outward * randf_range(50.0, data.place_radius * 0.7) + side * randf_range(-70.0, 70.0)
			if _can_place(data, p, team):
				return p
	return Vector2.INF


func ai_building_count(team: int, building_id: String) -> int:
	## Count all non-dead buildings (including constructing) so AI does not spam mines.
	var n := 0
	for node in get_tree().get_nodes_in_group("battle_buildings"):
		if node is BattleBuilding:
			var b: BattleBuilding = node
			if not b.is_dead and b.team == team and b.data and b.data.building_id == building_id:
				n += 1
	return n


func ai_asset_under_attack(team: int) -> Dictionary:
	## Most valuable threatened asset: keep > mines > captures.
	var best := {"threatened": false, "pos": Vector2.ZERO, "value": 0.0, "kind": ""}
	var home := ai_base_pos(team)
	var enemies_near_home := _enemy_power_near(team, home, 280.0)
	if enemies_near_home > 20.0:
		best = {"threatened": true, "pos": home, "value": 1000.0 + enemies_near_home, "kind": "keep"}
	for n in get_tree().get_nodes_in_group("battle_buildings"):
		if not (n is BattleBuilding):
			continue
		var b: BattleBuilding = n
		if b.is_dead or b.team != team or b.data == null:
			continue
		if b.data.kind != BuildingData.Kind.MINE:
			continue
		var ep := _enemy_power_near(team, b.global_position, 200.0)
		if ep > 15.0:
			var val := 400.0 + ep + float(b.level) * 40.0
			if val > float(best.value):
				best = {"threatened": true, "pos": b.global_position, "value": val, "kind": "mine"}
	for cp in _capture_points:
		if not (cp is CapturePoint):
			continue
		var p: CapturePoint = cp
		if p.owner_team != team:
			continue
		var ep2 := _enemy_power_near(team, p.global_position, 180.0)
		if ep2 > 18.0:
			var val2 := 220.0 + ep2
			if val2 > float(best.value):
				best = {"threatened": true, "pos": p.global_position, "value": val2, "kind": "capture"}
	return best


func _enemy_power_near(team: int, pos: Vector2, radius: float) -> float:
	var power := 0.0
	for n in get_tree().get_nodes_in_group("battle_units"):
		if not (n is CharacterActor):
			continue
		var u: CharacterActor = n
		if u.is_dead or u.team == team:
			continue
		if u.global_position.distance_to(pos) <= radius:
			power += float(u.stats.cost if u.stats else 40)
			power += float(u.hp) * 0.12
	return power


func _friendly_power_near(team: int, pos: Vector2, radius: float) -> float:
	var power := 0.0
	for n in get_tree().get_nodes_in_group("battle_units"):
		if not (n is CharacterActor):
			continue
		var u: CharacterActor = n
		if u.is_dead or u.team != team:
			continue
		if u.global_position.distance_to(pos) <= radius:
			power += float(u.stats.cost if u.stats else 40)
			power += float(u.hp) * 0.12
	return power


func ai_local_fight_lost(team: int, at: Vector2, radius: float = 200.0) -> bool:
	var foes := _enemy_power_near(team, at, radius)
	if foes < 25.0:
		return false
	var friends := _friendly_power_near(team, at, radius)
	if friends <= 0.0:
		return foes > 0.0
	# Outnumbered or badly damaged cluster.
	var hp_ratio := 0.0
	var n := 0
	for u in get_tree().get_nodes_in_group("battle_units"):
		if not (u is CharacterActor):
			continue
		var a: CharacterActor = u
		if a.is_dead or a.team != team:
			continue
		if a.global_position.distance_to(at) > radius:
			continue
		hp_ratio += float(a.hp) / maxf(1.0, float(a.max_hp))
		n += 1
	var avg_hp := hp_ratio / float(maxi(1, n))
	return foes > friends * 1.35 or (foes > friends * 0.9 and avg_hp < 0.42)


func ai_army_centroid(team: int) -> Vector2:
	var c := Vector2.ZERO
	var n := 0
	for u in get_tree().get_nodes_in_group("battle_units"):
		if u is CharacterActor and not (u as CharacterActor).is_dead and (u as CharacterActor).team == team:
			c += (u as CharacterActor).global_position
			n += 1
	if n <= 0:
		return ai_rally_point(team)
	return c / float(n)


func ai_attack_threshold(team: int, minutes: float) -> float:
	var base_v := 70.0 + minutes * 38.0
	match GameState.difficulty:
		GameState.DIFF_EASY:
			base_v *= 1.25
		GameState.DIFF_HARD:
			base_v *= 0.78
		_:
			pass
	base_v *= clampf(GameState.enemy_income_multiplier(), 0.55, 1.45)
	return base_v


func ai_home_defence_quota(team: int, minutes: float) -> int:
	var threat := 0
	if ai_base_threatened(team):
		threat = 3
	var asset := ai_asset_under_attack(team)
	if bool(asset.get("threatened", false)):
		threat = maxi(threat, 2)
	var quota := 1 + int(minutes / 3.5) + threat
	if GameState.difficulty == GameState.DIFF_HARD:
		quota += 1
	return clampi(quota, 1, 6)


func ai_unit_count(team: int) -> int:
	return _count_team(team)


func ai_army_power(team: int) -> float:
	var power := 0.0
	for n in get_tree().get_nodes_in_group("battle_units"):
		if n is CharacterActor:
			var u: CharacterActor = n
			if u.is_dead or u.team != team:
				continue
			power += float(u.stats.cost if u.stats else 40)
			power += float(u.hp) * 0.15
	return power


func ai_biggest_threat(team: int) -> Dictionary:
	var best := {"power": 0.0, "pos": Vector2.ZERO, "team": -1}
	for t in team_count:
		if t == team:
			continue
		if t < team_bases.size() and (team_bases[t] == null or not is_instance_valid(team_bases[t]) or team_bases[t].is_dead):
			continue
		var p := ai_army_power(t)
		if p >= float(best.power):
			best.power = p
			best.team = t
			best.pos = ai_base_pos(t)
			# Prefer centroid of that army if any.
			var c := Vector2.ZERO
			var n := 0
			for u in get_tree().get_nodes_in_group("battle_units"):
				if u is CharacterActor and not (u as CharacterActor).is_dead and (u as CharacterActor).team == t:
					c += (u as CharacterActor).global_position
					n += 1
			if n > 0:
				best.pos = c / float(n)
	return best


func ai_base_threatened(team: int) -> bool:
	var home := ai_base_pos(team)
	for n in get_tree().get_nodes_in_group("battle_units"):
		if n is CharacterActor:
			var u: CharacterActor = n
			if u.is_dead or u.team == team:
				continue
			if u.global_position.distance_to(home) < 260.0:
				return true
	return false


func ai_base_pos(team: int) -> Vector2:
	if team < team_bases.size() and team_bases[team] and is_instance_valid(team_bases[team]):
		return (team_bases[team] as BattleBase).global_position
	return Vector2(balance.lane_width * 0.5, balance.field_mid_y())


func ai_rally_point(team: int) -> Vector2:
	var home := ai_base_pos(team)
	var center := map.map_center() if map else Vector2(balance.lane_width * 0.5, balance.field_mid_y())
	var p := home.lerp(center, 0.18)
	return map.nearest_walkable_world(p) if map else p


func ai_best_capture_target(team: int) -> Vector2:
	var best: Vector2 = ai_rally_point(team)
	var best_d := 999999.0
	var home := ai_base_pos(team)
	for cp in _capture_points:
		if cp is CapturePoint:
			var p: CapturePoint = cp
			if p.owner_team == team:
				continue
			var d := home.distance_to(p.global_position)
			if d < best_d:
				best_d = d
				best = p.global_position
	return best


func ai_nearest_enemy_base_pos(team: int) -> Vector2:
	var home := ai_base_pos(team)
	var best := home
	var best_d := 999999.0
	for t in team_count:
		if t == team:
			continue
		if t >= team_bases.size():
			continue
		var b: BattleBase = team_bases[t]
		if b == null or not is_instance_valid(b) or b.is_dead:
			continue
		var d := home.distance_to(b.global_position)
		if d < best_d:
			best_d = d
			best = b.global_position
	return best


func ai_idle_units(team: int) -> Array:
	var out: Array = []
	for n in get_tree().get_nodes_in_group("battle_units"):
		if not (n is CharacterActor):
			continue
		var u: CharacterActor = n
		if u.is_dead or u.team != team:
			continue
		var brain := _brain_of(u)
		if brain and int(brain.get("order")) == 0:
			out.append(u)
	return out


func ai_order_group(units: Array, kind: String, dest: Vector2) -> void:
	for u in units:
		if not (u is CharacterActor):
			continue
		var brain := _brain_of(u)
		if brain == null:
			continue
		var jitter := dest + Vector2(randf_range(-28, 28), randf_range(-28, 28))
		if map:
			jitter = map.nearest_walkable_world(jitter)
		if kind == "attack_move":
			brain.call("issue_attack_move", jitter)
		else:
			brain.call("issue_move", jitter)


func team_supply_used(team: int) -> int:
	var used := 0
	for u in get_tree().get_nodes_in_group("battle_units"):
		if u is CharacterActor and not (u as CharacterActor).is_dead and int(u.get("team")) == team:
			var actor: CharacterActor = u
			if actor.stats:
				used += actor.stats.resolved_supply_cost()
	used += _train_queue_supply(team)
	return used


func team_supply_cap(team: int) -> int:
	## Keep levels + mines + captures + gentle late-game time bonus (no forever hard cap).
	var level := 1
	if team >= 0 and team < team_bases.size():
		var keep: BattleBase = team_bases[team]
		if keep and is_instance_valid(keep) and not keep.is_dead:
			level = keep.level
	var cap := balance.supply_cap_for_base_level(level) if balance else 20
	var mines := 0
	for n in get_tree().get_nodes_in_group("battle_buildings"):
		if n is BattleBuilding:
			var b: BattleBuilding = n
			if not b.is_dead and b.team == team and b.data and b.data.kind == BuildingData.Kind.MINE:
				mines += 1
	cap += mines * (balance.mine_supply_bonus if balance else 3)
	var caps := 0
	for cp in _capture_points:
		if cp is CapturePoint and (cp as CapturePoint).owner_team == team:
			caps += 1
	cap += caps * (balance.capture_supply_bonus if balance else 2)
	if balance and match_time > balance.supply_time_start_sec:
		var ticks := int((match_time - balance.supply_time_start_sec) / maxf(1.0, balance.supply_time_interval_sec))
		cap += mini(balance.supply_time_bonus_cap, maxi(0, ticks))
	return cap


func team_supply_remaining(team: int) -> int:
	return maxi(0, team_supply_cap(team) - team_supply_used(team))


## Shared affordability check for player and every AI team.
func can_buy_unit(team: int, unit_id: String) -> bool:
	if match_over:
		return false
	if not UnitRoster.has_unit(unit_id):
		return false
	if not _research_for(team).is_unlocked(unit_id):
		return false
	var cost := UnitRoster.deploy_cost(unit_id)
	var supply := UnitRoster.deploy_supply(unit_id)
	if cost <= 0:
		return false
	var max_alive := balance.max_player_units_alive if team == 0 else balance.max_enemy_units_alive
	if _count_team(team) + _train_queue_count(team) >= max_alive:
		return false
	if team_gold(team) + 0.0001 < float(cost):
		return false
	if supply > team_supply_remaining(team):
		return false
	return true


func _train_queue_count(team: int) -> int:
	return (_train_queues.get(team, []) as Array).size()


func _train_queue_supply(team: int) -> int:
	var used := 0
	for job in _train_queues.get(team, []):
		used += UnitRoster.deploy_supply(str(job.get("unit_id")))
	return used


## Single purchase path: validate gold+supply, deduct gold, enqueue training. Never free or negative.
## Gold charged is always UnitRoster.deploy_cost (same number the Units tab shows).
func try_buy_unit(team: int, unit_id: String, gear: Array = [], lane_override: int = -1) -> bool:
	if not can_buy_unit(team, unit_id):
		return false
	var cost := float(UnitRoster.deploy_cost(unit_id))
	if not spend_team_gold(team, cost):
		return false
	if not _train_queues.has(team):
		_train_queues[team] = []
	var queue: Array = _train_queues[team]
	queue.append({
		"unit_id": unit_id,
		"gear": gear,
		"lane": lane_override,
		"time_left": MatchResearch.train_time(unit_id),
	})
	_train_queues[team] = queue
	if team == 0:
		_deploy_cds[unit_id] = balance.deploy_cooldown_for(int(cost)) * _keep_cd_mult(0)
		_hud_dirty = true
		_refresh_hud()
	return true


func _ensure_supply_label() -> void:
	if _supply_label != null and is_instance_valid(_supply_label):
		return
	var row := money_label.get_parent() if money_label else null
	if row == null:
		return
	_supply_label = Label.new()
	_supply_label.name = "SupplyLabel"
	_supply_label.add_theme_font_size_override("font_size", 14)
	_supply_label.add_theme_color_override("font_color", Color(0.82, 0.88, 0.94))
	row.add_child(_supply_label)
	row.move_child(_supply_label, money_label.get_index() + 1)


func _try_deploy(unit_id: String) -> void:
	if match_over or paused:
		return
	if float(_deploy_cds.get(unit_id, 0.0)) > 0.0:
		return
	try_buy_unit(0, unit_id, GameState.get_equipment(unit_id), -1)


func _upgrade_level(team: int, unit_id: String, track: String) -> int:
	var by_unit: Dictionary = _unit_upgrade_levels.get(team, {})
	var levels: Dictionary = by_unit.get(unit_id, {})
	return int(levels.get(track, 0))


func _upgrade_levels_for(team: int, unit_id: String) -> Dictionary:
	var by_unit: Dictionary = _unit_upgrade_levels.get(team, {})
	var levels: Dictionary = by_unit.get(unit_id, {})
	return levels.duplicate()


func _try_buy_unit_upgrade(unit_id: String, track: String, team: int = 0) -> void:
	if match_over or paused or team != 0:
		return
	_buy_unit_upgrade(0, unit_id, track, false)


func _buy_unit_upgrade(team: int, unit_id: String, track: String, use_enemy_money: bool) -> bool:
	if upgrade_table == null:
		return false
	var research := _research_for(team)
	var base_lv := _base_level_for(team)
	var lv := _upgrade_level(team, unit_id, track)
	var payer := team if use_enemy_money or team != 0 else 0
	var gold := team_gold(payer)
	if not research.can_start_upgrade(unit_id, track, lv, gold, base_lv, upgrade_table):
		return false
	var cost := upgrade_table.cost_to_upgrade(lv, track)
	if cost < 0:
		return false
	if not spend_team_gold(payer, float(cost)):
		return false
	research.start_upgrade(unit_id, track, lv, cost)
	if team == 0:
		_refresh_upgrade_buttons()
		_refresh_hud()
	return true


func _apply_upgrades_to_living(team: int, unit_id: String) -> void:
	var levels := _upgrade_levels_for(team, unit_id)
	for u in get_tree().get_nodes_in_group("battle_units"):
		if not (u is CharacterActor):
			continue
		var actor: CharacterActor = u
		if actor.is_dead or actor.team != team:
			continue
		if actor.stats == null or actor.stats.unit_id != unit_id:
			continue
		actor.set_battle_upgrades(levels, upgrade_table)


func _refresh_deploy_tooltip(unit_id: String) -> void:
	if not _deploy_buttons.has(unit_id):
		return
	var stats := UnitRoster.load_stats(unit_id)
	if stats == null:
		return
	var levels := _upgrade_levels_for(0, unit_id)
	var eff := EffectiveStats.compute(stats, GameState.get_equipment(unit_id))
	if upgrade_table:
		upgrade_table.apply(eff, levels)
	var btn: Button = _deploy_buttons[unit_id]
	btn.tooltip_text = "%s\n%d gold · %d supply\nHP %d · ATK %d · BLD %d · SPD %.0f\nCD %.2fs%s" % [
		stats.display_name,
		UnitRoster.deploy_cost(unit_id),
		UnitRoster.deploy_supply(unit_id),
		eff.max_hp, eff.attack, eff.building_damage, eff.speed, eff.attack_cooldown,
		" · RNG %.0f" % eff.range_px if stats.is_ranged else "",
	]


func _refresh_upgrade_buttons() -> void:
	if upgrade_table == null:
		return
	var research := _research_for(0)
	var base_lv := _base_level_for(0)
	for unit_id in _unlock_buttons.keys():
		var ub: Button = _unlock_buttons[unit_id]
		var unlock_job := _research_job_for(0, MatchResearch.KIND_UNLOCK, unit_id)
		if research.is_unlocked(unit_id):
			ub.text = "Unlocked"
			ub.disabled = true
			ub.modulate = Color(0.55, 0.75, 0.55)
			ub.tooltip_text = "Unit unlocked"
		elif not unlock_job.is_empty():
			var left := maxf(0.0, float(unlock_job.get("time_left", 0.0)))
			ub.text = "Unlocking %.0fs" % ceilf(left)
			ub.disabled = true
			ub.modulate = Color(0.85, 0.9, 0.55)
			ub.tooltip_text = "Researching unlock…"
		else:
			var ucost := MatchResearch.unlock_cost(unit_id)
			var utime := MatchResearch.unlock_time(unit_id)
			ub.text = "Unlock %dg · %.0fs" % [ucost, utime]
			var can := research.can_start_unlock(unit_id, money, base_lv) and not match_over
			ub.disabled = not can
			ub.modulate = Color.WHITE if can else Color(0.6, 0.6, 0.65)
			ub.tooltip_text = "Unlock to train this unit\n%d gold · %.0fs" % [ucost, utime]
	for key in _upgrade_buttons.keys():
		var parts: PackedStringArray = str(key).split("|")
		if parts.size() != 2:
			continue
		var unit_id2 := parts[0]
		var track := parts[1]
		var btn: Button = _upgrade_buttons[key]
		var lv := _upgrade_level(0, unit_id2, track)
		var label := UnitUpgradeTable.track_label(track)
		var up_job := _research_job_for(0, MatchResearch.KIND_UPGRADE, unit_id2, track)
		if not research.is_unlocked(unit_id2):
			btn.text = "%s · locked" % label
			btn.disabled = true
			btn.modulate = Color(0.5, 0.5, 0.55)
			btn.tooltip_text = "Unlock unit first"
		elif not up_job.is_empty():
			var left2 := maxf(0.0, float(up_job.get("time_left", 0.0)))
			btn.text = "%s researching %.0fs" % [label, ceilf(left2)]
			btn.disabled = true
			btn.modulate = Color(0.85, 0.9, 0.55)
			btn.tooltip_text = "Research in progress"
		else:
			btn.modulate = Color.WHITE
			var cost := upgrade_table.cost_to_upgrade(lv, track)
			if cost < 0:
				btn.text = "%s Lv%d · MAX" % [label, lv]
				btn.disabled = true
				btn.tooltip_text = "%s maxed (Lv%d · %s)" % [label, lv, upgrade_table.bonus_text(track, lv)]
			else:
				var tsec := MatchResearch.upgrade_research_time(track, lv)
				btn.text = "%s Lv%d · %dg · %.0fs" % [label, lv, cost, tsec]
				var can_up := research.can_start_upgrade(unit_id2, track, lv, money, base_lv, upgrade_table)
				btn.disabled = not can_up or match_over
				btn.tooltip_text = "%s Lv%d → Lv%d\n%s\nCost %dg · %.0fs research" % [
					label, lv, lv + 1, upgrade_table.next_bonus_text(track), cost, tsec
				]
	for unit_id3 in _upgrade_stat_labels.keys():
		_refresh_upgrade_stat_label(str(unit_id3))
	for unit_id4 in _deploy_buttons.keys():
		_refresh_deploy_tooltip(str(unit_id4))


func _refresh_upgrade_stat_label(unit_id: String) -> void:
	if not _upgrade_stat_labels.has(unit_id):
		return
	var stats := UnitRoster.load_stats(unit_id)
	if stats == null:
		return
	var levels := _upgrade_levels_for(0, unit_id)
	var eff := EffectiveStats.compute(stats, GameState.get_equipment(unit_id))
	if upgrade_table:
		upgrade_table.apply(eff, levels)
	var lbl: Label = _upgrade_stat_labels[unit_id]
	var rng := "  RNG %.0f" % eff.range_px if stats.is_ranged else ""
	lbl.text = "HP %d  ATK %d  BLD %d\nSPD %.0f  CD %.2fs%s" % [
		eff.max_hp, eff.attack, eff.building_damage, eff.speed, eff.attack_cooldown, rng
	]


func _spawn_unit(unit_id: String, team: int, gear: Array, lane_override: int, force: bool = false) -> bool:
	## Hard supply gate for every spawn path (player, AI, waves). `force` is capture/sim only.
	if not force:
		var st_check := UnitRoster.load_stats(unit_id)
		if st_check and st_check.resolved_supply_cost() > team_supply_remaining(team):
			return false
	var packed := UnitRoster.load_scene(unit_id)
	if packed == null:
		return false
	var actor: CharacterActor = packed.instantiate() as CharacterActor
	if actor == null:
		return false
	actor.battle_mode = true
	actor.team = team
	actor.scale = Vector2(balance.unit_scale, balance.unit_scale)
	actor.set_battle_upgrades(_upgrade_levels_for(team, unit_id), upgrade_table)
	_apply_match_items_to_actor(actor, team)
	for item in gear:
		if item is ItemData:
			actor.equip_item(item)

	var lane := lane_override if lane_override >= 0 else randi() % maxi(1, balance.lane_count)
	var spawn := Vector2(balance.player_base_x + 70.0, balance.lane_y(lane))
	if map:
		spawn = map.lane_spawn_world(team, lane)
	spawn.y += randf_range(-balance.unit_spawn_y_jitter, balance.unit_spawn_y_jitter)
	# Prefer spawn at owned forward capture if any (player)
	if team == 0 and not ffa_mode:
		var forward: CapturePoint = null
		for cp in _capture_points:
			if cp is CapturePoint and (cp as CapturePoint).owner_team == 0:
				if forward == null or (cp as CapturePoint).global_position.x > forward.global_position.x:
					forward = cp
		if forward and randf() < 0.55:
			spawn = forward.global_position + Vector2(randf_range(-20, 20), randf_range(-24, 24))
	actor.position = spawn
	if map:
		actor.position = map.nearest_walkable_world(actor.position)

	units_root.add_child(actor)
	var ring := actor.get_node_or_null("SelectRing") as ColorRect
	if ring:
		ring.offset_left = -20.0
		ring.offset_right = 20.0
		ring.offset_top = -3.0
		ring.offset_bottom = 4.0
	if actor.hp_bar:
		actor.hp_bar.custom_minimum_size = Vector2(36, 5)
		actor.hp_bar.size = Vector2(36, 5)
		actor.hp_bar.position = Vector2(-18, -6)

	var brain: Node = BrainScript.new()
	actor.add_child(brain)
	brain.call(
		"configure",
		actor,
		team,
		balance,
		player_base,
		enemy_base,
		units_root,
		projectiles_root,
		map,
		team_bases,
		combat_pool
	)

	if team == 0:
		brain.call("issue_attack_move", rally_point)
	else:
		var dest := ai_rally_point(team)
		brain.call("issue_attack_move", dest)

	if not actor.died.is_connected(_on_unit_died.bind(actor, team)):
		actor.died.connect(_on_unit_died.bind(actor, team))
	return true


func _apply_match_items_to_actor(actor: CharacterActor, team: int) -> void:
	if actor == null or actor.stats == null or item_table == null:
		return
	actor.set_meta("match_item_table", item_table)
	actor.set_meta("match_item_levels", _item_levels_for(team))
	if team < team_bases.size() and team_bases[team] and is_instance_valid(team_bases[team]):
		actor.set_meta("match_item_keep_pos", (team_bases[team] as BattleBase).global_position)
	# Refresh vitals so Plate Armor HP/DEF apply immediately.
	var ratio := 1.0 if actor.max_hp <= 0 else float(actor.hp) / float(actor.max_hp)
	var eff := actor.get_effective()
	actor.max_hp = eff.max_hp
	actor.defence = eff.defence
	actor.special_defence = eff.special_defence
	if not actor.is_dead:
		actor.hp = clampi(int(round(float(actor.max_hp) * ratio)), 1, actor.max_hp)


func _on_unit_died(actor: CharacterActor, team: int) -> void:
	if match_over:
		return
	if actor == null or actor.stats == null:
		return
	var bounty := float(balance.bounty_for(actor.stats.cost))
	# Killer bounty: distribute to every other living team evenly? Prefer nearest rival.
	# Simple: player gets bounty for any AI kill; AI killer teams get bounty for player kills.
	if team != 0:
		spend_team_gold(0, -bounty) # credit player
	else:
		# Give bounty to a random living AI (or team 1 in duel).
		var recipients: Array[int] = []
		for t in range(1, team_count):
			if t < team_bases.size() and team_bases[t] and is_instance_valid(team_bases[t]) and not team_bases[t].is_dead:
				recipients.append(t)
		if recipients.is_empty():
			return
		var r: int = recipients[randi() % recipients.size()]
		spend_team_gold(r, -bounty)


func _count_team(team: int) -> int:
	var n := 0
	for u in get_tree().get_nodes_in_group("battle_units"):
		if u is CharacterActor and not (u as CharacterActor).is_dead and int(u.get("team")) == team:
			n += 1
	return n


func _arm_build(data: BuildingData) -> void:
	if team_gold(0) + 0.0001 < float(data.cost):
		return
	# Clear other-building selection but keep the keep selected for restore after place/cancel.
	if _selected_building and is_instance_valid(_selected_building):
		_selected_building.set_selected(false)
	_selected_building = null
	if player_base:
		_base_selected = true
		player_base.set_selected(true)
	_place_data = data
	_attack_move_armed = false
	_pure_move_armed = false
	if _ghost:
		_ghost.queue_free()
	_ghost = Node2D.new()
	fx_root.add_child(_ghost)
	var lv1 := data.get_level(1)
	var tex := data.get_texture(1)
	var sc := lv1.display_scale if lv1 else 0.4
	if tex:
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.centered = false
		spr.scale = Vector2(sc, sc)
		spr.position = Vector2(-float(tex.get_width()) * sc * 0.5, -float(tex.get_height()) * sc)
		var center := map.map_center() if map else Vector2.ZERO
		spr.flip_h = data.should_flip_for_team(0, Vector2.ZERO, center)
		spr.modulate = Color(1, 1, 1, 0.55)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_ghost.add_child(spr)
	else:
		var g := ColorRect.new()
		g.size = Vector2(36, 36)
		g.position = Vector2(-18, -30)
		g.color = Color(0.4, 0.9, 0.5, 0.4)
		_ghost.add_child(g)
	# Hide bottom panel + base info while ghost placement is active.
	if building_info:
		building_info.visible = false
	_sync_chrome_for_selection()
	_refresh_hud()


func _cancel_build() -> void:
	var was_placing := _place_data != null
	_place_data = null
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	if was_placing:
		# Restore Buildings tab with the keep still selected.
		if player_base:
			_base_selected = true
			player_base.set_selected(true)
		_show_buildings_tab()
	_sync_chrome_for_selection()
	_refresh_hud()


func _update_ghost() -> void:
	if _ghost == null or _place_data == null:
		return
	var world_pos := _screen_to_world(get_viewport().get_mouse_position())
	if map:
		world_pos = map.nearest_walkable_world(world_pos)
	_ghost.global_position = world_pos
	var ok := _can_place(_place_data, world_pos, 0)
	var tint := Color(0.45, 1.0, 0.55, 0.55) if ok else Color(1.0, 0.35, 0.3, 0.55)
	if _ghost.get_child_count() > 0:
		var child := _ghost.get_child(0)
		if child is Sprite2D:
			(child as Sprite2D).modulate = tint
		elif child is ColorRect:
			(child as ColorRect).color = tint


func _can_place(data: BuildingData, world_pos: Vector2, team: int) -> bool:
	if map == null or data == null:
		return false
	if not map.is_world_walkable(world_pos):
		return false
	# Must be near base or owned capture
	var ok_anchor := false
	var base_pos := Vector2(balance.player_base_x if team == 0 else balance.enemy_base_x, balance.field_mid_y())
	if team < team_bases.size() and team_bases[team] and is_instance_valid(team_bases[team]):
		base_pos = (team_bases[team] as BattleBase).global_position
	var place_slack := 56.0
	if data.place_near_base and world_pos.distance_to(base_pos) <= data.place_radius + place_slack:
		ok_anchor = true
	if data.place_near_capture:
		for cp in _capture_points:
			if cp is CapturePoint and (cp as CapturePoint).owner_team == team:
				if world_pos.distance_to((cp as CapturePoint).global_position) <= data.place_radius + place_slack:
					ok_anchor = true
	if not ok_anchor:
		return false
	# Not overlapping other buildings / keep footprint
	if world_pos.distance_to(base_pos) < 52.0:
		return false
	for n in get_tree().get_nodes_in_group("battle_buildings"):
		if n is BattleBuilding and not (n as BattleBuilding).is_dead:
			if (n as BattleBuilding).global_position.distance_to(world_pos) < 40.0:
				return false
	return true


func _place_building(data: BuildingData, team: int, world_pos: Vector2) -> bool:
	if not _can_place(data, world_pos, team):
		return false
	var b := BattleBuilding.new()
	world.add_child(b)
	b.setup(data, team, world_pos, map, 1, MatchResearch.build_time(data))
	return true


func _try_place_near(data: BuildingData, team: int, world_pos: Vector2) -> bool:
	## Snap to walkable and spiral-search a valid site so clicks near the keep plaza succeed.
	var seeds: Array[Vector2] = [world_pos]
	var base_pos := Vector2(balance.player_base_x if team == 0 else balance.enemy_base_x, balance.field_mid_y())
	if team < team_bases.size() and team_bases[team] and is_instance_valid(team_bases[team]):
		base_pos = (team_bases[team] as BattleBase).global_position
	var outward := Vector2.RIGHT if team == 0 else Vector2.LEFT
	if map:
		seeds.append(map.nearest_walkable_world(world_pos))
		var toward := (world_pos - base_pos)
		if toward.length() < 8.0:
			toward = outward
		else:
			toward = toward.normalized()
		for dist in [72.0, 96.0, 120.0, 148.0]:
			seeds.append(map.nearest_walkable_world(base_pos + toward * dist))
			seeds.append(map.nearest_walkable_world(base_pos + toward * dist + Vector2(0, 40)))
			seeds.append(map.nearest_walkable_world(base_pos + toward * dist + Vector2(0, -40)))
			seeds.append(map.nearest_walkable_world(base_pos + outward * dist))
	for seed_pos in seeds:
		if _place_building(data, team, seed_pos):
			return true
		for r in range(20, 120, 20):
			for ang_i in 12:
				var ang := float(ang_i) * TAU / 12.0
				var p := seed_pos + Vector2(cos(ang), sin(ang)) * float(r)
				if map:
					p = map.nearest_walkable_world(p)
				if _place_building(data, team, p):
					return true
	return false


func _confirm_place_default() -> void:
	## Enter while placing: drop at the best valid site near own keep.
	if _place_data == null or match_over or paused:
		return
	var data := _place_data
	var cost := float(data.cost)
	if team_gold(0) + 0.0001 < cost:
		return
	var base_pos := Vector2(balance.player_base_x, balance.field_mid_y())
	if player_base and is_instance_valid(player_base):
		base_pos = player_base.global_position
	var aim := base_pos + Vector2.RIGHT * 110.0
	if _try_place_near(data, 0, aim):
		spend_team_gold(0, cost)
		_cancel_build()


func _on_player_base_level(new_level: int) -> void:
	economy_level = new_level
	_refresh_hud()


func _try_upgrade_selected() -> void:
	if match_over or paused:
		return
	if _base_selected and player_base:
		if not player_base.can_upgrade():
			_refresh_building_info()
			return
		var cost := player_base.next_upgrade_cost()
		if cost < 0 or money < float(cost):
			_refresh_building_info()
			return
		if player_base.start_upgrade():
			money -= float(cost)
		_refresh_hud()
		return
	if _selected_building and is_instance_valid(_selected_building) and not _selected_building.is_dead:
		if not _selected_building.can_upgrade():
			_refresh_building_info()
			return
		var bcost := _selected_building.next_upgrade_cost()
		if bcost < 0 or money < float(bcost):
			_refresh_building_info()
			return
		if _selected_building.start_upgrade():
			money -= float(bcost)
		_refresh_hud()



func _toggle_pause() -> void:
	paused = not paused
	pause_btn.text = "Resume" if paused else "Pause"
	world.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT


func _refresh_hud() -> void:
	if player_base:
		economy_level = player_base.level
	money = team_money[0] if team_money.size() > 0 else money
	if team_money.size() > 1:
		enemy_money = team_money[1]
	var money_i := int(money)
	if money_i != _hud_money_shown:
		_hud_money_shown = money_i
		money_label.text = "Gold %d" % money_i
	var income := team_income_per_sec(0)
	var keep_only := balance.keep_income_at_time(match_time)
	income_label.text = "+%.0f/s (keep %.0f)" % [income, keep_only]
	_ensure_supply_label()
	if _supply_label:
		var supply_txt := "Supply %d/%d" % [team_supply_used(0), team_supply_cap(0)]
		if supply_txt != _hud_supply_shown:
			_hud_supply_shown = supply_txt
			_supply_label.text = supply_txt
	if enemy_gold_label:
		var diff := GameState.difficulty_short()
		if ffa_mode:
			enemy_gold_label.text = "AI %s · gold %d/%d/%d · Sup %d/%d" % [
				diff,
				int(team_gold(1)), int(team_gold(2)), int(team_gold(3)),
				team_supply_used(1), team_supply_cap(1),
			]
		else:
			enemy_gold_label.text = "E-Gold %d · %s · Sup %d/%d" % [
				int(enemy_money),
				diff,
				team_supply_used(1),
				team_supply_cap(1),
			]
	wave_label.text = "Wave %d · %d:%02d" % [wave_index, int(match_time) / 60, int(match_time) % 60]
	_ensure_research_hud_label()
	if _research_hud_label:
		var research := _research_for(0)
		if research.queue.is_empty():
			_research_hud_label.text = ""
		else:
			var bits: PackedStringArray = PackedStringArray()
			for job in research.queue:
				bits.append("%s %.0fs" % [str(job.get("label", "Research")), ceilf(float(job.get("time_left", 0.0)))])
			_research_hud_label.text = "Research: " + " · ".join(bits)
	if player_base:
		player_base_hp.max_value = player_base.max_hp
		player_base_hp.value = player_base.hp
		_style_hp_bar(player_base_hp, TeamColors.player)
	if enemy_base:
		enemy_base_hp.max_value = enemy_base.max_hp
		enemy_base_hp.value = enemy_base.hp
		_style_hp_bar(enemy_base_hp, TeamColors.enemy)
	for i in _extra_base_bars.size():
		var t := i + 2
		var bar: ProgressBar = _extra_base_bars[i]
		if t < team_bases.size() and team_bases[t] and is_instance_valid(team_bases[t]):
			var b: BattleBase = team_bases[t]
			bar.max_value = b.max_hp
			bar.value = 0 if b.is_dead else b.hp
			bar.visible = true
		else:
			bar.visible = false
	var flags := ""
	if _attack_move_armed:
		flags = "Attack-move armed"
	elif _pure_move_armed:
		flags = "Move armed"
	elif _place_data:
		flags = "Place %s" % _place_data.display_name
	elif _base_selected:
		flags = "Base selected"
	elif _selected_building:
		flags = "%s Lv%d" % [_selected_building.display_name, _selected_building.level]
	elif _selected.size() > 0:
		flags = "%d selected" % _selected.size()
	status_label.text = flags
	_refresh_building_info()


func _update_deploy_button_states() -> void:
	var supply_left := team_supply_remaining(0)
	var research := _research_for(0)
	for unit_id in _deploy_buttons.keys():
		var btn: Button = _deploy_buttons[unit_id]
		if not UnitRoster.has_unit(unit_id):
			continue
		var unlocked := research.is_unlocked(unit_id)
		var cd := float(_deploy_cds.get(unit_id, 0.0))
		var supply_ok := UnitRoster.deploy_supply(unit_id) <= supply_left
		var deploy_g := UnitRoster.deploy_cost(unit_id)
		var can := (
			unlocked
			and money >= float(deploy_g)
			and cd <= 0.0
			and supply_ok
			and not match_over
			and not paused
		)
		btn.disabled = not can
		if not unlocked:
			btn.modulate = Color(0.45, 0.45, 0.48)
			btn.tooltip_text = "Research to unlock"
		elif not supply_ok and cd <= 0.0:
			btn.modulate = Color(0.55, 0.55, 0.58)
			_refresh_deploy_tooltip(unit_id)
		else:
			btn.modulate = Color(0.65, 0.65, 0.7) if cd > 0.0 else (Color.WHITE if can else Color(0.75, 0.75, 0.78))
			_refresh_deploy_tooltip(unit_id)
	for id in _build_buttons.keys():
		var data := BuildingCatalog.by_id(id)
		var btn2: Button = _build_buttons[id]
		if data:
			btn2.disabled = money < float(data.cost) or match_over or paused
	# Research button text only when the research tab is visible.
	if _bottom_tab == "upgrades":
		_refresh_upgrade_buttons()
	if _bottom_tab == "items":
		_refresh_item_buttons()


func _mouse_over_ui() -> bool:
	var mp := get_viewport().get_mouse_position()
	var vr := get_viewport().get_visible_rect().size
	if mp.y <= 56.0:
		return true
	if _bottom_panel_open and bottom_panel.visible and bottom_panel.get_global_rect().has_point(mp):
		return true
	if not _bottom_panel_open and mp.y >= vr.y - 8.0:
		# Thin dead zone at the very bottom only when the panel is tucked away.
		return true
	if help_panel.visible and help_panel.get_global_rect().has_point(mp):
		return true
	if building_info.visible and building_info.get_global_rect().has_point(mp):
		return true
	if minimap_panel.get_global_rect().has_point(mp):
		return true
	return false


func _screen_to_world(screen_pos: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * screen_pos


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).physical_keycode
		var ctrl: bool = event.ctrl_pressed or event.meta_pressed
		if ctrl and key == KEY_A:
			_select_all_player()
			get_viewport().set_input_as_handled()
			return
		match key:
			KEY_ESCAPE:
				if help_panel.visible:
					help_panel.visible = false
				elif _place_data:
					_cancel_build()
				elif _attack_move_armed or _pure_move_armed:
					_attack_move_armed = false
					_pure_move_armed = false
					_refresh_hud()
				elif _base_selected or _selected_building != null or not _selected.is_empty():
					_clear_selection()
					_clear_building_selection()
					_sync_chrome_for_selection()
					_refresh_hud()
				else:
					_toggle_pause()
				get_viewport().set_input_as_handled()
			KEY_F1:
				_toggle_help()
				get_viewport().set_input_as_handled()
			KEY_A:
				_place_data = null
				_pure_move_armed = false
				_attack_move_armed = true
				_refresh_hud()
				get_viewport().set_input_as_handled()
			KEY_M:
				_place_data = null
				_attack_move_armed = false
				_pure_move_armed = true
				_refresh_hud()
				get_viewport().set_input_as_handled()
			KEY_H:
				_hold_selected()
			KEY_B:
				## Select own keep (opens Units/Research/Buildings panel).
				_clear_selection()
				_select_base()
				_sync_chrome_for_selection()
				_refresh_hud()
				get_viewport().set_input_as_handled()
			KEY_N:
				## Arm Gold Mine placement (affordability checked in _arm_build).
				var mine := BuildingCatalog.by_id("gold_mine")
				if mine:
					_arm_build(mine)
				get_viewport().set_input_as_handled()
			KEY_ENTER, KEY_KP_ENTER:
				if _place_data != null:
					_confirm_place_default()
					get_viewport().set_input_as_handled()
			KEY_U:
				_try_upgrade_selected()
				get_viewport().set_input_as_handled()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
				var idx := key - KEY_1
				if idx >= 0 and idx < _loadout.size():
					_try_deploy(_loadout[idx])
		return

	if paused or match_over:
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_camera(0.1)
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_camera(-0.1)
			return
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			_middle_dragging = mb.pressed
			_middle_last = mb.position
			get_viewport().set_input_as_handled()
			return
		if _mouse_over_ui():
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_on_left_mouse(mb)
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_on_right_mouse(mb)
			return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _middle_dragging:
			camera.position -= (mm.position - _middle_last) / camera.zoom
			_middle_last = mm.position
			_clamp_camera()
		elif _right_pressing:
			if not _right_panning and (mm.position - _right_press_screen).length() >= CLICK_DRAG_THRESHOLD_PX:
				_right_panning = true
			if _right_panning:
				camera.position -= (mm.position - _right_last_screen) / camera.zoom
				_right_last_screen = mm.position
				_clamp_camera()
				get_viewport().set_input_as_handled()
		elif _box_selecting:
			_update_select_box(mm.position)


func _on_right_mouse(mb: InputEventMouseButton) -> void:
	if mb.pressed:
		if _place_data:
			_cancel_build()
			get_viewport().set_input_as_handled()
			return
		_right_pressing = true
		_right_panning = false
		_right_press_screen = mb.position
		_right_last_screen = mb.position
		get_viewport().set_input_as_handled()
		return
	if not _right_pressing:
		return
	_right_pressing = false
	var was_pan := _right_panning
	_right_panning = false
	if not was_pan:
		_on_right_click(mb.position)
	get_viewport().set_input_as_handled()


func _on_left_mouse(mb: InputEventMouseButton) -> void:
	if mb.pressed:
		if _place_data:
			var world := _screen_to_world(mb.position)
			var pdata := _place_data
			var cost := float(pdata.cost)
			if team_gold(0) + 0.0001 >= cost and _try_place_near(pdata, 0, world):
				spend_team_gold(0, cost)
				_cancel_build()
			get_viewport().set_input_as_handled()
			return
		if _attack_move_armed:
			_order_attack_move(_screen_to_world(mb.position))
			_attack_move_armed = false
			_refresh_hud()
			get_viewport().set_input_as_handled()
			return
		if _pure_move_armed:
			_order_move(_screen_to_world(mb.position))
			_pure_move_armed = false
			_refresh_hud()
			get_viewport().set_input_as_handled()
			return
		_box_selecting = true
		_box_start_screen = mb.position
		# Keep the marquee hidden until drag exceeds the click threshold.
		select_box.visible = false
		select_box.size = Vector2.ZERO
		get_viewport().set_input_as_handled()
	else:
		if not _box_selecting:
			return
		_box_selecting = false
		select_box.visible = false
		var end_screen := mb.position
		var add := Input.is_physical_key_pressed(KEY_SHIFT)
		if (end_screen - _box_start_screen).length() < CLICK_DRAG_THRESHOLD_PX:
			# Plain left click: pick friendly unit/building, else clear selection + panels.
			_click_select(_screen_to_world(end_screen), add)
		else:
			_box_select(_box_start_screen, end_screen, add)
		get_viewport().set_input_as_handled()


func _update_select_box(end_screen: Vector2) -> void:
	var a := _box_start_screen
	var b := end_screen
	if (b - a).length() < CLICK_DRAG_THRESHOLD_PX:
		select_box.visible = false
		return
	select_box.visible = true
	select_box.position = Vector2(minf(a.x, b.x), minf(a.y, b.y))
	select_box.size = Vector2(absf(a.x - b.x), absf(a.y - b.y))


func _click_select(world_pos: Vector2, add: bool) -> void:
	# Prefer owned structures so the keep is always clickable (no unit overlap steal).
	if player_base and player_base.contains_point(world_pos):
		_clear_selection()
		_select_base()
		_last_click_unit = null
		return
	var bhit := _pick_player_building(world_pos)
	if bhit != null:
		_clear_selection()
		_select_building(bhit)
		_last_click_unit = null
		return

	var hit := _pick_player_unit(world_pos)
	var now := Time.get_ticks_msec()
	if hit != null and hit == _last_click_unit and now - _last_click_ms < 350:
		_clear_building_selection()
		_select_all_of_type(hit.stats.unit_id if hit.stats else "")
		_last_click_ms = 0
		_last_click_unit = null
		return
	_last_click_ms = now
	_last_click_unit = hit
	if hit != null:
		_clear_building_selection()
		if add:
			_toggle_select(hit)
			_sync_chrome_for_selection()
		else:
			_set_selection([hit])
		return
	if not add:
		_clear_selection()
		_clear_building_selection()
		_sync_chrome_for_selection()


func _pick_player_building(world_pos: Vector2) -> BattleBuilding:
	var best: BattleBuilding = null
	var best_d := 9999.0
	for n in get_tree().get_nodes_in_group("battle_player_buildings"):
		if n is BattleBuilding:
			var b: BattleBuilding = n
			if b.is_dead:
				continue
			if b.contains_point(world_pos):
				var d := b.global_position.distance_to(world_pos)
				if d < best_d:
					best_d = d
					best = b
	return best


func _select_building(b: BattleBuilding) -> void:
	_clear_building_selection()
	_selected_building = b
	_base_selected = false
	if b:
		b.set_selected(true)
	_refresh_building_info()
	_sync_chrome_for_selection()


func _select_base() -> void:
	_clear_building_selection()
	_base_selected = true
	if player_base:
		player_base.set_selected(true)
	if _place_data == null:
		_show_units_tab()
	_refresh_building_info()
	_sync_chrome_for_selection()


func _clear_building_selection() -> void:
	if _selected_building and is_instance_valid(_selected_building):
		_selected_building.set_selected(false)
	_selected_building = null
	_base_selected = false
	if player_base:
		player_base.set_selected(false)
	if building_info:
		building_info.visible = false


func _refresh_building_info() -> void:
	if building_info == null:
		return
	if _place_data != null:
		building_info.visible = false
		return
	var show := false
	var title := ""
	var stats_text := ""
	var can_up := false
	var cost := -1
	var upgrading := false
	var prog := 0.0
	var prog_max := 1.0

	if _base_selected and player_base:
		show = true
		title = "Base  ·  Lv%d / %d" % [player_base.level, player_base.data.max_level() if player_base.data else 4]
		var st := player_base.current_stats()
		var next := player_base.data.get_level(player_base.level + 1) if player_base.can_upgrade() else null
		var cap_now := team_supply_cap(0)
		var used_now := team_supply_used(0)
		stats_text = "HP %d/%d\nDEF %d  ATK %d\nSupply %d/%d\nKeep income +%.1f/s" % [
			player_base.hp, player_base.max_hp,
			st.defence if st else player_base.defence,
			st.attack if st else 0,
			used_now, cap_now,
			balance.keep_income_at_time(match_time),
		]
		if next:
			var gain := balance.supply_gain_on_base_upgrade(player_base.level)
			var next_cap := balance.supply_cap_for_base_level(player_base.level + 1)
			stats_text += "\nNext: HP %d  DEF %d  ATK %d\nSupply from keep %d (+%d)" % [
				next.max_hp, next.defence, next.attack, next_cap, gain,
			]
		var train_bits: PackedStringArray = PackedStringArray()
		for job in _train_queues.get(0, []):
			var uid := str(job.get("unit_id"))
			var st_u := UnitRoster.load_stats(uid)
			var nm := st_u.display_name if st_u else uid
			train_bits.append("%s (%.0fs)" % [nm, ceilf(float(job.get("time_left", 0.0)))])
		if train_bits.is_empty():
			stats_text += "\nTraining: —"
		else:
			stats_text += "\nTraining: " + " | ".join(train_bits)
		can_up = player_base.can_upgrade()
		cost = player_base.next_upgrade_cost()
		upgrading = player_base.upgrading
		prog = player_base.upgrade_time_total - player_base.upgrade_time_left
		prog_max = maxf(0.01, player_base.upgrade_time_total)
	elif _selected_building and is_instance_valid(_selected_building) and not _selected_building.is_dead:
		var b := _selected_building
		show = true
		title = "%s  ·  Lv%d / %d" % [b.display_name, b.level, b.data.max_level() if b.data else 4]
		var st2 := b.current_stats()
		match b.data.kind if b.data else BuildingData.Kind.TOWER:
			BuildingData.Kind.TOWER:
				stats_text = "HP %d/%d\nATK %d  Range %.0f" % [b.hp, b.max_hp, st2.attack if st2 else 0, st2.attack_range if st2 else 0.0]
			BuildingData.Kind.MINE:
				stats_text = "HP %d/%d\nIncome +%.1f/s" % [b.hp, b.max_hp, st2.income_per_sec if st2 else 0.0]
			_:
				stats_text = "HP %d/%d" % [b.hp, b.max_hp]
		if b.constructing:
			stats_text += "\nBuilding… %.0fs left" % ceilf(b.build_time_left)
			upgrading = true
			prog = b.build_time_total - b.build_time_left
			prog_max = maxf(0.01, b.build_time_total)
			can_up = false
			cost = -1
		else:
			can_up = b.can_upgrade()
			cost = b.next_upgrade_cost()
			upgrading = b.upgrading
			prog = b.upgrade_time_total - b.upgrade_time_left
			prog_max = maxf(0.01, b.upgrade_time_total)

	building_info.visible = show
	if not show:
		return
	building_info_title.text = title
	building_info_stats.text = stats_text
	building_info_progress.visible = upgrading
	if upgrading:
		building_info_progress.max_value = prog_max
		building_info_progress.value = prog
	if upgrading:
		building_upgrade_btn.text = "Upgrading…"
		building_upgrade_btn.disabled = true
	elif not can_up:
		building_upgrade_btn.text = "Max level"
		building_upgrade_btn.disabled = true
	else:
		building_upgrade_btn.text = "Upgrade %d  [U]" % cost
		building_upgrade_btn.disabled = money < float(cost)


func _box_select(screen_a: Vector2, screen_b: Vector2, add: bool) -> void:
	_clear_building_selection()
	var wa := _screen_to_world(screen_a)
	var wb := _screen_to_world(screen_b)
	var rect := Rect2(Vector2(minf(wa.x, wb.x), minf(wa.y, wb.y)), Vector2(absf(wa.x - wb.x), absf(wa.y - wb.y)))
	var hits: Array[CharacterActor] = []
	for u in get_tree().get_nodes_in_group("battle_player"):
		if u is CharacterActor and not (u as CharacterActor).is_dead and rect.has_point((u as CharacterActor).global_position):
			hits.append(u)
	if add:
		for h in hits:
			if h not in _selected:
				_selected.append(h)
				h.set_selected(true)
		_sync_chrome_for_selection()
	else:
		_set_selection(hits)


func _pick_player_unit(world_pos: Vector2) -> CharacterActor:
	var best: CharacterActor = null
	var best_d := 22.0
	for u in get_tree().get_nodes_in_group("battle_player"):
		if u is CharacterActor and not (u as CharacterActor).is_dead:
			var d: float = (u as CharacterActor).global_position.distance_to(world_pos)
			if d < best_d:
				best_d = d
				best = u
	return best


func _pick_enemy_at(world_pos: Vector2) -> Combatant:
	var best: Combatant = null
	var best_d := 24.0
	for u in get_tree().get_nodes_in_group("battle_enemy"):
		if u is CharacterActor and not (u as CharacterActor).is_dead:
			var d: float = (u as CharacterActor).global_position.distance_to(world_pos)
			if d < best_d:
				best_d = d
				best = u
	for n in get_tree().get_nodes_in_group("battle_buildings"):
		if n is BattleBuilding:
			var b: BattleBuilding = n
			if not b.is_dead and b.team != 0 and b.contains_point(world_pos):
				return b
	if enemy_base and not enemy_base.is_dead and enemy_base.contains_point(world_pos):
		return enemy_base
	return best


func _on_right_click(screen_pos: Vector2) -> void:
	var world := _screen_to_world(screen_pos)
	if player_base and player_base.contains_point(world):
		rally_point = balance.clamp_field(Vector2(balance.player_base_x + balance.rally_offset_x, world.y))
		_update_rally_marker()
		_flash_marker(_rally_marker, rally_point)
		return
	# Rally to owned capture
	for cp in _capture_points:
		if cp is CapturePoint and (cp as CapturePoint).owner_team == 0:
			if world.distance_to((cp as CapturePoint).global_position) < 40.0 and _selected.is_empty():
				rally_point = (cp as CapturePoint).global_position
				_update_rally_marker()
				return
	if _selected.is_empty():
		return
	var enemy := _pick_enemy_at(world)
	var pure_move := (
		_pure_move_armed
		or Input.is_physical_key_pressed(KEY_ALT)
		or Input.is_physical_key_pressed(KEY_CTRL)
	)
	_pure_move_armed = false
	if enemy != null and not pure_move:
		_order_attack(enemy)
	elif pure_move:
		_order_move(world)
	else:
		# Default ground RMB = attack-move (engage along the way).
		_order_attack_move(world)
	_refresh_hud()


func _order_move(world_pos: Vector2) -> void:
	_issue_group_ground_order(world_pos, false)


func _order_attack_move(world_pos: Vector2) -> void:
	_issue_group_ground_order(world_pos, true)


func _issue_group_ground_order(world_pos: Vector2, attack_move: bool) -> void:
	_prune_selection()
	if _selected.is_empty():
		return
	_flash_marker(_move_marker, world_pos)
	var destinations := _formation_destinations(_selected, world_pos)
	var speed_cap := _formation_speed_cap(_selected)
	for u in _selected:
		if not is_instance_valid(u) or u.is_dead:
			continue
		var brain := _brain_of(u)
		if brain == null:
			continue
		var dest: Vector2 = destinations[u] if destinations.has(u) else world_pos
		if attack_move:
			brain.call("issue_attack_move", dest, speed_cap)
		else:
			brain.call("issue_move", dest, speed_cap)


func _order_attack(target: Combatant) -> void:
	_set_focus_target(target)
	_flash_marker(_move_marker, target.global_position)
	for u in _selected:
		var brain := _brain_of(u)
		if brain:
			brain.call("issue_attack", target)


func _set_focus_target(target: Combatant) -> void:
	_focus_target = target
	_update_focus_marker()


func _update_focus_marker() -> void:
	if _focus_marker == null:
		return
	if _focus_target == null or not is_instance_valid(_focus_target) or _focus_target.is_dead:
		_focus_target = null
		_focus_marker.visible = false
		return
	_focus_marker.visible = true
	_focus_marker.global_position = _focus_target.global_position + Vector2(0, -8)
	_focus_marker.modulate.a = 0.75 + 0.25 * sin(match_time * 6.0)


func _hold_selected() -> void:
	for u in _selected:
		var brain := _brain_of(u)
		if brain:
			brain.call("issue_hold")


func _unit_is_backline(unit: CharacterActor) -> bool:
	if unit == null or unit.stats == null:
		return false
	return unit.stats.resolves_as_backline()


func _formation_speed_cap(units: Array[CharacterActor]) -> float:
	var cap := 0.0
	var found := false
	for u in units:
		if not is_instance_valid(u) or u.is_dead:
			continue
		var spd := u.get_effective().speed
		if not found or spd < cap:
			cap = spd
			found = true
	return cap if found else 0.0


## Direction-relative front/back ranks. Returns CharacterActor -> world destination.
func _formation_destinations(units: Array[CharacterActor], dest: Vector2) -> Dictionary:
	var out: Dictionary = {}
	var living: Array[CharacterActor] = []
	for u in units:
		if is_instance_valid(u) and not u.is_dead:
			living.append(u)
	if living.is_empty():
		return out
	if living.size() == 1:
		out[living[0]] = dest
		return out

	var centroid := Vector2.ZERO
	for u in living:
		centroid += u.global_position
	centroid /= float(living.size())

	var forward := dest - centroid
	if forward.length() < 8.0:
		forward = Vector2.RIGHT
	else:
		forward = forward.normalized()
	var right := Vector2(-forward.y, forward.x)

	var front: Array[CharacterActor] = []
	var back: Array[CharacterActor] = []
	for u in living:
		if _unit_is_backline(u):
			back.append(u)
		else:
			front.append(u)
	# Homogeneous group: one block still oriented toward the destination.
	if front.is_empty():
		front = back.duplicate()
		back.clear()
	elif back.is_empty():
		pass

	var base_spacing := balance.formation_spacing if balance else 34.0
	var widest := maxi(front.size(), back.size())
	var spacing := _compress_formation_spacing(dest, right, base_spacing, widest)
	var rank_gap := spacing * FORMATION_RANK_GAP_MULT

	# Frontline sits on / slightly past the click; backline sits clearly behind.
	var front_anchor := dest + forward * (spacing * 0.15)
	_place_formation_rank(out, front, front_anchor, forward, right, spacing)
	if not back.is_empty():
		var back_anchor := dest - forward * rank_gap
		_place_formation_rank(out, back, back_anchor, forward, right, spacing)
	return out


func _compress_formation_spacing(center: Vector2, right: Vector2, spacing: float, rank_count: int) -> float:
	if map == null or rank_count <= 1:
		return spacing
	var half_span := float(rank_count - 1) * 0.5 * spacing
	var edge := center + right * half_span
	var edge2 := center - right * half_span
	if map.is_world_walkable(edge) and map.is_world_walkable(edge2):
		return spacing
	# Lane too narrow — shrink lateral spacing until edges fit (or hit floor).
	var s := spacing
	var floor_s := spacing * FORMATION_MIN_SPACING_MULT
	while s > floor_s + 0.5:
		s *= 0.85
		half_span = float(rank_count - 1) * 0.5 * s
		edge = center + right * half_span
		edge2 = center - right * half_span
		if map.is_world_walkable(edge) and map.is_world_walkable(edge2):
			break
	return maxf(s, floor_s)


func _place_formation_rank(
	out: Dictionary,
	rank: Array[CharacterActor],
	anchor: Vector2,
	forward: Vector2,
	right: Vector2,
	spacing: float
) -> void:
	if rank.is_empty():
		return
	# Wider ranks use multiple rows; row 0 is the leading edge toward the destination.
	var cols := mini(rank.size(), 4) if rank.size() <= 4 else int(ceil(sqrt(float(rank.size()))))
	cols = maxi(cols, 1)
	for i in rank.size():
		var col := i % cols
		var row := int(i / cols)
		var lat := (float(col) - float(cols - 1) * 0.5) * spacing
		if row % 2 == 1:
			lat += spacing * 0.28
		var along := -float(row) * spacing * FORMATION_DEPTH_MULT
		var pos := anchor + right * lat + forward * along
		out[rank[i]] = _clamp_formation_point(pos)


func _clamp_formation_point(pos: Vector2) -> Vector2:
	if map and map.is_world_walkable(pos):
		return pos
	if map:
		var cell: Vector2i = map.nearest_walkable(map.world_to_cell(pos))
		return map.cell_to_world_center(cell)
	return balance.clamp_field(pos) if balance else pos


func _update_minimap() -> void:
	if _minimap_dots == null or map == null:
		return
	for c in _minimap_dots.get_children():
		c.queue_free()
	var size := minimap_draw.size
	if size.x < 4.0 or size.y < 4.0:
		size = Vector2(276, 106)
	var field_h := balance.field_bottom - balance.field_top
	var sx := size.x / balance.lane_width
	var sy := size.y / field_h

	# Organic route sketches on the minimap
	if map.get("_lane_polylines") is Array:
		for poly_v in map.get("_lane_polylines"):
			if not (poly_v is PackedVector2Array):
				continue
			var poly: PackedVector2Array = poly_v
			var step := maxi(1, int(poly.size() / 24))
			var i := 0
			while i < poly.size():
				var wp: Vector2 = poly[i]
				var d := ColorRect.new()
				d.size = Vector2(3, 3)
				d.position = Vector2(wp.x * sx - 1.5, (wp.y - balance.field_top) * sy - 1.5)
				d.color = Color(0.45, 0.36, 0.22, 0.7)
				d.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_minimap_dots.add_child(d)
				i += step

	for cp in _capture_points:
		if cp is CapturePoint:
			var p: CapturePoint = cp
			var dot := ColorRect.new()
			dot.size = Vector2(6, 6)
			dot.position = Vector2(p.global_position.x * sx - 3.0, (p.global_position.y - balance.field_top) * sy - 3.0)
			match p.owner_team:
				0:
					dot.color = TeamColors.player
				1:
					dot.color = TeamColors.enemy
				_:
					dot.color = Color(0.85, 0.88, 0.9)
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_minimap_dots.add_child(dot)

	for n in get_tree().get_nodes_in_group("battle_units"):
		if n is CharacterActor and not (n as CharacterActor).is_dead:
			var u: CharacterActor = n
			var ud := ColorRect.new()
			ud.size = Vector2(3, 3)
			ud.position = Vector2(u.global_position.x * sx - 1.5, (u.global_position.y - balance.field_top) * sy - 1.5)
			ud.color = TeamColors.for_team(u.team)
			ud.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_minimap_dots.add_child(ud)

	# Camera frustum
	var half := get_viewport().get_visible_rect().size * 0.5 / camera.zoom
	var cam_r := ColorRect.new()
	cam_r.position = Vector2((camera.position.x - half.x) * sx, (camera.position.y - half.y - balance.field_top) * sy)
	cam_r.size = Vector2(half.x * 2.0 * sx, half.y * 2.0 * sy)
	cam_r.color = Color(1, 1, 1, 0.12)
	cam_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_dots.add_child(cam_r)


func _on_minimap_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var local := minimap_draw.get_local_mouse_position()
		var size := minimap_draw.size
		if size.x < 4.0:
			size = Vector2(276, 106)
		var field_h := balance.field_bottom - balance.field_top
		camera.position = Vector2(
			clampf(local.x / size.x * balance.lane_width, 0.0, balance.lane_width),
			balance.field_top + clampf(local.y / size.y * field_h, 0.0, field_h)
		)
		_clamp_camera()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var local2 := minimap_draw.get_local_mouse_position()
		var size2 := minimap_draw.size
		if size2.x < 4.0:
			size2 = Vector2(168, 120)
		var field_h2 := balance.field_bottom - balance.field_top
		camera.position = Vector2(
			clampf(local2.x / size2.x * balance.lane_width, 0.0, balance.lane_width),
			balance.field_top + clampf(local2.y / size2.y * field_h2, 0.0, field_h2)
		)
		_clamp_camera()


func _brain_of(unit: CharacterActor) -> Node:
	for c in unit.get_children():
		if c.has_method("issue_move"):
			return c
	return null


func _flash_marker(marker: Node2D, pos: Vector2) -> void:
	marker.global_position = pos
	marker.visible = true
	marker.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_property(marker, "modulate:a", 0.0, 0.9)
	tw.tween_callback(func() -> void: marker.visible = false)


func _update_rally_marker() -> void:
	_rally_marker.global_position = rally_point
	_rally_marker.visible = true
	_rally_marker.modulate.a = 0.55


func _set_selection(units: Array) -> void:
	_clear_building_selection()
	_clear_selection()
	for u in units:
		if u is CharacterActor and not (u as CharacterActor).is_dead:
			_selected.append(u)
			(u as CharacterActor).set_selected(true)
	_sync_chrome_for_selection()


func _toggle_select(unit: CharacterActor) -> void:
	if unit in _selected:
		_selected.erase(unit)
		unit.set_selected(false)
	else:
		_selected.append(unit)
		unit.set_selected(true)


func _clear_selection() -> void:
	for u in _selected:
		if is_instance_valid(u):
			u.set_selected(false)
	_selected.clear()


func _select_all_player() -> void:
	var units: Array[CharacterActor] = []
	for u in get_tree().get_nodes_in_group("battle_player"):
		if u is CharacterActor and not (u as CharacterActor).is_dead:
			units.append(u)
	_set_selection(units)


func _select_all_of_type(unit_id: String) -> void:
	if unit_id == "":
		return
	var units: Array[CharacterActor] = []
	for u in get_tree().get_nodes_in_group("battle_player"):
		if u is CharacterActor and not (u as CharacterActor).is_dead:
			var a: CharacterActor = u
			if a.stats and a.stats.unit_id == unit_id:
				units.append(a)
	_set_selection(units)


func _prune_selection() -> void:
	var keep: Array[CharacterActor] = []
	for u in _selected:
		if is_instance_valid(u) and not u.is_dead:
			keep.append(u)
	_selected = keep
	if _selected_building != null and (not is_instance_valid(_selected_building) or _selected_building.is_dead):
		_selected_building = null
		if building_info:
			building_info.visible = false


func _zoom_camera(delta_zoom: float) -> void:
	var z_min := maxf(balance.cam_min_zoom, _camera_cover_min_zoom())
	var z := clampf(camera.zoom.x + delta_zoom, z_min, balance.cam_max_zoom)
	camera.zoom = Vector2(z, z)
	_clamp_camera()


func _on_player_base_destroyed() -> void:
	if ffa_mode:
		_on_team_base_destroyed(0)
	else:
		_end_match(false)


func _on_enemy_base_destroyed() -> void:
	if ffa_mode:
		_on_team_base_destroyed(1)
	else:
		_end_match(true)


func _on_team_base_destroyed(team: int) -> void:
	if match_over:
		return
	var alive: Array[int] = []
	for t in team_count:
		if t >= team_bases.size():
			continue
		var b: BattleBase = team_bases[t]
		if b and is_instance_valid(b) and not b.is_dead:
			alive.append(t)
	if alive.size() <= 1:
		_end_match(alive.size() == 1 and alive[0] == 0)


func _end_match(player_won: bool) -> void:
	if match_over:
		return
	match_over = true
	paused = true
	world.process_mode = Node.PROCESS_MODE_DISABLED
	result_layer.visible = true
	result_title.text = "Victory" if player_won else "Defeat"
	result_sub.text = ("%s in %d:%02d" % [
		"Enemy base destroyed" if player_won else "Your base fell",
		int(match_time) / 60, int(match_time) % 60
	])


func _restart() -> void:
	get_tree().change_scene_to_file("res://scenes/battle.tscn")


func _to_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func _run_sim() -> void:
	await get_tree().create_timer(0.5).timeout
	var timing_fails: PackedStringArray = PackedStringArray()

	# --- Timing / research self-tests ---
	# 1) Locked unit cannot be bought (stone_golem starts locked).
	spend_team_gold(1, -5000.0)
	if can_buy_unit(1, "stone_golem"):
		timing_fails.append("locked_stone_golem_buyable")
	else:
		print("SELFTEST ok: AI cannot buy locked stone_golem")

	# 2) Research deducts gold and completes only after time.
	var r0 := _research_for(0)
	var before_gold := team_gold(0)
	spend_team_gold(0, -500.0)
	before_gold = team_gold(0)
	var unlock_id := "feathered_shaman"
	if not _start_unlock_research(0, unlock_id):
		timing_fails.append("research_start_failed")
	else:
		var after_start := team_gold(0)
		var cost := MatchResearch.unlock_cost(unlock_id)
		if after_start > before_gold - float(cost) + 0.5:
			timing_fails.append("research_did_not_deduct_gold")
		if r0.is_unlocked(unlock_id):
			timing_fails.append("research_instant_unlock")
		# Tick less than full unlock time — still locked.
		var need := MatchResearch.unlock_time(unlock_id)
		_tick_research(need * 0.4)
		if r0.is_unlocked(unlock_id):
			timing_fails.append("research_unlocked_too_early")
		_tick_research(need + 1.0)
		if not r0.is_unlocked(unlock_id):
			timing_fails.append("research_did_not_complete")
		else:
			print("SELFTEST ok: research deducts gold and completes after time (cost=%d t=%.1f)" % [cost, need])

	# 3) Constructing mine gives no income until operational.
	var mine_data := BuildingCatalog.by_id("gold_mine")
	var mine_income_before := _mine_income(0)
	if mine_data:
		spend_team_gold(0, -400.0)
		var mpos := _ai_build_site(0, mine_data)
		if mpos == Vector2.INF:
			# Fallback near keep mid-lane.
			mpos = Vector2(balance.player_base_x + 120.0, balance.field_mid_y())
			if map:
				mpos = map.nearest_walkable_world(mpos)
		if _place_building(mine_data, 0, mpos):
			_income_cache.clear()
			var while_building := _mine_income(0)
			if while_building > mine_income_before + 0.01:
				timing_fails.append("mine_income_while_constructing")
			else:
				print("SELFTEST ok: mine income 0 while constructing (%.2f)" % while_building)
			# Finish construction for later sim use (fast-forward build timer).
			for n in get_tree().get_nodes_in_group("battle_buildings"):
				if n is BattleBuilding:
					var b: BattleBuilding = n
					if b.team == 0 and b.data and b.data.kind == BuildingData.Kind.MINE and b.constructing:
						b.build_time_left = 0.01
						b._process(0.05)
		else:
			timing_fails.append("mine_place_failed")

	if not timing_fails.is_empty():
		print("SELFTEST FAIL: %s" % ", ".join(timing_fails))

	# Confirm each lane paths base-to-base on the longer map
	var path_ok := 0
	if map:
		for lane_i in balance.lane_count:
			var a := map.lane_spawn_world(0, lane_i)
			var b := map.lane_spawn_world(1, lane_i)
			var path := map.find_path(a, b)
			var span := 0.0
			for j in path.size():
				if j > 0:
					span += path[j - 1].distance_to(path[j])
			if path.size() >= 8 and span > balance.lane_width * 0.55:
				path_ok += 1

	# Unlock loadout units so the rest of the sim can still exercise combat.
	for unit_id in _loadout:
		_research_for(0).unlocked[unit_id] = true
	_research_for(1).unlocked["goblin_wolf_rider"] = true
	_research_for(1).unlocked["feathered_shaman"] = true
	_research_for(1).unlocked["bow_archer"] = true

	var spawned := 0
	for unit_id2 in _loadout:
		spend_team_gold(0, -400.0)
		if try_buy_unit(0, unit_id2, [], -1):
			spawned += 1
		# Finish training immediately for sim pacing.
		for job in _train_queues.get(0, []):
			job["time_left"] = 0.0
		_tick_train_queues(0.05)
		await get_tree().create_timer(0.05).timeout
	# Place a tower and mine near base, then upgrade
	var tower := BuildingCatalog.by_id("arrow_tower")
	var wall := BuildingCatalog.by_id("wall")
	if tower:
		spend_team_gold(0, -400.0)
		_place_building(tower, 0, Vector2(balance.player_base_x + 150.0, balance.lane_y(1)))
	if wall:
		spend_team_gold(0, -200.0)
		_place_building(wall, 0, Vector2(balance.player_base_x + 220.0, balance.lane_y(1)))
	spend_team_gold(0, -800.0)
	# Queue a couple unit upgrade researches (wolf already unlocked).
	_buy_unit_upgrade(0, "goblin_wolf_rider", UnitUpgradeTable.TRACK_HP, false)
	_buy_unit_upgrade(0, "goblin_wolf_rider", UnitUpgradeTable.TRACK_ATTACK, false)
	# Complete research jobs for sim.
	_tick_research(60.0)
	for n in get_tree().get_nodes_in_group("battle_player_buildings"):
		if n is BattleBuilding and (n as BattleBuilding).can_upgrade():
			var b2: BattleBuilding = n
			var c := b2.next_upgrade_cost()
			if money >= float(c) and b2.start_upgrade():
				money -= float(c)
	if player_base and player_base.can_upgrade():
		var bc := player_base.next_upgrade_cost()
		if money >= float(bc) and player_base.start_upgrade():
			money -= float(bc)
	# Capture progress: dump units on a point
	_select_all_player()
	if _capture_points.size() > 0:
		_order_attack_move((_capture_points[0] as CapturePoint).global_position)
	# Enemy uses the same earned-gold economy (no free budget). Seed enough to exercise AI.
	if team_money.size() > 1:
		team_money[1] = 280.0
		enemy_money = 280.0
	for _i in 5:
		ai_try_spawn(1, 1.0)
		for job2 in _train_queues.get(1, []):
			job2["time_left"] = 0.0
		_tick_train_queues(0.05)
		await get_tree().create_timer(0.08).timeout
	ai_try_build(1, "gold_mine")
	ai_try_structure_upgrade(1)
	ai_try_research(1)
	ai_try_unit_upgrade(1)
	ai_try_item_upgrade(1)

	# Force a close unit-vs-unit engagement to guard the offense_stat crash.
	var combat_ok := false
	var p_units: Array = get_tree().get_nodes_in_group("battle_player")
	var e_units: Array = get_tree().get_nodes_in_group("battle_enemy")
	if p_units.size() > 0 and e_units.size() > 0:
		var mid := Vector2(balance.player_base_x + 320.0, balance.field_mid_y())
		if map:
			mid = map.nearest_walkable_world(mid)
		for u in p_units:
			if u is CharacterActor:
				(u as CharacterActor).global_position = mid + Vector2(-24, randf_range(-20, 20))
		for u in e_units:
			if u is CharacterActor:
				(u as CharacterActor).global_position = mid + Vector2(24, randf_range(-20, 20))
				var brain := _brain_of(u)
				if brain and p_units[0] is Combatant:
					brain.call("issue_attack", p_units[0])
		await get_tree().create_timer(2.5).timeout
		combat_ok = AbilityRunner.self_test_offense_routing()
		print("combat_engage_ok=%s offense_self_test=%s" % [true, combat_ok])
	else:
		combat_ok = AbilityRunner.self_test_offense_routing()

	await get_tree().create_timer(5.0).timeout
	var owned := 0
	for cp in _capture_points:
		if cp is CapturePoint and (cp as CapturePoint).owner_team == 0:
			owned += 1
	var bcount := get_tree().get_nodes_in_group("battle_buildings").size()
	var max_lv := 1
	for n2 in get_tree().get_nodes_in_group("battle_buildings"):
		if n2 is BattleBuilding:
			max_lv = maxi(max_lv, (n2 as BattleBuilding).level)
	var timing_ok := timing_fails.is_empty()
	var report := "battle_sim ok rts+map spawned=%d players=%d enemies=%d money=%d e_gold=%d captures=%d buildings=%d max_bld_lv=%d base_lv=%d path_ok=%d/%d world=%dx%d time=%.1f combat=%s timing=%s\n" % [
		spawned, _count_team(0), _count_team(1), int(money), int(enemy_money), owned, bcount, max_lv,
		player_base.level if player_base else 1, path_ok, balance.lane_count,
		int(balance.lane_width), int(balance.field_bottom - balance.field_top), match_time,
		"ok" if combat_ok else "FAIL",
		"ok" if timing_ok else ("FAIL:" + ",".join(timing_fails))
	]
	var f := FileAccess.open("res://artifacts/battle_sim.txt", FileAccess.WRITE)
	if f:
		f.store_string(report)
		f.close()
	print(report)
	var exit_code := 0
	if not timing_ok:
		exit_code = 12
	elif path_ok != balance.lane_count:
		exit_code = 2
	elif not combat_ok:
		exit_code = 11
	get_tree().quit(exit_code)
