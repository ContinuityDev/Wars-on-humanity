class_name BuildingData
extends Resource
## Editable building definition. Create .tres under data/buildings/.
##
## Art: `levels[i].texture_path` → `assets/buildings/<id>/level_N.png`.
## Anchor: bottom-center (feet). Scale via `levels[i].display_scale`.
## Barracks still uses the placeholder PNG until real art arrives.

enum Kind { TOWER, WALL, MINE, BARRACKS, BASE }
## Direction the source art faces (before any flip_h).
enum Facing { LEFT = 0, RIGHT = 1 }

@export var building_id: String = ""
@export var display_name: String = "Building"
@export_multiline var description: String = ""
@export var kind: Kind = Kind.TOWER
## Gold to place at level 1.
@export var cost: int = 100
@export var footprint: Vector2i = Vector2i(1, 1)
## How the texture faces in the PNG. Castle/tower/wall/mine/barracks face LEFT.
@export var native_facing: Facing = Facing.LEFT

@export_group("Levels")
## Exactly 4 entries (level 1..4). Stats + art live here.
@export var levels: Array[BuildingLevelStats] = []

@export_group("Legacy fallback (level 1 if levels empty)")
@export var max_hp: int = 200
@export var sprite: Texture2D
@export var sprite_path: String = ""
@export var sprite_size: Vector2i = Vector2i(64, 64)
@export var sprite_offset: Vector2 = Vector2(-32, -64)
@export var attack: int = 0
@export var attack_range: float = 0.0
@export var attack_cooldown: float = 1.0
@export var income_per_sec: float = 0.0
@export var deploy_cooldown_mult: float = 1.0
@export var display_scale: float = 0.4

@export_group("Placement")
@export var place_near_base: bool = true
@export var place_near_capture: bool = true
@export var place_radius: float = 200.0


func level_count() -> int:
	return maxi(1, levels.size()) if levels.size() > 0 else 1


func max_level() -> int:
	return level_count()


func get_level(level: int) -> BuildingLevelStats:
	if levels.is_empty():
		return _legacy_level()
	var idx := clampi(level - 1, 0, levels.size() - 1)
	return levels[idx]


func upgrade_cost_to(next_level: int) -> int:
	if next_level <= 1 or next_level > max_level():
		return -1
	var lv := get_level(next_level)
	return lv.upgrade_cost_from_prev if lv else -1


func get_texture(level: int = 1) -> Texture2D:
	var lv := get_level(level)
	if lv:
		var t := lv.get_texture()
		if t:
			return t
	if sprite != null:
		return sprite
	if sprite_path != "" and ResourceLoader.exists(sprite_path):
		return load(sprite_path) as Texture2D
	return null


## 1v1: player faces RIGHT, enemies LEFT. FFA: face toward map center when center is set.
static func desired_facing_for_team(team: int, world_pos: Vector2 = Vector2.ZERO, map_center: Vector2 = Vector2.ZERO) -> Facing:
	if map_center != Vector2.ZERO:
		return Facing.RIGHT if map_center.x >= world_pos.x else Facing.LEFT
	return Facing.RIGHT if team == 0 else Facing.LEFT


func should_flip_for_team(team: int, world_pos: Vector2 = Vector2.ZERO, map_center: Vector2 = Vector2.ZERO) -> bool:
	return BuildingData.desired_facing_for_team(team, world_pos, map_center) != native_facing


func _legacy_level() -> BuildingLevelStats:
	var lv := BuildingLevelStats.new()
	lv.texture_path = sprite_path
	lv.max_hp = max_hp
	lv.attack = attack
	lv.attack_range = attack_range
	lv.attack_cooldown = attack_cooldown
	lv.income_per_sec = income_per_sec
	lv.deploy_cooldown_mult = deploy_cooldown_mult
	lv.display_scale = display_scale
	return lv
