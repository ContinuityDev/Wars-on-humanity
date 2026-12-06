class_name BuildingData
extends Resource
## Editable building definition. Create .tres under data/buildings/.
##
## Sprite swap: set `sprite` / `sprite_path` to your art.
## Expected size: 64x64 (wall 64x48). Anchor: bottom-center (feet on ground).

enum Kind { TOWER, WALL, MINE, BARRACKS }

@export var building_id: String = ""
@export var display_name: String = "Building"
@export_multiline var description: String = ""
@export var kind: Kind = Kind.TOWER
@export var cost: int = 100
@export var max_hp: int = 200
@export var footprint: Vector2i = Vector2i(1, 1)

@export_group("Art")
## Prefer assigning a Texture2D in the inspector. Path kept for docs/swap.
@export var sprite: Texture2D
@export var sprite_path: String = ""
## Pixel size of the art asset (documentation / ghost sizing).
@export var sprite_size: Vector2i = Vector2i(64, 64)
## Offset from building origin to sprite top-left (origin = feet / bottom-center).
@export var sprite_offset: Vector2 = Vector2(-32, -64)

@export_group("Combat")
@export var attack: int = 0
@export var attack_range: float = 0.0
@export var attack_cooldown: float = 1.0

@export_group("Economy / Utility")
@export var income_per_sec: float = 0.0
@export var deploy_cooldown_mult: float = 1.0

@export_group("Placement")
@export var place_near_base: bool = true
@export var place_near_capture: bool = true
@export var place_radius: float = 160.0


func get_texture() -> Texture2D:
	if sprite != null:
		return sprite
	if sprite_path != "" and ResourceLoader.exists(sprite_path):
		return load(sprite_path) as Texture2D
	return null
