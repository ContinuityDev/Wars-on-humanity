class_name CapturePoint
extends Area2D
## Stand uncontested to capture. Grants passive gold and acts as forward rally.

signal owner_changed(point: CapturePoint, new_owner: int)

const OWNER_NONE := -1
const OWNER_PLAYER := 0
const OWNER_ENEMY := 1

@export var capture_radius: float = 54.0
@export var capture_time: float = 4.0
@export var income_per_sec: float = 3.5

var point_id: String = ""
var owner_team: int = OWNER_NONE
## -1..1 progress toward player (positive) or enemy (negative) while contesting.
var progress: float = 0.0

var _ring: Polygon2D
var _fill: Polygon2D
var _label: Label
var _pulse: float = 0.0


func setup(id: String, pos: Vector2, radius: float = 54.0, time: float = 4.0, income: float = 3.5) -> void:
	point_id = id
	global_position = pos
	capture_radius = radius
	capture_time = time
	income_per_sec = income
	_build_visuals()


func _build_visuals() -> void:
	_ring = Polygon2D.new()
	_ring.polygon = _circle_poly(capture_radius, 28)
	_ring.color = Color(0.75, 0.78, 0.82, 0.25)
	add_child(_ring)

	_fill = Polygon2D.new()
	_fill.polygon = _circle_poly(capture_radius * 0.15, 20)
	_fill.color = Color(0.7, 0.72, 0.76, 0.55)
	add_child(_fill)

	var core := ColorRect.new()
	core.size = Vector2(16, 16)
	core.position = Vector2(-8, -8)
	core.color = Color(0.85, 0.88, 0.9, 0.9)
	add_child(core)

	_label = Label.new()
	_label.position = Vector2(-50, -capture_radius - 22)
	_label.size = Vector2(100, 18)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.08))
	_label.add_theme_constant_override("outline_size", 3)
	_label.text = "Neutral"
	add_child(_label)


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
			# Decay toward neutral slowly when empty
			if progress > 0.0:
				rate = -0.25 / capture_time
			elif progress < 0.0:
				rate = 0.25 / capture_time

	progress = clampf(progress + rate * delta, -1.0, 1.0)
	var prev_owner := owner_team
	if progress >= 1.0:
		owner_team = OWNER_PLAYER
	elif progress <= -1.0:
		owner_team = OWNER_ENEMY
	elif absf(progress) < 0.05 and players == 0 and enemies == 0:
		owner_team = OWNER_NONE
		progress = 0.0

	if owner_team != prev_owner:
		owner_changed.emit(self, owner_team)
	_refresh_visual()


func _refresh_visual() -> void:
	var col := Color(0.75, 0.78, 0.82, 0.35)
	var name := "Neutral"
	if owner_team == OWNER_PLAYER:
		col = Color(0.35, 0.65, 1.0, 0.45)
		name = "Allied"
	elif owner_team == OWNER_ENEMY:
		col = Color(1.0, 0.35, 0.35, 0.45)
		name = "Enemy"
	elif progress > 0.05:
		col = Color(0.45, 0.7, 1.0, 0.35)
		name = "Capturing…"
	elif progress < -0.05:
		col = Color(1.0, 0.5, 0.45, 0.35)
		name = "Losing…"
	_ring.color = col
	var t := absf(progress)
	_fill.polygon = _circle_poly(capture_radius * lerpf(0.12, 0.92, t), 24)
	_fill.color = col.lightened(0.1)
	_fill.color.a = 0.55 + 0.15 * sin(_pulse * 3.0)
	if _label:
		_label.text = "%s  %d%%" % [name, int(round(t * 100.0))]
		_label.add_theme_color_override("font_color", col.lightened(0.35))


func _circle_poly(radius: float, pts: int) -> PackedVector2Array:
	var poly := PackedVector2Array()
	for i in pts:
		var a := TAU * float(i) / float(pts)
		poly.append(Vector2(cos(a), sin(a)) * radius)
	return poly
