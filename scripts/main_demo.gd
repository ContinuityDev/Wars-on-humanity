extends Node2D
## Demo: 16 units, icon item browser, equip/consumables, dummy combat.

@onready var characters_root: Node2D = $Characters
@onready var status_label: Label = $UI/StatusLabel
@onready var combat_log: Label = $UI/CombatLog
@onready var equip_title: Label = $UI/EquipPanel/Title
@onready var equip_slots: Label = $UI/EquipPanel/Slots
@onready var equip_detail: Label = $UI/EquipPanel/Detail
@onready var equip_hint: Label = $UI/EquipPanel/Hint
@onready var bag_grid: GridContainer = $UI/EquipPanel/BagGrid
@onready var page_label: Label = $UI/EquipPanel/PageLabel
@onready var dummy: Combatant = $TargetDummy

const PAGE_SIZE := 8

var _facing_right: bool = true
var _current_anim: String = "idle"
var _log_lines: PackedStringArray = PackedStringArray()
var _units: Array[Node] = []
var _selected_index: int = 0
var _all_items: Array[ItemData] = []
var _filtered: Array[ItemData] = []
var _category: int = 0  # 0 equip, 1 consumable, 2 material
var _page: int = 0
var _cursor: int = 0  # index within current page
var _icon_buttons: Array[Button] = []


func _ready() -> void:
	_all_items = ItemCatalog.load_all()
	_build_bag_buttons()
	_wire_onscreen_controls()
	_ensure_gallery_back_button()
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
	_set_category(0)
	_play_all("idle")
	_update_status()
	_push_log("Click a unit or bag icon · on-screen buttons work in browser · A/Q fight")


func _ensure_gallery_back_button() -> void:
	var ui := get_node_or_null("UI")
	if ui == null:
		return
	if ui.get_node_or_null("BackToMenu") != null:
		return
	var btn := Button.new()
	btn.name = "BackToMenu"
	btn.text = "Menu"
	btn.position = Vector2(12, 8)
	btn.size = Vector2(90, 32)
	btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/title.tscn")
	)
	ui.add_child(btn)


func _wire_onscreen_controls() -> void:
	var root := get_node_or_null("UI/ControlsHint/VBox")
	if root == null:
		return
	_connect_btn(root.get_node_or_null("ButtonRow/BtnIdle"), func() -> void: _play_all("idle"))
	_connect_btn(root.get_node_or_null("ButtonRow/BtnRun"), func() -> void: _play_all("run"))
	_connect_btn(root.get_node_or_null("ButtonRow/BtnAtkAnim"), func() -> void: _play_all("attack"))
	_connect_btn(root.get_node_or_null("ButtonRow/BtnDeath"), func() -> void: _play_all("death"))
	_connect_btn(root.get_node_or_null("ButtonRow/BtnFlip"), func() -> void:
		_facing_right = not _facing_right
		for child in _units:
			if child.has_method("set_facing"):
				child.set_facing(_facing_right)
		_update_status()
	)
	_connect_btn(root.get_node_or_null("ButtonRow/BtnBasic"), _all_basic_attack)
	_connect_btn(root.get_node_or_null("ButtonRow/BtnSpecial"), _all_special)
	_connect_btn(root.get_node_or_null("ButtonRow/BtnReset"), _reset_combat)
	_connect_btn(root.get_node_or_null("ButtonRow2/BtnNextUnit"), func() -> void:
		_select_index(_selected_index + 1)
	)
	_connect_btn(root.get_node_or_null("ButtonRow2/BtnCatEquip"), func() -> void: _set_category(0))
	_connect_btn(root.get_node_or_null("ButtonRow2/BtnCatCons"), func() -> void: _set_category(1))
	_connect_btn(root.get_node_or_null("ButtonRow2/BtnCatMat"), func() -> void: _set_category(2))
	_connect_btn(root.get_node_or_null("ButtonRow2/BtnPrevPage"), func() -> void:
		_page = maxi(0, _page - 1)
		_cursor = 0
		_refresh_equip_panel()
	)
	_connect_btn(root.get_node_or_null("ButtonRow2/BtnNextPage"), func() -> void:
		var max_page := maxi(0, int(ceil(float(_filtered.size()) / float(PAGE_SIZE))) - 1)
		_page = mini(max_page, _page + 1)
		_cursor = 0
		_refresh_equip_panel()
	)
	_connect_btn(root.get_node_or_null("ButtonRow2/BtnUse"), _activate_cursor)
	_connect_btn(root.get_node_or_null("ButtonRow2/BtnUnequip"), _unequip_selected)


func _connect_btn(btn: Node, cb: Callable) -> void:
	if btn is BaseButton:
		(btn as BaseButton).pressed.connect(cb)


func _build_bag_buttons() -> void:
	for c in bag_grid.get_children():
		c.queue_free()
	_icon_buttons.clear()
	for i in PAGE_SIZE:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(84, 84)
		btn.clip_text = true
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.pressed.connect(_on_bag_pressed.bind(i))
		bag_grid.add_child(btn)
		_icon_buttons.append(btn)


func _on_bag_pressed(page_index: int) -> void:
	_cursor = page_index
	_activate_cursor()
	_refresh_equip_panel()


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
		match key:
			KEY_Z:
				_set_category((_category + 2) % 3)
			KEY_X:
				_set_category((_category + 1) % 3)
			KEY_BRACKETLEFT:
				_page = maxi(0, _page - 1)
				_cursor = 0
				_refresh_equip_panel()
			KEY_BRACKETRIGHT:
				var max_page := maxi(0, int(ceil(float(_filtered.size()) / float(PAGE_SIZE))) - 1)
				_page = mini(max_page, _page + 1)
				_cursor = 0
				_refresh_equip_panel()
			KEY_E:
				_activate_cursor()
			KEY_LEFT:
				_cursor = maxi(0, _cursor - 1)
				_refresh_equip_panel()
			KEY_RIGHT:
				_cursor = mini(PAGE_SIZE - 1, _cursor + 1)
				_refresh_equip_panel()


func _set_category(cat: int) -> void:
	_category = cat
	_page = 0
	_cursor = 0
	match cat:
		0:
			_filtered = ItemCatalog.filter_kind(_all_items, ItemData.Kind.EQUIPMENT)
		1:
			_filtered = ItemCatalog.filter_kind(_all_items, ItemData.Kind.CONSUMABLE)
		_:
			_filtered = ItemCatalog.filter_kind(_all_items, ItemData.Kind.MATERIAL)
	_refresh_equip_panel()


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
				_push_log("%s basic: %d" % [child.display_name, result.damage])
			else:
				_push_log("%s basic: %s" % [child.display_name, result.get("notes", "blocked")])
	_dummy_retaliate()
	_push_log("Dummy HP %d/%d (wave %d)" % [dummy.hp, dummy.max_hp, total])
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
				_push_log("%s special: %d — %s" % [child.display_name, result.damage, result.get("notes", "")])
			else:
				_push_log("%s special: %s" % [child.display_name, result.get("notes", "blocked")])
	_push_log("Dummy HP %d/%d (specials %d)" % [dummy.hp, dummy.max_hp, total])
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


func _current_item() -> ItemData:
	var start := _page * PAGE_SIZE
	var idx := start + _cursor
	if idx < 0 or idx >= _filtered.size():
		return null
	return _filtered[idx]


func _activate_cursor() -> void:
	var item := _current_item()
	var unit := _selected_unit()
	if item == null or unit == null:
		return
	if item.is_equippable():
		if unit.equipment.is_equipped(item):
			unit.unequip_slot(item.slot_key())
			_push_log("Unequipped %s" % item.display_name)
		else:
			var err: String = unit.equip_item(item)
			if err != "":
				_push_log("Cannot equip %s: %s" % [item.display_name, err])
			else:
				_push_log("Equipped %s" % item.display_name)
	elif item.is_consumable():
		var err2: String = unit.use_consumable(item)
		if err2 != "":
			_push_log("Cannot use %s: %s" % [item.display_name, err2])
		else:
			_push_log("Used %s on %s" % [item.display_name, unit.display_name])
	else:
		_push_log("%s is a material (value %d) — crafting later" % [item.display_name, item.material_value])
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
	var cat_names := ["Equipment", "Consumables", "Materials"]
	equip_title.text = "Bag — %s — %s" % [unit.display_name, cat_names[_category]]
	var weapon = unit.equipment.get_item("weapon")
	var armour = unit.equipment.get_item("armour")
	var accessory = unit.equipment.get_item("accessory")
	var deploy_g := UnitRoster.deploy_cost(unit.stats.unit_id) if unit.stats else 0
	equip_slots.text = "Wep: %s\nArm: %s\nAcc: %s\nEff ATK %d DEF %d SDEF %d SPD %.0f Deploy %dg" % [
		weapon.display_name if weapon else "—",
		armour.display_name if armour else "—",
		accessory.display_name if accessory else "—",
		eff.attack if eff else 0,
		eff.defence if eff else 0,
		eff.special_defence if eff else 0,
		eff.speed if eff else 0.0,
		deploy_g,
	]

	var start := _page * PAGE_SIZE
	var max_page := maxi(0, int(ceil(float(_filtered.size()) / float(PAGE_SIZE))) - 1)
	_page = clampi(_page, 0, max_page)
	page_label.text = "Page %d/%d  (Z/X cat  [ ] page  arrows  E use)" % [_page + 1, max_page + 1]

	for i in PAGE_SIZE:
		var btn: Button = _icon_buttons[i]
		var idx := start + i
		if idx >= _filtered.size():
			btn.icon = null
			btn.text = ""
			btn.disabled = true
			btn.modulate = Color(1, 1, 1, 0.35)
			continue
		var it: ItemData = _filtered[idx]
		btn.disabled = false
		btn.icon = it.icon
		var mark := ""
		if it.is_equippable() and unit.equipment.is_equipped(it):
			mark = "*"
		elif it.is_equippable() and not it.can_equip_on(unit.stats):
			mark = "!"
		btn.text = mark
		btn.modulate = Color(1.2, 1.15, 0.85) if i == _cursor else Color.WHITE

	var cur := _current_item()
	if cur:
		var kind_names: PackedStringArray = ["Equip", "Consumable", "Material"]
		var kind_s: String = kind_names[int(cur.kind)]
		equip_detail.text = "%s [%s]\n%s" % [cur.display_name, kind_s, cur.description]
	else:
		equip_detail.text = ""
	equip_hint.text = "Click icon or E to equip/use · ! = restricted · * = equipped"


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
