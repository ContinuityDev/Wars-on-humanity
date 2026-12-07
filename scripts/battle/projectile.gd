extends Node2D
## Simple lane projectile for ranged hits (pool-friendly).

var target: Node2D
var speed: float = 520.0
var on_hit: Callable
var _alive: bool = true
var _visual: Polygon2D
var _pool: RefCounted = null


func setup(
	from: Vector2,
	to_target: Node2D,
	proj_speed: float,
	color: Color,
	hit_cb: Callable,
	pool: RefCounted = null
) -> void:
	global_position = from
	target = to_target
	speed = proj_speed
	on_hit = hit_cb
	_pool = pool
	_alive = true
	visible = true
	set_process(true)
	if _visual == null:
		_visual = Polygon2D.new()
		_visual.polygon = PackedVector2Array([
			Vector2(-5, -3), Vector2(8, 0), Vector2(-5, 3),
		])
		add_child(_visual)
	_visual.color = color


func reset_pooled() -> void:
	_alive = false
	target = null
	on_hit = Callable()
	_pool = null


func _release() -> void:
	_alive = false
	if _pool != null and _pool.has_method("release_projectile"):
		_pool.call("release_projectile", self)
	else:
		queue_free()


func _process(delta: float) -> void:
	if not _alive:
		return
	if target == null or not is_instance_valid(target):
		_release()
		return
	if target is Combatant and (target as Combatant).is_dead:
		_release()
		return
	var dest := target.global_position + Vector2(0, -40)
	var to := dest - global_position
	var dist := to.length()
	var step := speed * delta
	if dist <= step or dist < 6.0:
		_alive = false
		if on_hit.is_valid():
			on_hit.call()
		_release()
		return
	global_position += to.normalized() * step
	rotation = to.angle()
