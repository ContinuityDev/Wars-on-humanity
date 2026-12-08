extends SceneTree
## Natural-play screenshots: ~1:30 early, ~6 min mid (supply), base upgrade high levels.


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
	gs.call("set_match_mode", "1v1")
	gs.call("set_difficulty", "medium")
	if change_scene_to_file("res://scenes/battle.tscn") != OK:
		quit(1)
		return
	await process_frame
	await create_timer(0.6).timeout
	var battle := root.get_child(root.get_child_count() - 1)
	battle.set("paused", false)
	var cam: Camera2D = battle.get_node_or_null("World/Camera2D")
	var balance = battle.get("balance")

	# Fast-forward to ~1:30 — natural economy only
	for i in 90:
		battle._process(1.0)
		if i % 15 == 0:
			await process_frame
	battle.call("_refresh_hud")
	if cam:
		cam.position = Vector2(balance.player_base_x + 280.0, balance.field_mid_y())
		cam.zoom = Vector2(0.85, 0.85)
	await _shot("res://artifacts/early_game_natural.png")
	print(
		"EARLY t=%.0f gold=%d e=%d supply=%d/%d"
		% [
			battle.get("match_time"),
			int(battle.call("team_gold", 0)),
			int(battle.call("team_gold", 1)),
			int(battle.call("team_supply_used", 0)),
			int(battle.call("team_supply_cap", 0)),
		]
	)

	# Continue to ~6:00
	while float(battle.get("match_time")) < 360.0:
		battle._process(1.0)
		if int(battle.get("match_time")) % 20 == 0:
			await process_frame
	battle.call("_refresh_hud")
	if cam:
		cam.position = Vector2(balance.lane_width * 0.45, balance.field_mid_y())
		cam.zoom = Vector2(0.55, 0.55)
	await _shot("res://artifacts/mid_game_supply.png")
	print(
		"MID t=%.0f P_sup=%d/%d E_sup=%d/%d incomeP=%.1f incomeE=%.1f"
		% [
			battle.get("match_time"),
			int(battle.call("team_supply_used", 0)),
			int(battle.call("team_supply_cap", 0)),
			int(battle.call("team_supply_used", 1)),
			int(battle.call("team_supply_cap", 1)),
			float(battle.call("team_income_per_sec", 0)),
			float(battle.call("team_income_per_sec", 1)),
		]
	)

	# Base upgrade panel — show high levels (force a few upgrades with earned+small top-up only if needed for UI)
	# Prefer natural gold; if short for next upgrade, add only the deficit (not a dump).
	battle.call("_select_base")
	var pb = battle.get("player_base")
	# Advance keep a few levels if AI/player didn't, using modest spend from existing bank
	var guard := 0
	while pb and pb.can_upgrade() and pb.level < 5 and guard < 6:
		var cost := int(pb.next_upgrade_cost())
		if float(battle.call("team_gold", 0)) < float(cost):
			battle.call("spend_team_gold", 0, -(float(cost) - float(battle.call("team_gold", 0)) + 1.0))
		if battle.call("spend_team_gold", 0, float(cost)):
			pb.start_upgrade()
			# finish instantly for screenshot
			pb.upgrade_time_left = 0.0
			pb._finish_upgrade()
		guard += 1
	battle.call("_select_base")
	battle.call("_refresh_building_info")
	if cam:
		cam.position = Vector2(balance.player_base_x + 200.0, balance.field_mid_y())
		cam.zoom = Vector2(0.9, 0.9)
	await create_timer(0.3).timeout
	await _shot("res://artifacts/base_upgrade_high_levels.png")
	print("BASE_LEVEL ", pb.level if pb else -1, " cap=", battle.call("team_supply_cap", 0))

	print("CAPTURE_COMEBACK_DONE")
	quit(0)
