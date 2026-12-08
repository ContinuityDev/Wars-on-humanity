extends Control
## Title screen: map picker (1v1 / 4FFA), difficulty, loadout, gallery.

@onready var play_btn: Button = $Center/VBox/PlayButton
@onready var play_ffa_btn: Button = $Center/VBox/PlayFfaButton
@onready var loadout_btn: Button = $Center/VBox/LoadoutButton
@onready var gallery_btn: Button = $Center/VBox/GalleryButton
@onready var subtitle: Label = $Center/VBox/Subtitle

var _diff_buttons: Dictionary = {} ## difficulty id -> Button


func _ready() -> void:
	_setup_difficulty_row()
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
		# Fallback if scene not yet updated: create button dynamically.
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


func _setup_difficulty_row() -> void:
	var vbox := $Center/VBox as VBoxContainer
	if vbox == null or subtitle == null:
		return
	if vbox.get_node_or_null("DifficultyRow") != null:
		return

	var row := HBoxContainer.new()
	row.name = "DifficultyRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)

	var lbl := Label.new()
	lbl.text = "Difficulty"
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color(0.78, 0.82, 0.88))
	row.add_child(lbl)

	var group := ButtonGroup.new()
	var choices: Array = [
		[GameState.DIFF_EASY, "Easy"],
		[GameState.DIFF_MEDIUM, "Medium"],
		[GameState.DIFF_HARD, "Hard"],
	]
	for pair in choices:
		var id: String = pair[0]
		var text: String = pair[1]
		var btn := Button.new()
		btn.name = "Diff_%s" % id
		btn.text = text
		btn.toggle_mode = true
		btn.button_group = group
		btn.custom_minimum_size = Vector2(88, 36)
		btn.button_pressed = GameState.difficulty == id
		btn.pressed.connect(_on_diff_pressed.bind(id))
		row.add_child(btn)
		_diff_buttons[id] = btn

	vbox.add_child(row)
	vbox.move_child(row, subtitle.get_index() + 1)


func _on_diff_pressed(id: String) -> void:
	GameState.set_difficulty(id)
	for k in _diff_buttons.keys():
		var b: Button = _diff_buttons[k]
		b.button_pressed = (k == GameState.difficulty)
