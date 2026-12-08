extends SceneTree
## Fast-forward AI-vs-AI and sample team income at 0/3/6/10 minutes.


func _gs() -> Node:
	return root.get_node_or_null("GameState")


func _initialize() -> void:
	call_deferred("_run")


func _income_of(battle: Node, team: int) -> float:
	return float(battle.call("team_income_per_sec", team))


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
		gs.call("set_difficulty", "medium")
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
	# True AI-vs-AI: also drive team 0 with AiCommander (player seat).
	var cmd0 := AiCommander.new()
	cmd0.configure(battle, 0)
	var st0: Dictionary = {}

	var marks := {0: null, 180: null, 360: null, 600: null}
	var next_keys: Array = marks.keys()
	next_keys.sort()
	var ki := 0
	var step := 1.0
	var elapsed := 0.0
	while ki < next_keys.size():
		var target: float = float(next_keys[ki])
		while elapsed + 0.001 < target:
			battle._process(step)
			cmd0.tick(step, st0)
			elapsed += step
			if int(elapsed) % 20 == 0:
				_park_scouts_on_captures(battle)
				await process_frame
		battle.set("_income_cache_cd", 0.0)
		battle.set("_income_cache", {})
		var p := _income_of(battle, 0)
		var e := _income_of(battle, 1)
		marks[next_keys[ki]] = {"player": p, "enemy": e, "avg": (p + e) * 0.5}
		print(
			"CURVE %dm player=%.2f enemy=%.2f avg=%.2f supply=%d/%d e_sup=%d/%d"
			% [
				int(target / 60.0),
				p,
				e,
				(p + e) * 0.5,
				int(battle.call("team_supply_used", 0)),
				int(battle.call("team_supply_cap", 0)),
				int(battle.call("team_supply_used", 1)),
				int(battle.call("team_supply_cap", 1)),
			]
		)
		ki += 1

	var out := "INCOME_CURVE AI-vs-AI (Medium)\n"
	for k in next_keys:
		var m: Dictionary = marks[k]
		out += "%dm  avg=%.2f  (P %.2f / E %.2f)\n" % [int(k / 60.0), m.avg, m.player, m.enemy]
	DirAccess.make_dir_recursive_absolute("res://artifacts")
	var f := FileAccess.open("res://artifacts/income_curve_comeback.txt", FileAccess.WRITE)
	f.store_string(out)
	f.close()
	print(out)
	print("ECONOMY_CURVE_DONE")
	quit(0)
