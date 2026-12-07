class_name CapturePoint
extends Area2D
## Flag + owner ring + progress arc. Supports 2+ teams (dominant presence captures).

signal owner_changed(point: CapturePoint, new_owner: int)

const OWNER_NONE := -1

@export var capture_radius: float = 48.0
@export var capture_time: float = 4.0
@export var income_per_sec: float = 3.5

var point_id: String = ""
var owner_team: int = OWNER_NONE
## 0..1 progress toward capturing `contest_team` (or holding current owner).
var progress: float = 0.0
var contest_team: int = OWNER_NONE

var _ring: Polygon2D
var _arc: Line2D
var _flag: Sprite2D
var _label: Label
var _hovered: bool = false
var _pulse: float = 0.0


func setup(id: String, pos: Vector2, radius: float = 48.0, time: float = 4.0, income: float = 3.5) -> void:
	point_id = id
	global_position = pos
	capture_radius = radius
	capture_time = time
	income_per_sec = income
	_build_visuals()
	mouse_entered.connect(func() -> void: _hovered = true; _refresh_visual())
	mouse_exited.connect(func() -> void: _hovered = false; _refresh_visual())


func _build_visuals() -> void:
	_ring = Polygon2D.new()
	_ring.polygon = _circle_poly(capture_radius, 32)
	_ring.color = Color(0.85, 0.88, 0.9, 0.18)
	add_child(_ring)

	_arc = Line2D.new()
	_arc.width = 4.0
	_arc.default_color = Color(0.9, 0.92, 0.95, 0.9)
	_arc.closed = false
	add_child(_arc)

	_flag = Sprite2D.new()
	if ResourceLoader.exists("res://assets/ui/capture_flag.png"):
		_flag.texture = load("res://assets/ui/capture_flag.png")
	_flag.centered = true
	_flag.position = Vector2(0, -10)
	add_child(_flag)

	_label = Label.new()
	_label.position = Vector2(-40, -capture_radius - 18)
	_label.size = Vector2(80, 16)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.08))
	_label.add_theme_constant_override("outline_size", 3)
	_label.visible = false
	add_child(_label)

	var cs := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = capture_radius
	cs.shape = circle
	add_child(cs)
	monitoring = true
	monitorable = false
	input_pickable = true


func _process(delta: float) -> void:
	_pulse += delta
	var counts: Dictionary = {} ## team -> count
	var nearby: Array = []
	var map_n := get_parent().get_node_or_null("BattleMap")
	if map_n != null and map_n.has_method("spatial_query"):
		nearby = map_n.call("spatial_query", global_position, capture_radius)
	else:
		nearby = get_tree().get_nodes_in_group("battle_units")
	var strength: Dictionary = {} ## team -> weighted presence
	var scout_boost: Dictionary = {} ## team -> true if a scout is present
	for n in nearby:
		if not (n is CharacterActor):
			continue
		var u: CharacterActor = n
		if u.is_dead:
			continue
		if global_position.distance_squared_to(u.global_position) > capture_radius * capture_radius:
			continue
		counts[u.team] = int(counts.get(u.team, 0)) + 1
		var w := 1.0
		if u.stats != null and ("scout" in u.stats.tags or u.stats.unit_id == "goblin_wolf_rider"):
			w = 1.85
			scout_boost[u.team] = true
		strength[u.team] = float(strength.get(u.team, 0.0)) + w

	var dominant := OWNER_NONE
	var best_n := 0.0
	var second_n := 0.0
	for team in strength.keys():
		var n: float = float(strength[team])
		if n > best_n:
			second_n = best_n
			best_n = n
			dominant = int(team)
		elif n > second_n:
			second_n = n
	var contested: bool = best_n > 0.0 and second_n > 0.0 and is_equal_approx(best_n, second_n)
	if contested:
		dominant = OWNER_NONE

	var rate := 0.0
	if not contested and dominant != OWNER_NONE:
		if contest_team != dominant:
			# Switching contestant decays prior progress quickly.
			progress = maxf(0.0, progress - delta / maxf(0.5, capture_time * 0.35))
			if progress <= 0.02:
				contest_team = dominant
				progress = 0.0
		else:
			rate = 1.0 / capture_time
			# Wolf riders / scouts grab points faster to kick-start income.
			if bool(scout_boost.get(dominant, false)):
				rate *= 1.55
			rate *= clampf(0.85 + best_n * 0.12, 0.85, 1.8)
	elif owner_team == OWNER_NONE and dominant == OWNER_NONE:
		progress = maxf(0.0, progress - delta * 0.25 / capture_time)
		if progress <= 0.02:
			contest_team = OWNER_NONE
			progress = 0.0
	elif contested:
		rate = 0.0

	progress = clampf(progress + rate * delta, 0.0, 1.0)
	var prev := owner_team
	if progress >= 1.0 and contest_team != OWNER_NONE:
		owner_team = contest_team
	elif best_n == 0 and second_n == 0 and owner_team == OWNER_NONE and progress < 0.04:
		owner_team = OWNER_NONE
		progress = 0.0
		contest_team = OWNER_NONE
	if owner_team != prev:
		owner_changed.emit(self, owner_team)
	_refresh_visual()


func _refresh_visual() -> void:
	var owned := owner_team != OWNER_NONE
	if owned:
		_ring.color = TeamColors.soft(owner_team, 0.28 + 0.04 * sin(_pulse * 3.0))
	elif contest_team != OWNER_NONE:
		_ring.color = TeamColors.soft(contest_team, 0.16)
	else:
		_ring.color = Color(0.85, 0.88, 0.9, 0.18)

	_arc.clear_points()
	var show_prog := progress > 0.02 and (contest_team != OWNER_NONE or owned)
	if show_prog:
		var col := TeamColors.for_team(contest_team if contest_team != OWNER_NONE else owner_team)
		_arc.default_color = TeamColors.with_alpha(col.lightened(0.15), 0.95)
		var segs := 28
		var ang := progress * TAU
		for i in segs + 1:
			var a := -PI * 0.5 + ang * (float(i) / float(segs))
			_arc.add_point(Vector2(cos(a), sin(a)) * (capture_radius - 2.0))

	var capturing := progress > 0.05 and contest_team != OWNER_NONE and contest_team != owner_team
	_label.visible = _hovered or capturing
	if _label.visible:
		if owned:
			_label.text = TeamColors.team_label(owner_team)
			_label.add_theme_color_override("font_color", TeamColors.for_team(owner_team).lightened(0.2))
		elif contest_team != OWNER_NONE:
			_label.text = "Capturing…"
			_label.add_theme_color_override("font_color", TeamColors.for_team(contest_team).lightened(0.15))
		else:
			_label.text = "Neutral"
			_label.add_theme_color_override("font_color", Color(0.85, 0.88, 0.9))


func _circle_poly(radius: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segments:
		var a := TAU * float(i) / float(segments)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return pts
