extends SceneTree
## Capture default (no bottom panel) and base-selected (panel open) views.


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
	var cam: Camera2D = battle.get_node_or_null("World/Camera2D")
	DirAccess.make_dir_recursive_absolute("res://artifacts")

	battle.set("paused", true)
	battle.set("money", 0.0)
	battle.set("match_time", 0.0)
	battle.call("_clear_selection")
	battle.call("_clear_building_selection")
	battle.call("_sync_chrome_for_selection")
	battle.call("_refresh_hud")
	if cam:
		cam.position = Vector2(balance.player_base_x + 280.0, mid)
		cam.zoom = Vector2(0.85, 0.85)
	await create_timer(0.35).timeout
	battle.set("money", 0.0)
	battle.call("_refresh_hud")
	await create_timer(0.15).timeout

	# Default: no bottom Units/Buildings panel
	var default_img: Image = root.get_viewport().get_texture().get_image()
	if default_img:
		default_img.save_png("res://artifacts/battle_panel_hidden.png")
		default_img.save_png("res://artifacts/battle_start_hud.png")
		print("Wrote battle_panel_hidden.png")

	# Select base → panel slides open
	battle.call("_select_base")
	await create_timer(0.35).timeout
	var open_img: Image = root.get_viewport().get_texture().get_image()
	if open_img:
		open_img.save_png("res://artifacts/battle_panel_base_open.png")
		open_img.save_png("res://artifacts/battle_base_upgrade_panel.png")
		print("Wrote battle_panel_base_open.png")

	# Path check still green on long map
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
	print("path_lanes_ok=%d/%d" % [path_ok, balance.lane_count])

	if cam:
		cam.position = Vector2(balance.lane_width * 0.5, mid)
		var z: float = minf(balance.cam_min_zoom, 1280.0 / balance.lane_width * 0.98)
		cam.zoom = Vector2(z, z)
	battle.call("_clear_building_selection")
	battle.call("_sync_chrome_for_selection")
	await create_timer(0.4).timeout
	var overview: Image = root.get_viewport().get_texture().get_image()
	if overview:
		overview.save_png("res://artifacts/battle_map_overview.png")
		overview.save_png("res://artifacts/battle_screenshot.png")
		print("Wrote battle_map_overview.png")

	quit(0 if path_ok == balance.lane_count else 2)
