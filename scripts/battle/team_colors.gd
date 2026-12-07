class_name TeamColors
extends RefCounted
## Team palette for 1v1 and 4-player FFA.
## 0 maroon (player), 1 blue, 2 green, 3 yellow/gold.

static var player: Color = Color(0.82, 0.28, 0.34, 1.0)
static var enemy: Color = Color(0.38, 0.58, 0.98, 1.0)
static var team2: Color = Color(0.32, 0.78, 0.42, 1.0)
static var team3: Color = Color(0.92, 0.78, 0.28, 1.0)

static var enemy_unit_modulate: Color = Color(0.55, 0.72, 1.22, 1.0)
static var enemy_building_modulate: Color = Color(0.62, 0.78, 1.25, 1.0)
static var team2_unit_modulate: Color = Color(0.62, 1.15, 0.72, 1.0)
static var team2_building_modulate: Color = Color(0.7, 1.12, 0.78, 1.0)
static var team3_unit_modulate: Color = Color(1.15, 1.05, 0.62, 1.0)
static var team3_building_modulate: Color = Color(1.12, 1.05, 0.7, 1.0)
static var selection: Color = Color(0.45, 0.95, 0.55, 0.55)


static func apply_from_balance(b: BattleBalance) -> void:
	if b == null:
		return
	player = b.team_player_color
	enemy = b.team_enemy_color
	enemy_unit_modulate = b.team_enemy_unit_modulate
	enemy_building_modulate = b.team_enemy_building_modulate
	selection = b.team_selection_color


static func for_team(team: int) -> Color:
	match team:
		0:
			return player
		1:
			return enemy
		2:
			return team2
		3:
			return team3
		_:
			return Color(0.75, 0.75, 0.8, 1.0)


static func with_alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)


static func soft(team: int, a: float = 0.35) -> Color:
	return with_alpha(for_team(team), a)


static func unit_modulate(team: int) -> Color:
	match team:
		0:
			return Color.WHITE
		1:
			return enemy_unit_modulate
		2:
			return team2_unit_modulate
		3:
			return team3_unit_modulate
		_:
			return Color(0.9, 0.9, 0.95, 1.0)


static func building_modulate(team: int) -> Color:
	match team:
		0:
			return Color.WHITE
		1:
			return enemy_building_modulate
		2:
			return team2_building_modulate
		3:
			return team3_building_modulate
		_:
			return Color(0.9, 0.9, 0.95, 1.0)


static func projectile(team: int, special: bool = false) -> Color:
	if special:
		return with_alpha(for_team(team).lightened(0.25), 1.0)
	if team == 0:
		return Color(0.95, 0.75, 0.35, 1.0)
	return with_alpha(for_team(team).lightened(0.15), 1.0)


static func team_label(team: int) -> String:
	match team:
		0:
			return "You"
		1:
			return "Blue"
		2:
			return "Green"
		3:
			return "Gold"
		_:
			return "Team %d" % team
