class_name BattleMap
extends Node2D
## Tall organic battlefield. Walkability grid and baked art share one seed.

var balance: BattleBalance
var cell_size: float = 24.0
var origin: Vector2 = Vector2.ZERO
var size_cells: Vector2i = Vector2i.ZERO
var ffa_mode: bool = false
## Corner base world positions for FFA (team index order).
var base_positions: Array[Vector2] = []

var _blocked: Dictionary = {} ## Vector2i -> true (impassable)
var _water: Dictionary = {} ## decorative blocked water cells
var _crossings: Array[Vector2] = []
var _clearings: Array[Vector2] = []
var _lane_polylines: Array = [] ## Array of PackedVector2Array (world)
## Walkable cells carved as main lanes (2) vs side connectors (1) for bake tint.
var _path_weight: Dictionary = {} ## Vector2i -> int
var _sprite: Sprite2D
var _rng := RandomNumberGenerator.new()
var _seed: int = 42
var _spatial := BattleSpatialHash.new()
var _path_cache: Dictionary = {} ## String -> PackedVector2Array
var _path_cache_budget: int = 256


func setup(p_balance: BattleBalance, p_ffa: bool = false) -> void:
	balance = p_balance
	ffa_mode = p_ffa
	cell_size = balance.cell_size
	_seed = balance.map_seed + (17 if p_ffa else 0)
	_rng.seed = _seed
	origin = Vector2(0.0, balance.field_top)
	var world_w := balance.lane_width
	var world_h := balance.field_bottom - balance.field_top
	size_cells = Vector2i(int(ceil(world_w / cell_size)), int(ceil(world_h / cell_size)))
	_blocked.clear()
	_water.clear()
	_crossings.clear()
	_clearings.clear()
	_lane_polylines.clear()
	_path_weight.clear()
	base_positions.clear()
	_path_cache.clear()
	_spatial.cell_size = maxf(48.0, cell_size * 2.5)
	if _sprite != null:
		_sprite.queue_free()
	if ffa_mode:
		_generate_ffa_map()
	else:
		_generate_organic_map()
	_bake_visuals()


func spatial_query(pos: Vector2, radius: float) -> Array:
	_spatial.ensure_built(get_tree())
	return _spatial.query_radius(pos, radius)


func invalidate_paths() -> void:
	_path_cache.clear()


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
	invalidate_paths()


func find_path(from_world: Vector2, to_world: Vector2) -> PackedVector2Array:
	var a := nearest_walkable(world_to_cell(from_world))
	var b := nearest_walkable(world_to_cell(to_world))
	var out := PackedVector2Array()
	if a == b:
		out.append(to_world if is_world_walkable(to_world) else cell_to_world_center(b))
		return out
	var cache_key := "%d:%d>%d:%d" % [a.x, a.y, b.x, b.y]
	if _path_cache.has(cache_key):
		var cached: PackedVector2Array = _path_cache[cache_key]
		out = cached.duplicate()
		if is_world_walkable(to_world) and out.size() > 0:
			out[out.size() - 1] = to_world
		return out
	var came: Dictionary = {}
	var q: Array[Vector2i] = []
	q.append(a)
	came[a] = a
	var found := false
	var guard := 0
	var limit := size_cells.x * size_cells.y + 2000
	while not q.is_empty() and guard < limit:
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
	if _path_cache.size() >= _path_cache_budget:
		_path_cache.clear()
	_path_cache[cache_key] = out.duplicate()
	if is_world_walkable(to_world) and out.size() > 0:
		out[out.size() - 1] = to_world
	return out


func lane_y(lane_index: int) -> float:
	return balance.lane_y(lane_index)


func lane_spawn_world(team: int, lane_index: int) -> Vector2:
	## Point on the organic route near the team's base.
	if ffa_mode and team >= 0 and team < base_positions.size():
		var base_pos: Vector2 = base_positions[team]
		var center := Vector2(balance.lane_width * 0.5, balance.field_mid_y())
		var toward := (center - base_pos).normalized()
		var lateral := Vector2(-toward.y, toward.x)
		var jitter := lateral * (float(lane_index) - 1.0) * 36.0
		return nearest_walkable_world(base_pos + toward * 90.0 + jitter)
	if _lane_polylines.is_empty():
		var y := lane_y(lane_index)
		var x := balance.player_base_x + 80.0 if team == 0 else balance.enemy_base_x - 80.0
		return nearest_walkable_world(Vector2(x, y))
	var idx := clampi(lane_index, 0, _lane_polylines.size() - 1)
	var poly: PackedVector2Array = _lane_polylines[idx]
	if poly.is_empty():
		return nearest_walkable_world(Vector2(balance.field_mid_y(), lane_y(lane_index)))
	var t := 0.04 if team == 0 else 0.96
	var i := clampi(int(t * float(poly.size() - 1)), 0, poly.size() - 1)
	return nearest_walkable_world(poly[i])


func map_center() -> Vector2:
	return Vector2(balance.lane_width * 0.5, balance.field_mid_y())


func _generate_ffa_map() -> void:
	for y in size_cells.y:
		for x in size_cells.x:
			_blocked[Vector2i(x, y)] = true

	var w := balance.lane_width
	var h := balance.field_bottom - balance.field_top
	# Corners: SW player, NW blue, NE green, SE gold.
	base_positions = [
		Vector2(220.0, h - 220.0),
		Vector2(220.0, 220.0),
		Vector2(w - 220.0, 220.0),
		Vector2(w - 220.0, h - 220.0),
	]
	var center := map_center()

	# Neighbor ring roads + spokes to center.
	var ring: Array[Vector2] = base_positions.duplicate()
	ring.append(base_positions[0])
	for i in 4:
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[i + 1]
		var poly := _make_connector(a, b)
		# Slight bow toward center so roads wind.
		for j in poly.size():
			var t := float(j) / float(maxi(1, poly.size() - 1))
			var bow := sin(t * PI) * 90.0
			var mid_dir := (center - (a + b) * 0.5).normalized()
			poly[j] = poly[j] + mid_dir * bow * 0.35
		_lane_polylines.append(poly)
		_carve_polyline(poly, balance.lane_path_radius * 0.95, true, 2)
		_crossings.append((a + b) * 0.5)

	for base_pos in base_positions:
		var spoke := _make_connector(base_pos, center)
		_lane_polylines.append(spoke)
		_carve_polyline(spoke, balance.lane_path_radius * 0.85, true, 2)

	# Contested center clearing + mid-edge captures.
	_carve_disk(world_to_cell(center), 8.0)
	_clearings.append(nearest_walkable_world(center))
	for i in 4:
		var a: Vector2 = base_positions[i]
		var b: Vector2 = base_positions[(i + 1) % 4]
		var mid := (a + b) * 0.5
		mid = mid.lerp(center, 0.22)
		_carve_disk(world_to_cell(mid), 5.5)
		_clearings.append(nearest_walkable_world(mid))
		# Near-base resource pockets
		var pocket := a.lerp(center, 0.28)
		_carve_disk(world_to_cell(pocket), 4.5)
		_clearings.append(nearest_walkable_world(pocket))

	for base_pos in base_positions:
		_carve_disk(world_to_cell(base_pos), 7.5)
		_carve_disk(world_to_cell(base_pos.lerp(center, 0.12)), 4.0)


func clearing_points() -> Array[Vector2]:
	return _clearings.duplicate()


func random_crossing() -> Vector2:
	if _crossings.is_empty():
		return nearest_walkable_world(Vector2(balance.lane_width * 0.5, balance.field_mid_y()))
	return _crossings[_rng.randi() % _crossings.size()]


func nearest_walkable_world(pos: Vector2) -> Vector2:
	return cell_to_world_center(nearest_walkable(world_to_cell(pos)))


func nearest_walkable(c: Vector2i) -> Vector2i:
	c = _clamp_cell(c)
	if is_walkable(c):
		return c
	for r in 14:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := _clamp_cell(c + Vector2i(dx, dy))
				if is_walkable(n):
					return n
	return c


func _clamp_cell(c: Vector2i) -> Vector2i:
	return Vector2i(clampi(c.x, 0, size_cells.x - 1), clampi(c.y, 0, size_cells.y - 1))


func _generate_organic_map() -> void:
	# Everything starts blocked (forest).
	for y in size_cells.y:
		for x in size_cells.x:
			_blocked[Vector2i(x, y)] = true

	var n_lanes := maxi(1, balance.lane_count)
	# Main lanes: wider carve so the five routes read clearly.
	for lane_i in n_lanes:
		var poly := _make_lane_polyline(lane_i, n_lanes)
		_lane_polylines.append(poly)
		_carve_polyline(poly, balance.lane_path_radius, true, 2)

	# Side connectors: sparse + narrow so main lanes stay the visual spine.
	var cross_xs: Array[float] = [0.28, 0.72]
	for xi in cross_xs.size():
		var xt := cross_xs[xi]
		for lane_i in n_lanes - 1:
			var a := _sample_poly(_lane_polylines[lane_i], xt)
			var b := _sample_poly(_lane_polylines[lane_i + 1], xt)
			var connector := _make_connector(a, b)
			_carve_polyline(connector, 0.85, false, 1)
			_crossings.append(cell_to_world_center(world_to_cell((a + b) * 0.5)))

	# Clearings for capture points — ~2–3 per lane across all 5 routes
	var clearing_specs: Array[Dictionary] = [
		{"lane": 0, "t": 0.20, "r": 4.0},
		{"lane": 0, "t": 0.50, "r": 4.0},
		{"lane": 0, "t": 0.78, "r": 3.8},
		{"lane": 1, "t": 0.28, "r": 4.2},
		{"lane": 1, "t": 0.58, "r": 4.5},
		{"lane": 1, "t": 0.82, "r": 4.0},
		{"lane": 2, "t": 0.18, "r": 3.8},
		{"lane": 2, "t": 0.45, "r": 4.2},
		{"lane": 2, "t": 0.72, "r": 4.0},
		{"lane": 3, "t": 0.26, "r": 4.0},
		{"lane": 3, "t": 0.55, "r": 4.2},
		{"lane": 4, "t": 0.22, "r": 3.8},
		{"lane": 4, "t": 0.48, "r": 4.0},
		{"lane": 4, "t": 0.75, "r": 4.0},
	]
	for spec in clearing_specs:
		var li: int = clampi(int(spec.lane), 0, n_lanes - 1)
		var p := _sample_poly(_lane_polylines[li], float(spec.t))
		_carve_disk(world_to_cell(p), float(spec.r))
		_clearings.append(nearest_walkable_world(p))

	# Base plazas
	_carve_disk(world_to_cell(Vector2(balance.player_base_x, balance.field_mid_y())), 7.0)
	_carve_disk(world_to_cell(Vector2(balance.enemy_base_x, balance.field_mid_y())), 7.0)
	for lane_i in n_lanes:
		_carve_disk(world_to_cell(lane_spawn_world(0, lane_i)), 4.0)
		_carve_disk(world_to_cell(lane_spawn_world(1, lane_i)), 4.0)

	# Pond + bridge between lane 0 and 1 on the left-middle
	_place_pond_and_bridge()


func _make_lane_polyline(lane_i: int, n_lanes: int) -> PackedVector2Array:
	var base_y := balance.lane_y(lane_i)
	# Very mild wobble — five parallel highways, not a maze.
	var amp := (balance.field_bottom - balance.field_top) * 0.010
	var poly := PackedVector2Array()
	var steps := maxi(48, int(round(balance.lane_width / 58.0)))
	for s in steps + 1:
		var t := float(s) / float(steps)
		var x := lerpf(40.0, balance.lane_width - 40.0, t)
		var phase := float(lane_i) * 1.7 + float(_seed) * 0.01
		var freq := balance.lane_width / 3200.0
		var wobble := sin(t * TAU * 1.05 * freq + phase) * amp
		wobble += sin(t * TAU * 2.1 * freq + phase * 1.3) * amp * 0.18
		wobble += (_hash01(lane_i * 97 + s * 13 + _seed) - 0.5) * amp * 0.18
		var y := clampf(base_y + wobble, balance.field_top + 80.0, balance.field_bottom - 80.0)
		poly.append(Vector2(x, y))
	return poly


func _make_connector(a: Vector2, b: Vector2) -> PackedVector2Array:
	var mid := (a + b) * 0.5
	var offset := Vector2(-(b.y - a.y), b.x - a.x).normalized() * (_hash01(int(a.x) + _seed) - 0.5) * 80.0
	var poly := PackedVector2Array()
	for s in 12:
		var t := float(s) / 11.0
		var p := a.lerp(b, t)
		# Quadratic bend
		var bent := p.lerp(mid + offset, sin(t * PI) * 0.55)
		poly.append(bent)
	return poly


func _sample_poly(poly: PackedVector2Array, t: float) -> Vector2:
	if poly.is_empty():
		return Vector2(balance.lane_width * 0.5, balance.field_mid_y())
	var tt := clampf(t, 0.0, 1.0)
	var f := tt * float(poly.size() - 1)
	var i := clampi(int(floor(f)), 0, poly.size() - 2)
	return poly[i].lerp(poly[i + 1], f - float(i))


func _carve_polyline(poly: PackedVector2Array, base_radius_cells: float, vary: bool, weight: int = 2) -> void:
	if poly.is_empty():
		return
	var min_r := 2.4 if weight >= 2 else 0.85
	for i in poly.size():
		var t := float(i) / float(maxi(1, poly.size() - 1))
		var r := base_radius_cells
		if vary and weight >= 2:
			# Mild mid-route widen; keep main lanes thick and parallel.
			var pinch := 1.0
			if absf(t - 0.35) < 0.04 or absf(t - 0.68) < 0.04:
				pinch = 0.82
			elif absf(t - 0.5) < 0.08:
				pinch = 1.18
			r = base_radius_cells * pinch
			r += (_hash01(i * 17 + _seed) - 0.5) * 0.35
		_carve_disk(world_to_cell(poly[i]), maxf(min_r, r), weight)
		# Also carve between consecutive points so the path is continuous
		if i > 0:
			var steps := int(poly[i - 1].distance_to(poly[i]) / (cell_size * 0.55)) + 1
			for s in steps:
				var p: Vector2 = poly[i - 1].lerp(poly[i], float(s) / float(steps))
				_carve_disk(world_to_cell(p), maxf(min_r, r * 0.92), weight)


func _carve_disk(center: Vector2i, radius_cells: float, weight: int = 2) -> void:
	var r := int(ceil(radius_cells))
	var r2 := radius_cells * radius_cells
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			# Soft irregular edge via hash
			var d2 := float(dx * dx + dy * dy)
			var jitter := (_hash01(center.x * 31 + center.y * 17 + dx * 3 + dy * 7 + _seed) - 0.5) * 1.2
			if d2 <= (radius_cells + jitter) * (radius_cells + jitter) or d2 <= r2 * 0.55:
				var c := _clamp_cell(center + Vector2i(dx, dy))
				_blocked.erase(c)
				_water.erase(c)
				var prev_w := int(_path_weight.get(c, 0))
				if weight > prev_w:
					_path_weight[c] = weight


func _place_pond_and_bridge() -> void:
	# Pond nestled between lane 0 and 1 around x~35%
	var a := _sample_poly(_lane_polylines[0], 0.40) if _lane_polylines.size() > 0 else Vector2(1000, 400)
	var b := _sample_poly(_lane_polylines[mini(1, _lane_polylines.size() - 1)], 0.42) if _lane_polylines.size() > 1 else a + Vector2(0, 200)
	var pond_c := (a + b) * 0.5 + Vector2(40, 0)
	var pc := world_to_cell(pond_c)
	var pr := 5
	for dy in range(-pr, pr + 1):
		for dx in range(-pr - 1, pr + 2):
			var d2 := float(dx * dx) / 1.6 + float(dy * dy)
			if d2 <= float(pr * pr) * 0.95:
				var c := _clamp_cell(pc + Vector2i(dx, dy))
				if _blocked.has(c) or true:
					# Water is impassable unless bridge
					_blocked[c] = true
					_water[c] = true
	# Bridge: thin strip through the pond (keep subtler than main lanes)
	var bridge := _make_connector(a, b)
	_carve_polyline(bridge, 0.9, false, 1)
	for p in bridge:
		_water.erase(world_to_cell(p))


func _hash01(n: int) -> float:
	var x := n * 374761393 + _seed * 668265263
	x = (x ^ (x >> 13)) * 1274126177
	return float(x & 0xFFFFFF) / float(0xFFFFFF)


func _build_edge_dist() -> PackedInt32Array:
	## Multi-source BFS: distance (cells) from nearest walkable. Fast falloff field.
	var total := size_cells.x * size_cells.y
	var dist := PackedInt32Array()
	dist.resize(total)
	dist.fill(99)
	var q: Array[Vector2i] = []
	for y in size_cells.y:
		for x in size_cells.x:
			var c := Vector2i(x, y)
			if is_walkable(c):
				dist[y * size_cells.x + x] = 0
				q.append(c)
	var head := 0
	while head < q.size():
		var cur: Vector2i = q[head]
		head += 1
		var cd: int = dist[cur.y * size_cells.x + cur.x]
		if cd >= 5:
			continue
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = cur + d
			if n.x < 0 or n.y < 0 or n.x >= size_cells.x or n.y >= size_cells.y:
				continue
			var ni: int = n.y * size_cells.x + n.x
			if dist[ni] > cd + 1:
				dist[ni] = cd + 1
				q.append(n)
	return dist


func _bake_visuals() -> void:
	## Bake 1px/cell then nearest-scale — keeps pathing 1:1 and stays fast.
	var edge := _build_edge_dist()
	var low := Image.create(size_cells.x, size_cells.y, false, Image.FORMAT_RGBA8)
	for y in size_cells.y:
		for x in size_cells.x:
			var c := Vector2i(x, y)
			var n := _hash01(x * 19 + y * 47 + _seed)
			var col: Color
			if _water.has(c) and not is_walkable(c):
				col = Color(0.18, 0.34 + n * 0.08, 0.50 + n * 0.08, 1.0)
			elif is_walkable(c):
				var pw := int(_path_weight.get(c, 2))
				if pw <= 1:
					# Side connectors: darker / cooler dirt so main lanes dominate.
					col = Color(0.34 + n * 0.04, 0.30 + n * 0.03, 0.20, 1.0)
				else:
					# Main lanes: brighter packed earth.
					col = Color(0.54 + n * 0.06, 0.42 + n * 0.04, 0.24, 1.0)
				# Soft edge tint toward grass
				for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
					var nb: Vector2i = c + d
					if nb.x < 0 or nb.y < 0 or nb.x >= size_cells.x or nb.y >= size_cells.y or not is_walkable(nb):
						col = col.lerp(Color(0.30, 0.34, 0.18, 1.0), 0.35)
						break
			else:
				var d: int = edge[y * size_cells.x + x]
				var shade := 0.09 + float((x * 13 + y * 7) % 5) * 0.012
				col = Color(shade, shade + 0.10, shade * 0.65, 1.0)
				var density := 0.12 + float(d) * 0.17
				var roll := _hash01(x * 53 + y * 91 + _seed)
				if roll <= density:
					if ((x * 3 + y * 5 + _seed) % 7) == 0:
						col = Color(0.40, 0.42, 0.44, 1.0) # rock
					elif ((x + y * 2) % 6) == 0:
						col = Color(0.12, 0.30, 0.12, 1.0) # bush
					else:
						col = Color(0.07, 0.26, 0.10, 1.0) if (x + y) % 2 == 0 else Color(0.10, 0.32, 0.12, 1.0)
				elif d <= 2 and roll > 0.7:
					col = Color(0.14, 0.30, 0.12, 1.0) # fringe tuft
			low.set_pixel(x, y, col)

	# Keep 1px/cell and scale the sprite — a full-world pixel bake
	# (e.g. 8400×3300) exceeds WebGL MAX_TEXTURE_SIZE and blanks the field.
	var tex := ImageTexture.create_from_image(low)
	_sprite = Sprite2D.new()
	_sprite.texture = tex
	_sprite.centered = false
	_sprite.position = origin
	_sprite.scale = Vector2(cell_size, cell_size)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
