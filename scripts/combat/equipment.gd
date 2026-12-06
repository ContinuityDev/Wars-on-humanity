class_name Equipment
extends RefCounted
## Equip/unequip API for the three Miragine-style gear slots.

signal changed

const SLOTS: PackedStringArray = ["weapon", "armour", "accessory"]

var _slots: Dictionary = {
	"weapon": null,
	"armour": null,
	"accessory": null,
}


func get_item(slot_key: String) -> ItemData:
	return _slots.get(slot_key, null)


func all_equipped() -> Array:
	var out: Array = []
	for key in SLOTS:
		var item: ItemData = _slots[key]
		if item != null:
			out.append(item)
	return out


func equip(item: ItemData, base_stats: UnitStats) -> String:
	## Returns empty string on success, otherwise an error message.
	if item == null:
		return "no item"
	if not item.is_equippable():
		return "not equippable"
	if not item.can_equip_on(base_stats):
		return "restricted for this unit"
	var key := item.slot_key()
	if key == "":
		return "no slot"
	_slots[key] = item
	changed.emit()
	return ""


func unequip_slot(slot_key: String) -> void:
	if _slots.has(slot_key):
		_slots[slot_key] = null
		changed.emit()


func unequip_item(item: ItemData) -> void:
	if item == null:
		return
	var key := item.slot_key()
	if _slots.get(key) == item:
		_slots[key] = null
		changed.emit()


func unequip_all() -> void:
	for key in SLOTS:
		_slots[key] = null
	changed.emit()


func is_equipped(item: ItemData) -> bool:
	if item == null:
		return false
	return _slots.get(item.slot_key()) == item
