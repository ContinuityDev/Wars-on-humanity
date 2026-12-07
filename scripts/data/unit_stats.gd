class_name UnitStats
extends Resource
## Editable per-unit combat sheet. Create one .tres under data/units/.
##
## Speed is the Miragine-style lane move stat (px/s). Attack cooldown stays
## separate so tanks can walk slowly without forcing a sluggish swing rate.

@export var unit_id: String = ""
@export var display_name: String = "Unit"

@export_group("Vitals")
@export var max_hp: int = 100
## Lane movement speed in pixels per second (Miragine-style Speed).
@export var speed: float = 120.0
## Seconds between basic attacks. Independent of Speed.
@export var attack_cooldown: float = 1.0
## Deploy cost (gold/mana) to spawn this unit.
@export var cost: int = 100
## Population/supply cost (1 cheap → 6 heavy). 0 = derive from gold cost.
@export var supply_cost: int = 0

@export_group("Offense / Defence")
@export var attack: int = 15
## Damage dealt to buildings and bases (separate from Attack vs units).
@export var building_damage: int = 12
@export var defence: int = 10
@export var special_defence: int = 10

@export_group("Range")
@export var is_ranged: bool = false
@export var range_px: float = 80.0
## Free-form tags for combat rules (e.g. "mounted").
@export var tags: PackedStringArray = []
## Formation rank. When false, auto-defaults from ranged/caster/long range.
@export var is_backline: bool = false

@export_group("Special")
@export var special: SpecialAbility

## Long-range melee/support threshold used when `is_backline` is left false.
## Tuned for post-shrink world ranges (~0.58× prior art).
const AUTO_BACKLINE_RANGE_PX := 105.0


## True for formation rear ranks (ranged, casters/healers, cannoneer, long range).
func resolves_as_backline() -> bool:
	if is_backline:
		return true
	if is_ranged:
		return true
	for tag in tags:
		if tag == "caster" or tag == "healer":
			return true
	return range_px >= AUTO_BACKLINE_RANGE_PX


## Supply used when this unit is alive. Scales with gold power tier.
func resolved_supply_cost() -> int:
	if supply_cost > 0:
		return supply_cost
	return supply_for_gold_cost(cost)


static func supply_for_gold_cost(gold_cost: int) -> int:
	if gold_cost <= 40:
		return 1
	if gold_cost <= 80:
		return 2
	if gold_cost <= 125:
		return 3
	if gold_cost <= 160:
		return 4
	if gold_cost <= 195:
		return 5
	return 6


## Suggested deploy cost from base stats (before role tuning).
## cost ≈ round_to_5( HP/15 + ATK*2 + DEF*1.5 + SDEF + Speed/30 + range_term )
## range_term = range_px/40 if ranged else range_px/100
## Then apply role multipliers in data (tank ≈ ×1.2, ranged ≈ ×1.2, glass ≈ ×0.95).
static func suggest_cost(s: UnitStats) -> int:
	if s == null:
		return 100
	var range_term := (s.range_px / 40.0) if s.is_ranged else (s.range_px / 100.0)
	var score := (
		float(s.max_hp) / 15.0
		+ float(s.attack) * 2.0
		+ float(s.defence) * 1.5
		+ float(s.special_defence)
		+ s.speed / 30.0
		+ range_term
	)
	var raw := int(round(score / 5.0) * 5)
	return clampi(raw, 40, 200)
