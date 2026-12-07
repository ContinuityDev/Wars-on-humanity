extends Node2D
## Brief floating combat number / note (pool-friendly).

var _label: Label
var _velocity := Vector2(0, -40)
var _life := 0.9
var _pool: RefCounted = null


func setup(text: String, color: Color = Color(1, 0.85, 0.4), pool: RefCounted = null) -> void:
	_pool = pool
	_life = 0.9
	_velocity = Vector2(0, -40)
	modulate = Color(1, 1, 1, 1)
	visible = true
	set_process(true)
	if _label == null:
		_label = Label.new()
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.08))
		_label.add_theme_constant_override("outline_size", 4)
		_label.add_theme_font_size_override("font_size", 16)
		_label.position = Vector2(-40, -10)
		_label.size = Vector2(80, 24)
		add_child(_label)
	_label.text = text
	_label.add_theme_color_override("font_color", color)


func reset_pooled() -> void:
	_pool = null
	_life = 0.0


func _release() -> void:
	if _pool != null and _pool.has_method("release_float"):
		_pool.call("release_float", self)
	else:
		queue_free()


func _process(delta: float) -> void:
	position += _velocity * delta
	_life -= delta
	modulate.a = clampf(_life / 0.35, 0.0, 1.0)
	if _life <= 0.0:
		_release()
