class_name BattleBalance
extends Resource
## Tunable RTS-lane battle numbers. Edit data/battle/battle_balance.tres.

@export_group("Field")
@export var lane_width: float = 2800.0
## World height ~3× viewport so the camera scrolls freely up/down.
@export var field_top: float = 0.0
@export var field_bottom: float = 2160.0
@export var lane_count: int = 3
@export var player_base_x: float = 140.0
@export var enemy_base_x: float = 2660.0
@export var base_max_hp: int = 1200
@export var unit_scale: float = 0.36
@export var unit_spawn_y_jitter: float = 28.0
@export var cell_size: float = 24.0
## Half-height of each dirt lane in cells (legacy straight lanes; organic uses path radius).
@export var lane_half_cells: int = 3
## Base carve radius (cells) for winding dirt routes.
@export var lane_path_radius: float = 3.2
@export var map_seed: int = 42
@export var formation_spacing: float = 44.0

@export_group("Economy")
@export var starting_money: int = 180
@export var base_income_per_sec: float = 12.0
@export var starting_max_money: int = 400
@export var income_mult_by_level: PackedFloat32Array = PackedFloat32Array([1.0, 1.35, 1.75, 2.2, 2.8])
@export var max_money_by_level: PackedInt32Array = PackedInt32Array([400, 550, 750, 1000, 1400])
@export var economy_upgrade_costs: PackedInt32Array = PackedInt32Array([120, 220, 360, 520])
@export var bounty_cost_ratio: float = 0.35
@export var bounty_min: int = 8
@export var bounty_max: int = 70

@export_group("Deploy")
@export var deploy_cooldown_mult: float = 1.15
@export var min_deploy_cooldown: float = 1.5
@export var max_deploy_cooldown: float = 8.0
@export var max_player_units_alive: int = 24
@export var max_enemy_units_alive: int = 26
@export var loadout_size: int = 8
@export var rally_offset_x: float = 110.0

@export_group("Enemy AI")
@export var enemy_starting_budget: float = 80.0
@export var enemy_budget_per_sec: float = 14.0
@export var enemy_budget_ramp_per_min: float = 8.0
@export var enemy_spawn_interval_start: float = 3.2
@export var enemy_spawn_interval_min: float = 1.1
@export var enemy_interval_shrink_per_min: float = 0.35
@export var enemy_max_spend_fraction: float = 0.65
@export var enemy_prefer_cheap_until_sec: float = 45.0

@export_group("Combat / RTS")
@export var special_use_chance: float = 0.45
@export var projectile_speed: float = 520.0
@export var death_despawn_delay: float = 1.1
@export var aggro_range: float = 220.0
@export var move_arrive_dist: float = 14.0
@export var separation_radius: float = 30.0
@export var separation_strength: float = 110.0
@export var range_scale: float = 0.55

@export_group("Camera")
@export var cam_min_zoom: float = 0.35
@export var cam_max_zoom: float = 1.35
@export var cam_edge_scroll_px: float = 28.0
@export var cam_edge_speed: float = 620.0
@export var cam_key_speed: float = 680.0

@export_group("Team Colors")
## Player UI / captures / minimap (units keep natural art). Matches maroon banners.
@export var team_player_color: Color = Color(0.82, 0.28, 0.34, 1.0)
## Enemy UI / captures / minimap / projectile accent.
@export var team_enemy_color: Color = Color(0.38, 0.58, 0.98, 1.0)
## Multiply tint on enemy unit sprites (readable blue, not a flat fill).
@export var team_enemy_unit_modulate: Color = Color(0.55, 0.72, 1.22, 1.0)
## Multiply tint on enemy buildings / base.
@export var team_enemy_building_modulate: Color = Color(0.62, 0.78, 1.25, 1.0)
## Unit/building selection ring (neutral so it stays clear on both teams).
@export var team_selection_color: Color = Color(0.45, 0.95, 0.55, 0.55)


func income_for_level(level: int) -> float:
	var idx := clampi(level - 1, 0, income_mult_by_level.size() - 1)
	return base_income_per_sec * income_mult_by_level[idx]


func max_money_for_level(level: int) -> int:
	var idx := clampi(level - 1, 0, max_money_by_level.size() - 1)
	return max_money_by_level[idx]


func upgrade_cost_for_level(level: int) -> int:
	var idx := level - 1
	if idx < 0 or idx >= economy_upgrade_costs.size():
		return -1
	return economy_upgrade_costs[idx]


func max_economy_level() -> int:
	return income_mult_by_level.size()


func deploy_cooldown_for(cost: int) -> float:
	var cd := float(cost) / 55.0 * deploy_cooldown_mult
	return clampf(cd, min_deploy_cooldown, max_deploy_cooldown)


func bounty_for(cost: int) -> int:
	return clampi(int(round(float(cost) * bounty_cost_ratio)), bounty_min, bounty_max)


func field_mid_y() -> float:
	return (field_top + field_bottom) * 0.5


func lane_y(lane_index: int) -> float:
	var n := maxi(1, lane_count)
	var t := (float(lane_index) + 0.5) / float(n)
	return lerpf(field_top + 40.0, field_bottom - 40.0, t)


func clamp_field(pos: Vector2) -> Vector2:
	return Vector2(
		clampf(pos.x, player_base_x + 40.0, enemy_base_x - 40.0),
		clampf(pos.y, field_top, field_bottom)
	)
