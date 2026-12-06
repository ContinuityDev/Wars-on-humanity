class_name TeamColors
extends RefCounted
## Single source for player/enemy team colors.
## Defaults match maroon banners (player) and a readable medium blue (enemy).
## Override via BattleBalance.team_* exports — applied at battle start.

## Maroon / banner red — HUD, captures, minimap (player units stay natural).
static var player: Color = Color(0.82, 0.28, 0.34, 1.0)
## Medium blue — enemy units, buildings, HUD, captures, minimap.
static var enemy: Color = Color(0.38, 0.58, 0.98, 1.0)
## Multiply tint for enemy sprites (keeps detail; not a flat fill).
static var enemy_unit_modulate: Color = Color(0.55, 0.72, 1.22, 1.0)
static var enemy_building_modulate: Color = Color(0.62, 0.78, 1.25, 1.0)
## Selection rings stay readable (warm lime) so they don't fight team red/blue.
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
	return player if team == 0 else enemy


static func with_alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)


static func soft(team: int, a: float = 0.35) -> Color:
	return with_alpha(for_team(team), a)


static func unit_modulate(team: int) -> Color:
	return Color.WHITE if team == 0 else enemy_unit_modulate


static func building_modulate(team: int) -> Color:
	return Color.WHITE if team == 0 else enemy_building_modulate


static func projectile(team: int, special: bool = false) -> Color:
	if special:
		return with_alpha(for_team(team).lightened(0.25), 1.0)
	if team == 0:
		return Color(0.95, 0.75, 0.35, 1.0)
	return with_alpha(enemy.lightened(0.15), 1.0)
