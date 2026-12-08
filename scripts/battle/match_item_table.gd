class_name MatchItemTable
extends Resource
## Team-wide match items bought from the Items tab (leveled, rising cost).

const ITEM_WHETSTONE := "whetstone"
const ITEM_FLETCHING := "fletching"
const ITEM_PLATE := "plate_armor"
const ITEM_BOOTS := "swift_boots"
const ITEM_SIEGE := "siege_kit"
const ITEM_MANA := "mana_crystal"
const ITEM_BANNER := "banner_of_war"
const ITEM_TITHE := "tithe_ledger"

@export var max_level: int = 5
@export var base_cost: int = 55
@export var cost_growth: float = 1.65


static func all_ids() -> PackedStringArray:
	return PackedStringArray([
		ITEM_WHETSTONE, ITEM_FLETCHING, ITEM_PLATE, ITEM_BOOTS,
		ITEM_SIEGE, ITEM_MANA, ITEM_BANNER, ITEM_TITHE,
	])


static func display_name(item_id: String) -> String:
	match item_id:
		ITEM_WHETSTONE:
			return "Whetstone"
		ITEM_FLETCHING:
			return "Fletching"
		ITEM_PLATE:
			return "Plate Armor"
		ITEM_BOOTS:
			return "Swift Boots"
		ITEM_SIEGE:
			return "Siege Kit"
		ITEM_MANA:
			return "Mana Crystal"
		ITEM_BANNER:
			return "Banner of War"
		ITEM_TITHE:
			return "Tithe Ledger"
		_:
			return item_id


static func description(item_id: String) -> String:
	match item_id:
		ITEM_WHETSTONE:
			return "Melee units gain Attack."
		ITEM_FLETCHING:
			return "Ranged units gain Range and Attack Speed."
		ITEM_PLATE:
			return "All units gain Defence and Max HP."
		ITEM_BOOTS:
			return "All units gain Move Speed."
		ITEM_SIEGE:
			return "All units gain Building Damage."
		ITEM_MANA:
			return "Casters refresh specials faster."
		ITEM_BANNER:
			return "Units near your keep deal bonus damage."
		ITEM_TITHE:
			return "Extra gold income per second."
		_:
			return ""


func cost_to_upgrade(current_level: int) -> int:
	if current_level < 0 or current_level >= max_level:
		return -1
	return int(round(float(base_cost) * pow(cost_growth, float(current_level)) / 5.0) * 5)


func bonus_text(item_id: String, level: int) -> String:
	if level <= 0:
		return "none"
	match item_id:
		ITEM_WHETSTONE:
			return "+%d ATK (melee)" % (2 * level)
		ITEM_FLETCHING:
			return "+%d RNG · −%.0f%% AS CD (ranged)" % [12 * level, 4.0 * float(level)]
		ITEM_PLATE:
			return "+%d DEF · +%d HP" % [2 * level, 8 * level]
		ITEM_BOOTS:
			return "+%.0f SPD" % (4.0 * float(level))
		ITEM_SIEGE:
			return "+%d BLD" % (3 * level)
		ITEM_MANA:
			return "−%.0f%% special CD (casters)" % (6.0 * float(level))
		ITEM_BANNER:
			return "+%.0f%% dmg near keep" % (5.0 * float(level))
		ITEM_TITHE:
			return "+%.1f gold/s" % (1.0 * float(level))
		_:
			return ""


func next_bonus_text(item_id: String, current_level: int) -> String:
	if current_level >= max_level:
		return "MAX"
	return bonus_text(item_id, current_level + 1)


## Apply team item levels onto a unit's effective sheet.
func apply_to_unit(eff: EffectiveStats, levels: Dictionary, stats: UnitStats) -> void:
	if eff == null or stats == null:
		return
	var whet := int(levels.get(ITEM_WHETSTONE, 0))
	var fletch := int(levels.get(ITEM_FLETCHING, 0))
	var plate := int(levels.get(ITEM_PLATE, 0))
	var boots := int(levels.get(ITEM_BOOTS, 0))
	var siege := int(levels.get(ITEM_SIEGE, 0))
	var mana := int(levels.get(ITEM_MANA, 0))
	if whet > 0 and not stats.is_ranged:
		eff.attack += 2 * whet
	if fletch > 0 and stats.is_ranged:
		eff.range_px += 12.0 * float(fletch)
		eff.attack_cooldown = maxf(0.25, eff.attack_cooldown * (1.0 - 0.04 * float(fletch)))
	if plate > 0:
		eff.defence += 2 * plate
		eff.max_hp += 8 * plate
	if boots > 0:
		eff.speed += 4.0 * float(boots)
	if siege > 0:
		eff.building_damage += 3 * siege
	if mana > 0 and ("caster" in stats.tags):
		eff.special_cooldown_mult *= (1.0 - 0.06 * float(mana))


func tithe_income(levels: Dictionary) -> float:
	## Stronger mid/late tithe so economy isn't forever-flat after the slow open.
	return 1.0 * float(int(levels.get(ITEM_TITHE, 0)))


func banner_damage_mult(levels: Dictionary) -> float:
	return 1.0 + 0.05 * float(int(levels.get(ITEM_BANNER, 0)))
