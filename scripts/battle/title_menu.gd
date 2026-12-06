extends Control
## Title screen: play battle, edit loadout, open unit gallery.

@onready var play_btn: Button = $Center/VBox/PlayButton
@onready var loadout_btn: Button = $Center/VBox/LoadoutButton
@onready var gallery_btn: Button = $Center/VBox/GalleryButton
@onready var subtitle: Label = $Center/VBox/Subtitle


func _ready() -> void:
	play_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/battle.tscn")
	)
	loadout_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/loadout.tscn")
	)
	gallery_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/gallery.tscn")
	)
	var n := GameState.selected_unit_ids.size()
	subtitle.text = "RTS lane battler · %d-unit loadout ready" % n
