class_name BattleMap
extends Node2D
## 3-lane field with forest belts, crossings, and BFS grid pathing.

var balance: BattleBalance
var cell_size: float = 32.0
var origin: Vector2 = Vector2.ZERO
var size_cells: Vector2i = Vector2i.ZERO

var _blocked: Dictionary = {}  # Vector2i -> true
var _visual_root: Node2D
var _crossings: Array[Vector2] = []


func setup(p_balance: BattleBalance) -> void:
	balance = p_balance
	cell_size = 32.0
	origin = Vector2(0.0, balance.field_top - 16.0)
	var world_w := balance.lane_width
	var world_h := (balance.field_bottom - balance.field_top) + 32.0
	size_cells = Vector2i(int(ceil(world_w / cell_size)), int(ceil(world_h / cell_size)))
	_blocked.clear()
	_crossings.clear()
	if _visual_root != null:
		_visual_root.queue_free()
	_visual_root = Node2D.new()
	_visual_root.name = "MapVisuals"
	add_child(_visual_root)
	_paint_lanes_and_forest()


func world_to_cell(pos: Vector2) -> Vector2i:
	var local := pos - origin
	return Vector2i(int(floor(local.x / cell_size)), int(floor(local.y / cell_size)))


func cell_to_world_center(cell: Vector2i) -> Vector2:
	return origin + Vector2((float(cell.x) + 0.5) * cell_size, (float(cell.y) + 0.5) * cell_size)


func is_walkable(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= size_cells.x or cell.y >= size_cells.y:
		return false
	return not _blocked.has(cell)


func is_world_walkable(pos: Vector2) -> bool:
	return is_walkable(world_to_cell(pos))


func set_blocked_rect(world_pos: Vector2, footprint: Vector2i, blocked: bool) -> void:
	var start := world_to_cell(world_pos)
	for y in footprint.y:
		for x in footprint.x:
			var c := start + Vector2i(x, y)
			if blocked:
				_blocked[c] = true
			else:
				_blocked.erase(c)


func find_path(from_world: Vector2, to_world: Vector2) -> PackedVector2Array:
	var a := nearest_walkable(world_to_cell(from_world))
	var b := nearest_walkable(world_to_cell(to_world))
	if a == b:
		var single := PackedVector2Array()
		single.append(to_world if is_world_walkable(to_world) else cell_to_world_center(b))
		return single
	var came: Dictionary = {}
	var q: Array[Vector2i] = []
	q.append(a)
	came[a] = a
	var found := false
	var guard := 0
	while not q.is_empty() and guard < 8000:
		guard += 1
		var cur: Vector2i = q.pop_front()
		if cur == b:
			found = true
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var n: Vector2i = cur + d
			if not is_walkable(n) or came.has(n):
				continue
			# Prevent cutting corners through blocked diagonals
			if d.x != 0 and d.y != 0:
				if not is_walkable(cur + Vector2i(d.x, 0)) or not is_walkable(cur + Vector2i(0, d.y)):
					continue
			came[n] = cur
			q.append(n)
	var out := PackedVector2Array()
	if not found:
		out.append(cell_to_world_center(a))
		return out
	var walk: Array[Vector2i] = []
	var step: Vector2i = b
	while step != a:
		walk.append(step)
		step = came[step]
	walk.reverse()
	for c in walk:
		out.append(cell_to_world_center(c))
	if is_world_walkable(to_world) and out.size() > 0:
		out[out.size() - 1] = to_world
	return out


func lane_y(lane_index: int) -> float:
	return balance.lane_y(lane_index)


func random_crossing() -> Vector2:
	if _crossings.is_empty():
		return Vector2(balance.lane_width * 0.5, balance.field_mid_y())
	return _crossings[randi() % _crossings.size()]


func nearest_walkable(c: Vector2i) -> Vector2i:
	c = _clamp_cell(c)
	if is_walkable(c):
		return c
	for r in 8:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := _clamp_cell(c + Vector2i(dx, dy))
				if is_walkable(n):
					return n
	return c


func _clamp_cell(c: Vector2i) -> Vector2i:
	return Vector2i(clampi(c.x, 0, size_cells.x - 1), clampi(c.y, 0, size_cells.y - 1))


func _paint_lanes_and_forest() -> void:
	for y in size_cells.y:
		for x in size_cells.x:
			_blocked[Vector2i(x, y)] = true

	var lane_half_cells := 2
	for lane_i in balance.lane_count:
		var wy := balance.lane_y(lane_i)
		var cy := world_to_cell(Vector2(0, wy)).y
		for y in range(cy - lane_half_cells, cy + lane_half_cells + 1):
			for x in size_cells.x:
				_blocked.erase(Vector2i(x, y))
		var band := ColorRect.new()
		band.size = Vector2(balance.lane_width, float(lane_half_cells * 2 + 1) * cell_size)
		band.position = Vector2(0, wy - band.size.y * 0.5)
		band.color = Color(0.30, 0.34, 0.22, 1.0) if lane_i % 2 == 0 else Color(0.27, 0.32, 0.20, 1.0)
		_visual_root.add_child(band)

	var gap_cells := 3
	var x := 8
	while x < size_cells.x - 4:
		for lane_i in balance.lane_count - 1:
			var y0 := world_to_cell(Vector2(0, balance.lane_y(lane_i))).y
			var y1 := world_to_cell(Vector2(0, balance.lane_y(lane_i + 1))).y
			var lo := mini(y0, y1)
			var hi := maxi(y0, y1)
			for yy in range(lo, hi + 1):
				for xx in range(x, x + gap_cells):
					_blocked.erase(Vector2i(xx, yy))
			var mid := cell_to_world_center(Vector2i(x + 1, int((lo + hi) * 0.5)))
			_crossings.append(mid)
			var bridge := ColorRect.new()
			bridge.size = Vector2(float(gap_cells) * cell_size, float(hi - lo + 1) * cell_size)
			bridge.position = cell_to_world_center(Vector2i(x, lo)) - Vector2(cell_size * 0.5, cell_size * 0.5)
			bridge.color = Color(0.33, 0.36, 0.24, 1.0)
			_visual_root.add_child(bridge)
		x += 14

	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for y in size_cells.y:
		for x2 in size_cells.x:
			var c := Vector2i(x2, y)
			if not _blocked.has(c):
				continue
			if rng.randf() > 0.22:
				continue
			var p := cell_to_world_center(c)
			if rng.randf() < 0.65:
				_add_tree(p, rng)
			else:
				_add_rock(p, rng)


func _add_tree(p: Vector2, rng: RandomNumberGenerator) -> void:
	var trunk := ColorRect.new()
	trunk.size = Vector2(6, 10)
	trunk.position = p + Vector2(-3, -2)
	trunk.color = Color(0.28, 0.18, 0.12)
	_visual_root.add_child(trunk)
	var canopy := ColorRect.new()
	var s := rng.randf_range(14, 22)
	canopy.size = Vector2(s, s)
	canopy.position = p + Vector2(-s * 0.5, -s * 0.75)
	canopy.color = Color(0.14, 0.32, 0.16) if rng.randf() < 0.5 else Color(0.12, 0.28, 0.14)
	_visual_root.add_child(canopy)


func _add_rock(p: Vector2, rng: RandomNumberGenerator) -> void:
	var rock := ColorRect.new()
	var w := rng.randf_range(10, 18)
	var h := rng.randf_range(8, 14)
	rock.size = Vector2(w, h)
	rock.position = p + Vector2(-w * 0.5, -h * 0.5)
	rock.color = Color(0.38, 0.40, 0.42)
	_visual_root.add_child(rock)
