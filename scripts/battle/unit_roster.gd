class_name UnitRoster
extends RefCounted
## Maps unit_id → packed scene + stats. Explicit paths for web exports.

const DEFAULT_LOADOUT: PackedStringArray = [
	"goblin_wolf_rider",
	"dagger_rogue",
	"bow_archer",
	"spearman",
	"swordswoman",
	"crossbow_archer",
	"dwarf_axe",
	"stone_golem",
]

const ALL_IDS: PackedStringArray = [
	"goblin_wolf_rider",
	"dagger_rogue",
	"skeleton_scythe",
	"bow_archer",
	"crossbow_archer",
	"spearman",
	"swordswoman",
	"cleric",
	"feathered_shaman",
	"crystal_wizard",
	"horse_lancer",
	"hammer_soldier",
	"hand_cannoneer",
	"dwarf_axe",
	"cleaver_brute",
	"stone_golem",
]

const STATS_PATHS := {
	"goblin_wolf_rider": "res://data/units/goblin_wolf_rider.tres",
	"dagger_rogue": "res://data/units/dagger_rogue.tres",
	"skeleton_scythe": "res://data/units/skeleton_scythe.tres",
	"bow_archer": "res://data/units/bow_archer.tres",
	"crossbow_archer": "res://data/units/crossbow_archer.tres",
	"spearman": "res://data/units/spearman.tres",
	"swordswoman": "res://data/units/swordswoman.tres",
	"cleric": "res://data/units/cleric.tres",
	"feathered_shaman": "res://data/units/feathered_shaman.tres",
	"crystal_wizard": "res://data/units/crystal_wizard.tres",
	"horse_lancer": "res://data/units/horse_lancer.tres",
	"hammer_soldier": "res://data/units/hammer_soldier.tres",
	"hand_cannoneer": "res://data/units/hand_cannoneer.tres",
	"dwarf_axe": "res://data/units/dwarf_axe.tres",
	"cleaver_brute": "res://data/units/cleaver_brute.tres",
	"stone_golem": "res://data/units/stone_golem.tres",
}

const SCENE_PATHS := {
	"goblin_wolf_rider": "res://scenes/characters/GoblinWolfRider.tscn",
	"dagger_rogue": "res://scenes/characters/DaggerRogue.tscn",
	"skeleton_scythe": "res://scenes/characters/SkeletonScythe.tscn",
	"bow_archer": "res://scenes/characters/BowArcher.tscn",
	"crossbow_archer": "res://scenes/characters/CrossbowArcher.tscn",
	"spearman": "res://scenes/characters/Spearman.tscn",
	"swordswoman": "res://scenes/characters/Swordswoman.tscn",
	"cleric": "res://scenes/characters/Cleric.tscn",
	"feathered_shaman": "res://scenes/characters/FeatheredShaman.tscn",
	"crystal_wizard": "res://scenes/characters/CrystalWizard.tscn",
	"horse_lancer": "res://scenes/characters/HorseLancer.tscn",
	"hammer_soldier": "res://scenes/characters/HammerSoldier.tscn",
	"hand_cannoneer": "res://scenes/characters/HandCannoneer.tscn",
	"dwarf_axe": "res://scenes/characters/DwarfAxe.tscn",
	"cleaver_brute": "res://scenes/characters/CleaverBrute.tscn",
	"stone_golem": "res://scenes/characters/StoneGolem.tscn",
}


static func all_ids() -> PackedStringArray:
	return ALL_IDS


static func has_unit(unit_id: String) -> bool:
	return STATS_PATHS.has(unit_id)


static func load_stats(unit_id: String) -> UnitStats:
	if not STATS_PATHS.has(unit_id):
		return null
	## Always load from the live .tres path (no stale embedded copy).
	return load(str(STATS_PATHS[unit_id])) as UnitStats


## Single deploy gold price for UI, tooltips, gallery, AI, and spend.
## Gear/EffectiveStats must NOT change what the Units tab charges.
static func deploy_cost(unit_id: String) -> int:
	var stats := load_stats(unit_id)
	return stats.cost if stats else 0


static func deploy_supply(unit_id: String) -> int:
	var stats := load_stats(unit_id)
	return stats.resolved_supply_cost() if stats else 0


static func load_scene(unit_id: String) -> PackedScene:
	if not SCENE_PATHS.has(unit_id):
		return null
	return load(str(SCENE_PATHS[unit_id])) as PackedScene


static func portrait_for(unit_id: String) -> Texture2D:
	var scene := load_scene(unit_id)
	if scene == null:
		return null
	var inst := scene.instantiate()
	var tex: Texture2D = null
	var sprite := inst.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation("idle"):
		tex = sprite.sprite_frames.get_frame_texture("idle", 0)
	inst.free()
	return tex
