extends Node
## Drives a CharacterActor along the lane: walk → range stop → attack → death.

enum Team { PLAYER = 0, ENEMY = 1 }

var team: int = Team.PLAYER
var balance: BattleBalance
var player_base: BattleBase
var enemy_base: BattleBase
var units_root: Node2D
var projectiles_root: Node2D

var _unit: CharacterActor
var _busy_attack: bool = false
var _dying: bool = false


func configure(
	actor: CharacterActor,
	p_team: int,
	p_balance: BattleBalance,
	p_player_base: BattleBase,
	p_enemy_base: BattleBase,
	p_units_root: Node2D,
	p_projectiles_root: Node2D
) -> void:
	_unit = actor
	team = p_team
	balance = p_balance
	player_base = p_player_base
	enemy_base = p_enemy_base
	units_root = p_units_root
	projectiles_root = p_projectiles_root
	_unit.battle_mode = true
	_unit.team = team
	_unit.add_to_group("battle_units")
	if team == Team.PLAYER:
		_unit.add_to_group("battle_player")
		_unit.set_facing(true)
	else:
		_unit.add_to_group("battle_enemy")
		_unit.set_facing(false)
		if _unit.sprite:
			_unit.sprite.modulate = Color(1.0, 0.62, 0.62, 1.0)
	_unit.died.connect(_on_died)


func _process(delta: float) -> void:
	if _unit == null or _dying or _unit.is_dead:
		return
	if _unit.is_stunned():
		return
	if _busy_attack:
		return

	var target := _find_target()
	if target == null:
		_walk(delta)
		return

	var dist := _distance_to(target)
	var range_px := _unit.get_effective().range_px
	if dist <= range_px:
		_try_attack(target)
	else:
		_walk(delta)


func _walk(delta: float) -> void:
	var eff := _unit.get_effective()
	var dir := 1.0 if team == Team.PLAYER else -1.0
	_unit.position.x += dir * eff.speed * delta
	# Soft clamp inside lane
	var min_x := balance.player_base_x + 40.0
	var max_x := balance.enemy_base_x - 40.0
	_unit.position.x = clampf(_unit.position.x, min_x, max_x)
	if _unit.sprite and _unit.sprite.animation != &"run":
		_unit.play_anim("run")


func _distance_to(target: Node2D) -> float:
	if target is BattleBase:
		var b := target as BattleBase
		return absf(_unit.global_position.x - b.get_hit_x())
	return absf(_unit.global_position.x - target.global_position.x)


func _find_target() -> Combatant:
	var best: Combatant = null
	var best_dist := INF
	var facing_right := team == Team.PLAYER

	for n in get_tree().get_nodes_in_group("battle_units"):
		if n == _unit or not (n is CharacterActor):
			continue
		var other: CharacterActor = n
		if other.is_dead or other.team == team:
			continue
		# Only engage targets in front.
		if facing_right and other.global_position.x < _unit.global_position.x - 8.0:
			continue
		if not facing_right and other.global_position.x > _unit.global_position.x + 8.0:
			continue
		var d := absf(other.global_position.x - _unit.global_position.x)
		if d < best_dist:
			best_dist = d
			best = other

	var base_target: BattleBase = enemy_base if team == Team.PLAYER else player_base
	if base_target != null and not base_target.is_dead:
		var bd := absf(_unit.global_position.x - base_target.get_hit_x())
		# Prefer units when similarly close; otherwise push for the base.
		if best == null or bd + 20.0 < best_dist:
			best = base_target
	return best


func _try_attack(target: Combatant) -> void:
	if _unit.can_special() and randf() < balance.special_use_chance:
		_start_attack(target, true)
	elif _unit.can_basic_attack():
		_start_attack(target, false)


func _start_attack(target: Combatant, use_special: bool) -> void:
	_busy_attack = true
	var eff := _unit.get_effective()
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
			_unit.play_anim("idle")


func _ranged_attack(target: Combatant, use_special: bool) -> void:
	await get_tree().create_timer(0.12).timeout
	if not is_instance_valid(_unit) or _unit.is_dead:
		_busy_attack = false
		return
	if not is_instance_valid(target) or target.is_dead:
		_busy_attack = false
		if is_instance_valid(_unit):
			_unit.play_anim("idle")
		return

	var color := Color(0.95, 0.75, 0.35) if team == Team.PLAYER else Color(1.0, 0.4, 0.35)
	if use_special:
		color = Color(0.55, 0.85, 1.0) if team == Team.PLAYER else Color(1.0, 0.55, 0.85)

	var proj_script: Script = load("res://scripts/battle/projectile.gd")
	var proj: Node2D = proj_script.new()
	projectiles_root.add_child(proj)
	var from := _unit.global_position + Vector2(20 if team == Team.PLAYER else -20, -50)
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
				unit_ref.try_basic_attack(target)
	)
	# Unlock after windup; projectile carries the hit.
	await get_tree().create_timer(0.2).timeout
	_busy_attack = false
	if is_instance_valid(_unit) and not _unit.is_dead:
		_unit.play_anim("idle")


func _on_died() -> void:
	_dying = true
	_busy_attack = false
	_unit.play_anim("death")
	await get_tree().create_timer(balance.death_despawn_delay).timeout
	if is_instance_valid(_unit):
		_unit.queue_free()
