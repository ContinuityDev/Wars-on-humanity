extends SceneTree
## Capture mid-fight scale, Upgrades tab, and ~30s enemy economy proof.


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

	var balance = battle.get("balance")
	var map = battle.get("map")
	if balance == null or map == null:
		quit(1)
		return

	if not AbilityRunner.self_test_offense_routing():
		push_error("offense self-test failed")
		quit(11)
		return

	var mid: float = balance.field_mid_y()
	var cam: Camera2D = battle.get_node_or_null("World/Camera2D")
	DirAccess.make_dir_recursive_absolute("res://artifacts")

	battle.set("money", 400.0)
	battle.set("enemy_money", 0.0)
	battle.set("match_time", 0.0)
	battle.call("_clear_selection")
	battle.call("_clear_building_selection")
	battle.call("_sync_chrome_for_selection")
	battle.call("_refresh_hud")

	# Spawn mixed player + enemy units close for a mid-fight (no crash) shot.
	var player_ids: PackedStringArray = PackedStringArray([
		"stone_golem", "dwarf_axe", "bow_archer", "cleric",
	])
	for unit_id in player_ids:
		var ok: bool = battle.call("_spawn_unit", unit_id, 0, [], 1)
		if not ok:
			push_error("player spawn failed %s" % unit_id)
			quit(2)
			return
	var enemy_ids: PackedStringArray = PackedStringArray([
		"hammer_soldier", "hand_cannoneer", "cleaver_brute",
	])
	for unit_id in enemy_ids:
		var ok2: bool = battle.call("_spawn_unit", unit_id, 1, [], 1)
		if not ok2:
			push_error("enemy spawn failed %s" % unit_id)
			quit(2)
			return
	await process_frame

	var meet := Vector2(balance.player_base_x + 380.0, mid)
	if map:
		meet = map.nearest_walkable_world(meet)
	var pi := 0
	var ei := 0
	for n in battle.get_tree().get_nodes_in_group("battle_player"):
		if n is CharacterActor:
			(n as CharacterActor).global_position = map.nearest_walkable_world(
				meet + Vector2(-30.0, float(pi) * 22.0 - 22.0)
			)
			pi += 1
	for n in battle.get_tree().get_nodes_in_group("battle_enemy"):
		if n is CharacterActor:
			(n as CharacterActor).global_position = map.nearest_walkable_world(
				meet + Vector2(30.0, float(ei) * 22.0 - 22.0)
			)
			var brain = null
			for c in (n as CharacterActor).get_children():
				if c.has_method("issue_attack"):
					brain = c
					break
			var foes: Array = battle.get_tree().get_nodes_in_group("battle_player")
			if brain and foes.size() > 0:
				brain.call("issue_attack", foes[0])
			ei += 1

	if cam:
		cam.position = meet
		cam.zoom = Vector2(1.05, 1.05)
	battle.set("paused", false)
	await create_timer(1.6).timeout
	battle.set("paused", true)
	battle.call("_refresh_hud")
	await create_timer(0.15).timeout

	var fight_img: Image = root.get_viewport().get_texture().get_image()
	if fight_img:
		fight_img.save_png("res://artifacts/battle_midfight_scaled.png")
		print("Wrote battle_midfight_scaled.png")

	# Upgrades tab open
	battle.set("money", 500.0)
	battle.call("_select_base")
	battle.call("_show_upgrades_tab")
	await create_timer(0.35).timeout
	if cam:
		cam.position = Vector2(balance.player_base_x + 220.0, mid)
		cam.zoom = Vector2(0.9, 0.9)
	await create_timer(0.15).timeout
	var up_img: Image = root.get_viewport().get_texture().get_image()
	if up_img:
		up_img.save_png("res://artifacts/battle_upgrades_tab.png")
		print("Wrote battle_upgrades_tab.png")

	# ~30s enemy economy: start from 0, tick the same income/spend path, confirm no free rush.
	for n in battle.get_tree().get_nodes_in_group("battle_units"):
		if is_instance_valid(n):
			n.queue_free()
	await process_frame
	battle.set("enemy_money", 0.0)
	battle.set("money", 0.0)
	battle.set("match_time", 0.0)
	battle.set("enemy_spawn_cd", 0.1)
	battle.set("enemy_build_cd", 8.0)
	battle.set("enemy_upgrade_cd", 12.0)
	battle.set("paused", false)
	battle.call("_clear_selection")
	battle.call("_clear_building_selection")
	battle.call("_sync_chrome_for_selection")
	# Fast-forward ~30s of enemy economy (0.5s steps).
	for _i in 60:
		var dt := 0.5
		battle.set("match_time", float(battle.get("match_time")) + dt)
		battle.set(
			"enemy_money",
			float(battle.get("enemy_money")) + (balance.base_income_per_sec + float(battle.call("_owned_income", 1))) * dt
		)
		battle.set(
			"money",
			float(battle.get("money")) + (balance.base_income_per_sec + float(battle.call("_owned_income", 0))) * dt
		)
		battle.call("_tick_enemy", dt)
		battle.call("_refresh_hud")
		await process_frame
	battle.set("paused", true)
	battle.call("_refresh_hud")
	var e_gold: float = float(battle.get("enemy_money"))
	var e_units: int = int(battle.call("_count_team", 1))
	var t: float = float(battle.get("match_time"))
	print("enemy_30s gold=%.1f units=%d time=%.1f" % [e_gold, e_units, t])
	# With +5/s for 30s ≈ 150g before spends; free-budget rush used to dump many units immediately.
	if e_units > 4:
		push_error("enemy rushed too hard with earned gold only (units=%d)" % e_units)
		quit(4)
		return
	if cam:
		cam.position = Vector2(balance.enemy_base_x - 280.0, mid)
		cam.zoom = Vector2(0.85, 0.85)
	await create_timer(0.25).timeout
	var econ_img: Image = root.get_viewport().get_texture().get_image()
	if econ_img:
		econ_img.save_png("res://artifacts/battle_enemy_30s_economy.png")
		print("Wrote battle_enemy_30s_economy.png")

	print("capture_ok scale=%.2f formation=%.1f" % [balance.unit_scale, balance.formation_spacing])
	quit(0)
