extends SceneTree
## Capture mid-battle shots: wide winding map + close blue-enemy fight.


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

	battle.set("money", 2500.0)
	battle.set("enemy_budget", 900.0)
	battle.set("enemy_money", 900.0)
	var balance = battle.get("balance")
	var map = battle.get("map")
	var cam: Camera2D = battle.get_node_or_null("World/Camera2D")

	# Wide overview of winding lanes / terrain
	if cam and balance:
		cam.position = Vector2(balance.lane_width * 0.45, balance.field_mid_y())
		cam.zoom = Vector2(0.38, 0.38)
	await create_timer(0.4).timeout
	var img_wide: Image = root.get_viewport().get_texture().get_image()
	if img_wide:
		DirAccess.make_dir_recursive_absolute("res://artifacts")
		img_wide.save_png("res://artifacts/battle_map_overview.png")
		print("Wrote battle_map_overview.png ", img_wide.get_width(), "x", img_wide.get_height())

	var loadout: PackedStringArray = battle.get("_loadout")
	for i in mini(6, loadout.size()):
		battle.call("_try_deploy", loadout[i])
		await create_timer(0.08).timeout

	var tower = BuildingCatalog.by_id("arrow_tower")
	var mine = BuildingCatalog.by_id("gold_mine")
	var wall = BuildingCatalog.by_id("wall")
	if tower and balance and map:
		var tp = map.lane_spawn_world(0, 1) + Vector2(80, 0)
		battle.call("_place_building", tower, 0, map.nearest_walkable_world(tp))
	if mine and balance and map:
		var mp = map.lane_spawn_world(0, 0) + Vector2(90, 0)
		battle.call("_place_building", mine, 0, map.nearest_walkable_world(mp))
	if wall and balance and map:
		var wp = map.lane_spawn_world(0, 1) + Vector2(140, 10)
		battle.call("_place_building", wall, 0, map.nearest_walkable_world(wp))

	for _i in 10:
		battle.call("_enemy_try_spawn")
		await create_timer(0.05).timeout
	battle.call("_enemy_try_build")

	var fight := Vector2(balance.lane_width * 0.35, balance.field_mid_y()) if balance else Vector2(900, 1080)
	if map and map.clearing_points().size() > 0:
		fight = map.clearing_points()[0]
	if battle.has_method("_select_all_player"):
		battle.call("_select_all_player")
	if battle.has_method("_order_attack_move"):
		battle.call("_order_attack_move", fight)
	for u in battle.get_tree().get_nodes_in_group("battle_enemy"):
		if u is CharacterActor:
			for c in u.get_children():
				if c.has_method("issue_attack_move"):
					c.call("issue_attack_move", fight + Vector2(randf_range(-50, 50), randf_range(-40, 40)))
					break

	await create_timer(3.5).timeout
	# Frame a cluster that includes blue enemies if present
	var focus := fight
	var enemies = battle.get_tree().get_nodes_in_group("battle_enemy")
	if enemies.size() > 0 and enemies[0] is Node2D:
		focus = (enemies[0] as Node2D).global_position
		for e in enemies:
			if e is Node2D and not (e as CharacterActor).is_dead:
				focus = ((focus + (e as Node2D).global_position) * 0.5)
				break
	if cam:
		cam.position = focus
		cam.zoom = Vector2(1.05, 1.05)
	await create_timer(1.2).timeout
	var img: Image = root.get_viewport().get_texture().get_image()
	if img:
		img.save_png("res://artifacts/battle_screenshot.png")
		print("Wrote battle_screenshot.png ", img.get_width(), "x", img.get_height())
	quit(0)
