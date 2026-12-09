class_name BattleBuilding
extends Combatant
## Placeable structure with 4 upgrade levels. Art from BuildingData.levels.

signal building_destroyed(building: BattleBuilding)
signal level_changed(building: BattleBuilding, new_level: int)
signal selected_changed(building: BattleBuilding, is_selected: bool)

var data: BuildingData
var team: int = 0
var map: BattleMap
var level: int = 1
var attack_cd: float = 0.0

var upgrading: bool = false
var upgrade_time_left: float = 0.0
var upgrade_time_total: float = 0.0
## Under construction after placement — no income/attacks until finished.
var constructing: bool = false
var build_time_left: float = 0.0
var build_time_total: float = 0.0

var _sprite: Sprite2D
var _hp_bar: ProgressBar
var _upgrade_bar: ProgressBar
var _select_ring: Polygon2D
var _selected: bool = false


func setup(
	p_data: BuildingData,
	p_team: int,
	world_pos: Vector2,
	p_map: BattleMap,
	start_level: int = 1,
	p_build_time: float = 0.0
) -> void:
	data = p_data
	team = p_team
	map = p_map
	level = clampi(start_level, 1, data.max_level() if data else 1)
	display_name = data.display_name if data else "Building"
	global_position = world_pos
	add_to_group("battle_buildings")
	if team == 0:
		add_to_group("battle_player_buildings")
	else:
		add_to_group("battle_enemy_buildings")
	_apply_level_stats(false)
	_build_visuals()
	_refresh_sprite()
	if map:
		map.set_blocked_rect(global_position - Vector2(5, 5), data.footprint, true)
	hp_changed.connect(_on_hp)
	died.connect(_on_died)
	_on_hp(hp, max_hp)
	if p_build_time > 0.05:
		constructing = true
		build_time_total = p_build_time
		build_time_left = p_build_time
		if _sprite:
			_sprite.modulate = Color(0.65, 0.65, 0.7, 0.85)
		if _upgrade_bar:
			_upgrade_bar.visible = true
			_upgrade_bar.max_value = build_time_total
			_upgrade_bar.value = 0.0


func is_operational() -> bool:
	return not is_dead and not constructing


func can_upgrade() -> bool:
	return data != null and is_operational() and not upgrading and level < data.max_level()


func current_stats() -> BuildingLevelStats:
	return data.get_level(level) if data else null


func next_upgrade_cost() -> int:
	if not can_upgrade():
		return -1
	return data.upgrade_cost_to(level + 1)


func start_upgrade() -> bool:
	if not can_upgrade():
		return false
	var next := data.get_level(level + 1)
	upgrading = true
	upgrade_time_total = maxf(0.4, next.upgrade_time)
	upgrade_time_left = upgrade_time_total
	if _upgrade_bar:
		_upgrade_bar.visible = true
		_upgrade_bar.max_value = upgrade_time_total
		_upgrade_bar.value = 0.0
	return true


func set_selected(value: bool) -> void:
	_selected = value
	if _select_ring:
		_select_ring.visible = value
	_update_hp_bar_vis()
	selected_changed.emit(self, value)


func is_selected() -> bool:
	return _selected


func contains_point(world_pos: Vector2) -> bool:
	var stats := current_stats()
	var sc := stats.display_scale if stats else 0.4
	var tex := data.get_texture(level) if data else null
	var half_w := 28.0
	var tall := 48.0
	if tex:
		half_w = maxf(20.0, float(tex.get_width()) * sc * 0.5)
		tall = maxf(32.0, float(tex.get_height()) * sc)
	return Rect2(global_position - Vector2(half_w, tall), Vector2(half_w * 2.0, tall + 8.0)).has_point(world_pos)


func _process(delta: float) -> void:
	super._process(delta)
	if is_dead or data == null:
		return
	if constructing:
		build_time_left = maxf(0.0, build_time_left - delta)
		if _upgrade_bar:
			_upgrade_bar.visible = true
			_upgrade_bar.max_value = maxf(0.01, build_time_total)
			_upgrade_bar.value = build_time_total - build_time_left
		if build_time_left <= 0.0:
			constructing = false
			if _upgrade_bar and not upgrading:
				_upgrade_bar.visible = false
			if _sprite:
				_sprite.modulate = TeamColors.building_modulate(team)
			hp_changed.emit(hp, max_hp)
		return
	if upgrading:
		upgrade_time_left = maxf(0.0, upgrade_time_left - delta)
		if _upgrade_bar:
			_upgrade_bar.value = upgrade_time_total - upgrade_time_left
		if upgrade_time_left <= 0.0:
			_finish_upgrade()
		return
	attack_cd = maxf(0.0, attack_cd - delta)
	var stats := current_stats()
	if stats and data.kind == BuildingData.Kind.TOWER and attack_cd <= 0.0 and stats.attack > 0:
		_tower_try_shot(stats)


func _finish_upgrade() -> void:
	upgrading = false
	if _upgrade_bar:
		_upgrade_bar.visible = false
	level = mini(level + 1, data.max_level())
	_apply_level_stats(true)
	_refresh_sprite()
	level_changed.emit(self, level)


func _apply_level_stats(keep_hp_ratio: bool) -> void:
	var stats := current_stats()
	if stats == null:
		return
	var old_max := max_hp
	var old_hp := hp
	max_hp = stats.max_hp
	defence = stats.defence if stats.defence > 0 else (8 if data.kind != BuildingData.Kind.WALL else 14)
	special_defence = maxi(4, defence - 2)
	if keep_hp_ratio and old_max > 0:
		var ratio := float(old_hp) / float(old_max)
		hp = clampi(int(round(float(max_hp) * ratio)), 1, max_hp)
		# Bonus: also heal the newly gained max a bit
		hp = mini(max_hp, hp + maxi(0, max_hp - old_max) / 2)
	else:
		hp = max_hp
	hp_changed.emit(hp, max_hp)


func _tower_try_shot(stats: BuildingLevelStats) -> void:
	var best: Combatant = null
	var best_d := stats.attack_range
	var nearby: Array = []
	var map_n := get_parent().get_node_or_null("BattleMap") if get_parent() else null
	if map_n != null and map_n.has_method("spatial_query"):
		nearby = map_n.call("spatial_query", global_position, stats.attack_range)
	else:
		nearby = get_tree().get_nodes_in_group("battle_units")
	for n in nearby:
		if not (n is CharacterActor):
			continue
		var u: CharacterActor = n
		if u.is_dead or u.team == team:
			continue
		var d := global_position.distance_to(u.global_position)
		if d < best_d:
			best_d = d
			best = u
	if best == null:
		return
	attack_cd = stats.attack_cooldown
	var dmg := DamageFormula.physical_damage(float(stats.attack), best.get_defence())
	best.take_damage(dmg, false, self)
	_spawn_bolt(best.global_position)


func _spawn_bolt(to: Vector2) -> void:
	var bolt := ColorRect.new()
	bolt.size = Vector2(8, 3)
	bolt.color = TeamColors.projectile(team, false)
	var parent: Node = get_tree().current_scene
	if parent and parent.get_node_or_null("World/Projectiles"):
		parent = parent.get_node("World/Projectiles")
	parent.add_child(bolt)
	bolt.global_position = global_position + Vector2(0, -30)
	var tw := bolt.create_tween()
	tw.tween_property(bolt, "global_position", to, 0.18)
	tw.tween_callback(bolt.queue_free)


func _build_visuals() -> void:
	_select_ring = Polygon2D.new()
	_select_ring.color = TeamColors.with_alpha(TeamColors.selection, 0.4)
	_select_ring.polygon = PackedVector2Array([
		Vector2(-13, 0), Vector2(-6, -4), Vector2(6, -4), Vector2(13, 0),
		Vector2(6, 4), Vector2(-6, 4),
	])
	_select_ring.visible = false
	add_child(_select_ring)

	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)

	_hp_bar = ProgressBar.new()
	_hp_bar.size = Vector2(34, 5)
	_hp_bar.show_percentage = false
	_hp_bar.visible = false
	add_child(_hp_bar)

	_upgrade_bar = ProgressBar.new()
	_upgrade_bar.size = Vector2(64, 11)
	_upgrade_bar.show_percentage = false
	_upgrade_bar.visible = false
	_upgrade_bar.z_index = 20
	var ubg := StyleBoxFlat.new()
	ubg.bg_color = Color(0.05, 0.05, 0.07, 0.98)
	ubg.set_corner_radius_all(2)
	ubg.set_content_margin_all(1)
	var ufg := StyleBoxFlat.new()
	ufg.bg_color = Color(1.0, 0.88, 0.12)
	ufg.set_corner_radius_all(2)
	_upgrade_bar.add_theme_stylebox_override("background", ubg)
	_upgrade_bar.add_theme_stylebox_override("fill", ufg)
	add_child(_upgrade_bar)


func _refresh_sprite() -> void:
	var stats := current_stats()
	var tex := data.get_texture(level) if data else null
	var sc := stats.display_scale if stats else 0.23
	if tex != null:
		_sprite.texture = tex
		_sprite.scale = Vector2(sc, sc)
		# Bottom-center foot anchor; flip_h mirrors inside the same draw rect (no shift).
		_sprite.position = Vector2(-float(tex.get_width()) * sc * 0.5, -float(tex.get_height()) * sc)
		var center := Vector2.ZERO
		if map and map.has_method("map_center"):
			center = map.map_center()
		_sprite.flip_h = data.should_flip_for_team(team, global_position, center) if data else false
		_sprite.visible = true
	else:
		_sprite.visible = false
	_sprite.modulate = TeamColors.building_modulate(team)
	# HUD bars stay unflipped (not children of the sprite).
	var top := _sprite.position.y - 8.0
	_hp_bar.position = Vector2(-17, top)
	_upgrade_bar.position = Vector2(-32, top - 16.0)
	_upgrade_bar.size = Vector2(64, 11)


func _on_hp(current: int, maximum: int) -> void:
	if _hp_bar:
		_hp_bar.max_value = maximum
		_hp_bar.value = current
	_update_hp_bar_vis()


func _update_hp_bar_vis() -> void:
	if _hp_bar:
		_hp_bar.visible = _selected or (hp < max_hp and hp > 0)


func _on_died() -> void:
	if map and data:
		map.set_blocked_rect(global_position - Vector2(5, 5), data.footprint, false)
	building_destroyed.emit(self)
	queue_free()
