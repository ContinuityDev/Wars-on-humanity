extends SceneTree
## Stress FFA armies and report frame hitch stats (ms).


func _initialize() -> void:
	call_deferred("_run")


func _gs() -> Node:
	return root.get_node_or_null("GameState")


func _run() -> void:
	await process_frame
	var gs := _gs()
	if gs:
		gs.call("set_match_mode", "ffa4")
	if change_scene_to_file("res://scenes/battle.tscn") != OK:
		push_error("open battle failed")
		quit(1)
		return
	await process_frame
	await create_timer(1.0).timeout
	var battle := root.get_child(root.get_child_count() - 1)
	if battle == null or not bool(battle.get("ffa_mode")):
		push_error("ffa not active")
		quit(2)
		return

	# Seed gold and fill toward supply caps with mixed quality.
	for t in 4:
		battle.call("spend_team_gold", t, -800.0)
	var roster := [
		["stone_golem", "dwarf_axe", "bow_archer"],
		["hand_cannoneer", "hammer_soldier", "cleric"],
		["cleaver_brute", "crossbow_archer", "spearman"],
		["crystal_wizard", "horse_lancer", "dagger_rogue"],
	]
	for t in 4:
		for _cycle in 4:
			for unit_id in roster[t]:
				var stats = null
				# Prefer spawn helper path through ai / direct
				if int(battle.call("team_supply_remaining", t)) <= 0:
					break
				battle.call("spend_team_gold", t, -250.0)
				battle.call("_spawn_unit", str(unit_id), t, [], t % 3, true)

	await process_frame
	var map = battle.get("map")
	var center: Vector2 = map.map_center()
	for t in 4:
		var units: Array = []
		for n in battle.get_tree().get_nodes_in_group("battle_team_%d" % t):
			if n is CharacterActor and not (n as CharacterActor).is_dead:
				units.append(n)
		battle.call("ai_order_group", units, "attack_move", center)

	battle.set("paused", false)
	var samples: Array[float] = []
	var worst := 0.0
	var over50 := 0
	var frames := 0
	var duration := 8.0
	var elapsed := 0.0
	while elapsed < duration:
		var t0 := Time.get_ticks_usec()
		await process_frame
		var dt_ms := float(Time.get_ticks_usec() - t0) / 1000.0
		samples.append(dt_ms)
		worst = maxf(worst, dt_ms)
		if dt_ms > 50.0:
			over50 += 1
		frames += 1
		elapsed += dt_ms / 1000.0
		# Keep AI ticking naturally via battle._process

	samples.sort()
	var avg := 0.0
	for s in samples:
		avg += s
	avg /= float(maxi(1, samples.size()))
	var p95: float = samples[mini(samples.size() - 1, int(samples.size() * 0.95))]
	var units_n := battle.get_tree().get_nodes_in_group("battle_units").size()
	var report := (
		"perf_sim units=%d frames=%d avg_ms=%.2f p95_ms=%.2f worst_ms=%.2f hitches_over_50ms=%d"
		% [units_n, frames, avg, p95, worst, over50]
	)
	print(report)
	var f := FileAccess.open("res://artifacts/perf_sim.txt", FileAccess.WRITE)
	if f:
		f.store_string(report + "\n")
		f.close()
	quit(0)
