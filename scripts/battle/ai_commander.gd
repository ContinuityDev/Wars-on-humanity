class_name AiCommander
extends RefCounted
## Build-order + fight-intent AI for one team. Spends only that team's gold.


var team: int = 1
var controller: Node = null


func configure(p_controller: Node, p_team: int) -> void:
	controller = p_controller
	team = p_team


func tick(delta: float, state: Dictionary) -> void:
	if controller == null:
		return
	# state keys mutated by controller: spawn_cd, build_cd, upgrade_cd, gather_cd, army_ready
	state["spawn_cd"] = float(state.get("spawn_cd", 0.0)) - delta
	state["build_cd"] = float(state.get("build_cd", 0.0)) - delta
	state["upgrade_cd"] = float(state.get("upgrade_cd", 0.0)) - delta
	state["order_cd"] = float(state.get("order_cd", 0.0)) - delta

	var minutes: float = float(controller.get("match_time")) / 60.0
	_develop(state, minutes)
	if float(state.get("order_cd", 0.0)) <= 0.0:
		state["order_cd"] = randf_range(2.4, 3.8)
		_fight(state, minutes)


func _gold() -> float:
	return float(controller.call("team_gold", team))


func _spend(amount: float) -> void:
	controller.call("spend_team_gold", team, amount)


func _develop(state: Dictionary, minutes: float) -> void:
	# 1) Early gold mine
	if float(state.get("build_cd", 0.0)) <= 0.0:
		state["build_cd"] = randf_range(6.5, 10.0)
		if _mine_count() < (1 if minutes < 2.0 else 2):
			if controller.call("ai_try_build", team, "gold_mine"):
				return
		# Mid: tower then barracks then wall
		var wants: PackedStringArray = PackedStringArray(["arrow_tower", "barracks", "wall", "gold_mine"])
		if minutes < 1.2:
			wants = PackedStringArray(["gold_mine", "arrow_tower"])
		for id in wants:
			if controller.call("ai_try_build", team, id):
				return

	# 2) Base / structure upgrades
	if float(state.get("upgrade_cd", 0.0)) <= 0.0:
		state["upgrade_cd"] = randf_range(8.0, 13.0)
		if randf() < 0.35:
			controller.call("ai_try_item_upgrade", team)
		elif randf() < 0.45:
			controller.call("ai_try_unit_upgrade", team)
		else:
			controller.call("ai_try_structure_upgrade", team)

	# 3) Spawn — slower cadence; prefer quality (handled in ai_try_spawn). Keep gold for upgrades/items.
	if float(state.get("spawn_cd", 0.0)) <= 0.0:
		var interval := 6.5 - minutes * 0.25
		interval = clampf(interval, 3.2, 7.0)
		state["spawn_cd"] = interval
		var reserve := 55.0 if minutes < 2.0 else 30.0
		if _gold() > reserve:
			controller.call("ai_try_spawn", team, minutes)


func _fight(state: Dictionary, minutes: float) -> void:
	var my_power := float(controller.call("ai_army_power", team))
	var threat := controller.call("ai_biggest_threat", team) as Dictionary
	var threat_power := float(threat.get("power", 0.0))
	var threat_pos: Vector2 = threat.get("pos", Vector2.ZERO)
	var base_under_attack: bool = bool(controller.call("ai_base_threatened", team))

	var idle: Array = controller.call("ai_idle_units", team)
	if idle.is_empty():
		return

	# Gather near own base until we have a small pack, then commit.
	var gather_n := 3 if minutes < 2.0 else 4
	var army_n := int(controller.call("ai_unit_count", team))
	if army_n < gather_n and not base_under_attack:
		var rally: Vector2 = controller.call("ai_rally_point", team)
		controller.call("ai_order_group", idle, "attack_move", rally)
		return

	if base_under_attack:
		var home: Vector2 = controller.call("ai_base_pos", team)
		controller.call("ai_order_group", idle, "attack_move", home)
		return

	# Capture when weak/equal; push when stronger.
	if my_power + 40.0 < threat_power:
		var cap: Vector2 = controller.call("ai_best_capture_target", team)
		controller.call("ai_order_group", idle, "attack_move", cap)
	else:
		if threat_pos != Vector2.ZERO:
			controller.call("ai_order_group", idle, "attack_move", threat_pos)
		else:
			var enemy_keep: Vector2 = controller.call("ai_nearest_enemy_base_pos", team)
			controller.call("ai_order_group", idle, "attack_move", enemy_keep)


func _mine_count() -> int:
	return int(controller.call("ai_building_count", team, "gold_mine"))
