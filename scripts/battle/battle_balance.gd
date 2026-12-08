class_name BattleBalance
extends Resource
## Tunable RTS-lane battle numbers. Edit data/battle/battle_balance.tres.

@export_group("Field")
## Horizontal world length (base-to-base stretch). Height stays ~3× viewport.
@export var lane_width: float = 5600.0
## World height ~3× viewport so the camera scrolls freely up/down.
@export var field_top: float = 0.0
@export var field_bottom: float = 2160.0
@export var lane_count: int = 3
@export var player_base_x: float = 140.0
@export var enemy_base_x: float = 5460.0
@export var base_max_hp: int = 1200
## Visual scale for unit actors (~0.21 ≈ 58% of prior 0.36).
@export var unit_scale: float = 0.21
@export var unit_spawn_y_jitter: float = 16.0
@export var cell_size: float = 24.0
## Half-height of each dirt lane in cells (legacy straight lanes; organic uses path radius).
@export var lane_half_cells: int = 3
## Base carve radius (cells) for winding dirt routes.
@export var lane_path_radius: float = 3.2
@export var map_seed: int = 42
@export var formation_spacing: float = 26.0
## Multiplier on unit walk speed (longer map needs a slight nudge).
@export var move_speed_scale: float = 1.22

@export_group("Economy")
## Start broke — flat keep income + mines/captures snowball. No gold cap.
@export var starting_money: int = 0
## Flat keep income (does not scale with base upgrades). Slow early game.
@export var base_income_per_sec: float = 2.0
@export var starting_max_money: int = 0
@export var income_mult_by_level: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 1.0])
@export var max_money_by_level: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
@export var economy_upgrade_costs: PackedInt32Array = PackedInt32Array([120, 220, 360, 520])
@export var bounty_cost_ratio: float = 0.35
@export var bounty_min: int = 6
@export var bounty_max: int = 55

@export_group("Deploy")
@export var deploy_cooldown_mult: float = 1.15
@export var min_deploy_cooldown: float = 1.5
@export var max_deploy_cooldown: float = 8.0
@export var max_player_units_alive: int = 40
@export var max_enemy_units_alive: int = 40
@export var loadout_size: int = 8
@export var rally_offset_x: float = 110.0
## Soft army size: each unit spends supply. Keep (base) levels raise the cap.
@export var base_supply_cap: int = 20
## Index 0 = keep Lv1 (usually 0). Index 1 = bonus when reaching Lv2, etc.
@export var base_supply_bonus_by_level: PackedInt32Array = PackedInt32Array([0, 5, 5, 6])
## Legacy unused — supply now comes from the keep, not Barracks.
@export var barracks_supply_bonus: int = 0

@export_group("Enemy AI")
## Legacy unused — enemy spends `enemy_money` only (same economy as player).
@export var enemy_starting_budget: float = 0.0
@export var enemy_budget_per_sec: float = 0.0
@export var enemy_budget_ramp_per_min: float = 0.0
@export var enemy_spawn_interval_start: float = 5.5
@export var enemy_spawn_interval_min: float = 2.2
@export var enemy_interval_shrink_per_min: float = 0.25
@export var enemy_max_spend_fraction: float = 0.55
@export var enemy_prefer_cheap_until_sec: float = 55.0
## Same open as the player: 0 gold, earn via keep + mines + captures.
@export var enemy_starting_money: float = 0.0
## Chance each upgrade tick to invest in a unit-type upgrade instead of buildings.
@export var enemy_unit_upgrade_chance: float = 0.42

@export_group("Combat / RTS")
@export var special_use_chance: float = 0.45
@export var projectile_speed: float = 300.0
@export var death_despawn_delay: float = 1.1
@export var aggro_range: float = 128.0
@export var move_arrive_dist: float = 8.0
@export var separation_radius: float = 18.0
@export var separation_strength: float = 64.0
@export var range_scale: float = 0.55

@export_group("Camera")
## Low enough to frame the full 5600×2160 world in a 1280×720 viewport.
@export var cam_min_zoom: float = 0.22
@export var cam_max_zoom: float = 1.35
@export var cam_edge_scroll_px: float = 28.0
@export var cam_edge_speed: float = 780.0
@export var cam_key_speed: float = 860.0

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


func income_for_level(_level: int) -> float:
	## Keep income is flat; level no longer multiplies gold/s.
	return base_income_per_sec


func max_money_for_level(_level: int) -> int:
	## 0 = uncapped.
	return 0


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


## Supply cap for a keep at the given level (Lv1 starts at base_supply_cap).
func supply_cap_for_base_level(level: int) -> int:
	var cap := base_supply_cap
	var lim := mini(maxi(1, level), base_supply_bonus_by_level.size())
	for i in lim:
		cap += int(base_supply_bonus_by_level[i])
	return cap


## Extra supply gained by upgrading from `from_level` → `from_level + 1`.
func supply_gain_on_base_upgrade(from_level: int) -> int:
	var idx := from_level # bonus index for the level being entered
	if idx < 0 or idx >= base_supply_bonus_by_level.size():
		return 0
	return int(base_supply_bonus_by_level[idx])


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
