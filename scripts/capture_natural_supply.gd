extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	await process_frame
	var gs = root.get_node_or_null("GameState")
	gs.call("set_match_mode", "1v1")
	gs.call("set_difficulty", "medium")
	change_scene_to_file("res://scenes/battle.tscn")
	await process_frame
	await create_timer(0.5).timeout
	var battle = root.get_child(root.get_child_count() - 1)
	battle.set("paused", false)
	# ~8 minutes
	for i in 480:
		battle._process(1.0)
		if i % 40 == 0:
			await process_frame
	battle.call("_refresh_hud")
	await process_frame
	var used = int(battle.call("team_supply_used", 1))
	var cap = int(battle.call("team_supply_cap", 1))
	print("NATURAL_AI_SUPPLY ", used, "/", cap, " E-Gold=", battle.call("team_gold", 1), " t=", battle.get("match_time"))
	# Attempt spawn — must fail if at cap
	var gold_before = float(battle.call("team_gold", 1))
	var tried = bool(battle.call("ai_try_spawn", 1, 10.0))
	print("TRY_SPAWN_AT_STATE tried=", tried, " used=", int(battle.call("team_supply_used", 1)), "/", cap)
	var img = root.get_viewport().get_texture().get_image()
	img.save_png("res://artifacts/ai_supply_natural.png")
	print("SHOT ai_supply_natural")
	quit(0)
