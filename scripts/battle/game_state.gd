extends Node
## Autoload: persists loadout between title → loadout → battle.

signal loadout_changed
signal difficulty_changed(difficulty: String)

const MODE_DUEL := "1v1"
const MODE_FFA4 := "ffa4"

const DIFF_EASY := "easy"
const DIFF_MEDIUM := "medium"
const DIFF_HARD := "hard"
const SETTINGS_PATH := "user://woh_settings.cfg"
## Bump when saved shape changes. Never persist unit gold costs — always read UnitRoster.
const SETTINGS_VERSION := 2


var selected_unit_ids: PackedStringArray = PackedStringArray()
## unit_id → Array[ItemData] equipped for battle (weapon/armour/accessory).
var equipment_by_unit: Dictionary = {}
var balance: BattleBalance
## "1v1" (default duel) or "ffa4" (4-player free-for-all).
var match_mode: String = MODE_DUEL
## Enemy income multiplier tier. Never applied to the player.
var difficulty: String = DIFF_MEDIUM


func _ready() -> void:
	balance = load("res://data/battle/battle_balance.tres") as BattleBalance
	if balance == null:
		balance = BattleBalance.new()
	TeamColors.apply_from_balance(balance)
	_load_settings()
	if selected_unit_ids.is_empty():
		selected_unit_ids = UnitRoster.DEFAULT_LOADOUT.duplicate()
	_sanitize_loadout()


func is_ffa() -> bool:
	return match_mode == MODE_FFA4


func set_match_mode(mode: String) -> void:
	if mode == MODE_FFA4:
		match_mode = MODE_FFA4
	else:
		match_mode = MODE_DUEL


func set_difficulty(diff: String) -> void:
	var next := DIFF_MEDIUM
	if diff == DIFF_EASY or diff == DIFF_HARD or diff == DIFF_MEDIUM:
		next = diff
	if difficulty == next:
		return
	difficulty = next
	_save_settings()
	difficulty_changed.emit(difficulty)


func difficulty_label() -> String:
	match difficulty:
		DIFF_EASY:
			return "Easy"
		DIFF_HARD:
			return "Hard"
		_:
			return "Medium"


func difficulty_short() -> String:
	match difficulty:
		DIFF_EASY:
			return "Easy"
		DIFF_HARD:
			return "Hard"
		_:
			return "Med"


## Multiplier on ALL enemy gold income (keep, mines, captures, tithe). Player always 1.0.
func enemy_income_multiplier() -> float:
	match difficulty:
		DIFF_EASY:
			return 0.5
		DIFF_HARD:
			return 1.5
		_:
			return 1.0


func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) != OK:
		return
	var ver := int(cf.get_value("game", "settings_version", 0))
	var d := str(cf.get_value("game", "difficulty", DIFF_MEDIUM)).to_lower()
	if d == DIFF_EASY or d == DIFF_HARD or d == DIFF_MEDIUM:
		difficulty = d
	# Loadout: IDs only. Ignore any legacy "unit_costs" / price blobs from older builds.
	if ver >= 2 and cf.has_section_key("loadout", "unit_ids"):
		var raw: Variant = cf.get_value("loadout", "unit_ids", PackedStringArray())
		var ids := PackedStringArray()
		if raw is PackedStringArray:
			ids = raw
		elif raw is Array:
			for x in raw:
				ids.append(str(x))
		elif raw is String:
			for part in str(raw).split(",", false):
				ids.append(part.strip_edges())
		if not ids.is_empty():
			selected_unit_ids = ids
	# Deliberately do NOT read unit_costs / prices — deploy gold always from UnitRoster.


func _save_settings() -> void:
	var cf := ConfigFile.new()
	cf.load(SETTINGS_PATH) # preserve unrelated keys
	cf.set_value("game", "settings_version", SETTINGS_VERSION)
	cf.set_value("game", "difficulty", difficulty)
	# IDs only — never write gold costs (those live in data/units/*.tres).
	cf.set_value("loadout", "unit_ids", selected_unit_ids)
	if cf.has_section_key("loadout", "unit_costs"):
		cf.erase_section_key("loadout", "unit_costs")
	if cf.has_section_key("loadout", "prices"):
		cf.erase_section_key("loadout", "prices")
	cf.save(SETTINGS_PATH)


func _sanitize_loadout() -> void:
	var clean: PackedStringArray = PackedStringArray()
	for id in selected_unit_ids:
		if UnitRoster.has_unit(id) and id not in clean:
			clean.append(id)
	if clean.is_empty():
		clean = UnitRoster.DEFAULT_LOADOUT.duplicate()
	var max_n := balance.loadout_size if balance else 8
	if clean.size() > max_n:
		clean = clean.slice(0, max_n)
	selected_unit_ids = clean


func set_loadout(ids: PackedStringArray) -> void:
	selected_unit_ids = ids.duplicate()
	_sanitize_loadout()
	_save_settings()
	loadout_changed.emit()


func toggle_unit(unit_id: String) -> void:
	var ids := selected_unit_ids.duplicate()
	var idx := ids.find(unit_id)
	if idx >= 0:
		ids.remove_at(idx)
	else:
		var max_n := balance.loadout_size if balance else 8
		if ids.size() >= max_n:
			return
		if not UnitRoster.has_unit(unit_id):
			return
		ids.append(unit_id)
	set_loadout(ids)


func get_equipment(unit_id: String) -> Array:
	return equipment_by_unit.get(unit_id, [])


func set_equipment(unit_id: String, items: Array) -> void:
	equipment_by_unit[unit_id] = items.duplicate()
	loadout_changed.emit()


func clear_equipment(unit_id: String) -> void:
	equipment_by_unit.erase(unit_id)
	loadout_changed.emit()


func reset_to_defaults() -> void:
	selected_unit_ids = UnitRoster.DEFAULT_LOADOUT.duplicate()
	equipment_by_unit.clear()
	_save_settings()
	loadout_changed.emit()
