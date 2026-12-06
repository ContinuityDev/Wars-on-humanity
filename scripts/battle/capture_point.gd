class_name CapturePoint
extends Area2D
## Flag + owner ring + progress arc. Label only while capturing / on hover.

signal owner_changed(point: CapturePoint, new_owner: int)

const OWNER_NONE := -1
const OWNER_PLAYER := 0
const OWNER_ENEMY := 1

@export var capture_radius: float = 48.0
@export var capture_time: float = 4.0
@export var income_per_sec: float = 3.5

var point_id: String = ""
var owner_team: int = OWNER_NONE
var progress: float = 0.0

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

	# Hover area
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
	var players := 0
	var enemies := 0
	for n in get_tree().get_nodes_in_group("battle_units"):
		if not (n is CharacterActor):
			continue
		var u: CharacterActor = n
		if u.is_dead:
			continue
		if global_position.distance_to(u.global_position) > capture_radius:
			continue
		if u.team == 0:
			players += 1
		else:
			enemies += 1

	var contested := players > 0 and enemies > 0
	var rate := 0.0
	if not contested:
		if players > 0:
			rate = 1.0 / capture_time
		elif enemies > 0:
			rate = -1.0 / capture_time
		elif owner_team == OWNER_NONE:
			if progress > 0.0:
				rate = -0.25 / capture_time
			elif progress < 0.0:
				rate = 0.25 / capture_time

	progress = clampf(progress + rate * delta, -1.0, 1.0)
	var prev := owner_team
	if progress >= 1.0:
		owner_team = OWNER_PLAYER
	elif progress <= -1.0:
		owner_team = OWNER_ENEMY
	elif absf(progress) < 0.04 and players == 0 and enemies == 0:
		owner_team = OWNER_NONE
		progress = 0.0
	if owner_team != prev:
		owner_changed.emit(self, owner_team)
	_refresh_visual()


func _refresh_visual() -> void:
	var col := Color(0.82, 0.85, 0.88, 0.22)
	var capturing := absf(progress) > 0.04 and owner_team == OWNER_NONE
	if owner_team == OWNER_PLAYER:
		col = TeamColors.soft(OWNER_PLAYER, 0.38)
	elif owner_team == OWNER_ENEMY:
		col = TeamColors.soft(OWNER_ENEMY, 0.38)
	elif progress > 0.04:
		col = TeamColors.soft(OWNER_PLAYER, 0.28)
	elif progress < -0.04:
		col = TeamColors.soft(OWNER_ENEMY, 0.28)
	_ring.color = col
	_update_arc(absf(progress), col.lightened(0.2))
	if _flag:
		_flag.modulate = Color(1, 1, 1) if owner_team == OWNER_NONE else col.lightened(0.4)
	var show_label := _hovered or capturing
	_label.visible = show_label
	if show_label:
		var name := "Neutral"
		if owner_team == OWNER_PLAYER:
			name = "Allied"
		elif owner_team == OWNER_ENEMY:
			name = "Enemy"
		elif progress > 0.04:
			name = "Capturing"
		elif progress < -0.04:
			name = "Contested"
		_label.text = "%s %d%%" % [name, int(round(absf(progress) * 100.0))]
		_label.add_theme_color_override("font_color", col.lightened(0.4))


func _update_arc(t: float, color: Color) -> void:
	_arc.clear_points()
	if t <= 0.02:
		return
	_arc.default_color = color
	var pts := int(lerpf(4, 36, t))
	for i in pts + 1:
		var a := -PI * 0.5 + TAU * t * float(i) / float(maxi(1, pts))
		_arc.add_point(Vector2(cos(a), sin(a)) * (capture_radius - 2.0))


func _circle_poly(radius: float, pts: int) -> PackedVector2Array:
	var poly := PackedVector2Array()
	for i in pts:
		var a := TAU * float(i) / float(pts)
		poly.append(Vector2(cos(a), sin(a)) * radius)
	return poly
