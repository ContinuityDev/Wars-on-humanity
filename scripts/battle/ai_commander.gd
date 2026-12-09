class_name AiCommander
extends RefCounted
## Build-order + fight-intent AI for one team. Spends only that team's gold.
## Prefers research unlocks, grouped attacks, and defending threatened assets.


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
	state["research_cd"] = float(state.get("research_cd", 0.0)) - delta
	state["order_cd"] = float(state.get("order_cd", 0.0)) - delta

	var minutes: float = float(controller.get("match_time")) / 60.0
	_develop(state, minutes)
	if float(state.get("order_cd", 0.0)) <= 0.0:
		state["order_cd"] = randf_range(2.2, 3.6)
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

	# Research unlocks / upgrade nodes on a steady cadence.
	if float(state.get("research_cd", 0.0)) <= 0.0:
		state["research_cd"] = randf_range(4.5, 8.0)
		if minutes >= 0.4 and _gold() >= 20.0:
			if controller.call("ai_try_research", team):
				# Still allow other spends this tick if research was cheap.
				pass

	if float(state.get("build_cd", 0.0)) <= 0.0:
		state["build_cd"] = randf_range(7.0, 11.0)
		if mines < 1 and minutes >= 0.85 and _gold() >= mine_cost:
			if controller.call("ai_try_build", team, "gold_mine"):
				return
		# Home defence: tower near keep once a mine exists or under threat.
		var base_threat: bool = bool(controller.call("ai_base_threatened", team))
		var towers := int(controller.call("ai_building_count", team, "arrow_tower"))
		if (mines >= 1 or base_threat) and towers < 1 and minutes >= 1.4 and _gold() >= 70.0:
			if controller.call("ai_try_build", team, "arrow_tower"):
				return
		if towers < 2 and minutes >= 4.5 and _gold() >= 120.0:
			if controller.call("ai_try_build", team, "arrow_tower"):
				return
		if mines >= 1 and minutes >= 2.5 and _gold() >= 140.0:
			# Prefer upgrading mine / keep (supply + turret) before a second mine.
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
			elif randf() < 0.22:
				controller.call("ai_try_item_upgrade", team)
			elif randf() < 0.5:
				controller.call("ai_try_research", team)
			elif randf() < 0.55:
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
	var asset := controller.call("ai_asset_under_attack", team) as Dictionary
	var asset_hit: bool = bool(asset.get("threatened", false))
	var home: Vector2 = controller.call("ai_base_pos", team)
	var rally: Vector2 = controller.call("ai_rally_point", team)
	var centroid: Vector2 = controller.call("ai_army_centroid", team)
	var idle: Array = controller.call("ai_idle_units", team)
	var all_units: Array = _team_units()
	if all_units.is_empty():
		return

	# Retreat clusters that are losing a local fight back toward territory.
	if ai_should_retreat(centroid, minutes):
		state["mode"] = "retreat"
		controller.call("ai_order_group", all_units, "attack_move", rally)
		return

	# Defend the most valuable threatened asset (keep / mine / capture).
	if asset_hit or base_under_attack:
		state["mode"] = "defend"
		var defend_pos: Vector2 = asset.get("pos", home) if asset_hit else home
		var defenders := _pick_near(all_units, home, 420.0)
		if defenders.is_empty():
			defenders = all_units
		controller.call("ai_order_group", defenders, "attack_move", defend_pos)
		# Keep a home garrison; send overflow to the asset if different.
		return

	# Early game: light scouting to captures, stay grouped near rally otherwise.
	if minutes < 2.0:
		state["mode"] = "scout"
		var cap: Vector2 = controller.call("ai_best_capture_target", team)
		var scouts := idle if not idle.is_empty() else all_units
		if scouts.size() <= 2:
			controller.call("ai_order_group", scouts, "attack_move", cap)
		else:
			controller.call("ai_order_group", scouts.slice(0, 2), "attack_move", cap)
			controller.call("ai_order_group", scouts.slice(2), "attack_move", rally)
		return

	# Hold a home defence quota near keep; only commit the rest to a push.
	var quota := int(controller.call("ai_home_defence_quota", team, minutes))
	var near_home := _pick_near(all_units, home, 300.0)
	var field: Array = []
	for u in all_units:
		if not near_home.has(u):
			field.append(u)
	while near_home.size() < quota and not field.is_empty():
		near_home.append(field.pop_back())
	if near_home.size() > quota:
		for i in range(quota, near_home.size()):
			field.append(near_home[i])
		near_home = near_home.slice(0, quota)
	if not near_home.is_empty():
		controller.call("ai_order_group", near_home, "attack_move", home.lerp(rally, 0.35))

	var strikers: Array = field if not field.is_empty() else idle
	if strikers.is_empty():
		return

	var threshold := float(controller.call("ai_attack_threshold", team, minutes))
	var army_n := int(controller.call("ai_unit_count", team))
	var gather_n := 3 if minutes < 3.0 else (4 if minutes < 6.0 else 5)
	if GameState.difficulty == GameState.DIFF_HARD:
		gather_n = maxi(2, gather_n - 1)
	elif GameState.difficulty == GameState.DIFF_EASY:
		gather_n += 1

	# Gather as a group until army value / count crosses the threshold.
	if my_power < threshold or army_n < gather_n:
		state["mode"] = "gather"
		controller.call("ai_order_group", strikers, "attack_move", rally)
		return

	state["mode"] = "attack"
	# Prefer focusing the biggest threat blob; otherwise push enemy keep.
	if threat_pos != Vector2.ZERO and (my_power + 30.0 >= threat_power * 0.85):
		controller.call("ai_order_group", strikers, "attack_move", threat_pos)
	elif my_power + 40.0 < threat_power:
		# Too weak for a direct fight — pressure a capture instead of overextending.
		var cap2: Vector2 = controller.call("ai_best_capture_target", team)
		controller.call("ai_order_group", strikers, "attack_move", cap2)
	else:
		var enemy_keep: Vector2 = controller.call("ai_nearest_enemy_base_pos", team)
		controller.call("ai_order_group", strikers, "attack_move", enemy_keep)


func ai_should_retreat(at: Vector2, minutes: float) -> bool:
	if minutes < 1.2:
		return false
	return bool(controller.call("ai_local_fight_lost", team, at, 210.0))


func _team_units() -> Array:
	var out: Array = []
	for n in controller.get_tree().get_nodes_in_group("battle_units"):
		if n is CharacterActor and not (n as CharacterActor).is_dead and int(n.get("team")) == team:
			out.append(n)
	return out


func _pick_near(units: Array, pos: Vector2, radius: float) -> Array:
	var out: Array = []
	for u in units:
		if u is CharacterActor and (u as CharacterActor).global_position.distance_to(pos) <= radius:
			out.append(u)
	return out


func _mine_count() -> int:
	return int(controller.call("ai_building_count", team, "gold_mine"))
