class_name BattleBalance
extends Resource
## Tunable RTS-lane battle numbers. Edit data/battle/battle_balance.tres.

@export_group("Field")
## Horizontal world length (base-to-base stretch). Height stays ~3× viewport.
@export var lane_width: float = 8400.0
## World height fits 5 lanes with jungle belts between; camera scrolls freely.
@export var field_top: float = 0.0
@export var field_bottom: float = 3300.0
@export var lane_count: int = 5
@export var player_base_x: float = 140.0
@export var enemy_base_x: float = 8260.0
@export var base_max_hp: int = 1200
## Visual scale for unit actors (~0.21 ≈ 58% of prior 0.36).
@export var unit_scale: float = 0.21
@export var unit_spawn_y_jitter: float = 16.0
@export var cell_size: float = 24.0
## Half-height of each dirt lane in cells (legacy straight lanes; organic uses path radius).
@export var lane_half_cells: int = 3
## Base carve radius (cells) for main lane dirt routes (connectors use a smaller radius).
@export var lane_path_radius: float = 4.8
@export var map_seed: int = 42
@export var formation_spacing: float = 26.0
## Multiplier on unit walk speed (longer map needs a slight nudge).
@export var move_speed_scale: float = 1.28

@export_group("Economy")
## Start broke — slow open, then mines/captures/keep ramp snowball mid/late.
@export var starting_money: int = 0
## Keep income at match start (ramps via keep_income_at_time).
@export var base_income_per_sec: float = 2.0
## Keep income after keep_income_ramp_sec seconds.
@export var keep_income_late_per_sec: float = 7.0
@export var keep_income_ramp_sec: float = 600.0
@export var starting_max_money: int = 0
@export var income_mult_by_level: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 1.0])
@export var max_money_by_level: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
@export var economy_upgrade_costs: PackedInt32Array = PackedInt32Array([140, 260, 420, 620, 880, 1200, 1600])
@export var bounty_cost_ratio: float = 0.35
@export var bounty_min: int = 6
@export var bounty_max: int = 55
## Subtle catch-up when army value is well behind the strongest rival.
@export var catch_up_threshold: float = 0.65
@export var catch_up_income_mult: float = 1.12
## Leader's capture income is scaled down (anti-snowball).
@export var leader_capture_income_mult: float = 0.72

@export_group("Deploy")
@export var deploy_cooldown_mult: float = 1.15
@export var min_deploy_cooldown: float = 1.5
@export var max_deploy_cooldown: float = 8.0
@export var max_player_units_alive: int = 120
@export var max_enemy_units_alive: int = 120
@export var loadout_size: int = 8
@export var rally_offset_x: float = 110.0
## Soft army size: each unit spends supply. Keep levels + mines/captures/time raise the cap.
@export var base_supply_cap: int = 20
## Index 0 = keep Lv1 (usually 0). Index 1 = bonus when reaching Lv2, etc. (8 keep levels → ~80).
@export var base_supply_bonus_by_level: PackedInt32Array = PackedInt32Array([0, 6, 7, 8, 9, 10, 10, 12])
@export var mine_supply_bonus: int = 3
@export var capture_supply_bonus: int = 2
## After this many seconds, +1 supply every supply_time_interval_sec (capped).
@export var supply_time_start_sec: float = 180.0
@export var supply_time_interval_sec: float = 60.0
@export var supply_time_bonus_cap: int = 12
## Legacy unused — supply now comes from the keep, not Barracks.
@export var barracks_supply_bonus: int = 0

@export_group("Anti-snowball")
@export var home_aura_radius: float = 320.0
@export var home_aura_attack: int = 6
@export var home_aura_defence: int = 8
@export var early_grace_sec: float = 90.0
@export var early_grace_structure_damage_mult: float = 0.45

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
## Low enough to frame the full 8400×3300 world in a 1280×720 viewport.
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
	return base_income_per_sec


## Keep gold/s ramps from base_income_per_sec → keep_income_late_per_sec over the match.
func keep_income_at_time(match_time_sec: float) -> float:
	var t := clampf(match_time_sec / maxf(1.0, keep_income_ramp_sec), 0.0, 1.0)
	# Ease-in so the first ~2–3 minutes stay close to the open, then climb.
	var eased := t * t
	return lerpf(base_income_per_sec, keep_income_late_per_sec, eased)


## Captures pay little early, full value mid/late (slow start, not forever-flat).
func capture_income_mult_at_time(match_time_sec: float) -> float:
	if match_time_sec < 180.0:
		return 0.2
	if match_time_sec < 360.0:
		return lerpf(0.2, 0.9, (match_time_sec - 180.0) / 180.0)
	return lerpf(0.9, 1.7, clampf((match_time_sec - 360.0) / 240.0, 0.0, 1.0))


## Mines also ramp — first mine is a decision, not an instant boom.
func mine_income_mult_at_time(match_time_sec: float) -> float:
	if match_time_sec < 180.0:
		return 0.4
	if match_time_sec < 360.0:
		return lerpf(0.4, 1.05, (match_time_sec - 180.0) / 180.0)
	return lerpf(1.05, 1.55, clampf((match_time_sec - 360.0) / 240.0, 0.0, 1.0))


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
