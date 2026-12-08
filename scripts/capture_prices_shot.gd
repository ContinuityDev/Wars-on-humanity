extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	await process_frame
	var gs = root.get_node_or_null("GameState")
	gs.call("set_match_mode", "1v1")
	gs.call("set_difficulty", "medium")
	change_scene_to_file("res://scenes/battle.tscn")
	await process_frame
	await create_timer(0.7).timeout
	var battle = root.get_child(root.get_child_count() - 1)
	battle.call("spend_team_gold", 0, -800.0)
	battle.call("_select_base")
	battle.call("_show_units_tab")
	await create_timer(0.35).timeout
	var img = root.get_viewport().get_texture().get_image()
	img.save_png("res://artifacts/units_steep_prices.png")
	print("SHOT units_steep_prices")
	quit(0)
