class_name UnitUpgradeTable
extends Resource
## Data-driven permanent unit-type upgrades (per team).
## Tracks: HP, Attack, Speed, Attack Speed or Range, plus Building Damage for all.

const TRACK_HP := "hp"
const TRACK_ATTACK := "attack"
const TRACK_SPEED := "speed"
const TRACK_ATTACK_SPEED := "attack_speed"
const TRACK_RANGE := "range"
const TRACK_BUILDING := "building"

@export var max_level: int = 5
@export var base_cost: int = 40
@export var cost_growth: float = 1.55
## Slightly cheaper curve for Building Damage.
@export var building_base_cost: int = 32
@export var building_cost_growth: float = 1.5

@export_group("Bonus per level")
@export var hp_pct: float = 0.12
@export var attack_pct: float = 0.10
@export var speed_pct: float = 0.08
## Shortens attack cooldown (faster swings).
@export var attack_speed_pct: float = 0.08
@export var range_pct: float = 0.10
## Raises the separate building_damage stat (% of current).
@export var building_pct: float = 0.18


static func tracks_for(stats: UnitStats) -> PackedStringArray:
	var tracks := PackedStringArray([TRACK_HP, TRACK_ATTACK, TRACK_SPEED])
	if stats != null and stats.is_ranged:
		tracks.append(TRACK_RANGE)
	else:
		tracks.append(TRACK_ATTACK_SPEED)
	tracks.append(TRACK_BUILDING)
	return tracks


static func track_label(track: String) -> String:
	match track:
		TRACK_HP:
			return "HP"
		TRACK_ATTACK:
			return "ATK"
		TRACK_SPEED:
			return "SPD"
		TRACK_ATTACK_SPEED:
			return "AS"
		TRACK_RANGE:
			return "RNG"
		TRACK_BUILDING:
			return "BLD"
		_:
			return track.to_upper()


func cost_to_upgrade(current_level: int, track: String = "") -> int:
	if current_level < 0 or current_level >= max_level:
		return -1
	var base := float(building_base_cost if track == TRACK_BUILDING else base_cost)
	var growth := building_cost_growth if track == TRACK_BUILDING else cost_growth
	return int(round(base * pow(growth, float(current_level))))


func bonus_text(track: String, level: int) -> String:
	if level <= 0:
		return "+0%"
	var pct := _pct_for(track) * float(level) * 100.0
	if track == TRACK_ATTACK_SPEED:
		return "-%.0f%% attack CD" % pct
	if track == TRACK_BUILDING:
		return "+%.0f%% building damage" % pct
	return "+%.0f%%" % pct


func next_bonus_text(track: String) -> String:
	var pct := _pct_for(track) * 100.0
	if track == TRACK_ATTACK_SPEED:
		return "-%.0f%% attack CD / level" % pct
	if track == TRACK_BUILDING:
		return "+%.0f%% building damage / level" % pct
	return "+%.0f%% / level" % pct


func apply(eff: EffectiveStats, levels: Dictionary) -> void:
	if eff == null or levels.is_empty():
		return
	var hp_lv := int(levels.get(TRACK_HP, 0))
	var atk_lv := int(levels.get(TRACK_ATTACK, 0))
	var spd_lv := int(levels.get(TRACK_SPEED, 0))
	var as_lv := int(levels.get(TRACK_ATTACK_SPEED, 0))
	var rng_lv := int(levels.get(TRACK_RANGE, 0))
	var bld_lv := int(levels.get(TRACK_BUILDING, 0))
	if hp_lv > 0:
		eff.max_hp = maxi(1, int(round(float(eff.max_hp) * (1.0 + hp_pct * float(hp_lv)))))
	if atk_lv > 0:
		eff.attack = maxi(1, int(round(float(eff.attack) * (1.0 + attack_pct * float(atk_lv)))))
	if spd_lv > 0:
		eff.speed = maxf(1.0, eff.speed * (1.0 + speed_pct * float(spd_lv)))
	if as_lv > 0:
		eff.attack_cooldown = maxf(0.2, eff.attack_cooldown * (1.0 - attack_speed_pct * float(as_lv)))
	if rng_lv > 0:
		eff.range_px = maxf(1.0, eff.range_px * (1.0 + range_pct * float(rng_lv)))
	if bld_lv > 0:
		eff.building_damage = maxi(1, int(round(float(eff.building_damage) * (1.0 + building_pct * float(bld_lv)))))


func _pct_for(track: String) -> float:
	match track:
		TRACK_HP:
			return hp_pct
		TRACK_ATTACK:
			return attack_pct
		TRACK_SPEED:
			return speed_pct
		TRACK_ATTACK_SPEED:
			return attack_speed_pct
		TRACK_RANGE:
			return range_pct
		TRACK_BUILDING:
			return building_pct
		_:
			return 0.0
