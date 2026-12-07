extends Node
## Autoload: persists loadout between title → loadout → battle.

signal loadout_changed

const MODE_DUEL := "1v1"
const MODE_FFA4 := "ffa4"

var selected_unit_ids: PackedStringArray = PackedStringArray()
## unit_id → Array[ItemData] equipped for battle (weapon/armour/accessory).
var equipment_by_unit: Dictionary = {}
var balance: BattleBalance
## "1v1" (default duel) or "ffa4" (4-player free-for-all).
var match_mode: String = MODE_DUEL


func _ready() -> void:
	balance = load("res://data/battle/battle_balance.tres") as BattleBalance
	if balance == null:
		balance = BattleBalance.new()
	TeamColors.apply_from_balance(balance)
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
	loadout_changed.emit()
