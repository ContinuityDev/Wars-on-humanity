class_name BattleBase
extends Combatant
## Player/enemy keep with 4 castle upgrade levels (base_castle art).

signal base_destroyed
signal level_changed(new_level: int)
signal selected_changed(is_selected: bool)

@export var is_player_base: bool = true
@export var body_width: float = 96.0
@export var body_height: float = 128.0
## 0 = player, 1..3 = AI teams (FFA).
var team: int = 0
var map_center: Vector2 = Vector2.ZERO

var data: BuildingData
var level: int = 1
var upgrading: bool = false
var upgrade_time_left: float = 0.0
var upgrade_time_total: float = 0.0
var attack_cd: float = 0.0

var _sprite: Sprite2D
var _hp_bar: ProgressBar
var _upgrade_bar: ProgressBar
var _select_ring: Polygon2D
var _selected: bool = false


func setup(player_side: bool, _hp_unused: int, mid_y: float, p_data: BuildingData = null) -> void:
	setup_team(0 if player_side else 1, Vector2(position.x, mid_y), p_data)


func setup_team(p_team: int, world_pos: Vector2, p_data: BuildingData = null, p_center: Vector2 = Vector2.ZERO) -> void:
	team = p_team
	is_player_base = p_team == 0
	map_center = p_center
	data = p_data if p_data else (load("res://data/buildings/base.tres") as BuildingData)
	level = 1
	display_name = "%s Keep" % TeamColors.team_label(p_team)
	global_position = world_pos
	_apply_level_stats(false)
	_build_visuals()
	_refresh_sprite()
	if not hp_changed.is_connected(_on_hp_changed):
		hp_changed.connect(_on_hp_changed)
	if not died.is_connected(_on_died):
		died.connect(_on_died)
	_on_hp_changed(hp, max_hp)


func current_stats() -> BuildingLevelStats:
	return data.get_level(level) if data else null


func can_upgrade() -> bool:
	return data != null and not is_dead and not upgrading and level < data.max_level()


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
	_update_hp_vis()
	selected_changed.emit(value)


func is_selected() -> bool:
	return _selected


func income_per_sec() -> float:
	var stats := current_stats()
	return stats.income_per_sec if stats else 0.0


func get_hit_x() -> float:
	var face_right := true
	if map_center != Vector2.ZERO:
		face_right = map_center.x >= global_position.x
	else:
		face_right = is_player_base or team == 0
	if face_right:
		return global_position.x + body_width * 0.35
	return global_position.x - body_width * 0.35


func contains_point(world_pos: Vector2) -> bool:
	var stats := current_stats()
	var sc := stats.display_scale if stats else 0.55
	var tex := data.get_texture(level) if data else null
	var half_w := body_width * 0.55
	var tall := body_height
	if tex:
		half_w = maxf(40.0, float(tex.get_width()) * sc * 0.5)
		tall = maxf(60.0, float(tex.get_height()) * sc)
	var local := to_local(world_pos)
	return Rect2(-half_w, -tall - 8.0, half_w * 2.0, tall + 20.0).has_point(local)


func _process(delta: float) -> void:
	super._process(delta)
	if is_dead:
		return
	if upgrading:
		upgrade_time_left = maxf(0.0, upgrade_time_left - delta)
		if _upgrade_bar:
			_upgrade_bar.value = upgrade_time_total - upgrade_time_left
		if upgrade_time_left <= 0.0:
			_finish_upgrade()
		return
	# Garrison / keep turret — scales with base level stats.
	attack_cd = maxf(0.0, attack_cd - delta)
	var stats := current_stats()
	if stats and stats.attack > 0 and attack_cd <= 0.0:
		_keep_try_shot(stats)


func _keep_try_shot(stats: BuildingLevelStats) -> void:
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
		if u.is_dead or int(u.get("team")) == team:
			continue
		var d := global_position.distance_to(u.global_position)
		if d < best_d:
			best_d = d
			best = u
	if best == null:
		return
	attack_cd = maxf(0.35, stats.attack_cooldown)
	var dmg := DamageFormula.physical_damage(float(stats.attack), best.get_defence())
	best.take_damage(dmg, false, self)
	_spawn_keep_bolt(best.global_position)


func _spawn_keep_bolt(to: Vector2) -> void:
	var bolt := ColorRect.new()
	bolt.size = Vector2(10, 4)
	bolt.color = TeamColors.projectile(team, false)
	var parent: Node = get_tree().current_scene
	if parent and parent.get_node_or_null("World/Projectiles"):
		parent = parent.get_node("World/Projectiles")
	parent.add_child(bolt)
	bolt.global_position = global_position + Vector2(0, -40)
	var tw := bolt.create_tween()
	tw.tween_property(bolt, "global_position", to, 0.16)
	tw.tween_callback(bolt.queue_free)


func _finish_upgrade() -> void:
	upgrading = false
	if _upgrade_bar:
		_upgrade_bar.visible = false
	level = mini(level + 1, data.max_level())
	_apply_level_stats(true)
	_refresh_sprite()
	level_changed.emit(level)


func _apply_level_stats(keep_ratio: bool) -> void:
	var stats := current_stats()
	if stats == null:
		max_hp = 1200
		hp = max_hp
		return
	var old_max := max_hp
	var old_hp := hp
	max_hp = stats.max_hp
	defence = stats.defence
	special_defence = stats.defence
	if keep_ratio and old_max > 0:
		var ratio := float(old_hp) / float(old_max)
		hp = clampi(int(round(float(max_hp) * ratio)), 1, max_hp)
		hp = mini(max_hp, hp + maxi(0, max_hp - old_max) / 2)
	else:
		hp = max_hp
	var tex := data.get_texture(level) if data else null
	var sc := stats.display_scale
	if tex:
		body_width = float(tex.get_width()) * sc
		body_height = float(tex.get_height()) * sc
	hp_changed.emit(hp, max_hp)


func _build_visuals() -> void:
	_select_ring = Polygon2D.new()
	_select_ring.color = TeamColors.with_alpha(TeamColors.selection, 0.4)
	_select_ring.polygon = PackedVector2Array([
		Vector2(-22, 0), Vector2(-10, -5), Vector2(10, -5), Vector2(22, 0),
		Vector2(10, 5), Vector2(-10, 5),
	])
	_select_ring.visible = false
	add_child(_select_ring)

	var shadow := ColorRect.new()
	shadow.size = Vector2(48, 8)
	shadow.position = Vector2(-24, -3)
	shadow.color = Color(0.05, 0.06, 0.07, 0.4)
	shadow.name = "Shadow"
	add_child(shadow)

	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)

	_hp_bar = ProgressBar.new()
	_hp_bar.size = Vector2(44, 6)
	_hp_bar.show_percentage = false
	_hp_bar.visible = false
	add_child(_hp_bar)

	_upgrade_bar = ProgressBar.new()
	_upgrade_bar.size = Vector2(44, 4)
	_upgrade_bar.show_percentage = false
	_upgrade_bar.visible = false
	var ubg := StyleBoxFlat.new()
	ubg.bg_color = Color(0.12, 0.12, 0.14, 0.9)
	var ufg := StyleBoxFlat.new()
	ufg.bg_color = Color(0.95, 0.75, 0.25)
	_upgrade_bar.add_theme_stylebox_override("background", ubg)
	_upgrade_bar.add_theme_stylebox_override("fill", ufg)
	add_child(_upgrade_bar)


func _refresh_sprite() -> void:
	var stats := current_stats()
	var tex := data.get_texture(level) if data else null
	var sc := stats.display_scale if stats else 0.36
	if tex != null:
		_sprite.texture = tex
		_sprite.scale = Vector2(sc, sc)
		# Bottom-center foot; flip_h keeps the draw rect (anchor stable).
		_sprite.position = Vector2(-float(tex.get_width()) * sc * 0.5, -float(tex.get_height()) * sc)
		_sprite.flip_h = data.should_flip_for_team(team, global_position, map_center) if data else (not is_player_base)
	_sprite.modulate = TeamColors.building_modulate(team)
	var top := _sprite.position.y - 10.0
	_hp_bar.position = Vector2(-22, top)
	_upgrade_bar.position = Vector2(-22, top - 6.0)
	var shadow := get_node_or_null("Shadow") as ColorRect
	if shadow:
		shadow.size = Vector2(body_width * 0.7, 8)
		shadow.position = Vector2(-shadow.size.x * 0.5, -3)


func _on_hp_changed(current: int, maximum: int) -> void:
	if _hp_bar:
		_hp_bar.max_value = maximum
		_hp_bar.value = current
	_update_hp_vis()


func _update_hp_vis() -> void:
	if _hp_bar:
		_hp_bar.visible = _selected or (hp < max_hp and hp > 0)


func _on_died() -> void:
	if _sprite:
		_sprite.modulate = Color(0.45, 0.45, 0.45, 1.0)
	base_destroyed.emit()
