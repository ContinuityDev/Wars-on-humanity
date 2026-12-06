extends SceneTree
## Capture facing check: player vs enemy buildings side-by-side.


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	if change_scene_to_file("res://scenes/battle.tscn") != OK:
		push_error("Failed to open battle")
		quit(1)
		return
	await process_frame
	await create_timer(0.7).timeout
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

	# Player row: tower, barricade, mine, barracks (castle already at base)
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

	# Bump a couple levels so art is clear
	await create_timer(0.2).timeout
	for n in battle.get_tree().get_nodes_in_group("battle_buildings"):
		if n is BattleBuilding:
			var b: BattleBuilding = n
			while b.level < 2 and b.can_upgrade():
				b.start_upgrade()
				b.upgrade_time_left = 0.01
				await create_timer(0.08).timeout

	var cam: Camera2D = battle.get_node_or_null("World/Camera2D")
	# Two shots: player side facing right, then pull back / or one wide mid shot
	if cam:
		cam.position = Vector2((px + ex) * 0.5, mid)
		cam.zoom = Vector2(0.55, 0.55)
	await create_timer(0.6).timeout

	# Prefer framing both bases if zoomed out enough; else left then note
	if cam:
		cam.position = Vector2(balance.lane_width * 0.5, mid)
		cam.zoom = Vector2(0.42, 0.42)
	await create_timer(0.5).timeout

	DirAccess.make_dir_recursive_absolute("res://artifacts")
	var img: Image = root.get_viewport().get_texture().get_image()
	if img:
		img.save_png("res://artifacts/battle_screenshot.png")
		print("Wrote battle_screenshot.png ", img.get_width(), "x", img.get_height())

	# Closer shot of player buildings facing right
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

	quit(0)
