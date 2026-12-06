extends Node2D
## Simple lane projectile for ranged hits.

var target: Node2D
var speed: float = 520.0
var on_hit: Callable
var _alive: bool = true
var _visual: Polygon2D


func setup(from: Vector2, to_target: Node2D, proj_speed: float, color: Color, hit_cb: Callable) -> void:
	global_position = from
	target = to_target
	speed = proj_speed
	on_hit = hit_cb
	_visual = Polygon2D.new()
	_visual.polygon = PackedVector2Array([
		Vector2(-5, -3), Vector2(8, 0), Vector2(-5, 3),
	])
	_visual.color = color
	add_child(_visual)


func _process(delta: float) -> void:
	if not _alive:
		return
	if target == null or not is_instance_valid(target):
		queue_free()
		return
	if target is Combatant and (target as Combatant).is_dead:
		queue_free()
		return
	var dest := target.global_position + Vector2(0, -40)
	var to := dest - global_position
	var dist := to.length()
	var step := speed * delta
	if dist <= step or dist < 6.0:
		_alive = false
		if on_hit.is_valid():
			on_hit.call()
		queue_free()
		return
	global_position += to.normalized() * step
	rotation = to.angle()
