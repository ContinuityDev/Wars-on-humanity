extends Node2D
## Demo: anims, stats/equip panel, dummy combat using effective stats.

@onready var characters_root: Node2D = $Characters
@onready var status_label: Label = $UI/StatusLabel
@onready var combat_log: Label = $UI/CombatLog
@onready var equip_title: Label = $UI/EquipPanel/Title
@onready var equip_slots: Label = $UI/EquipPanel/Slots
@onready var equip_bag: Label = $UI/EquipPanel/Bag
@onready var equip_hint: Label = $UI/EquipPanel/Hint
@onready var dummy: Combatant = $TargetDummy

var _facing_right: bool = true
var _current_anim: String = "idle"
var _log_lines: PackedStringArray = PackedStringArray()
var _units: Array[Node] = []
var _selected_index: int = 0
var _items: Array[ItemData] = []


func _ready() -> void:
	_items = ItemCatalog.load_all()
	for child in characters_root.get_children():
		_units.append(child)
		if child.has_signal("equipment_changed"):
			child.equipment_changed.connect(_refresh_equip_panel)
		if child.has_signal("selected_changed"):
			child.selected_changed.connect(func(_v: bool) -> void:
				_sync_selected_from_units()
			)
	if not _units.is_empty():
		_select_index(0)
	_play_all("idle")
	_update_status()
	_refresh_equip_panel()
	_push_log("Tab select | F1-F10 toggle item | U unequip | A/Q fight | R reset")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("anim_idle"):
		_play_all("idle")
	elif event.is_action_pressed("anim_run"):
		_play_all("run")
	elif event.is_action_pressed("anim_attack"):
		_play_all("attack")
	elif event.is_action_pressed("anim_death"):
		_play_all("death")
	elif event.is_action_pressed("flip_facing"):
		_facing_right = not _facing_right
		for child in _units:
			if child.has_method("set_facing"):
				child.set_facing(_facing_right)
		_update_status()
	elif event.is_action_pressed("basic_attack"):
		_all_basic_attack()
	elif event.is_action_pressed("use_special"):
		_all_special()
	elif event.is_action_pressed("reset_combat"):
		_reset_combat()
	elif event.is_action_pressed("select_next_unit"):
		_select_index(_selected_index + 1)
	elif event.is_action_pressed("unequip_all"):
		_unequip_selected()
	elif event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).physical_keycode
		# F1..F10 => item indices 0..9 (keeps 1-4 free for anims)
		if key >= KEY_F1 and key <= KEY_F10:
			_toggle_item(key - KEY_F1)


func _play_all(anim_name: String) -> void:
	_current_anim = anim_name
	for child in _units:
		if child.has_method("play_anim"):
			child.play_anim(anim_name)
	_update_status()


func _all_basic_attack() -> void:
	if dummy == null:
		return
	if dummy.is_dead:
		_push_log("Dummy is down — press R to reset.")
		return
	var total := 0
	for child in _units:
		if child.has_method("try_basic_attack"):
			var result: Dictionary = child.try_basic_attack(dummy)
			if result.get("ok", false):
				total += int(result.get("damage", 0))
				_push_log("%s basic: %d%s" % [
					child.display_name,
					result.damage,
					(" (%s)" % result.notes) if result.get("notes", "") != "basic hit" else "",
				])
			else:
				_push_log("%s basic: %s" % [child.display_name, result.get("notes", "blocked")])
	# Dummy retaliates so thorns passives can fire.
	_dummy_retaliate()
	_push_log("Dummy HP %d/%d (wave total %d)" % [dummy.hp, dummy.max_hp, total])
	_update_status()
	_refresh_equip_panel()


func _dummy_retaliate() -> void:
	if dummy == null or dummy.is_dead or dummy.is_stunned():
		return
	for child in _units:
		if child == null or not (child is Combatant):
			continue
		var unit: Combatant = child
		if unit.is_dead:
			continue
		var smack := DamageFormula.physical_damage(12, unit.get_defence())
		unit.take_damage(smack, false, dummy)
		_push_log("Dummy hits %s for %d" % [unit.display_name, smack])


func _all_special() -> void:
	if dummy == null:
		return
	if dummy.is_dead:
		_push_log("Dummy is down — press R to reset.")
		return
	var total := 0
	for child in _units:
		if child.has_method("try_special"):
			var result: Dictionary = child.try_special(dummy)
			if result.get("ok", false):
				total += int(result.get("damage", 0))
				_push_log("%s special: %d dmg — %s" % [
					child.display_name, result.damage, result.get("notes", "")
				])
			else:
				_push_log("%s special: %s" % [child.display_name, result.get("notes", "blocked")])
	_push_log("Dummy HP %d/%d (specials total %d)" % [dummy.hp, dummy.max_hp, total])
	_update_status()
	_refresh_equip_panel()


func _reset_combat() -> void:
	if dummy and dummy.has_method("reset_combat"):
		dummy.reset_combat()
	for child in _units:
		if child.has_method("reset_combat"):
			child.reset_combat()
	_push_log("Combat reset.")
	_update_status()
	_refresh_equip_panel()


func _select_index(index: int) -> void:
	if _units.is_empty():
		return
	_selected_index = wrapi(index, 0, _units.size())
	for i in _units.size():
		if _units[i].has_method("set_selected"):
			_units[i].set_selected(i == _selected_index)
	_refresh_equip_panel()
	_update_status()


func _sync_selected_from_units() -> void:
	for i in _units.size():
		if _units[i].has_method("is_selected") and _units[i].is_selected():
			_selected_index = i
			break
	_refresh_equip_panel()
	_update_status()


func _selected_unit() -> Node:
	if _units.is_empty():
		return null
	return _units[_selected_index]


func _toggle_item(index: int) -> void:
	if index < 0 or index >= _items.size():
		return
	var unit := _selected_unit()
	if unit == null or not unit.has_method("equip_item"):
		return
	var item: ItemData = _items[index]
	if unit.equipment.is_equipped(item):
		unit.unequip_slot(item.slot_key())
		_push_log("Unequipped %s from %s" % [item.display_name, unit.display_name])
	else:
		var err: String = unit.equip_item(item)
		if err != "":
			_push_log("Cannot equip %s: %s" % [item.display_name, err])
		else:
			_push_log("Equipped %s on %s" % [item.display_name, unit.display_name])
	_refresh_equip_panel()


func _unequip_selected() -> void:
	var unit := _selected_unit()
	if unit and unit.has_method("unequip_all"):
		unit.unequip_all()
		_push_log("Cleared gear on %s" % unit.display_name)
		_refresh_equip_panel()


func _refresh_equip_panel() -> void:
	var unit := _selected_unit()
	if unit == null:
		return
	var eff: EffectiveStats = unit.get_effective() if unit.has_method("get_effective") else null
	equip_title.text = "Equip — %s" % unit.display_name
	var weapon = unit.equipment.get_item("weapon")
	var armour = unit.equipment.get_item("armour")
	var accessory = unit.equipment.get_item("accessory")
	equip_slots.text = "Weapon: %s\nArmour: %s\nAccessory: %s\nEffective: ATK %d DEF %d SDEF %d SPD %.0f Cost %d" % [
		weapon.display_name if weapon else "—",
		armour.display_name if armour else "—",
		accessory.display_name if accessory else "—",
		eff.attack if eff else 0,
		eff.defence if eff else 0,
		eff.special_defence if eff else 0,
		eff.speed if eff else 0.0,
		eff.cost if eff else 0,
	]
	var lines: PackedStringArray = PackedStringArray()
	for i in _items.size():
		var it: ItemData = _items[i]
		var key := "F%d" % (i + 1)
		var mark := "[E]" if unit.equipment.is_equipped(it) else "[ ]"
		var ok := it.can_equip_on(unit.stats)
		var restrict := "" if ok else " (restricted)"
		var slot_names: PackedStringArray = ["Wep", "Arm", "Acc"]
		var slot_name: String = slot_names[int(it.slot)]
		lines.append("%s %s %s %s%s" % [key, mark, slot_name, it.display_name, restrict])
	equip_bag.text = "\n".join(lines)
	equip_hint.text = "Tab cycle · F1-F10 toggle · U unequip all · click unit"


func _update_status() -> void:
	var facing := "right" if _facing_right else "left"
	var dummy_hp := "%d/%d" % [dummy.hp, dummy.max_hp] if dummy else "-"
	var selected := _selected_unit()
	var sel: String = selected.display_name if selected != null else "-"
	status_label.text = "Anim: %s | Facing: %s | Dummy: %s | Selected: %s" % [
		_current_anim, facing, dummy_hp, sel
	]


func _push_log(line: String) -> void:
	_log_lines.append(line)
	while _log_lines.size() > 10:
		_log_lines.remove_at(0)
	if combat_log:
		combat_log.text = "\n".join(_log_lines)
