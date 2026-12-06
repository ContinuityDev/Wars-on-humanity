extends SceneTree
## Capture mid-battle screenshot: lanes, capture point, buildings, selection.


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	if change_scene_to_file("res://scenes/battle.tscn") != OK:
		push_error("Failed to open battle")
		quit(1)
		return
	await process_frame
	await create_timer(0.6).timeout
	var battle := root.get_child(root.get_child_count() - 1)
	if battle == null:
		quit(1)
		return

	battle.set("money", 1200.0)
	battle.set("enemy_budget", 800.0)
	battle.set("enemy_money", 500.0)
	var loadout: PackedStringArray = battle.get("_loadout")
	for i in mini(6, loadout.size()):
		battle.call("_try_deploy", loadout[i])
		await create_timer(0.1).timeout

	var balance = battle.get("balance")
	var tower = BuildingCatalog.by_id("arrow_tower")
	var mine = BuildingCatalog.by_id("gold_mine")
	var wall = BuildingCatalog.by_id("wall")
	if tower and balance:
		battle.call("_place_building", tower, 0, Vector2(balance.player_base_x + 160.0, balance.lane_y(1)))
	if mine and balance:
		battle.call("_place_building", mine, 0, Vector2(balance.player_base_x + 160.0, balance.lane_y(0)))
	if wall and balance:
		battle.call("_place_building", wall, 0, Vector2(balance.player_base_x + 220.0, balance.lane_y(1)))

	for _i in 7:
		battle.call("_enemy_try_spawn")
		await create_timer(0.08).timeout
	battle.call("_enemy_try_build")

	if battle.has_method("_select_all_player"):
		battle.call("_select_all_player")
	var cps = battle.get("_capture_points")
	var dest := Vector2(1400, 360)
	if cps is Array and cps.size() > 0 and cps[0] != null:
		dest = cps[0].global_position
	elif balance:
		dest = Vector2(balance.lane_width * 0.45, balance.field_mid_y())
	if battle.has_method("_order_attack_move"):
		battle.call("_order_attack_move", dest)

	var cam: Camera2D = battle.get_node_or_null("World/Camera2D")
	if cam:
		cam.position = dest

	await create_timer(5.0).timeout
	var img: Image = root.get_viewport().get_texture().get_image()
	if img:
		DirAccess.make_dir_recursive_absolute("res://artifacts")
		img.save_png("res://artifacts/battle_screenshot.png")
		print("Wrote battle_screenshot.png ", img.get_width(), "x", img.get_height())
	quit(0)
