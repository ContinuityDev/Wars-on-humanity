extends SceneTree
## Capture longer-map overview, start HUD, base upgrade panel, unit upgrade UI.


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	if change_scene_to_file("res://scenes/battle.tscn") != OK:
		push_error("Failed to open battle")
		quit(1)
		return
	await process_frame
	await create_timer(0.8).timeout
	var battle := root.get_child(root.get_child_count() - 1)
	if battle == null:
		quit(1)
		return

	var balance = battle.get("balance")
	var map = battle.get("map")
	if balance == null or map == null:
		quit(1)
		return

	var mid: float = balance.field_mid_y()
	var px: float = balance.player_base_x + 120.0
	var ex: float = balance.enemy_base_x - 120.0
	var cam: Camera2D = battle.get_node_or_null("World/Camera2D")
	DirAccess.make_dir_recursive_absolute("res://artifacts")

	# Start HUD: 0 gold, no cap, +5/s (pause so income doesn't tick during the shot)
	battle.set("paused", true)
	battle.set("money", 0.0)
	battle.set("match_time", 0.0)
	battle.call("_refresh_hud")
	if cam:
		cam.position = Vector2(balance.player_base_x + 280.0, mid)
		cam.zoom = Vector2(0.85, 0.85)
	await create_timer(0.25).timeout
	battle.set("money", 0.0)
	battle.call("_refresh_hud")
	await create_timer(0.1).timeout
	var start_img: Image = root.get_viewport().get_texture().get_image()
	if start_img:
		start_img.save_png("res://artifacts/battle_start_hud.png")
		print("Wrote battle_start_hud.png gold=", int(battle.get("money")))
	battle.set("paused", false)

	# Path check
	var path_ok := 0
	for lane_i in balance.lane_count:
		var a: Vector2 = map.lane_spawn_world(0, lane_i)
		var b: Vector2 = map.lane_spawn_world(1, lane_i)
		var path: PackedVector2Array = map.find_path(a, b)
		var span := 0.0
		for j in path.size():
			if j > 0:
				span += path[j - 1].distance_to(path[j])
		var ok: bool = path.size() >= 8 and span > balance.lane_width * 0.55
		if ok:
			path_ok += 1
	print("path_lanes_ok=%d/%d world=%dx%d" % [
		path_ok, balance.lane_count, int(balance.lane_width), int(balance.field_bottom - balance.field_top)
	])

	# Full map overview
	if cam:
		cam.position = Vector2(balance.lane_width * 0.5, mid)
		var z: float = minf(balance.cam_min_zoom, 1280.0 / balance.lane_width * 0.98)
		cam.zoom = Vector2(z, z)
	await create_timer(0.5).timeout
	var overview: Image = root.get_viewport().get_texture().get_image()
	if overview:
		overview.save_png("res://artifacts/battle_map_overview.png")
		overview.save_png("res://artifacts/battle_screenshot.png")
		print("Wrote battle_map_overview.png")

	# Place a few buildings then select base for upgrade panel
	battle.set("money", 800.0)
	var tower = BuildingCatalog.by_id("arrow_tower")
	var mine = BuildingCatalog.by_id("gold_mine")
	if tower:
		battle.call("_place_building", tower, 0, map.nearest_walkable_world(Vector2(px, mid - 60.0)))
	if mine:
		battle.call("_place_building", mine, 0, map.nearest_walkable_world(Vector2(px, mid + 60.0)))
	battle.call("_clear_selection")
	battle.call("_select_base")
	if cam:
		cam.position = Vector2(balance.player_base_x + 200.0, mid)
		cam.zoom = Vector2(0.9, 0.9)
	await create_timer(0.4).timeout
	var base_img: Image = root.get_viewport().get_texture().get_image()
	if base_img:
		base_img.save_png("res://artifacts/battle_base_upgrade_panel.png")
		print("Wrote battle_base_upgrade_panel.png")

	# Units tab readable upgrades
	battle.call("_show_units_tab")
	var loadout = battle.get("_loadout")
	if loadout != null and loadout.size() > 0:
		battle.set("money", 500.0)
		battle.call("_buy_unit_upgrade", 0, str(loadout[0]), "hp", false)
		battle.call("_buy_unit_upgrade", 0, str(loadout[0]), "building", false)
		if loadout.size() > 1:
			battle.call("_buy_unit_upgrade", 0, str(loadout[1]), "attack", false)
	battle.call("_refresh_upgrade_buttons")
	battle.call("_refresh_hud")
	await create_timer(0.35).timeout
	var ui_img: Image = root.get_viewport().get_texture().get_image()
	if ui_img:
		ui_img.save_png("res://artifacts/battle_unit_upgrades_ui.png")
		print("Wrote battle_unit_upgrades_ui.png")

	quit(0 if path_ok == balance.lane_count else 2)
