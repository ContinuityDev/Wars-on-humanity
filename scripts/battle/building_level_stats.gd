class_name BuildingLevelStats
extends Resource
## One upgrade tier for a building (levels 1–4).

@export var texture_path: String = ""
@export var max_hp: int = 200
## Flat defence applied to Combatant when this level is active.
@export var defence: int = 8
## Gold to upgrade FROM the previous level TO this one. Level 1 uses BuildingData.cost.
@export var upgrade_cost_from_prev: int = 0
@export var upgrade_time: float = 2.0
@export var attack: int = 0
@export var attack_range: float = 0.0
@export var attack_cooldown: float = 1.0
@export var income_per_sec: float = 0.0
@export var deploy_cooldown_mult: float = 1.0
## Sprite scale in world (art is ~150–256px; keep small vs units).
@export var display_scale: float = 0.40


func get_texture() -> Texture2D:
	if texture_path != "" and ResourceLoader.exists(texture_path):
		return load(texture_path) as Texture2D
	return null
