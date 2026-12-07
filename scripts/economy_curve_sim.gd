extends SceneTree
## Fast-forward AI-vs-AI and sample team income at 0/2/5/10 minutes.


func _gs() -> Node:
	return root.get_node_or_null("GameState")


func _initialize() -> void:
	call_deferred("_run")


func _income_of(battle: Node, team: int) -> float:
	var bal = battle.get("balance")
	return (
		float(bal.base_income_per_sec)
		+ float(battle.call("_owned_income", team))
		+ float(battle.call("_tithe_income", team))
	)


func _park_scouts_on_captures(battle: Node) -> void:
	var cps = battle.get("_capture_points")
	if cps == null or cps.is_empty():
		return
	var map = battle.get("map")
	for t in int(battle.get("team_count")):
		var scouts: Array = []
		for n in battle.get_tree().get_nodes_in_group("battle_team_%d" % t):
			if n is CharacterActor and not (n as CharacterActor).is_dead:
				var a: CharacterActor = n
				if a.stats and (a.stats.unit_id == "goblin_wolf_rider" or "scout" in a.stats.tags):
					scouts.append(a)
		if scouts.is_empty():
			continue
		for i in scouts.size():
			var cp = cps[i % cps.size()]
			if cp == null or not is_instance_valid(cp):
				continue
			var pos: Vector2 = cp.global_position
			if map:
				pos = map.nearest_walkable_world(pos)
			(scouts[i] as CharacterActor).global_position = pos + Vector2(randf_range(-8, 8), randf_range(-8, 8))


func _run() -> void:
	await process_frame
	var gs := _gs()
	if gs:
		gs.call("set_match_mode", "1v1")
	if change_scene_to_file("res://scenes/battle.tscn") != OK:
		quit(1)
		return
	await process_frame
	await create_timer(0.5).timeout
	var battle := root.get_child(root.get_child_count() - 1)
	if battle == null:
		quit(1)
		return
	battle.set("paused", false)
	# AI-vs-AI: also command team 0.
	var commanders: Dictionary = battle.get("_ai_commanders")
	var states: Dictionary = battle.get("_ai_states")
	if not commanders.has(0):
		var cmd0 := AiCommander.new()
		cmd0.configure(battle, 0)
		commanders[0] = cmd0
		states[0] = {"spawn_cd": 1.0, "build_cd": 3.0, "upgrade_cd": 12.0, "order_cd": 1.0}

	var checkpoints := [0.0, 120.0, 300.0, 600.0]
	var labels := ["0m", "2m", "5m", "10m"]
	var next_i := 0
	var sim_t := 0.0
	var step_i := 0
	while next_i < checkpoints.size():
		var target: float = checkpoints[next_i]
		while sim_t + 0.001 < target:
			var dt := mini(1.0, target - sim_t)
			sim_t += dt
			step_i += 1
			battle.set("match_time", sim_t)
			battle.set("_income_cache_cd", 0.0)
			battle.set("_income_cache", {})
			var money: Array = battle.get("team_money")
			for t in int(battle.get("team_count")):
				var bases = battle.get("team_bases")
				if t >= bases.size():
					continue
				var base_n = bases[t]
				if base_n == null or not is_instance_valid(base_n) or base_n.is_dead:
					continue
				money[t] = float(money[t]) + _income_of(battle, t) * dt
			# Tick every living team's commander (AI vs AI).
			var bases2 = battle.get("team_bases")
			for t in int(battle.get("team_count")):
				if t >= bases2.size():
					continue
				var b = bases2[t]
				if b == null or not is_instance_valid(b) or b.is_dead:
					continue
				var cmd = commanders.get(t)
				var st: Dictionary = states.get(t, {})
				if cmd:
					cmd.tick(dt, st)
					states[t] = st
			# Keep scouts on capture points so income curve reflects typical early grabs.
			if step_i % 5 == 0:
				_park_scouts_on_captures(battle)
			if step_i % 4 == 0:
				await process_frame
		battle.set("_income_cache_cd", 0.0)
		battle.set("_income_cache", {})
		var i0 := _income_of(battle, 0)
		var i1 := _income_of(battle, 1)
		print(
			"curve %s player=%.2f/s enemy=%.2f/s avg=%.2f/s gold=%d/%d units=%d/%d mines=%d/%d"
			% [
				labels[next_i], i0, i1, (i0 + i1) * 0.5,
				int(battle.call("team_gold", 0)), int(battle.call("team_gold", 1)),
				int(battle.call("_count_team", 0)), int(battle.call("_count_team", 1)),
				int(battle.call("ai_building_count", 0, "gold_mine")),
				int(battle.call("ai_building_count", 1, "gold_mine")),
			]
		)
		next_i += 1

	print("economy_curve_done")
	quit(0)
