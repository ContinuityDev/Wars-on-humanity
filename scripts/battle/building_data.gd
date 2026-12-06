class_name BuildingData
extends Resource
## Editable building definition. Create .tres under data/buildings/.

enum Kind { TOWER, WALL, MINE, BARRACKS }

@export var building_id: String = ""
@export var display_name: String = "Building"
@export_multiline var description: String = ""
@export var kind: Kind = Kind.TOWER
@export var cost: int = 100
@export var max_hp: int = 200
@export var footprint: Vector2i = Vector2i(1, 1)

@export_group("Combat")
@export var attack: int = 0
@export var attack_range: float = 0.0
@export var attack_cooldown: float = 1.0

@export_group("Economy / Utility")
## Passive gold per second while owned.
@export var income_per_sec: float = 0.0
## Multiplier applied to unit deploy cooldowns (barracks).
@export var deploy_cooldown_mult: float = 1.0

@export_group("Placement")
@export var place_near_base: bool = true
@export var place_near_capture: bool = true
@export var place_radius: float = 160.0
