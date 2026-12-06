class_name BattleBuilding
extends Combatant
## Placeable structure: tower / wall / mine / barracks.
## Art comes from BuildingData.sprite / sprite_path (swap textures freely).

signal building_destroyed(building: BattleBuilding)

var data: BuildingData
var team: int = 0
var map: BattleMap
var attack_cd: float = 0.0
var _sprite: Sprite2D
var _hp_bar: ProgressBar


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
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tex := data.get_texture() if data else null
	if tex != null:
		_sprite.texture = tex
		_sprite.position = data.sprite_offset
	else:
		# Fallback colored block if texture missing
		_sprite.position = Vector2(-16, -32)
	add_child(_sprite)
	if tex == null:
		var fallback := ColorRect.new()
		fallback.size = Vector2(32, 32)
		fallback.position = Vector2(-16, -32)
		fallback.color = Color(0.4, 0.42, 0.48) if team == 0 else Color(0.5, 0.28, 0.28)
		add_child(fallback)
	elif team == 1:
		_sprite.modulate = Color(1.15, 0.85, 0.85)

	_hp_bar = ProgressBar.new()
	_hp_bar.position = Vector2(-28, data.sprite_offset.y - 10.0 if data else -66.0)
	_hp_bar.size = Vector2(56, 7)
	_hp_bar.show_percentage = false
	_hp_bar.visible = false
	add_child(_hp_bar)


func _on_hp(current: int, maximum: int) -> void:
	if _hp_bar:
		_hp_bar.max_value = maximum
		_hp_bar.value = current
		_hp_bar.visible = current < maximum and current > 0


func _on_died() -> void:
	if map and data:
		map.set_blocked_rect(global_position - Vector2(8, 8), data.footprint, false)
	building_destroyed.emit(self)
	queue_free()
