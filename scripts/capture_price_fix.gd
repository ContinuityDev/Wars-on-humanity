extends SceneTree
## Units tab new prices + natural AI supply (no injected gold) + buy deduction check.


func _gs() -> Node:
	return root.get_node_or_null("GameState")


func _initialize() -> void:
	call_deferred("_run")


func _shot(path: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(path)
	print("SHOT ", path)


func _run() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute("res://artifacts")
	var gs := _gs()
	if gs == null:
		quit(1)
		return

	# Simulate stale saved loadout with bogus unit_costs — GameState must ignore them.
	var cf := ConfigFile.new()
	cf.set_value("game", "settings_version", 1)
	cf.set_value("game", "difficulty", "medium")
	cf.set_value("loadout", "unit_ids", PackedStringArray([
		"goblin_wolf_rider", "dagger_rogue", "bow_archer", "spearman",
		"swordswoman", "crossbow_archer", "dwarf_axe", "stone_golem",
	]))
	cf.set_value("loadout", "unit_costs", {
		"stone_golem": 210, "spearman": 70, "dagger_rogue": 55, "dwarf_axe": 125,
	})
	cf.save("user://woh_settings.cfg")
	gs.call("_load_settings")
	gs.call("_sanitize_loadout")

	gs.call("set_match_mode", "1v1")
	gs.call("set_difficulty", "medium")
	if change_scene_to_file("res://scenes/battle.tscn") != OK:
		quit(1)
		return
	await process_frame
	await create_timer(0.7).timeout
	var battle := root.get_child(root.get_child_count() - 1)

	# Print roster costs vs button path
	for id in ["goblin_wolf_rider", "dagger_rogue", "spearman", "stone_golem"]:
		print("PRICE ", id, " = ", UnitRoster.deploy_cost(id))

	# Units tab — give just enough gold to enable buttons visually, then select base
	battle.call("spend_team_gold", 0, -50.0) # tiny, not staging economy
	battle.call("_select_base")
	battle.call("_show_units_tab")
	await create_timer(0.35).timeout
	await _shot("res://artifacts/units_tab_new_prices.png")

	# Verify buy deducts NEW golem price (700), not 210
	var tm = battle.get("team_money")
	tm[0] = 700.0
	battle.set("team_money", tm)
	battle.set("money", 700.0)
	var before: float = float(battle.call("team_gold", 0))
	var ok: bool = bool(battle.call("try_buy_unit", 0, "stone_golem", [], 0))
	var after: float = float(battle.call("team_gold", 0))
	print("GOLEM_BUY ok=", ok, " before=", before, " after=", after, " delta=", before - after)
	if not ok or absf((before - after) - 700.0) > 0.1:
		push_error("Golem buy did not deduct 700")
		quit(1)
		return

	# Natural-play supply proof: reset player gold injection side-effects, run AI a few minutes.
	# Fresh battle for clean economy.
	gs.call("set_match_mode", "1v1")
	if change_scene_to_file("res://scenes/battle.tscn") != OK:
		quit(1)
		return
	await process_frame
	await create_timer(0.5).timeout
	battle = root.get_child(root.get_child_count() - 1)
	battle.set("paused", false)
	# Fast-forward ~3.5 minutes with large deltas via repeated _process
	var steps := 210 # 210 * 1.0s = 3.5 min
	for i in steps:
		battle._process(1.0)
		if i % 30 == 0:
			await process_frame
	battle.call("_refresh_hud")
	await process_frame
	var used: int = int(battle.call("team_supply_used", 1))
	var cap: int = int(battle.call("team_supply_cap", 1))
	var eg: float = float(battle.call("team_gold", 1))
	print("NATURAL_AI_SUPPLY ", used, "/", cap, " E-Gold=", eg, " t=", battle.get("match_time"))
	await _shot("res://artifacts/ai_supply_natural.png")

	# Base upgrade UI (no huge gold dump — just enough for the button to enable)
	battle.call("spend_team_gold", 0, -140.0)
	battle.call("_select_base")
	battle.call("_show_units_tab")
	battle.call("_refresh_building_info")
	await create_timer(0.3).timeout
	await _shot("res://artifacts/base_supply_upgrade.png")

	print("CAPTURE_PRICE_FIX DONE")
	quit(0)
