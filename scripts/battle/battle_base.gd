class_name BattleBase
extends Combatant
## Pixel-ish tower base on the left (player) or right (enemy).

signal base_destroyed

@export var is_player_base: bool = true
@export var body_width: float = 96.0
@export var body_height: float = 128.0

var _root_visual: Node2D
var _hp_bar: ProgressBar
var _label: Label


func setup(player_side: bool, hp: int, mid_y: float) -> void:
	is_player_base = player_side
	max_hp = hp
	self.hp = hp
	display_name = "Player Base" if player_side else "Enemy Base"
	position.y = mid_y
	_build_visuals()
	hp_changed.connect(_on_hp_changed)
	died.connect(_on_died)
	_on_hp_changed(self.hp, max_hp)


func get_hit_x() -> float:
	if is_player_base:
		return global_position.x + body_width * 0.42
	return global_position.x - body_width * 0.42


func contains_point(world_pos: Vector2) -> bool:
	var local := to_local(world_pos)
	return Rect2(-body_width * 0.55, -body_height - 10.0, body_width * 1.1, body_height + 30.0).has_point(local)


func _build_visuals() -> void:
	_root_visual = Node2D.new()
	add_child(_root_visual)

	var ally := is_player_base
	var stone := Color(0.45, 0.48, 0.55) if ally else Color(0.42, 0.28, 0.30)
	var trim := Color(0.22, 0.38, 0.55) if ally else Color(0.55, 0.18, 0.20)
	var roof := Color(0.30, 0.34, 0.40) if ally else Color(0.32, 0.12, 0.14)
	var door := Color(0.18, 0.14, 0.12)

	# Shadow
	var shadow := ColorRect.new()
	shadow.size = Vector2(body_width + 20.0, 14.0)
	shadow.position = Vector2(-(body_width + 20.0) * 0.5, -6.0)
	shadow.color = Color(0.05, 0.06, 0.07, 0.45)
	_root_visual.add_child(shadow)

	# Main keep
	var keep := ColorRect.new()
	keep.size = Vector2(body_width, body_height)
	keep.position = Vector2(-body_width * 0.5, -body_height)
	keep.color = stone
	_root_visual.add_child(keep)

	# Battlements
	for i in 5:
		var merlon := ColorRect.new()
		merlon.size = Vector2(14.0, 16.0)
		merlon.position = Vector2(-body_width * 0.5 + 4.0 + i * 18.0, -body_height - 14.0)
		merlon.color = roof
		_root_visual.add_child(merlon)

	# Banner
	var pole := ColorRect.new()
	pole.size = Vector2(4.0, 46.0)
	pole.position = Vector2(-2.0, -body_height - 56.0)
	pole.color = Color(0.2, 0.18, 0.16)
	_root_visual.add_child(pole)
	var flag := ColorRect.new()
	flag.size = Vector2(28.0, 16.0)
	flag.position = Vector2(2.0, -body_height - 56.0)
	flag.color = trim
	_root_visual.add_child(flag)

	# Door + windows
	var gate := ColorRect.new()
	gate.size = Vector2(28.0, 40.0)
	gate.position = Vector2(-14.0, -40.0)
	gate.color = door
	_root_visual.add_child(gate)
	for wy in [-90.0, -70.0]:
		for wx in [-28.0, 16.0]:
			var win := ColorRect.new()
			win.size = Vector2(12.0, 14.0)
			win.position = Vector2(wx, wy)
			win.color = Color(0.12, 0.14, 0.18) if ally else Color(0.35, 0.12, 0.12)
			_root_visual.add_child(win)

	# Trim stripe
	var band := ColorRect.new()
	band.size = Vector2(body_width, 8.0)
	band.position = Vector2(-body_width * 0.5, -body_height * 0.45)
	band.color = trim
	_root_visual.add_child(band)

	_hp_bar = ProgressBar.new()
	_hp_bar.position = Vector2(-60, -body_height - 78)
	_hp_bar.size = Vector2(120, 12)
	_hp_bar.show_percentage = false
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	add_child(_hp_bar)

	_label = Label.new()
	_label.position = Vector2(-70, -body_height - 98)
	_label.size = Vector2(140, 18)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 12)
	_label.add_theme_color_override("font_color", Color(0.92, 0.93, 0.95))
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.08))
	_label.add_theme_constant_override("outline_size", 3)
	_label.text = display_name
	add_child(_label)


func _on_hp_changed(current: int, maximum: int) -> void:
	if _hp_bar:
		_hp_bar.max_value = maximum
		_hp_bar.value = current
	if _label:
		_label.text = "%s  %d/%d" % [display_name, current, maximum]


func _on_died() -> void:
	if _root_visual:
		_root_visual.modulate = Color(0.45, 0.45, 0.45, 1.0)
	base_destroyed.emit()
