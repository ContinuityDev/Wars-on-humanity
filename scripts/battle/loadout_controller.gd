extends Control
## Pick up to N units and optionally equip gear before battle.

@onready var grid: GridContainer = $Margin/VBox/UnitScroll/UnitGrid
@onready var gear_grid: GridContainer = $Margin/VBox/GearScroll/GearGrid
@onready var status: Label = $Margin/VBox/Status
@onready var selected_label: Label = $Margin/VBox/SelectedLabel
@onready var start_btn: Button = $Margin/VBox/Buttons/Start
@onready var reset_btn: Button = $Margin/VBox/Buttons/Reset
@onready var back_btn: Button = $Margin/VBox/Buttons/Back
@onready var clear_gear_btn: Button = $Margin/VBox/Buttons/ClearGear

var _focus_unit_id: String = ""
var _all_items: Array[ItemData] = []


func _ready() -> void:
	_all_items = ItemCatalog.filter_kind(ItemCatalog.load_all(), ItemData.Kind.EQUIPMENT)
	start_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/battle.tscn")
	)
	reset_btn.pressed.connect(func() -> void:
		GameState.reset_to_defaults()
		_rebuild()
	)
	back_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/title.tscn")
	)
	clear_gear_btn.pressed.connect(func() -> void:
		if _focus_unit_id != "":
			GameState.clear_equipment(_focus_unit_id)
			_rebuild_gear()
			_refresh_status()
	)
	GameState.loadout_changed.connect(_refresh_status)
	_rebuild()


func _rebuild() -> void:
	for c in grid.get_children():
		c.queue_free()
	for unit_id in UnitRoster.all_ids():
		var stats := UnitRoster.load_stats(unit_id)
		if stats == null:
			continue
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(140, 100)
		btn.toggle_mode = true
		btn.button_pressed = unit_id in GameState.selected_unit_ids
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		var portrait := UnitRoster.portrait_for(unit_id)
		if portrait:
			btn.icon = portrait
		btn.text = "%s\n%d" % [stats.display_name, UnitRoster.deploy_cost(unit_id)]
		btn.pressed.connect(_on_unit_pressed.bind(unit_id, btn))
		grid.add_child(btn)
	if _focus_unit_id == "" and GameState.selected_unit_ids.size() > 0:
		_focus_unit_id = GameState.selected_unit_ids[0]
	_rebuild_gear()
	_refresh_status()


func _on_unit_pressed(unit_id: String, btn: Button) -> void:
	# Click selected unit again focuses gear; shift-like: toggle membership.
	if unit_id in GameState.selected_unit_ids:
		if _focus_unit_id == unit_id:
			GameState.toggle_unit(unit_id)
			btn.button_pressed = unit_id in GameState.selected_unit_ids
		else:
			_focus_unit_id = unit_id
			btn.button_pressed = true
	else:
		GameState.toggle_unit(unit_id)
		btn.button_pressed = unit_id in GameState.selected_unit_ids
		if btn.button_pressed:
			_focus_unit_id = unit_id
	_rebuild_gear()
	_refresh_status()


func _rebuild_gear() -> void:
	for c in gear_grid.get_children():
		c.queue_free()
	if _focus_unit_id == "":
		return
	var stats := UnitRoster.load_stats(_focus_unit_id)
	var equipped: Array = GameState.get_equipment(_focus_unit_id)
	for item in _all_items:
		if stats and not item.can_equip_on(stats):
			continue
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(96, 84)
		btn.expand_icon = true
		btn.clip_text = true
		if item.icon:
			btn.icon = item.icon
		var on := false
		for e in equipped:
			if e is ItemData and (e as ItemData).item_id == item.item_id:
				on = true
				break
		btn.text = ("%s *" if on else "%s") % item.display_name
		btn.modulate = Color(1.15, 1.2, 0.9) if on else Color.WHITE
		btn.pressed.connect(_toggle_gear.bind(item))
		gear_grid.add_child(btn)


func _toggle_gear(item: ItemData) -> void:
	if _focus_unit_id == "":
		return
	var stats := UnitRoster.load_stats(_focus_unit_id)
	if stats == null or not item.can_equip_on(stats):
		return
	var equipped: Array = GameState.get_equipment(_focus_unit_id).duplicate()
	# Replace same slot or remove if already equipped.
	var slot_key := item.slot_key()
	var removed := false
	var next: Array = []
	for e in equipped:
		if e is ItemData:
			var ed: ItemData = e
			if ed.item_id == item.item_id:
				removed = true
				continue
			if ed.slot_key() == slot_key:
				continue
			next.append(ed)
	if not removed:
		next.append(item)
	GameState.set_equipment(_focus_unit_id, next)
	_rebuild_gear()
	_refresh_status()


func _refresh_status() -> void:
	var max_n := GameState.balance.loadout_size if GameState.balance else 8
	selected_label.text = "Loadout %d / %d" % [GameState.selected_unit_ids.size(), max_n]
	var focus_name := _focus_unit_id
	var st := UnitRoster.load_stats(_focus_unit_id)
	if st:
		focus_name = st.display_name
	var gear_names: PackedStringArray = PackedStringArray()
	for e in GameState.get_equipment(_focus_unit_id):
		if e is ItemData:
			gear_names.append((e as ItemData).display_name)
	status.text = "Focus: %s · Gear: %s\nClick a unit to add/remove (max %d). Click again to focus gear. Gear is optional." % [
		focus_name,
		(", ".join(gear_names) if gear_names.size() > 0 else "(none)"),
		max_n,
	]
	start_btn.disabled = GameState.selected_unit_ids.is_empty()
