extends SceneTree
## Stress a large late-game fight (~70+ supply/side) and report frame ms.


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var gs = root.get_node_or_null("GameState")
	if gs:
		gs.call("set_match_mode", "1v1")
		gs.call("set_difficulty", "medium")
	if change_scene_to_file("res://scenes/battle.tscn") != OK:
		quit(1)
		return
	await process_frame
	await create_timer(0.5).timeout
	var battle = root.get_child(root.get_child_count() - 1)
	# Raise keep levels for supply headroom (force).
	for t in 2:
		var bases = battle.get("team_bases")
		var keep = bases[t]
		while keep.level < 6:
			keep.level += 1
			keep._apply_level_stats(false)
			keep._refresh_sprite()
	battle.set("match_time", 480.0)
	var roster = [
		"stone_golem", "cleaver_brute", "hand_cannoneer", "dwarf_axe",
		"hammer_soldier", "spearman", "bow_archer", "crossbow_archer",
	]
	for t in 2:
		battle.call("spend_team_gold", t, -20000.0)
		var guard := 0
		while int(battle.call("team_supply_remaining", t)) >= 2 and guard < 80:
			var id: String = roster[guard % roster.size()]
			if not bool(battle.call("_spawn_unit", id, t, [], t % 3, true)):
				break
			guard += 1
	var map = battle.get("map")
	var center: Vector2 = map.map_center()
	for t in 2:
		var units: Array = []
		for n in battle.get_tree().get_nodes_in_group("battle_team_%d" % t):
			if n is CharacterActor and not (n as CharacterActor).is_dead:
				units.append(n)
		battle.call("ai_order_group", units, "attack_move", center)
	print(
		"ARMY P_sup=%d/%d E_sup=%d/%d"
		% [
			int(battle.call("team_supply_used", 0)),
			int(battle.call("team_supply_cap", 0)),
			int(battle.call("team_supply_used", 1)),
			int(battle.call("team_supply_cap", 1)),
		]
	)
	battle.set("paused", false)
	var samples: Array[float] = []
	var worst := 0.0
	var over33 := 0
	var frames := 0
	var elapsed := 0.0
	while elapsed < 6.0:
		var t0 := Time.get_ticks_usec()
		await process_frame
		var dt_ms := float(Time.get_ticks_usec() - t0) / 1000.0
		samples.append(dt_ms)
		worst = maxf(worst, dt_ms)
		if dt_ms > 33.0:
			over33 += 1
		frames += 1
		elapsed += dt_ms / 1000.0
	samples.sort()
	var avg := 0.0
	for s in samples:
		avg += s
	avg /= maxf(1.0, float(samples.size()))
	var p95: float = samples[mini(samples.size() - 1, int(float(samples.size()) * 0.95))]
	var line := "PERF_LATE avg=%.2fms p95=%.2fms worst=%.2fms frames=%d over33=%d" % [
		avg, p95, worst, frames, over33
	]
	print(line)
	var f := FileAccess.open("res://artifacts/perf_late_army.txt", FileAccess.WRITE)
	f.store_string(line + "\n")
	f.close()
	quit(0)
