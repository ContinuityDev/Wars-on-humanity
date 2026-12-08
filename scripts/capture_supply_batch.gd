extends SceneTree
## Capture supply HUD, units tab supply costs, and focused-attack marker.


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

	# Units tab with supply costs (1v1)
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
	battle.call("spend_team_gold", 0, -400.0)
	battle.call("_select_base")
	battle.call("_show_units_tab")
	if cam:
		cam.position = Vector2(balance.player_base_x + 220.0, balance.field_mid_y())
		cam.zoom = Vector2(0.95, 0.95)
	await create_timer(0.4).timeout
	var img: Image = root.get_viewport().get_texture().get_image()
	if img:
		img.save_png("res://artifacts/units_tab_supply.png")
		print("Wrote units_tab_supply.png")

	# Focused attack on enemy building with marker
	battle.call("spend_team_gold", 0, -600.0)
	for id in ["dwarf_axe", "hammer_soldier", "spearman"]:
		battle.call("_spawn_unit", id, 0, [], 1, true)
	await process_frame
	# Place/find an enemy tower or use enemy base as focus
	var enemy_base = battle.get("enemy_base")
	var units: Array = []
	for n in battle.get_tree().get_nodes_in_group("battle_player"):
		if n is CharacterActor and not (n as CharacterActor).is_dead:
			units.append(n)
	battle.call("_set_selection", units)
	if enemy_base:
		# Move units near enemy base then focus it
		var near = enemy_base.global_position + Vector2(-120, 0)
		if map:
			near = map.nearest_walkable_world(near)
		for u in units:
			(u as CharacterActor).global_position = near + Vector2(randf_range(-20, 20), randf_range(-30, 30))
		battle.call("_order_attack", enemy_base)
		if cam:
			cam.position = near
			cam.zoom = Vector2(1.05, 1.05)
	await create_timer(0.8).timeout
	img = root.get_viewport().get_texture().get_image()
	if img:
		img.save_png("res://artifacts/focus_attack_marker.png")
		print("Wrote focus_attack_marker.png")

	# FFA mid-game with supply HUD
	gs.call("set_match_mode", "ffa4")
	if change_scene_to_file("res://scenes/battle.tscn") != OK:
		quit(1)
		return
	await process_frame
	await create_timer(1.0).timeout
	battle = root.get_child(root.get_child_count() - 1)
	balance = battle.get("balance")
	map = battle.get("map")
	cam = battle.get_node_or_null("World/Camera2D")
	for t in 4:
		battle.call("spend_team_gold", t, -700.0)
	var roster := [
		["stone_golem", "bow_archer", "dwarf_axe"],
		["hand_cannoneer", "hammer_soldier"],
		["cleaver_brute", "crossbow_archer"],
		["crystal_wizard", "horse_lancer"],
	]
	for t in 4:
		for unit_id in roster[t]:
			battle.call("_spawn_unit", str(unit_id), t, [], t % 3, true)
	await process_frame
	var center: Vector2 = map.map_center()
	for t in 4:
		var group: Array = []
		for n in battle.get_tree().get_nodes_in_group("battle_team_%d" % t):
			if n is CharacterActor and not (n as CharacterActor).is_dead:
				group.append(n)
				(n as CharacterActor).global_position = map.nearest_walkable_world(
					center + Vector2(randf_range(-100, 100), randf_range(-80, 80))
				)
		battle.call("ai_order_group", group, "attack_move", center)
	# Simulate a few minutes of economy so supply HUD looks mid-match
	battle.set("match_time", 185.0)
	battle.call("spend_team_gold", 0, -120.0)
	# Spawn a few more player units to show used supply
	battle.call("_spawn_unit", "swordswoman", 0, [], 0, true)
	battle.call("_spawn_unit", "crossbow_archer", 0, [], 1, true)
	if cam:
		cam.position = center
		cam.zoom = Vector2(0.8, 0.8)
	battle.set("paused", false)
	await create_timer(2.5).timeout
	battle.set("paused", true)
	battle.call("_refresh_hud")
	await create_timer(0.2).timeout
	img = root.get_viewport().get_texture().get_image()
	if img:
		img.save_png("res://artifacts/ffa_supply_hud.png")
		print("Wrote ffa_supply_hud.png")
	print("capture_supply_batch ok")
	quit(0)
