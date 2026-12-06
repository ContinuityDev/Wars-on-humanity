class_name BattleBase
extends Combatant
## Lane endpoint: player (left) or enemy (right).

signal base_destroyed

@export var is_player_base: bool = true
@export var body_width: float = 110.0
@export var body_height: float = 160.0

var _body: ColorRect
var _hp_bar: ProgressBar
var _label: Label


func setup(player_side: bool, hp: int, ground_y: float) -> void:
	is_player_base = player_side
	max_hp = hp
	self.hp = hp
	display_name = "Player Base" if player_side else "Enemy Base"
	position.y = ground_y
	_build_visuals()
	hp_changed.connect(_on_hp_changed)
	died.connect(_on_died)
	_on_hp_changed(self.hp, max_hp)


func get_hit_x() -> float:
	## Edge facing the lane (where units clash against the base).
	if is_player_base:
		return global_position.x + body_width * 0.45
	return global_position.x - body_width * 0.45


func _build_visuals() -> void:
	_body = ColorRect.new()
	_body.size = Vector2(body_width, body_height)
	_body.position = Vector2(-body_width * 0.5, -body_height)
	if is_player_base:
		_body.color = Color(0.28, 0.42, 0.62, 1.0)
	else:
		_body.color = Color(0.55, 0.22, 0.24, 1.0)
	add_child(_body)

	var roof := ColorRect.new()
	roof.size = Vector2(body_width + 16.0, 22.0)
	roof.position = Vector2(-(body_width + 16.0) * 0.5, -body_height - 18.0)
	roof.color = Color(0.18, 0.16, 0.14, 1.0) if is_player_base else Color(0.35, 0.1, 0.12, 1.0)
	add_child(roof)

	_hp_bar = ProgressBar.new()
	_hp_bar.position = Vector2(-70, -body_height - 40)
	_hp_bar.size = Vector2(140, 14)
	_hp_bar.show_percentage = false
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	add_child(_hp_bar)

	_label = Label.new()
	_label.position = Vector2(-80, -body_height - 62)
	_label.size = Vector2(160, 20)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 13)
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
	if _body:
		_body.color = _body.color.darkened(0.45)
	base_destroyed.emit()
