extends SceneTree
## Load main scene, equip sample gear, fight dummy, save PNG.
## Usage: godot --path . --script res://scripts/capture_demo.gd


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
		# Equip a visible loadout on the dwarf for the screenshot.
		if main.has_method("_select_index"):
			main._select_index(0)
		var items: Array = ItemCatalog.load_all()
		var by_id := {}
		for it in items:
			by_id[it.item_id] = it
		var unit = main._selected_unit() if main.has_method("_selected_unit") else null
		if unit:
			for id in ["iron_cleaver", "oak_plate", "thorn_band"]:
				if by_id.has(id):
					unit.equip_item(by_id[id])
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

	var out_path := "res://artifacts/demo_screenshot.png"
	var abs_path := ProjectSettings.globalize_path(out_path)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var save_err := img.save_png(abs_path)
	if save_err != OK:
		push_error("save_png failed: %s" % save_err)
		quit(1)
		return
	print("Wrote screenshot: ", abs_path)
	quit(0)
