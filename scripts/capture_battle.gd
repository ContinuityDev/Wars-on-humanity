extends SceneTree
## Capture mid-battle screenshot: multi-level buildings + upgrade panel.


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

	battle.set("money", 2500.0)
	battle.set("enemy_budget", 800.0)
	battle.set("enemy_money", 800.0)
	var loadout: PackedStringArray = battle.get("_loadout")
	for i in mini(4, loadout.size()):
		battle.call("_try_deploy", loadout[i])
		await create_timer(0.08).timeout

	var balance = battle.get("balance")
	var tower = BuildingCatalog.by_id("arrow_tower")
	var mine = BuildingCatalog.by_id("gold_mine")
	var wall = BuildingCatalog.by_id("wall")
	var barracks = BuildingCatalog.by_id("barracks")
	if tower and balance:
		battle.call("_place_building", tower, 0, Vector2(balance.player_base_x + 160.0, balance.lane_y(1)))
	if mine and balance:
		battle.call("_place_building", mine, 0, Vector2(balance.player_base_x + 170.0, balance.lane_y(0)))
	if wall and balance:
		battle.call("_place_building", wall, 0, Vector2(balance.player_base_x + 230.0, balance.lane_y(1)))
	if barracks and balance:
		battle.call("_place_building", barracks, 0, Vector2(balance.player_base_x + 160.0, balance.lane_y(2)))

	# Upgrade buildings to different levels
	await create_timer(0.2).timeout
	var buildings = battle.get_tree().get_nodes_in_group("battle_player_buildings")
	for n in buildings:
		if not (n is BattleBuilding):
			continue
		var b: BattleBuilding = n
		var target := 2
		if b.data and b.data.kind == BuildingData.Kind.TOWER:
			target = 3
		elif b.data and b.data.kind == BuildingData.Kind.MINE:
			target = 2
		elif b.data and b.data.kind == BuildingData.Kind.WALL:
			target = 4
		while b.level < target and b.can_upgrade():
			var c := b.next_upgrade_cost()
			battle.set("money", float(battle.get("money")) + float(c) + 10.0)
			if b.start_upgrade():
				# Instant-complete for screenshot
				b.upgrade_time_left = 0.01
			await create_timer(0.15).timeout

	# Upgrade base to level 2
	var pbase = battle.get("player_base")
	if pbase and pbase.can_upgrade():
		var bc = pbase.next_upgrade_cost()
		battle.set("money", float(battle.get("money")) + float(bc) + 10.0)
		pbase.start_upgrade()
		pbase.upgrade_time_left = 0.01
		await create_timer(0.2).timeout

	for _i in 5:
		battle.call("_enemy_try_spawn")
		await create_timer(0.06).timeout
	battle.call("_enemy_try_build")
	battle.call("_enemy_try_upgrade")

	# Select a mid-level tower and open upgrade panel
	await create_timer(0.8).timeout
	var pick = null
	for n2 in battle.get_tree().get_nodes_in_group("battle_player_buildings"):
		if n2 is BattleBuilding and (n2 as BattleBuilding).data and (n2 as BattleBuilding).data.kind == BuildingData.Kind.TOWER:
			pick = n2
			break
	if pick == null:
		for n3 in battle.get_tree().get_nodes_in_group("battle_player_buildings"):
			if n3 is BattleBuilding:
				pick = n3
				break
	if pick and battle.has_method("_select_building"):
		battle.call("_select_building", pick)

	var cam: Camera2D = battle.get_node_or_null("World/Camera2D")
	if cam and balance:
		cam.position = Vector2(balance.player_base_x + 280.0, balance.field_mid_y())
		cam.zoom = Vector2(0.9, 0.9)

	await create_timer(1.2).timeout
	var img: Image = root.get_viewport().get_texture().get_image()
	if img:
		DirAccess.make_dir_recursive_absolute("res://artifacts")
		img.save_png("res://artifacts/battle_screenshot.png")
		print("Wrote battle_screenshot.png ", img.get_width(), "x", img.get_height())
	quit(0)
