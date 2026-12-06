extends Node2D
## Side-view lane battle: deploy, economy, enemy waves, win/lose.

const BrainScript = preload("res://scripts/battle/lane_brain.gd")

@onready var world: Node2D = $World
@onready var units_root: Node2D = $World/Units
@onready var projectiles_root: Node2D = $World/Projectiles
@onready var camera: Camera2D = $World/Camera2D
@onready var ground: ColorRect = $World/Ground
@onready var sky: ColorRect = $World/Sky

@onready var money_label: Label = $UI/TopBar/MoneyLabel
@onready var income_label: Label = $UI/TopBar/IncomeLabel
@onready var wave_label: Label = $UI/TopBar/WaveLabel
@onready var pause_btn: Button = $UI/TopBar/PauseButton
@onready var upgrade_btn: Button = $UI/TopBar/UpgradeButton
@onready var deploy_row: HBoxContainer = $UI/DeployBar/Row
@onready var hint_label: Label = $UI/HintLabel

@onready var result_layer: CanvasLayer = $ResultLayer
@onready var result_title: Label = $ResultLayer/Panel/VBox/Title
@onready var result_sub: Label = $ResultLayer/Panel/VBox/Subtitle
@onready var restart_btn: Button = $ResultLayer/Panel/VBox/Buttons/Restart
@onready var menu_btn: Button = $ResultLayer/Panel/VBox/Buttons/Menu

var balance: BattleBalance
var player_base: BattleBase
var enemy_base: BattleBase

var money: float = 0.0
var economy_level: int = 1
var match_time: float = 0.0
var wave_index: int = 1
var paused: bool = false
var match_over: bool = false

var _deploy_cds: Dictionary = {}  # unit_id -> remaining
var _deploy_buttons: Dictionary = {}  # unit_id -> Button
var _loadout: PackedStringArray = PackedStringArray()

var enemy_budget: float = 0.0
var enemy_spawn_cd: float = 2.0

var _dragging: bool = false
var _drag_last_x: float = 0.0
var _sim_mode: bool = false


func _ready() -> void:
	balance = GameState.balance if GameState.balance else BattleBalance.new()
	_loadout = GameState.selected_unit_ids.duplicate()
	if _loadout.is_empty():
		_loadout = UnitRoster.DEFAULT_LOADOUT.duplicate()

	_sim_mode = OS.get_cmdline_user_args().has("--battle-sim")
	_setup_world()
	_setup_ui()
	money = float(balance.starting_money)
	enemy_budget = balance.enemy_starting_budget
	enemy_spawn_cd = balance.enemy_spawn_interval_start
	result_layer.visible = false
	_refresh_hud()
	if _sim_mode:
		_run_sim()


func _setup_world() -> void:
	var w := balance.lane_width
	sky.size = Vector2(w + 400.0, 420.0)
	sky.position = Vector2(-100, -40)
	sky.color = Color(0.16, 0.22, 0.30, 1.0)

	ground.size = Vector2(w + 400.0, 320.0)
	ground.position = Vector2(-100, balance.ground_y - 40.0)
	ground.color = Color(0.22, 0.28, 0.18, 1.0)

	# Lane stripe
	var stripe := ColorRect.new()
	stripe.size = Vector2(w, 18.0)
	stripe.position = Vector2(0, balance.ground_y - 8.0)
	stripe.color = Color(0.30, 0.34, 0.22, 1.0)
	world.add_child(stripe)
	world.move_child(stripe, 1)

	player_base = BattleBase.new()
	player_base.name = "PlayerBase"
	world.add_child(player_base)
	player_base.position.x = balance.player_base_x
	player_base.setup(true, balance.base_max_hp, balance.ground_y)
	player_base.base_destroyed.connect(_on_player_base_destroyed)

	enemy_base = BattleBase.new()
	enemy_base.name = "EnemyBase"
	world.add_child(enemy_base)
	enemy_base.position.x = balance.enemy_base_x
	enemy_base.setup(false, balance.base_max_hp, balance.ground_y)
	enemy_base.base_destroyed.connect(_on_enemy_base_destroyed)

	camera.position = Vector2(640, 360)
	camera.make_current()


func _setup_ui() -> void:
	pause_btn.pressed.connect(_toggle_pause)
	upgrade_btn.pressed.connect(_try_upgrade_economy)
	restart_btn.pressed.connect(_restart)
	menu_btn.pressed.connect(_to_menu)
	_build_deploy_bar()


func _build_deploy_bar() -> void:
	for c in deploy_row.get_children():
		c.queue_free()
	_deploy_buttons.clear()
	var i := 0
	for unit_id in _loadout:
		var stats := UnitRoster.load_stats(unit_id)
		if stats == null:
			continue
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(118, 92)
		btn.clip_text = true
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		var portrait := UnitRoster.portrait_for(unit_id)
		if portrait:
			btn.icon = portrait
		var key_hint := str((i % 9) + 1) if i < 9 else ""
		btn.text = "%s\n%d%s" % [stats.display_name, stats.cost, ("  [" + key_hint + "]") if key_hint else ""]
		btn.pressed.connect(_try_deploy.bind(unit_id))
		deploy_row.add_child(btn)
		_deploy_buttons[unit_id] = btn
		_deploy_cds[unit_id] = 0.0
		i += 1


func _process(delta: float) -> void:
	if match_over:
		return
	if paused:
		return

	match_time += delta
	wave_index = 1 + int(match_time / 30.0)

	# Income
	var income := balance.income_for_level(economy_level)
	var cap := float(balance.max_money_for_level(economy_level))
	money = minf(cap, money + income * delta)

	# Deploy cooldowns
	for unit_id in _deploy_cds.keys():
		_deploy_cds[unit_id] = maxf(0.0, float(_deploy_cds[unit_id]) - delta)

	_tick_enemy(delta)
	_refresh_hud()
	_update_deploy_button_states()


func _tick_enemy(delta: float) -> void:
	var minutes := match_time / 60.0
	var budget_rate := balance.enemy_budget_per_sec + balance.enemy_budget_ramp_per_min * minutes
	enemy_budget += budget_rate * delta
	var interval := maxf(
		balance.enemy_spawn_interval_min,
		balance.enemy_spawn_interval_start - balance.enemy_interval_shrink_per_min * minutes
	)
	enemy_spawn_cd -= delta
	if enemy_spawn_cd > 0.0:
		return
	enemy_spawn_cd = interval
	_enemy_try_spawn()


func _enemy_try_spawn() -> void:
	if _count_team(1) >= balance.max_enemy_units_alive:
		return
	if enemy_base == null or enemy_base.is_dead:
		return

	var candidates: Array[Dictionary] = []
	for id in UnitRoster.all_ids():
		var stats := UnitRoster.load_stats(id)
		if stats == null:
			continue
		# Early game: prefer cheaper units.
		if match_time < balance.enemy_prefer_cheap_until_sec and stats.cost > 100:
			continue
		if float(stats.cost) > enemy_budget * balance.enemy_max_spend_fraction and stats.cost > int(enemy_budget):
			continue
		if stats.cost <= int(enemy_budget):
			candidates.append({"id": id, "cost": stats.cost})
	if candidates.is_empty():
		return
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.cost) < int(b.cost)
	)
	# Bias toward mid options as time goes on.
	var pick_idx := 0
	if match_time > 60.0 and candidates.size() > 2:
		pick_idx = mini(candidates.size() - 1, 1 + randi() % mini(4, candidates.size()))
	elif candidates.size() > 1:
		pick_idx = randi() % mini(3, candidates.size())
	var pick: Dictionary = candidates[pick_idx]
	if _spawn_unit(str(pick.id), 1, []):
		enemy_budget -= float(pick.cost)


func _try_deploy(unit_id: String) -> void:
	if match_over or paused:
		return
	var stats := UnitRoster.load_stats(unit_id)
	if stats == null:
		return
	if float(_deploy_cds.get(unit_id, 0.0)) > 0.0:
		return
	if money < float(stats.cost):
		return
	if _count_team(0) >= balance.max_player_units_alive:
		return
	var gear: Array = GameState.get_equipment(unit_id)
	if _spawn_unit(unit_id, 0, gear):
		money -= float(stats.cost)
		_deploy_cds[unit_id] = balance.deploy_cooldown_for(stats.cost)
		_refresh_hud()


func _spawn_unit(unit_id: String, team: int, gear: Array) -> bool:
	var packed := UnitRoster.load_scene(unit_id)
	if packed == null:
		return false
	var actor: CharacterActor = packed.instantiate() as CharacterActor
	if actor == null:
		return false
	actor.battle_mode = true
	actor.team = team
	for item in gear:
		if item is ItemData:
			actor.equip_item(item)

	var x := balance.player_base_x + 70.0 if team == 0 else balance.enemy_base_x - 70.0
	var y := balance.ground_y + randf_range(-balance.unit_spawn_y_jitter, balance.unit_spawn_y_jitter)
	actor.position = Vector2(x, y)
	units_root.add_child(actor)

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
		projectiles_root
	)

	if not actor.died.is_connected(_on_unit_died.bind(actor, team)):
		actor.died.connect(_on_unit_died.bind(actor, team))
	return true


func _on_unit_died(actor: CharacterActor, team: int) -> void:
	if match_over:
		return
	if team == 1 and actor != null and actor.stats != null:
		var bounty := balance.bounty_for(actor.stats.cost)
		var cap := float(balance.max_money_for_level(economy_level))
		money = minf(cap, money + float(bounty))


func _count_team(team: int) -> int:
	var n := 0
	for u in get_tree().get_nodes_in_group("battle_units"):
		if u is CharacterActor and not (u as CharacterActor).is_dead and int(u.get("team")) == team:
			n += 1
	return n


func _try_upgrade_economy() -> void:
	var cost := balance.upgrade_cost_for_level(economy_level)
	if cost < 0:
		return
	if money < float(cost):
		return
	money -= float(cost)
	economy_level += 1
	_refresh_hud()


func _toggle_pause() -> void:
	paused = not paused
	get_tree().paused = false  # we soft-pause via flag so UI still works
	pause_btn.text = "Resume" if paused else "Pause"
	# Freeze brains by setting process mode on world
	world.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT


func _refresh_hud() -> void:
	var cap := balance.max_money_for_level(economy_level)
	money_label.text = "Gold %d / %d" % [int(money), cap]
	var income := balance.income_for_level(economy_level)
	var next_cost := balance.upgrade_cost_for_level(economy_level)
	if next_cost < 0:
		income_label.text = "Income Lv%d  +%.0f/s  (MAX)" % [economy_level, income]
		upgrade_btn.disabled = true
		upgrade_btn.text = "Economy MAX"
	else:
		income_label.text = "Income Lv%d  +%.0f/s" % [economy_level, income]
		upgrade_btn.disabled = money < float(next_cost)
		upgrade_btn.text = "Upgrade Economy (%d)" % next_cost
	wave_label.text = "Wave %d   %d:%02d" % [wave_index, int(match_time) / 60, int(match_time) % 60]
	if player_base and enemy_base:
		hint_label.text = "Base HP  %d  vs  %d   ·  drag / arrows pan · 1-8 deploy" % [
			player_base.hp, enemy_base.hp
		]


func _update_deploy_button_states() -> void:
	for unit_id in _deploy_buttons.keys():
		var btn: Button = _deploy_buttons[unit_id]
		var stats := UnitRoster.load_stats(unit_id)
		if stats == null:
			continue
		var cd := float(_deploy_cds.get(unit_id, 0.0))
		var can := money >= float(stats.cost) and cd <= 0.0 and not match_over and not paused
		btn.disabled = not can
		if cd > 0.0:
			btn.modulate = Color(0.65, 0.65, 0.7)
			btn.text = "%s\nCD %.1fs" % [stats.display_name, cd]
		else:
			btn.modulate = Color.WHITE if can else Color(0.75, 0.75, 0.78)
			var idx := _loadout.find(unit_id)
			var key_hint := str((idx % 9) + 1) if idx >= 0 and idx < 9 else ""
			btn.text = "%s\n%d%s" % [stats.display_name, stats.cost, ("  [" + key_hint + "]") if key_hint else ""]


func _unhandled_input(event: InputEvent) -> void:
	if match_over:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).physical_keycode
		match key:
			KEY_ESCAPE:
				_toggle_pause()
			KEY_LEFT, KEY_A:
				_pan_camera(-80.0)
			KEY_RIGHT, KEY_D:
				_pan_camera(80.0)
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
				var idx := key - KEY_1
				if idx >= 0 and idx < _loadout.size():
					_try_deploy(_loadout[idx])
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			_drag_last_x = mb.position.x
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_pan_camera(-60.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_pan_camera(60.0)
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var dx := mm.position.x - _drag_last_x
		_drag_last_x = mm.position.x
		_pan_camera(-dx)


func _pan_camera(delta_x: float) -> void:
	camera.position.x = clampf(camera.position.x + delta_x, 420.0, balance.lane_width - 420.0)


func _on_player_base_destroyed() -> void:
	_end_match(false)


func _on_enemy_base_destroyed() -> void:
	_end_match(true)


func _end_match(player_won: bool) -> void:
	if match_over:
		return
	match_over = true
	paused = true
	world.process_mode = Node.PROCESS_MODE_DISABLED
	result_layer.visible = true
	if player_won:
		result_title.text = "Victory"
		result_sub.text = "Enemy base destroyed in %d:%02d" % [int(match_time) / 60, int(match_time) % 60]
	else:
		result_title.text = "Defeat"
		result_sub.text = "Your base fell at %d:%02d" % [int(match_time) / 60, int(match_time) % 60]


func _restart() -> void:
	get_tree().change_scene_to_file("res://scenes/battle.tscn")


func _to_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func _run_sim() -> void:
	## Headless smoke: spawn units, wait for fights, write a short report.
	await get_tree().create_timer(0.4).timeout
	var spawned := 0
	for unit_id in _loadout:
		if money < 40.0:
			money += 200.0
		_try_deploy(unit_id)
		spawned += 1
		await get_tree().create_timer(0.15).timeout
	# Force some enemy spawns
	enemy_budget = 500.0
	for _i in 6:
		_enemy_try_spawn()
		await get_tree().create_timer(0.1).timeout
	await get_tree().create_timer(6.0).timeout
	var players := _count_team(0)
	var enemies := _count_team(1)
	var report := "battle_sim ok spawned=%d players_alive=%d enemies_alive=%d money=%d time=%.1f pbase=%d ebase=%d\n" % [
		spawned, players, enemies, int(money), match_time,
		player_base.hp if player_base else -1,
		enemy_base.hp if enemy_base else -1,
	]
	var f := FileAccess.open("res://artifacts/battle_sim.txt", FileAccess.WRITE)
	if f:
		f.store_string(report)
		f.close()
	print(report)
	get_tree().quit(0)
