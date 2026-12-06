extends SceneTree
## Headless-friendly battle screenshot: open battle, spawn units, dump PNG.

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/battle.tscn")
	if err != OK:
		push_error("Failed to open battle scene: %s" % err)
		quit(1)
		return
	await process_frame
	await create_timer(0.5).timeout
	var battle := root.get_child(root.get_child_count() - 1)
	if battle and battle.has_method("_try_deploy"):
		# Give gold and deploy a few units + enemies.
		battle.set("money", 800.0)
		battle.set("enemy_budget", 600.0)
		var loadout: PackedStringArray = battle.get("_loadout")
		var n := mini(5, loadout.size())
		for i in n:
			battle.call("_try_deploy", loadout[i])
			await create_timer(0.12).timeout
		for _i in 5:
			battle.call("_enemy_try_spawn")
			await create_timer(0.08).timeout
	await create_timer(3.5).timeout
	var img: Image = root.get_viewport().get_texture().get_image()
	if img:
		DirAccess.make_dir_recursive_absolute("res://artifacts")
		var path := "res://artifacts/battle_screenshot.png"
		img.save_png(path)
		print("Wrote ", path, " size=", img.get_width(), "x", img.get_height())
	else:
		push_error("No viewport image")
		quit(1)
		return
	quit(0)
