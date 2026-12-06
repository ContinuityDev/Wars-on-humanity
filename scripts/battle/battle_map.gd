class_name BattleMap
extends Node2D
## Tall 3-lane field. Visuals are baked 1:1 with the walkability grid.

var balance: BattleBalance
var cell_size: float = 28.0
var origin: Vector2 = Vector2.ZERO
var size_cells: Vector2i = Vector2i.ZERO

var _blocked: Dictionary = {}
var _crossings: Array[Vector2] = []
var _sprite: Sprite2D


func setup(p_balance: BattleBalance) -> void:
	balance = p_balance
	cell_size = balance.cell_size
	origin = Vector2(0.0, balance.field_top)
	var world_w := balance.lane_width
	var world_h := balance.field_bottom - balance.field_top
	size_cells = Vector2i(int(ceil(world_w / cell_size)), int(ceil(world_h / cell_size)))
	_blocked.clear()
	_crossings.clear()
	if _sprite != null:
		_sprite.queue_free()
	_carve_lanes_and_crossings()
	_bake_visuals()


func world_to_cell(pos: Vector2) -> Vector2i:
	var local := pos - origin
	return Vector2i(int(floor(local.x / cell_size)), int(floor(local.y / cell_size)))


func cell_to_world_center(cell: Vector2i) -> Vector2:
	return origin + Vector2((float(cell.x) + 0.5) * cell_size, (float(cell.y) + 0.5) * cell_size)


func cell_to_world_topleft(cell: Vector2i) -> Vector2:
	return origin + Vector2(float(cell.x) * cell_size, float(cell.y) * cell_size)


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
	var out := PackedVector2Array()
	if a == b:
		out.append(to_world if is_world_walkable(to_world) else cell_to_world_center(b))
		return out
	var came: Dictionary = {}
	var q: Array[Vector2i] = []
	q.append(a)
	came[a] = a
	var found := false
	var guard := 0
	while not q.is_empty() and guard < 12000:
		guard += 1
		var cur: Vector2i = q.pop_front()
		if cur == b:
			found = true
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var n: Vector2i = cur + d
			if not is_walkable(n) or came.has(n):
				continue
			if d.x != 0 and d.y != 0:
				if not is_walkable(cur + Vector2i(d.x, 0)) or not is_walkable(cur + Vector2i(0, d.y)):
					continue
			came[n] = cur
			q.append(n)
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
	for r in 10:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := _clamp_cell(c + Vector2i(dx, dy))
				if is_walkable(n):
					return n
	return c


func _clamp_cell(c: Vector2i) -> Vector2i:
	return Vector2i(clampi(c.x, 0, size_cells.x - 1), clampi(c.y, 0, size_cells.y - 1))


func _carve_lanes_and_crossings() -> void:
	for y in size_cells.y:
		for x in size_cells.x:
			_blocked[Vector2i(x, y)] = true

	var half := balance.lane_half_cells
	for lane_i in balance.lane_count:
		var wy := balance.lane_y(lane_i)
		var cy := world_to_cell(Vector2(0, wy)).y
		for y in range(cy - half, cy + half + 1):
			for x in size_cells.x:
				_blocked.erase(Vector2i(x, y))

	# Crossings: clear vertical corridors between adjacent lanes
	var gap := 3
	var x := 7
	while x < size_cells.x - 5:
		for lane_i in balance.lane_count - 1:
			var y0 := world_to_cell(Vector2(0, balance.lane_y(lane_i))).y
			var y1 := world_to_cell(Vector2(0, balance.lane_y(lane_i + 1))).y
			var lo := mini(y0, y1) - half
			var hi := maxi(y0, y1) + half
			for yy in range(lo, hi + 1):
				for xx in range(x, x + gap):
					_blocked.erase(Vector2i(xx, yy))
			_crossings.append(cell_to_world_center(Vector2i(x + 1, int((y0 + y1) * 0.5))))
		x += 13


func _bake_visuals() -> void:
	var cs := int(cell_size)
	var img := Image.create(size_cells.x * cs, size_cells.y * cs, false, Image.FORMAT_RGBA8)
	# Soft grass base
	img.fill(Color(0.16, 0.23, 0.13, 1.0))

	for y in size_cells.y:
		for x in size_cells.x:
			var c := Vector2i(x, y)
			var px := x * cs
			var py := y * cs
			if is_walkable(c):
				_paint_dirt(img, px, py, cs, c)
			else:
				_paint_forest(img, px, py, cs, c)

	var tex := ImageTexture.create_from_image(img)
	_sprite = Sprite2D.new()
	_sprite.texture = tex
	_sprite.centered = false
	_sprite.position = origin
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)


func _paint_dirt(img: Image, px: int, py: int, cs: int, cell: Vector2i) -> void:
	var n := ((cell.x * 17 + cell.y * 31) % 7) / 7.0
	var base := Color(0.46, 0.36, 0.23, 1.0).lightened(n * 0.10 - 0.04)
	_fill_rect(img, px, py, cs, cs, base)
	# Texture speckles
	if ((cell.x + cell.y) % 3) == 0:
		_fill_rect(img, px + cs / 3, py + cs / 2, 3, 2, Color(0.55, 0.43, 0.28, 1.0))
	if ((cell.x * 5 + cell.y) % 5) == 0:
		_fill_rect(img, px + cs / 2, py + cs / 4, 2, 2, Color(0.38, 0.28, 0.18, 1.0))
	# Dark edge toward forest so lanes read clearly
	var edge := Color(0.28, 0.20, 0.12, 1.0)
	if not is_walkable(cell + Vector2i(0, -1)):
		_fill_rect(img, px, py, cs, 3, edge)
	if not is_walkable(cell + Vector2i(0, 1)):
		_fill_rect(img, px, py + cs - 3, cs, 3, edge)
	if not is_walkable(cell + Vector2i(-1, 0)):
		_fill_rect(img, px, py, 3, cs, edge)
	if not is_walkable(cell + Vector2i(1, 0)):
		_fill_rect(img, px + cs - 3, py, 3, cs, edge)


func _paint_forest(img: Image, px: int, py: int, cs: int, cell: Vector2i) -> void:
	var shade := 0.08 + float((cell.x * 13 + cell.y * 7) % 5) * 0.018
	_fill_rect(img, px, py, cs, cs, Color(shade, shade + 0.09, shade * 0.65, 1.0))
	var cx := px + cs / 2
	var cy := py + cs / 2 + 2
	if ((cell.x * 3 + cell.y * 5) % 5) == 0:
		# Rock cluster
		_fill_rect(img, cx - 7, cy - 3, 14, 9, Color(0.40, 0.42, 0.44, 1.0))
		_fill_rect(img, cx - 2, cy - 8, 8, 6, Color(0.48, 0.50, 0.52, 1.0))
	else:
		# Tree: trunk + dual canopy
		_fill_rect(img, cx - 2, cy - 1, 5, 9, Color(0.30, 0.18, 0.10, 1.0))
		var s := 15 + ((cell.x + cell.y) % 3) * 2
		var leaf := Color(0.09, 0.28, 0.12, 1.0) if (cell.x + cell.y) % 2 == 0 else Color(0.07, 0.24, 0.10, 1.0)
		_fill_rect(img, cx - s / 2, cy - s + 2, s, s, leaf)
		_fill_rect(img, cx - s / 4, cy - s - 2, int(s * 0.7), int(s * 0.7), Color(0.13, 0.34, 0.15, 1.0))


func _fill_rect(img: Image, x: int, y: int, w: int, h: int, color: Color) -> void:
	var iw := img.get_width()
	var ih := img.get_height()
	var rx := maxi(0, x)
	var ry := maxi(0, y)
	var rw := mini(iw, x + w) - rx
	var rh := mini(ih, y + h) - ry
	if rw > 0 and rh > 0:
		img.fill_rect(Rect2i(rx, ry, rw, rh), color)
