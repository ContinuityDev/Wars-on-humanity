extends SceneTree
## Capture full-map overview + facing spots on the longer battlefield.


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

	battle.set("money", 3000.0)
	battle.set("enemy_money", 3000.0)
	var balance = battle.get("balance")
	var map = battle.get("map")
	if balance == null or map == null:
		quit(1)
		return

	var mid: float = balance.field_mid_y()
	var px: float = balance.player_base_x + 120.0
	var ex: float = balance.enemy_base_x - 120.0

	var tower = BuildingCatalog.by_id("arrow_tower")
	var wall = BuildingCatalog.by_id("wall")
	var mine = BuildingCatalog.by_id("gold_mine")
	var barracks = BuildingCatalog.by_id("barracks")

	var player_spots := [
		Vector2(px, mid - 70.0),
		Vector2(px + 70.0, mid),
		Vector2(px, mid + 70.0),
		Vector2(px + 70.0, mid + 70.0),
	]
	var enemy_spots := [
		Vector2(ex, mid - 70.0),
		Vector2(ex - 70.0, mid),
		Vector2(ex, mid + 70.0),
		Vector2(ex - 70.0, mid + 70.0),
	]
	var kinds := [tower, wall, mine, barracks]
	for i in kinds.size():
		var data = kinds[i]
		if data == null:
			continue
		var pp = map.nearest_walkable_world(player_spots[i])
		var ep = map.nearest_walkable_world(enemy_spots[i])
		battle.call("_place_building", data, 0, pp)
		battle.call("_place_building", data, 1, ep)

	# Pathing check: each lane end-to-end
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
		print("path lane %d points=%d span=%.0f ok=%s" % [lane_i, path.size(), span, ok])
		if ok:
			path_ok += 1
	print("path_lanes_ok=%d/%d world=%dx%d" % [
		path_ok, balance.lane_count, int(balance.lane_width), int(balance.field_bottom - balance.field_top)
	])

	var cam: Camera2D = battle.get_node_or_null("World/Camera2D")
	DirAccess.make_dir_recursive_absolute("res://artifacts")

	# Full-map zoomed-out overview (fit width)
	if cam:
		cam.position = Vector2(balance.lane_width * 0.5, mid)
		var z: float = minf(balance.cam_min_zoom, 1280.0 / balance.lane_width * 0.98)
		cam.zoom = Vector2(z, z)
	await create_timer(0.7).timeout
	var overview: Image = root.get_viewport().get_texture().get_image()
	if overview:
		overview.save_png("res://artifacts/battle_map_overview.png")
		overview.save_png("res://artifacts/battle_screenshot.png")
		print("Wrote battle_map_overview.png ", overview.get_width(), "x", overview.get_height(),
			" zoom=", cam.zoom.x if cam else -1.0)

	# Units tab upgrade UI shot (buy a couple upgrades so levels show)
	battle.call("_show_units_tab")
	var loadout = battle.get("_loadout")
	if loadout != null and loadout.size() > 0:
		battle.set("money", 500.0)
		battle.call("_buy_unit_upgrade", 0, str(loadout[0]), "hp", false)
		battle.call("_buy_unit_upgrade", 0, str(loadout[0]), "attack", false)
		if loadout.size() > 1:
			battle.call("_buy_unit_upgrade", 0, str(loadout[1]), "speed", false)
	battle.call("_refresh_upgrade_buttons")
	battle.call("_refresh_hud")
	await create_timer(0.35).timeout
	var ui_img: Image = root.get_viewport().get_texture().get_image()
	if ui_img:
		ui_img.save_png("res://artifacts/battle_unit_upgrades_ui.png")
		print("Wrote battle_unit_upgrades_ui.png")

	# Facing close-ups (unchanged facing rules from f253b04)
	if cam:
		cam.position = Vector2(px + 40.0, mid)
		cam.zoom = Vector2(0.9, 0.9)
	await create_timer(0.4).timeout
	var img2: Image = root.get_viewport().get_texture().get_image()
	if img2:
		img2.save_png("res://artifacts/battle_facing_player.png")
		print("Wrote battle_facing_player.png")

	if cam:
		cam.position = Vector2(ex - 40.0, mid)
		cam.zoom = Vector2(0.9, 0.9)
	await create_timer(0.4).timeout
	var img3: Image = root.get_viewport().get_texture().get_image()
	if img3:
		img3.save_png("res://artifacts/battle_facing_enemy.png")
		print("Wrote battle_facing_enemy.png")

	quit(0 if path_ok == balance.lane_count else 2)
