class_name EffectiveStats
extends RefCounted
## Single place combat reads numbers: base UnitStats + equipped ItemData.

var unit_id: String = ""
var display_name: String = "Unit"
var max_hp: int = 100
var attack: int = 15
## Separate offense vs buildings / bases.
var building_damage: int = 12
var defence: int = 10
var special_defence: int = 10
var range_px: float = 80.0
var speed: float = 120.0
var attack_cooldown: float = 1.0
var special_cooldown_mult: float = 1.0
var cost: int = 100
var is_ranged: bool = false
var tags: PackedStringArray = []
var special: SpecialAbility
var passives: Array[ItemData] = []


func has_tag(tag: String) -> bool:
	return tag in tags


static func compute(base: UnitStats, equipped: Array) -> EffectiveStats:
	var e := EffectiveStats.new()
	if base == null:
		return e
	e.unit_id = base.unit_id
	e.display_name = base.display_name
	e.is_ranged = base.is_ranged
	e.tags = base.tags.duplicate()
	e.special = base.special

	var flat := {
		"max_hp": 0,
		"attack": 0,
		"defence": 0,
		"special_defence": 0,
		"range_px": 0.0,
		"speed": 0.0,
		"attack_cooldown": 0.0,
		"cost": 0,
	}
	var pct := {
		"max_hp": 0.0,
		"attack": 0.0,
		"defence": 0.0,
		"special_defence": 0.0,
		"range_px": 0.0,
		"speed": 0.0,
		"attack_cooldown": 0.0,
		"special_cooldown": 0.0,
		"cost": 0.0,
	}

	for item in equipped:
		if item == null:
			continue
		var it: ItemData = item
		if not it.is_equippable():
			continue
		flat.max_hp += it.flat_max_hp
		flat.attack += it.flat_attack
		flat.defence += it.flat_defence
		flat.special_defence += it.flat_special_defence
		flat.range_px += it.flat_range_px
		flat.speed += it.flat_speed
		flat.attack_cooldown += it.flat_attack_cooldown
		flat.cost += it.flat_cost
		pct.max_hp += it.pct_max_hp
		pct.attack += it.pct_attack
		pct.defence += it.pct_defence
		pct.special_defence += it.pct_special_defence
		pct.range_px += it.pct_range_px
		pct.speed += it.pct_speed
		pct.attack_cooldown += it.pct_attack_cooldown
		pct.special_cooldown += it.pct_special_cooldown
		pct.cost += it.pct_cost
		if it.passive_id != "":
			e.passives.append(it)

	e.max_hp = _i(base.max_hp, flat.max_hp, pct.max_hp, 1)
	e.attack = _i(base.attack, flat.attack, pct.attack, 1)
	e.building_damage = maxi(1, base.building_damage)
	e.defence = _i(base.defence, flat.defence, pct.defence, 0)
	e.special_defence = _i(base.special_defence, flat.special_defence, pct.special_defence, 0)
	e.range_px = maxf(1.0, (base.range_px + flat.range_px) * (1.0 + pct.range_px))
	e.speed = maxf(1.0, (base.speed + flat.speed) * (1.0 + pct.speed))
	# Faster attacks = lower cooldown; percent here shortens the interval.
	e.attack_cooldown = maxf(
		0.2,
		(base.attack_cooldown + flat.attack_cooldown) * (1.0 - pct.attack_cooldown)
	)
	e.special_cooldown_mult = maxf(0.35, 1.0 - pct.special_cooldown)
	e.cost = maxi(1, int(round((float(base.cost + flat.cost)) * (1.0 + pct.cost))))
	return e


static func _i(base: int, flat: int, pct: float, minimum: int) -> int:
	return maxi(minimum, int(round(float(base + flat) * (1.0 + pct))))
