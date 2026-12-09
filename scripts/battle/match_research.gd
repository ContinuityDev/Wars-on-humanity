class_name MatchResearch
extends RefCounted
## Per-team research: unit unlocks + upgrade nodes. Shared by player and AI.


const KIND_UNLOCK := "unlock"
const KIND_UPGRADE := "upgrade"

## Max concurrent researches. Base level can raise this via slots_for_base_level.
const BASE_RESEARCH_SLOTS := 1


var team: int = 0
## unit_id -> true
var unlocked: Dictionary = {}
## Active jobs: {kind, unit_id, track, time_left, time_total, label}
var queue: Array[Dictionary] = []


func configure(p_team: int) -> void:
	team = p_team
	unlocked.clear()
	queue.clear()
	unlocked["goblin_wolf_rider"] = true


func is_unlocked(unit_id: String) -> bool:
	return bool(unlocked.get(unit_id, false))


func slots_for_base_level(base_level: int) -> int:
	if base_level >= 5:
		return 2
	return BASE_RESEARCH_SLOTS


func active_count() -> int:
	return queue.size()


func has_free_slot(base_level: int) -> bool:
	return active_count() < slots_for_base_level(base_level)


## Tier 0 wolf … 5 golem from deploy cost.
static func tier_for_cost(cost: int) -> int:
	if cost <= 20:
		return 0
	if cost <= 60:
		return 1
	if cost <= 150:
		return 2
	if cost <= 350:
		return 3
	if cost <= 700:
		return 4
	return 5


static func unlock_cost(unit_id: String) -> int:
	var c := UnitRoster.deploy_cost(unit_id)
	if unit_id == "goblin_wolf_rider":
		return 0
	# Gold sink: roughly 0.9× deploy cost, rounded to 5.
	return maxi(15, int(round(float(c) * 0.9 / 5.0) * 5))


static func unlock_time(unit_id: String) -> float:
	var tier := tier_for_cost(UnitRoster.deploy_cost(unit_id))
	return 6.0 + float(tier) * 5.0


static func upgrade_research_time(track: String, level: int) -> float:
	return 5.0 + float(level) * 3.5 + (1.0 if track == UnitUpgradeTable.TRACK_BUILDING else 0.0)


static func train_time(unit_id: String) -> float:
	var tier := tier_for_cost(UnitRoster.deploy_cost(unit_id))
	return 1.5 + float(tier) * 1.8


static func build_time(data: BuildingData) -> float:
	if data == null:
		return 4.0
	match data.kind:
		BuildingData.Kind.WALL:
			return 3.5
		BuildingData.Kind.TOWER:
			return 6.0
		BuildingData.Kind.MINE:
			return 8.0
		_:
			return 5.0


func can_start_unlock(unit_id: String, gold: float, base_level: int) -> bool:
	if is_unlocked(unit_id):
		return false
	if not UnitRoster.has_unit(unit_id):
		return false
	if not has_free_slot(base_level):
		return false
	for j in queue:
		if str(j.get("kind")) == KIND_UNLOCK and str(j.get("unit_id")) == unit_id:
			return false
	return gold + 0.0001 >= float(unlock_cost(unit_id))


func can_start_upgrade(
	unit_id: String, track: String, current_level: int, gold: float, base_level: int, upgrade_table: UnitUpgradeTable
) -> bool:
	if not is_unlocked(unit_id):
		return false
	if not has_free_slot(base_level):
		return false
	if upgrade_table == null:
		return false
	var cost := upgrade_table.cost_to_upgrade(current_level, track)
	if cost < 0:
		return false
	for j in queue:
		if (
			str(j.get("kind")) == KIND_UPGRADE
			and str(j.get("unit_id")) == unit_id
			and str(j.get("track")) == track
		):
			return false
	return gold + 0.0001 >= float(cost)


func start_unlock(unit_id: String) -> Dictionary:
	var job := {
		"kind": KIND_UNLOCK,
		"unit_id": unit_id,
		"track": "",
		"time_left": unlock_time(unit_id),
		"time_total": unlock_time(unit_id),
		"label": "Unlock %s" % unit_id,
		"cost": unlock_cost(unit_id),
	}
	queue.append(job)
	return job


func start_upgrade(unit_id: String, track: String, current_level: int, cost: int) -> Dictionary:
	var t := upgrade_research_time(track, current_level)
	var job := {
		"kind": KIND_UPGRADE,
		"unit_id": unit_id,
		"track": track,
		"time_left": t,
		"time_total": t,
		"label": "%s %s Lv%d" % [unit_id, UnitUpgradeTable.track_label(track), current_level + 1],
		"cost": cost,
	}
	queue.append(job)
	return job


## Tick research. Returns Array of completed job dicts.
func tick(delta: float) -> Array:
	var done: Array = []
	var i := 0
	while i < queue.size():
		var job: Dictionary = queue[i]
		job["time_left"] = float(job.get("time_left", 0.0)) - delta
		if float(job["time_left"]) <= 0.0:
			if str(job.get("kind")) == KIND_UNLOCK:
				unlocked[str(job.get("unit_id"))] = true
			done.append(job)
			queue.remove_at(i)
			continue
		queue[i] = job
		i += 1
	return done
