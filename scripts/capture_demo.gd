extends SceneTree
## Load main, equip sample gear, capture PNG.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var err := change_scene_to_file("res://scenes/main.tscn")
	if err != OK:
		push_error("Failed to load main scene: %s" % err)
		quit(1)
		return
	await process_frame
	await process_frame

	var main := get_root().get_child(get_root().get_child_count() - 1)
	if main:
		if main.has_method("_select_index"):
			main._select_index(0)
		var items: Array = ItemCatalog.load_all()
		var by_id := {}
		for it in items:
			by_id[it.item_id] = it
		var unit = main._selected_unit() if main.has_method("_selected_unit") else null
		if unit:
			for id in ["battle_axe", "steel_chestplate", "skull_charm"]:
				if by_id.has(id):
					unit.equip_item(by_id[id])
		if main.has_method("_set_category"):
			main._set_category(0)
		if main.has_method("_refresh_equip_panel"):
			main._refresh_equip_panel()
		if main.has_method("_all_basic_attack"):
			main._all_basic_attack()
	await process_frame
	await create_timer(0.55).timeout

	var img: Image = get_root().get_viewport().get_texture().get_image()
	if img == null:
		push_error("No viewport image")
		quit(1)
		return
	var abs_path := ProjectSettings.globalize_path("res://artifacts/demo_screenshot.png")
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	img.save_png(abs_path)
	print("Wrote screenshot: ", abs_path)
	quit(0)
