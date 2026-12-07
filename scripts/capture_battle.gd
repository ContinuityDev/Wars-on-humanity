extends SceneTree
## Capture formation mid-move and left-click deselect views.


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
	battle.set("money", 9999.0)
	battle.set("match_time", 0.0)
	battle.call("_clear_selection")
	battle.call("_clear_building_selection")
	battle.call("_sync_chrome_for_selection")
	battle.call("_refresh_hud")

	# Spawn a mixed front/backline group near the player keep.
	var spawn_ids: PackedStringArray = PackedStringArray([
		"stone_golem",
		"dwarf_axe",
		"hammer_soldier",
		"bow_archer",
		"hand_cannoneer",
		"cleric",
	])
	for unit_id in spawn_ids:
		var ok: bool = battle.call("_spawn_unit", unit_id, 0, [], 1)
		if not ok:
			push_error("spawn failed: %s" % unit_id)
			quit(2)
			return
	await process_frame

	var players: Array = []
	for n in battle.get_tree().get_nodes_in_group("battle_player"):
		if n is CharacterActor and not (n as CharacterActor).is_dead:
			players.append(n)
	if players.size() < 4:
		push_error("expected mixed group, got %d" % players.size())
		quit(2)
		return

	# Place the group on the mid-lane dirt so pathing stays clean for the proof shot.
	var lane_start: Vector2 = map.lane_spawn_world(0, 1)
	var lane_end: Vector2 = map.lane_spawn_world(1, 1)
	var march_path: PackedVector2Array = map.find_path(lane_start, lane_end)
	var start: Vector2 = lane_start
	var dest: Vector2 = lane_end
	if march_path.size() >= 12:
		start = march_path[2]
		dest = march_path[mini(10, march_path.size() - 1)]
	start = map.nearest_walkable_world(start)
	dest = map.nearest_walkable_world(dest)

	var fi := 0
	var bi := 0
	for u in players:
		var actor: CharacterActor = u
		if actor.stats and actor.stats.resolves_as_backline():
			actor.global_position = map.nearest_walkable_world(start + Vector2(-40.0, float(bi) * 34.0 - 34.0))
			bi += 1
		else:
			actor.global_position = map.nearest_walkable_world(start + Vector2(40.0, float(fi) * 34.0 - 34.0))
			fi += 1
	battle.call("_set_selection", players)

	if cam:
		cam.position = start.lerp(dest, 0.45)
		cam.zoom = Vector2(0.95, 0.95)

	# Snap into formation, then march so mid-move shows clear ranks.
	battle.call("_order_move", map.nearest_walkable_world(start.lerp(dest, 0.18)))
	battle.set("paused", false)
	await create_timer(1.2).timeout
	battle.call("_order_move", dest)
	await create_timer(2.2).timeout
	battle.set("paused", true)
	battle.call("_refresh_hud")
	await create_timer(0.2).timeout

	# Assert frontline is ahead of backline along the move axis.
	var forward := Vector2.RIGHT
	var front_proj := 0.0
	var back_proj := 0.0
	var front_n := 0
	var back_n := 0
	for u in players:
		if not is_instance_valid(u) or (u as CharacterActor).is_dead:
			continue
		var actor: CharacterActor = u
		var along: float = (actor.global_position - start).dot(forward)
		var uid := actor.stats.unit_id if actor.stats else "?"
		var back := actor.stats != null and actor.stats.resolves_as_backline()
		print("unit %s backline=%s x=%.1f along=%.1f" % [uid, back, actor.global_position.x, along])
		if back:
			back_proj += along
			back_n += 1
		else:
			front_proj += along
			front_n += 1
	var front_avg := front_proj / float(maxi(front_n, 1))
	var back_avg := back_proj / float(maxi(back_n, 1))
	print("formation_front_avg=%.1f back_avg=%.1f front_n=%d back_n=%d" % [front_avg, back_avg, front_n, back_n])
	if front_n == 0 or back_n == 0 or front_avg <= back_avg + 12.0:
		push_error("formation ranks not ordered (front should lead)")
		quit(3)
		return

	# Keep selection rings for the formation proof shot.
	battle.call("_set_selection", players)
	await create_timer(0.15).timeout
	var form_img: Image = root.get_viewport().get_texture().get_image()
	if form_img:
		form_img.save_png("res://artifacts/battle_formation_midmove.png")
		print("Wrote battle_formation_midmove.png")

	# Left-click deselect: clear units + panels (also closes base panel).
	battle.call("_select_base")
	await create_timer(0.3).timeout
	if cam:
		cam.position = Vector2(balance.player_base_x + 220.0, mid)
	await create_timer(0.15).timeout
	battle.call("_click_select", Vector2(balance.player_base_x + 520.0, mid + 180.0), false)
	await create_timer(0.25).timeout
	var still_selected: int = (battle.get("_selected") as Array).size()
	var base_selected: bool = bool(battle.get("_base_selected"))
	var panel_open: bool = bool(battle.get("_bottom_panel_open"))
	print("deselect_selected=%d base=%s panel=%s" % [still_selected, base_selected, panel_open])
	if still_selected != 0 or base_selected or panel_open:
		push_error("left-click deselect failed")
		quit(4)
		return

	var deselect_img: Image = root.get_viewport().get_texture().get_image()
	if deselect_img:
		deselect_img.save_png("res://artifacts/battle_deselect_click.png")
		print("Wrote battle_deselect_click.png")

	# Keep prior panel / overview captures healthy.
	battle.call("_clear_selection")
	battle.call("_clear_building_selection")
	battle.call("_sync_chrome_for_selection")
	if cam:
		cam.position = Vector2(balance.player_base_x + 280.0, mid)
		cam.zoom = Vector2(0.85, 0.85)
	await create_timer(0.25).timeout
	var default_img: Image = root.get_viewport().get_texture().get_image()
	if default_img:
		default_img.save_png("res://artifacts/battle_panel_hidden.png")
		default_img.save_png("res://artifacts/battle_start_hud.png")

	battle.call("_select_base")
	await create_timer(0.3).timeout
	var open_img: Image = root.get_viewport().get_texture().get_image()
	if open_img:
		open_img.save_png("res://artifacts/battle_panel_base_open.png")
		open_img.save_png("res://artifacts/battle_base_upgrade_panel.png")

	var path_ok := 0
	for lane_i in balance.lane_count:
		var a: Vector2 = map.lane_spawn_world(0, lane_i)
		var b: Vector2 = map.lane_spawn_world(1, lane_i)
		var path: PackedVector2Array = map.find_path(a, b)
		var span := 0.0
		for j in path.size():
			if j > 0:
				span += path[j - 1].distance_to(path[j])
		var ok_path: bool = path.size() >= 8 and span > balance.lane_width * 0.55
		if ok_path:
			path_ok += 1
	print("path_lanes_ok=%d/%d" % [path_ok, balance.lane_count])

	if cam:
		cam.position = Vector2(balance.lane_width * 0.5, mid)
		var z: float = minf(balance.cam_min_zoom, 1280.0 / balance.lane_width * 0.98)
		cam.zoom = Vector2(z, z)
	battle.call("_clear_building_selection")
	battle.call("_sync_chrome_for_selection")
	await create_timer(0.35).timeout
	var overview: Image = root.get_viewport().get_texture().get_image()
	if overview:
		overview.save_png("res://artifacts/battle_map_overview.png")
		overview.save_png("res://artifacts/battle_screenshot.png")

	quit(0 if path_ok == balance.lane_count else 2)
