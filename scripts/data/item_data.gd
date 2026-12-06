class_name ItemData
extends Resource
## Editable item definition. Create one .tres under data/items/.

enum Kind { EQUIPMENT, CONSUMABLE, MATERIAL }
enum Slot { WEAPON, ARMOUR, ACCESSORY, NONE }
enum Restriction { NONE, MELEE_ONLY, RANGED_ONLY, CASTER_ONLY }

@export var item_id: String = ""
@export var display_name: String = "Item"
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var kind: Kind = Kind.EQUIPMENT
@export var slot: Slot = Slot.WEAPON
@export var restriction: Restriction = Restriction.NONE

@export_group("Flat modifiers")
@export var flat_max_hp: int = 0
@export var flat_attack: int = 0
@export var flat_defence: int = 0
@export var flat_special_defence: int = 0
@export var flat_range_px: float = 0.0
@export var flat_speed: float = 0.0
@export var flat_attack_cooldown: float = 0.0
@export var flat_cost: int = 0

@export_group("Percent modifiers")
## Applied as (base + flat) * (1 + percent). Attack/special cooldown percents shorten intervals.
@export var pct_max_hp: float = 0.0
@export var pct_attack: float = 0.0
@export var pct_defence: float = 0.0
@export var pct_special_defence: float = 0.0
@export var pct_range_px: float = 0.0
@export var pct_speed: float = 0.0
@export var pct_attack_cooldown: float = 0.0
@export var pct_special_cooldown: float = 0.0
@export var pct_cost: float = 0.0

@export_group("Passive")
## Hook id: thorns, lifesteal_basic, first_hit_bonus, special_haste, none.
@export var passive_id: String = ""
@export var passive_params: Dictionary = {}

@export_group("Consumable")
## Effect id: heal, restore_special, buff_attack, buff_defence, cure_poison, regen.
@export var consumable_effect: String = ""
@export var consumable_params: Dictionary = {}

@export_group("Material")
@export var stackable: bool = false
@export var material_value: int = 0


func is_equippable() -> bool:
	return kind == Kind.EQUIPMENT


func is_consumable() -> bool:
	return kind == Kind.CONSUMABLE


func is_material() -> bool:
	return kind == Kind.MATERIAL


func can_equip_on(stats: UnitStats) -> bool:
	if not is_equippable():
		return false
	if stats == null:
		return false
	match restriction:
		Restriction.MELEE_ONLY:
			return not stats.is_ranged
		Restriction.RANGED_ONLY:
			return stats.is_ranged
		Restriction.CASTER_ONLY:
			return "caster" in stats.tags
		_:
			return true


func slot_key() -> String:
	match slot:
		Slot.WEAPON:
			return "weapon"
		Slot.ARMOUR:
			return "armour"
		Slot.ACCESSORY:
			return "accessory"
		_:
			return ""
