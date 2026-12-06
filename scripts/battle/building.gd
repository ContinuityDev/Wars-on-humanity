class_name BattleBuilding
extends Combatant
## Placeable structure: tower / wall / mine / barracks.

signal building_destroyed(building: BattleBuilding)

var data: BuildingData
var team: int = 0
var map: BattleMap
var attack_cd: float = 0.0
var _visual: Node2D
var _hp_bar: ProgressBar
var _label: Label


func setup(p_data: BuildingData, p_team: int, world_pos: Vector2, p_map: BattleMap) -> void:
	data = p_data
	team = p_team
	map = p_map
	max_hp = data.max_hp
	hp = max_hp
	defence = 8 if data.kind != BuildingData.Kind.WALL else 14
	special_defence = 6
	display_name = data.display_name
	global_position = world_pos
	add_to_group("battle_buildings")
	if team == 0:
		add_to_group("battle_player_buildings")
	else:
		add_to_group("battle_enemy_buildings")
	_build_visuals()
	if map:
		map.set_blocked_rect(global_position - Vector2(8, 8), data.footprint, true)
	hp_changed.connect(_on_hp)
	died.connect(_on_died)
	_on_hp(hp, max_hp)


func _process(delta: float) -> void:
	super._process(delta)
	if is_dead or data == null:
		return
	attack_cd = maxf(0.0, attack_cd - delta)
	if data.kind == BuildingData.Kind.TOWER and attack_cd <= 0.0:
		_tower_try_shot()


func contains_point(world_pos: Vector2) -> bool:
	var half := Vector2(data.footprint) * 16.0
	return Rect2(global_position - half, half * 2.0).has_point(world_pos)


func _tower_try_shot() -> void:
	var best: Combatant = null
	var best_d := data.attack_range
	for n in get_tree().get_nodes_in_group("battle_units"):
		if not (n is CharacterActor):
			continue
		var u: CharacterActor = n
		if u.is_dead or u.team == team:
			continue
		var d := global_position.distance_to(u.global_position)
		if d < best_d:
			best_d = d
			best = u
	# Also shoot enemy buildings? skip for simplicity
	if best == null:
		return
	attack_cd = data.attack_cooldown
	var dmg := DamageFormula.physical_damage(float(data.attack), best.get_defence())
	best.take_damage(dmg, false, self)
	_spawn_bolt(best.global_position)


func _spawn_bolt(to: Vector2) -> void:
	var bolt := ColorRect.new()
	bolt.size = Vector2(8, 3)
	bolt.color = Color(0.95, 0.85, 0.35) if team == 0 else Color(1.0, 0.45, 0.35)
	var parent: Node = get_tree().current_scene
	if parent and parent.get_node_or_null("World/Projectiles"):
		parent = parent.get_node("World/Projectiles")
	parent.add_child(bolt)
	bolt.global_position = global_position
	var tw := bolt.create_tween()
	tw.tween_property(bolt, "global_position", to, 0.18)
	tw.tween_callback(bolt.queue_free)


func _build_visuals() -> void:
	_visual = Node2D.new()
	add_child(_visual)
	var ally := team == 0
	match data.kind:
		BuildingData.Kind.TOWER:
			_rect(Vector2(-14, -40), Vector2(28, 40), Color(0.4, 0.42, 0.48) if ally else Color(0.45, 0.28, 0.28))
			_rect(Vector2(-18, -48), Vector2(36, 10), Color(0.25, 0.45, 0.65) if ally else Color(0.55, 0.2, 0.2))
			_rect(Vector2(-4, -56), Vector2(8, 10), Color(0.2, 0.18, 0.16))
		BuildingData.Kind.WALL:
			_rect(Vector2(-20, -28), Vector2(40, 28), Color(0.42, 0.4, 0.38) if ally else Color(0.4, 0.3, 0.28))
			_rect(Vector2(-20, -34), Vector2(12, 8), Color(0.35, 0.34, 0.32))
			_rect(Vector2(-4, -34), Vector2(12, 8), Color(0.35, 0.34, 0.32))
			_rect(Vector2(12, -34), Vector2(8, 8), Color(0.35, 0.34, 0.32))
		BuildingData.Kind.MINE:
			_rect(Vector2(-18, -24), Vector2(36, 24), Color(0.45, 0.4, 0.22) if ally else Color(0.45, 0.32, 0.18))
			_rect(Vector2(-10, -34), Vector2(20, 12), Color(0.55, 0.5, 0.25))
		BuildingData.Kind.BARRACKS:
			_rect(Vector2(-22, -36), Vector2(44, 36), Color(0.32, 0.38, 0.48) if ally else Color(0.4, 0.28, 0.3))
			_rect(Vector2(-8, -20), Vector2(16, 20), Color(0.18, 0.14, 0.12))

	_hp_bar = ProgressBar.new()
	_hp_bar.position = Vector2(-28, -66)
	_hp_bar.size = Vector2(56, 8)
	_hp_bar.show_percentage = false
	add_child(_hp_bar)
	_label = Label.new()
	_label.position = Vector2(-40, -80)
	_label.size = Vector2(80, 14)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 10)
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.08))
	_label.add_theme_constant_override("outline_size", 2)
	_label.text = data.display_name
	add_child(_label)


func _rect(pos: Vector2, size: Vector2, color: Color) -> void:
	var r := ColorRect.new()
	r.position = pos
	r.size = size
	r.color = color
	_visual.add_child(r)


func _on_hp(current: int, maximum: int) -> void:
	if _hp_bar:
		_hp_bar.max_value = maximum
		_hp_bar.value = current


func _on_died() -> void:
	if map and data:
		map.set_blocked_rect(global_position - Vector2(8, 8), data.footprint, false)
	building_destroyed.emit(self)
	queue_free()
