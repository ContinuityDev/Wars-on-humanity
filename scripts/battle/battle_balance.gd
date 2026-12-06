class_name BattleBalance
extends Resource
## Tunable lane-battle numbers. Edit data/battle/battle_balance.tres.

@export_group("Lane")
@export var lane_width: float = 2800.0
@export var ground_y: float = 450.0
@export var player_base_x: float = 120.0
@export var enemy_base_x: float = 2680.0
@export var base_max_hp: int = 1200
@export var unit_spawn_y_jitter: float = 8.0

@export_group("Economy")
@export var starting_money: int = 180
@export var base_income_per_sec: float = 12.0
@export var starting_max_money: int = 400
## Income multiplier per economy level (index 0 = level 1).
@export var income_mult_by_level: PackedFloat32Array = PackedFloat32Array([1.0, 1.35, 1.75, 2.2, 2.8])
## Max wallet at each economy level.
@export var max_money_by_level: PackedInt32Array = PackedInt32Array([400, 550, 750, 1000, 1400])
## Cost to buy the NEXT level (from current level index).
@export var economy_upgrade_costs: PackedInt32Array = PackedInt32Array([120, 220, 360, 520])
## Bounty = unit.cost * bounty_cost_ratio (rounded).
@export var bounty_cost_ratio: float = 0.35
@export var bounty_min: int = 8
@export var bounty_max: int = 70

@export_group("Deploy")
@export var deploy_cooldown_mult: float = 1.15
@export var min_deploy_cooldown: float = 1.5
@export var max_deploy_cooldown: float = 8.0
@export var max_player_units_alive: int = 20
@export var max_enemy_units_alive: int = 22
@export var loadout_size: int = 8

@export_group("Enemy AI")
@export var enemy_starting_budget: float = 80.0
@export var enemy_budget_per_sec: float = 14.0
@export var enemy_budget_ramp_per_min: float = 8.0
@export var enemy_spawn_interval_start: float = 3.2
@export var enemy_spawn_interval_min: float = 1.1
@export var enemy_interval_shrink_per_min: float = 0.35
@export var enemy_max_spend_fraction: float = 0.65
@export var enemy_prefer_cheap_until_sec: float = 45.0

@export_group("Combat")
@export var special_use_chance: float = 0.45
@export var projectile_speed: float = 520.0
@export var death_despawn_delay: float = 1.1
@export var melee_stack_gap: float = 36.0


func income_for_level(level: int) -> float:
	var idx := clampi(level - 1, 0, income_mult_by_level.size() - 1)
	return base_income_per_sec * income_mult_by_level[idx]


func max_money_for_level(level: int) -> int:
	var idx := clampi(level - 1, 0, max_money_by_level.size() - 1)
	return max_money_by_level[idx]


func upgrade_cost_for_level(level: int) -> int:
	## Cost to go from `level` to `level + 1`. -1 if maxed.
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
