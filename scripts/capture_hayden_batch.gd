extends SceneTree
## Screenshots for Hayden batch: map picker, Units prices, Items tab, FFA midfight.


func _gs() -> Node:
	return root.get_node_or_null("GameState")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute("res://artifacts")
	var gs := _gs()
	if gs == null:
		push_error("GameState autoload missing")
		quit(1)
		return

	# 1) Title map picker
	gs.call("set_match_mode", "1v1")
	if change_scene_to_file("res://scenes/title.tscn") != OK:
		push_error("Failed to open title")
		quit(1)
		return
	await process_frame
	await create_timer(0.6).timeout
	var title_img: Image = root.get_viewport().get_texture().get_image()
	if title_img:
		title_img.save_png("res://artifacts/map_picker.png")
		print("Wrote map_picker.png")

	# 2) 1v1 battle — Units tab with prices + Items tab
	gs.call("set_match_mode", "1v1")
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
	var cam: Camera2D = battle.get_node_or_null("World/Camera2D")
	if balance == null or map == null:
		quit(1)
		return

	# Seed gold via spend API (negative = credit)
	battle.call("spend_team_gold", 0, -600.0)
	battle.call("_select_base")
	battle.call("_show_units_tab")
	if cam:
		cam.position = Vector2(balance.player_base_x + 220.0, balance.field_mid_y())
		cam.zoom = Vector2(0.95, 0.95)
	await create_timer(0.35).timeout
	var units_img: Image = root.get_viewport().get_texture().get_image()
	if units_img:
		units_img.save_png("res://artifacts/units_tab_prices.png")
		print("Wrote units_tab_prices.png")

	battle.call("_show_items_tab")
	# Level a couple items so current/next bonus text shows.
	battle.call("_buy_match_item", 0, "whetstone", false)
	battle.call("_buy_match_item", 0, "tithe_ledger", false)
	battle.call("_refresh_item_buttons")
	await create_timer(0.35).timeout
	var items_img: Image = root.get_viewport().get_texture().get_image()
	if items_img:
		items_img.save_png("res://artifacts/items_tab.png")
		print("Wrote items_tab.png")

	# 3) FFA mid-game with four team colors fighting near center
	gs.call("set_match_mode", "ffa4")
	if change_scene_to_file("res://scenes/battle.tscn") != OK:
		push_error("Failed to open FFA battle")
		quit(1)
		return
	await process_frame
	await create_timer(1.0).timeout
	battle = root.get_child(root.get_child_count() - 1)
	if battle == null or not bool(battle.get("ffa_mode")):
		push_error("FFA mode not active")
		quit(2)
		return
	balance = battle.get("balance")
	map = battle.get("map")
	cam = battle.get_node_or_null("World/Camera2D")
	var center: Vector2 = map.map_center()
	var meet: Vector2 = map.nearest_walkable_world(center)

	var roster: Array = [
		["stone_golem", "bow_archer", "dwarf_axe"],
		["hammer_soldier", "hand_cannoneer", "cleric"],
		["cleaver_brute", "crossbow_archer", "spearman"],
		["crystal_wizard", "horse_lancer", "dagger_rogue"],
	]
	for team in 4:
		var ids: Array = roster[team]
		for unit_id in ids:
			var ok: bool = battle.call("_spawn_unit", str(unit_id), team, [], 1, true)
			if not ok:
				push_error("spawn failed team=%d %s" % [team, unit_id])
				quit(3)
				return
	await process_frame

	var offsets := [
		Vector2(-70, -40), Vector2(-40, 50), Vector2(-90, 10),
		Vector2(70, -35), Vector2(45, 55), Vector2(95, 5),
		Vector2(-25, -90), Vector2(20, -100), Vector2(0, -60),
		Vector2(-15, 95), Vector2(30, 110), Vector2(5, 70),
	]
	var idx := 0
	for team in 4:
		var group := "battle_team_%d" % team
		for n in battle.get_tree().get_nodes_in_group(group):
			if n is CharacterActor and idx < offsets.size():
				(n as CharacterActor).global_position = map.nearest_walkable_world(meet + offsets[idx])
				idx += 1

	# Order each team to attack-move into the scrum so colors clash.
	for team in 4:
		var units: Array = []
		for n in battle.get_tree().get_nodes_in_group("battle_team_%d" % team):
			if n is CharacterActor and not (n as CharacterActor).is_dead:
				units.append(n)
		battle.call("ai_order_group", units, "attack_move", meet)

	if cam:
		cam.position = meet
		cam.zoom = Vector2(0.85, 0.85)
	battle.set("paused", false)
	await create_timer(2.2).timeout
	battle.set("paused", true)
	battle.call("_refresh_hud")
	await create_timer(0.2).timeout
	var ffa_img: Image = root.get_viewport().get_texture().get_image()
	if ffa_img:
		ffa_img.save_png("res://artifacts/ffa_midfight.png")
		print("Wrote ffa_midfight.png")

	print("capture_hayden_batch ok")
	quit(0)
