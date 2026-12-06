class_name SpecialAbility
extends Resource
## Tunable special-ability definition embedded on a UnitStats resource.

@export var ability_id: String = ""
@export var display_name: String = "Special"
@export_multiline var description: String = ""
@export var cooldown: float = 6.0
## Ability power used by the special/magic damage formula (vs special defence).
@export var power: float = 20.0
## Free-form knobs read by AbilityRunner (e.g. stun_duration, heal_ratio).
@export var params: Dictionary = {}
