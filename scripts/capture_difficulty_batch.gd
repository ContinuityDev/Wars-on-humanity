extends SceneTree
## Screenshots: difficulty selector, HUD difficulty, supply-capped AI, base supply upgrade, buildings without barracks.


func _gs() -> Node:
	return root.get_node_or_null("GameState")


func _initialize() -> void:
	call_deferred("_run")


func _shot(path: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(path)
	print("SHOT ", path)


func _run() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute("res://artifacts")
	var gs := _gs()
	if gs == null:
		quit(1)
		return

	# (a) Difficulty selector on title
	gs.call("set_difficulty", "hard")
	if change_scene_to_file("res://scenes/title.tscn") != OK:
		quit(1)
		return
	await process_frame
	await create_timer(0.6).timeout
	await _shot("res://artifacts/difficulty_selector.png")

	# (b) In-game HUD showing difficulty + enemy supply
	gs.call("set_match_mode", "1v1")
	gs.call("set_difficulty", "hard")
	if change_scene_to_file("res://scenes/battle.tscn") != OK:
		quit(1)
		return
	await process_frame
	await create_timer(0.8).timeout
	var battle := root.get_child(root.get_child_count() - 1)
	battle.set("paused", false)
	# Advance a bit so HUD is live
	for _i in 30:
		battle.set("match_time", float(battle.get("match_time")) + 0.2)
		battle.call("_refresh_hud")
		await process_frame
	await _shot("res://artifacts/hud_difficulty.png")

	# (c) AI at supply cap — fill enemy, show HUD Sup
	var cap: int = int(battle.call("team_supply_cap", 1))
	while int(battle.call("team_supply_used", 1)) < cap:
		if not bool(battle.call("_spawn_unit", "goblin_wolf_rider", 1, [], 0, true)):
			break
	battle.call("spend_team_gold", 1, -2000.0)
	# Attempt buys (should fail)
	battle.call("try_buy_unit", 1, "spearman", [], 0)
	battle.call("ai_try_spawn", 1, 6.0)
	battle.call("_refresh_hud")
	await _shot("res://artifacts/ai_supply_capped.png")
	var used: int = int(battle.call("team_supply_used", 1))
	var cap2: int = int(battle.call("team_supply_cap", 1))
	print("AI_SUPPLY ", used, "/", cap2)

	# Base upgrade UI with supply gain
	battle.call("spend_team_gold", 0, -500.0)
	battle.call("_select_base")
	battle.call("_refresh_building_info")
	await create_timer(0.3).timeout
	await _shot("res://artifacts/base_supply_upgrade.png")

	# Buildings tab — no Barracks
	battle.call("_show_buildings_tab")
	await create_timer(0.35).timeout
	await _shot("res://artifacts/buildings_no_barracks.png")

	print("CAPTURE_DIFFICULTY_BATCH DONE")
	quit(0)
