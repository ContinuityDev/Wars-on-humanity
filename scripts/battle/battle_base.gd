class_name BattleBase
extends Combatant
## Keep / castle base. Texture from assets/buildings/base_*.png (swappable).

signal base_destroyed

@export var is_player_base: bool = true
@export var body_width: float = 96.0
@export var body_height: float = 128.0

var _sprite: Sprite2D
var _hp_bar: ProgressBar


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
	var path := "res://assets/buildings/base_player.png" if is_player_base else "res://assets/buildings/base_enemy.png"
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(path):
		_sprite.texture = load(path)
	_sprite.position = Vector2(-body_width * 0.5, -body_height)
	add_child(_sprite)

	# Soft ground shadow
	var shadow := ColorRect.new()
	shadow.size = Vector2(body_width + 16.0, 12.0)
	shadow.position = Vector2(-(body_width + 16.0) * 0.5, -4.0)
	shadow.color = Color(0.05, 0.06, 0.07, 0.4)
	add_child(shadow)
	move_child(shadow, 0)

	_hp_bar = ProgressBar.new()
	_hp_bar.position = Vector2(-48, -body_height - 16)
	_hp_bar.size = Vector2(96, 8)
	_hp_bar.show_percentage = false
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_bar.visible = false
	add_child(_hp_bar)


func _on_hp_changed(current: int, maximum: int) -> void:
	if _hp_bar:
		_hp_bar.max_value = maximum
		_hp_bar.value = current
		_hp_bar.visible = current < maximum and current > 0


func _on_died() -> void:
	if _sprite:
		_sprite.modulate = Color(0.45, 0.45, 0.45, 1.0)
	base_destroyed.emit()
