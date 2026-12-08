extends SceneTree
## Screenshots: placement panel hide/restore, early wolf capture + low gold.


func _gs() -> Node:
	return root.get_node_or_null("GameState")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute("res://artifacts")
	var gs := _gs()
	if gs == null:
		quit(1)
		return
	gs.call("set_match_mode", "1v1")
	if change_scene_to_file("res://scenes/battle.tscn") != OK:
		quit(1)
		return
	await process_frame
	await create_timer(0.8).timeout
	var battle := root.get_child(root.get_child_count() - 1)
	var balance = battle.get("balance")
	var map = battle.get("map")
	var cam: Camera2D = battle.get_node_or_null("World/Camera2D")

	# Enough gold for a mine, select base, open buildings, arm place.
	battle.call("spend_team_gold", 0, -120.0)
	battle.call("_select_base")
	battle.call("_show_buildings_tab")
	await create_timer(0.35).timeout
	var mine = BuildingCatalog.by_id("gold_mine")
	battle.call("_arm_build", mine)
	if cam:
		cam.position = Vector2(balance.player_base_x + 200.0, balance.field_mid_y())
		cam.zoom = Vector2(0.95, 0.95)
	# Move ghost into view
	await create_timer(0.25).timeout
	var img: Image = root.get_viewport().get_texture().get_image()
	if img:
		img.save_png("res://artifacts/place_panel_hidden.png")
		print("Wrote place_panel_hidden.png")

	# Place the mine near base
	var place_pos := Vector2(balance.player_base_x + 150.0, balance.lane_y(1))
	if map:
		place_pos = map.nearest_walkable_world(place_pos)
	if battle.call("_place_building", mine, 0, place_pos):
		battle.call("spend_team_gold", 0, float(mine.cost))
	battle.call("_cancel_build")
	await create_timer(0.45).timeout
	img = root.get_viewport().get_texture().get_image()
	if img:
		img.save_png("res://artifacts/place_panel_restored.png")
		print("Wrote place_panel_restored.png")

	# Early-game wolves capturing (~1 minute look)
	for c in battle.get_tree().get_nodes_in_group("battle_units"):
		if is_instance_valid(c):
			c.queue_free()
	await process_frame
	battle.set("match_time", 60.0)
	# Reset money to ~1 minute of keep income with a few wolf spends.
	var money: Array = battle.get("team_money")
	money[0] = 2.0 * 60.0 - 9.0 * 3.0
	money[1] = 2.0 * 60.0 - 9.0 * 2.0
	for _i in 4:
		battle.call("_spawn_unit", "goblin_wolf_rider", 0, [], _i % 3, true)
	for _i in 3:
		battle.call("_spawn_unit", "goblin_wolf_rider", 1, [], _i % 3, true)
	await process_frame
	var cps = battle.get("_capture_points")
	if cps.size() > 0:
		var dest = (cps[0] as CapturePoint).global_position
		var wolves: Array = []
		for n in battle.get_tree().get_nodes_in_group("battle_player"):
			if n is CharacterActor:
				wolves.append(n)
				(n as CharacterActor).global_position = map.nearest_walkable_world(
					dest + Vector2(randf_range(-30, 30), randf_range(-24, 24))
				)
		battle.call("ai_order_group", wolves, "attack_move", dest)
		if cam:
			cam.position = dest
			cam.zoom = Vector2(1.0, 1.0)
	battle.set("paused", false)
	await create_timer(2.0).timeout
	battle.set("paused", true)
	battle.call("_clear_selection")
	battle.call("_clear_building_selection")
	battle.call("_sync_chrome_for_selection")
	battle.call("_refresh_hud")
	await create_timer(0.2).timeout
	img = root.get_viewport().get_texture().get_image()
	if img:
		img.save_png("res://artifacts/early_wolves_capture.png")
		print("Wrote early_wolves_capture.png")
	print("capture_economy_batch ok income=%.1f" % float(balance.base_income_per_sec))
	quit(0)
