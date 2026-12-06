class_name UnitStats
extends Resource
## Editable per-unit combat sheet. Create one .tres under data/units/.

@export var unit_id: String = ""
@export var display_name: String = "Unit"

@export_group("Vitals")
@export var max_hp: int = 100
@export var move_speed: float = 120.0
@export var attack_cooldown: float = 1.0

@export_group("Offense / Defence")
@export var attack: int = 15
@export var defence: int = 10
@export var special_defence: int = 10

@export_group("Range")
@export var is_ranged: bool = false
@export var range_px: float = 80.0

@export_group("Special")
@export var special: SpecialAbility
