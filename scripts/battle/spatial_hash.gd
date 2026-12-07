class_name BattleSpatialHash
extends RefCounted
## Grid buckets for neighbor / aggro queries. Rebuild once per frame.


var cell_size: float = 64.0
var _buckets: Dictionary = {} ## Vector2i -> Array[CharacterActor]
var _frame_built: int = -1


func ensure_built(tree: SceneTree, frame: int = -1) -> void:
	var f := frame if frame >= 0 else Engine.get_process_frames()
	if _frame_built == f:
		return
	_frame_built = f
	rebuild(tree)


func rebuild(tree: SceneTree) -> void:
	_buckets.clear()
	if tree == null:
		return
	for n in tree.get_nodes_in_group("battle_units"):
		if not (n is CharacterActor):
			continue
		var u: CharacterActor = n
		if u.is_dead:
			continue
		var key := _key(u.global_position)
		if not _buckets.has(key):
			_buckets[key] = []
		(_buckets[key] as Array).append(u)


func query_radius(pos: Vector2, radius: float) -> Array:
	var out: Array = []
	if radius <= 0.0:
		return out
	var r2 := radius * radius
	var min_c := _key(pos - Vector2(radius, radius))
	var max_c := _key(pos + Vector2(radius, radius))
	for y in range(min_c.y, max_c.y + 1):
		for x in range(min_c.x, max_c.x + 1):
			var bucket: Variant = _buckets.get(Vector2i(x, y), null)
			if bucket == null:
				continue
			for u in bucket as Array:
				if u == null or not is_instance_valid(u):
					continue
				var actor: CharacterActor = u
				if actor.is_dead:
					continue
				if pos.distance_squared_to(actor.global_position) <= r2:
					out.append(actor)
	return out


func _key(pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos.x / cell_size)), int(floor(pos.y / cell_size)))
