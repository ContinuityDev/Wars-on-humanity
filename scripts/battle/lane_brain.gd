extends Node
## RTS unit brain with grid pathing, orders, auto-acquire, separation.
## Target scans / separation use BattleSpatialHash and are frame-throttled.

enum Team { PLAYER = 0, ENEMY = 1 }
enum Order { IDLE, MOVE, ATTACK_MOVE, ATTACK_TARGET }

var team: int = Team.PLAYER
var balance: BattleBalance
var player_base: BattleBase
var enemy_base: BattleBase
## Optional list of all keeps (FFA). When set, base targeting uses nearest hostile.
var all_bases: Array = []
var units_root: Node2D
var projectiles_root: Node2D
var map: BattleMap
## Shared combat object pool (projectiles).
var combat_pool: RefCounted = null

var order: int = Order.IDLE
var move_target: Vector2 = Vector2.ZERO
var attack_target: Combatant = null
## When true, ATTACK_TARGET ignores other enemies until focus dies.
var focus_locked: bool = false
var _path: PackedVector2Array = PackedVector2Array()
var _path_i: int = 0
## Optional group-formation speed ceiling (raw UnitStats speed before move_speed_scale).
var _speed_cap: float = 0.0

var _unit: CharacterActor
var _busy_attack: bool = false
var _dying: bool = false
var _acquire_cd: int = 0
var _sep_cd: int = 0
var _tick_offset: int = 0


func configure(
	actor: CharacterActor,
	p_team: int,
	p_balance: BattleBalance,
	p_player_base: BattleBase,
	p_enemy_base: BattleBase,
	p_units_root: Node2D,
	p_projectiles_root: Node2D,
	p_map: BattleMap = null,
	p_all_bases: Array = [],
	p_pool: RefCounted = null
) -> void:
	_unit = actor
	team = p_team
	balance = p_balance
	player_base = p_player_base
	enemy_base = p_enemy_base
	all_bases = p_all_bases
	units_root = p_units_root
	projectiles_root = p_projectiles_root
	map = p_map
	combat_pool = p_pool
	_tick_offset = int(actor.get_instance_id()) & 7
	_unit.battle_mode = true
	_unit.team = team
	_unit.add_to_group("battle_units")
	_unit.add_to_group("battle_team_%d" % team)
	if team == Team.PLAYER:
		_unit.add_to_group("battle_player")
	else:
		_unit.add_to_group("battle_enemy")
		if _unit.sprite:
			_unit.sprite.modulate = TeamColors.unit_modulate(team)
	# Face toward map center (works for duel and FFA corner bases).
	var face_right := team == Team.PLAYER
	if map:
		face_right = map.map_center().x >= _unit.global_position.x
	_unit.set_facing(face_right)
	_unit.died.connect(_on_died)
	order = Order.IDLE


func issue_move(world_pos: Vector2, speed_cap: float = 0.0) -> void:
	order = Order.MOVE
	move_target = _clamp(world_pos)
	attack_target = null
	focus_locked = false
	_speed_cap = speed_cap
	_set_path(move_target)


func issue_attack_move(world_pos: Vector2, speed_cap: float = 0.0) -> void:
	order = Order.ATTACK_MOVE
	move_target = _clamp(world_pos)
	attack_target = null
	focus_locked = false
	_speed_cap = speed_cap
	_set_path(move_target)


func issue_attack(target: Combatant) -> void:
	if target == null or not is_instance_valid(target) or target.is_dead:
		return
	order = Order.ATTACK_TARGET
	attack_target = target
	focus_locked = true
	_speed_cap = 0.0
	move_target = _target_pos(target)
	_set_path(move_target)


func issue_hold() -> void:
	order = Order.IDLE
	attack_target = null
	focus_locked = false
	_speed_cap = 0.0
	_path = PackedVector2Array()
	_path_i = 0
	move_target = _unit.global_position


func _set_path(dest: Vector2) -> void:
	if map:
		_path = map.find_path(_unit.global_position, dest)
	else:
		_path = PackedVector2Array([dest])
	_path_i = 0


func _clamp(pos: Vector2) -> Vector2:
	if map and map.is_world_walkable(pos):
		return pos
	if map:
		var cell: Vector2i = map.nearest_walkable(map.world_to_cell(pos))
		return map.cell_to_world_center(cell)
	return balance.clamp_field(pos)


func _process(delta: float) -> void:
	if _unit == null or _dying or _unit.is_dead:
		return
	if _unit.is_stunned():
		return
	if _busy_attack:
		return

	var frame := Engine.get_process_frames()
	if ((frame + _tick_offset) % 3) == 0:
		_apply_separation(delta * 3.0)

	match order:
		Order.MOVE:
			_tick_move(delta, false)
		Order.ATTACK_MOVE:
			_tick_move(delta, true)
		Order.ATTACK_TARGET:
			_tick_attack_target(delta)
		_:
			_tick_idle(delta)


func _attack_range() -> float:
	return maxf(14.0, _unit.get_effective().range_px * balance.range_scale)


func _aggro_range() -> float:
	return maxf(_attack_range() + 40.0, balance.aggro_range)


func _tick_idle(delta: float) -> void:
	var foe := _throttled_acquire()
	if foe != null:
		_engage_or_chase(foe, delta)
	else:
		_play_idle()


func _tick_move(delta: float, allow_acquire: bool) -> void:
	if allow_acquire:
		var foe := _throttled_acquire()
		if foe != null:
			_engage_or_chase(foe, delta)
			return
	if _follow_path(delta):
		order = Order.IDLE
		_speed_cap = 0.0
		_play_idle()


func _tick_attack_target(delta: float) -> void:
	if attack_target == null or not is_instance_valid(attack_target) or attack_target.is_dead:
		attack_target = null
		focus_locked = false
		order = Order.IDLE
		_play_idle()
		return
	# Focus-fire: never retarget while locked, even if attacked by others.
	if Engine.get_process_frames() % 20 == 0:
		_set_path(_target_pos(attack_target))
	_engage_or_chase(attack_target, delta)


func _throttled_acquire() -> Combatant:
	_acquire_cd -= 1
	if _acquire_cd > 0 and attack_target != null and is_instance_valid(attack_target) and not attack_target.is_dead:
		# Keep pressing a recent soft target during attack-move between scans.
		if _distance_to(attack_target) <= _aggro_range():
			return attack_target
	if _acquire_cd > 0:
		return null
	_acquire_cd = 5 + (_tick_offset % 3) # ~8–12 Hz staggered
	var foe := _find_enemy_in_radius(_aggro_range())
	if foe != null and order == Order.ATTACK_MOVE:
		attack_target = foe
	return foe


func _engage_or_chase(foe: Combatant, delta: float) -> void:
	var dist := _distance_to(foe)
	var rng := _attack_range()
	var eff := _unit.get_effective()
	if dist <= rng:
		if eff.is_ranged and dist < rng * 0.35:
			var away := (_unit.global_position - _target_pos(foe)).normalized()
			_move_step(_unit.global_position + away * 40.0, delta)
			return
		_try_attack(foe)
	else:
		if _path.is_empty() or _path_i >= _path.size():
			_set_path(_target_pos(foe))
		_follow_path(delta)


func _follow_path(delta: float) -> bool:
	if _path.is_empty():
		return true
	while _path_i < _path.size():
		var waypoint: Vector2 = _path[_path_i]
		if _unit.global_position.distance_to(waypoint) <= balance.move_arrive_dist:
			_path_i += 1
			continue
		_move_step(waypoint, delta)
		return false
	return true


func _move_step(dest: Vector2, delta: float) -> void:
	var pos := _unit.global_position
	var to := dest - pos
	var dist := to.length()
	if dist < 0.001:
		return
	var speed := _unit.get_effective().speed
	if _speed_cap > 0.0:
		speed = minf(speed, _speed_cap)
	if balance:
		speed *= balance.move_speed_scale
	var step := minf(dist, speed * delta)
	var next := pos + to.normalized() * step
	if map and not map.is_world_walkable(next):
		_set_path(move_target if order != Order.ATTACK_TARGET else _target_pos(attack_target) if attack_target else dest)
		return
	_unit.global_position = next
	_unit.set_facing(to.x >= 0.0)
	if _unit.sprite and _unit.sprite.animation != &"run":
		_unit.play_anim("run")


func _apply_separation(delta: float) -> void:
	var push := Vector2.ZERO
	var r := balance.separation_radius
	var neighbors: Array = _nearby_units(r)
	for n in neighbors:
		if n == _unit or not (n is CharacterActor):
			continue
		var other: CharacterActor = n
		if other.is_dead:
			continue
		var d: Vector2 = _unit.global_position - other.global_position
		var dist := d.length()
		if dist < 0.001 or dist >= r:
			continue
		push += d.normalized() * ((r - dist) / r)
	if push != Vector2.ZERO:
		var next := _unit.global_position + push.normalized() * balance.separation_strength * delta
		if map == null or map.is_world_walkable(next):
			_unit.global_position = next


func _nearby_units(radius: float) -> Array:
	if map and map.has_method("spatial_query"):
		return map.call("spatial_query", _unit.global_position, radius)
	# Fallback: full scan (should be rare).
	return get_tree().get_nodes_in_group("battle_units")


func _target_pos(target: Node2D) -> Vector2:
	if target is BattleBase:
		var b := target as BattleBase
		return Vector2(b.get_hit_x(), b.global_position.y)
	return target.global_position


func _distance_to(target: Node2D) -> float:
	return _unit.global_position.distance_to(_target_pos(target))


func _find_enemy_in_radius(radius: float) -> Combatant:
	## Prefer nearby wounded / high-value units, then buildings/bases.
	var best: Combatant = null
	var best_score := -999999.0
	var origin := _unit.global_position
	for n in _nearby_units(radius):
		if n == _unit or not (n is CharacterActor):
			continue
		var other: CharacterActor = n
		if other.is_dead or other.team == team:
			continue
		var d := origin.distance_to(other.global_position)
		if d > radius:
			continue
		var score := _target_score_unit(other, d)
		if score > best_score:
			best_score = score
			best = other
	# Buildings are few — full scan is fine.
	for n in get_tree().get_nodes_in_group("battle_buildings"):
		if not (n is BattleBuilding):
			continue
		var b: BattleBuilding = n
		if b.is_dead or b.team == team:
			continue
		var d2 := origin.distance_to(b.global_position)
		if d2 > radius:
			continue
		var score_b := 40.0 - d2 * 0.08
		if score_b > best_score:
			best_score = score_b
			best = b
	for base_target in _hostile_bases():
		if base_target == null or not is_instance_valid(base_target) or base_target.is_dead:
			continue
		var bd := _distance_to(base_target)
		if bd > radius * 1.35:
			continue
		var score_base := 25.0 - bd * 0.05
		if score_base > best_score:
			best_score = score_base
			best = base_target
	return best


func _hostile_bases() -> Array:
	var out: Array = []
	if all_bases.size() > 0:
		for b in all_bases:
			if b is BattleBase and not (b as BattleBase).is_dead and int(b.get("team")) != team:
				out.append(b)
		return out
	var base_target: BattleBase = enemy_base if team == Team.PLAYER else player_base
	if base_target != null:
		out.append(base_target)
	return out


func _target_score_unit(other: CharacterActor, dist: float) -> float:
	var score := 100.0 - dist * 0.35
	# Prefer wounded (focus-fire without nested ally scans).
	if other.max_hp > 0:
		var missing := 1.0 - float(other.hp) / float(other.max_hp)
		score += missing * 70.0
	if other.stats:
		score += float(other.stats.cost) * 0.12
		if other.stats.is_ranged or other.stats.resolves_as_backline():
			score += 12.0
	return score


func _try_attack(target: Combatant) -> void:
	if _unit.can_special() and randf() < balance.special_use_chance:
		_start_attack(target, true)
	elif _unit.can_basic_attack():
		_start_attack(target, false)
	else:
		_play_idle()


func _start_attack(target: Combatant, use_special: bool) -> void:
	_busy_attack = true
	var eff := _unit.get_effective()
	_unit.set_facing(_target_pos(target).x >= _unit.global_position.x)
	_unit.play_anim("attack")
	if eff.is_ranged and projectiles_root != null:
		await _ranged_attack(target, use_special)
	else:
		await get_tree().create_timer(0.18).timeout
		if is_instance_valid(_unit) and not _unit.is_dead and is_instance_valid(target) and not target.is_dead:
			if use_special:
				_unit.try_special(target)
			else:
				_unit.try_basic_attack(target)
		_busy_attack = false
		if is_instance_valid(_unit) and not _unit.is_dead:
			_play_idle()


func _ranged_attack(target: Combatant, use_special: bool) -> void:
	await get_tree().create_timer(0.12).timeout
	if not is_instance_valid(_unit) or _unit.is_dead:
		_busy_attack = false
		return
	if not is_instance_valid(target) or target.is_dead:
		_busy_attack = false
		_play_idle()
		return
	var color := TeamColors.projectile(team, use_special)
	var proj: Node2D
	if combat_pool != null and combat_pool.has_method("acquire_projectile"):
		proj = combat_pool.call("acquire_projectile", projectiles_root) as Node2D
	else:
		var proj_script: Script = load("res://scripts/battle/projectile.gd")
		proj = proj_script.new() as Node2D
		projectiles_root.add_child(proj)
	var face_right := true
	if _unit.has_method("is_facing_right"):
		face_right = bool(_unit.call("is_facing_right"))
	else:
		face_right = team == Team.PLAYER
	var from := _unit.global_position + Vector2(12 if face_right else -12, -18)
	var unit_ref := _unit
	var special_flag := use_special
	proj.call(
		"setup",
		from,
		target,
		balance.projectile_speed,
		color,
		func() -> void:
			if not is_instance_valid(unit_ref) or unit_ref.is_dead:
				return
			if not is_instance_valid(target) or target.is_dead:
				return
			if special_flag:
				unit_ref.try_special(target)
			else:
				unit_ref.try_basic_attack(target),
		combat_pool
	)
	await get_tree().create_timer(0.2).timeout
	_busy_attack = false
	if is_instance_valid(_unit) and not _unit.is_dead:
		_play_idle()


func _play_idle() -> void:
	if is_instance_valid(_unit) and not _unit.is_dead:
		if _unit.sprite and _unit.sprite.animation != &"idle":
			_unit.play_anim("idle")


func _on_died() -> void:
	_dying = true
	_busy_attack = false
	focus_locked = false
	attack_target = null
	_unit.play_anim("death")
	await get_tree().create_timer(balance.death_despawn_delay).timeout
	if is_instance_valid(_unit):
		_unit.queue_free()
