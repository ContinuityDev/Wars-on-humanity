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
	state["spawn_cd"] = float(state.get("spawn_cd", 0.0)) - delta
	state["build_cd"] = float(state.get("build_cd", 0.0)) - delta
	state["upgrade_cd"] = float(state.get("upgrade_cd", 0.0)) - delta
	state["order_cd"] = float(state.get("order_cd", 0.0)) - delta

	var minutes: float = float(controller.get("match_time")) / 60.0
	_develop(state, minutes)
	if float(state.get("order_cd", 0.0)) <= 0.0:
		state["order_cd"] = randf_range(2.6, 4.0)
		_fight(state, minutes)


func _gold() -> float:
	return float(controller.call("team_gold", team))


func _spend(amount: float) -> void:
	controller.call("spend_team_gold", team, amount)


func _supply_left() -> int:
	return int(controller.call("team_supply_remaining", team))


func _develop(state: Dictionary, minutes: float) -> void:
	# 1) Save for the first mine — it's the key early economy decision.
	var mines := _mine_count()
	var mine_cost := 95.0
	var supply_left := _supply_left()

	# Supply-capped: spend spare gold on keep upgrades (raises supply) before anything else.
	if supply_left <= 0 and _gold() >= 80.0:
		if controller.call("ai_try_structure_upgrade", team):
			return

	if float(state.get("build_cd", 0.0)) <= 0.0:
		state["build_cd"] = randf_range(7.0, 11.0)
		if mines < 1 and minutes >= 0.85 and _gold() >= mine_cost:
			if controller.call("ai_try_build", team, "gold_mine"):
				return
		if mines >= 1 and minutes >= 2.5 and _gold() >= 140.0:
			# Prefer upgrading mine / keep (supply + garrison) before a second mine.
			if controller.call("ai_try_structure_upgrade", team):
				return
		if mines < 2 and minutes >= 4.0 and _gold() >= mine_cost + 30.0:
			if controller.call("ai_try_build", team, "gold_mine"):
				return
		if mines < 3 and minutes >= 7.0 and _gold() >= mine_cost + 80.0:
			if controller.call("ai_try_build", team, "gold_mine"):
				return
		var wants: PackedStringArray
		if minutes < 2.0:
			wants = PackedStringArray(["gold_mine", "arrow_tower"])
		elif minutes < 4.0:
			wants = PackedStringArray(["gold_mine", "arrow_tower", "wall"])
		else:
			wants = PackedStringArray(["gold_mine", "arrow_tower", "wall"])
		for id in wants:
			if controller.call("ai_try_build", team, id):
				return

	# 2) Upgrades/items once a mine exists (keep upgrade raises supply + turret).
	if float(state.get("upgrade_cd", 0.0)) <= 0.0:
		state["upgrade_cd"] = randf_range(8.0, 14.0)
		if minutes >= 2.2 and mines >= 1:
			if supply_left <= 4 or minutes >= 5.0:
				controller.call("ai_try_structure_upgrade", team)
			elif randf() < 0.28:
				controller.call("ai_try_item_upgrade", team)
			elif randf() < 0.45:
				controller.call("ai_try_unit_upgrade", team)
			else:
				controller.call("ai_try_structure_upgrade", team)

	# 3) Spawn — wolf opener, then bank for mid/elite prices (steep cost curve).
	# Never queue units when supply cannot fit them; save or upgrade keep instead.
	if float(state.get("spawn_cd", 0.0)) <= 0.0:
		var interval := 8.0 - minutes * 0.18
		interval = clampf(interval, 4.2, 8.5)
		state["spawn_cd"] = interval
		supply_left = _supply_left()
		if supply_left <= 0:
			if _gold() >= 80.0:
				controller.call("ai_try_structure_upgrade", team)
			return
		# Higher reserves so AI can afford mid (~150-340) then elites (500+).
		var reserve := 18.0
		if mines < 1:
			reserve = 18.0 if minutes < 0.9 else 9999.0 # hard stop: save for mine
		elif minutes < 2.5:
			reserve = 70.0
		elif minutes < 4.5:
			reserve = 140.0
		elif minutes < 7.0:
			reserve = 220.0
		else:
			reserve = 160.0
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

	# Early game: send scouts/idle to captures instead of gathering for a push.
	if minutes < 2.2 and not base_under_attack:
		var cap: Vector2 = controller.call("ai_best_capture_target", team)
		controller.call("ai_order_group", idle, "attack_move", cap)
		return

	var gather_n := 3 if minutes < 3.0 else 4
	var army_n := int(controller.call("ai_unit_count", team))
	if army_n < gather_n and not base_under_attack:
		var rally: Vector2 = controller.call("ai_rally_point", team)
		controller.call("ai_order_group", idle, "attack_move", rally)
		return

	if base_under_attack:
		var home: Vector2 = controller.call("ai_base_pos", team)
		controller.call("ai_order_group", idle, "attack_move", home)
		return

	if my_power + 40.0 < threat_power:
		var cap2: Vector2 = controller.call("ai_best_capture_target", team)
		controller.call("ai_order_group", idle, "attack_move", cap2)
	else:
		if threat_pos != Vector2.ZERO:
			controller.call("ai_order_group", idle, "attack_move", threat_pos)
		else:
			var enemy_keep: Vector2 = controller.call("ai_nearest_enemy_base_pos", team)
			controller.call("ai_order_group", idle, "attack_move", enemy_keep)


func _mine_count() -> int:
	return int(controller.call("ai_building_count", team, "gold_mine"))
