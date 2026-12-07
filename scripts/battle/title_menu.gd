extends Control
## Title screen: map picker (1v1 / 4FFA), loadout, gallery.

@onready var play_btn: Button = $Center/VBox/PlayButton
@onready var play_ffa_btn: Button = $Center/VBox/PlayFfaButton
@onready var loadout_btn: Button = $Center/VBox/LoadoutButton
@onready var gallery_btn: Button = $Center/VBox/GalleryButton
@onready var subtitle: Label = $Center/VBox/Subtitle


func _ready() -> void:
	if play_btn:
		play_btn.text = "Play 1v1 Duel"
		play_btn.pressed.connect(func() -> void:
			GameState.set_match_mode(GameState.MODE_DUEL)
			get_tree().change_scene_to_file("res://scenes/battle.tscn")
		)
	if play_ffa_btn:
		play_ffa_btn.pressed.connect(func() -> void:
			GameState.set_match_mode(GameState.MODE_FFA4)
			get_tree().change_scene_to_file("res://scenes/battle.tscn")
		)
	elif play_btn:
		# Fallback if scene not yet updated: long-press alternate — create button dynamically.
		var ffa := Button.new()
		ffa.name = "PlayFfaButton"
		ffa.custom_minimum_size = Vector2(280, 52)
		ffa.add_theme_font_size_override("font_size", 18)
		ffa.text = "Play 4-Player FFA"
		play_btn.get_parent().add_child(ffa)
		play_btn.get_parent().move_child(ffa, play_btn.get_index() + 1)
		play_ffa_btn = ffa
		play_ffa_btn.pressed.connect(func() -> void:
			GameState.set_match_mode(GameState.MODE_FFA4)
			get_tree().change_scene_to_file("res://scenes/battle.tscn")
		)
	loadout_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/loadout.tscn")
	)
	gallery_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/gallery.tscn")
	)
	var n := GameState.selected_unit_ids.size()
	subtitle.text = "Pick a map · %d-unit loadout ready" % n
