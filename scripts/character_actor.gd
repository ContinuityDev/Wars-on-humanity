class_name CharacterActor
extends Combatant
## Reusable character actor: sprite anims + stats + equipment.

signal equipment_changed
signal selected_changed(is_selected: bool)

@export var stats: UnitStats

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var name_label: Label = $Label
@onready var hp_bar: ProgressBar = $HUD/HPBar
@onready var stat_panel: Label = $HUD/StatPanel
@onready var cooldown_label: Label = $HUD/CooldownLabel
@onready var select_ring: ColorRect = get_node_or_null("SelectRing")

var equipment: Equipment = Equipment.new()
var attack_cd_left: float = 0.0
var special_cd_left: float = 0.0
var _facing_right: bool = true
var _selected: bool = false
var _first_hit_ready: bool = false
var _first_hit_bonus: float = 0.0
## When true, hide gallery chrome and skip click-to-select.
var battle_mode: bool = false
## 0 = player, 1 = enemy (lane battle).
var team: int = 0
## Permanent type upgrades for this match: track_id -> level.
var battle_upgrades: Dictionary = {}
var upgrade_table: UnitUpgradeTable = null


func _ready() -> void:
	if not battle_mode:
		add_to_group("demo_units")
	equipment.changed.connect(_on_equipment_changed)
	_apply_effective_to_combatant(false)
	super._ready()
	if name_label and stats != null:
		name_label.text = stats.display_name
		display_name = stats.display_name
	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation("idle"):
		play_anim("idle")
	_refresh_first_hit_state()
	_refresh_hud()
	_refresh_select_visual()
	if battle_mode:
		if stat_panel:
			stat_panel.visible = false
		if cooldown_label:
			cooldown_label.visible = false
		if name_label:
			name_label.visible = false
		if select_ring:
			select_ring.visible = false
		if hp_bar:
			hp_bar.position.y = -8
			hp_bar.visible = false
	else:
		if stat_panel:
			stat_panel.visible = _selected
		if cooldown_label:
			cooldown_label.visible = _selected
		if name_label:
			name_label.visible = _selected
	hp_changed.connect(_on_hp_changed)
	damaged.connect(_on_damaged)
	_update_battle_chrome()


func _process(delta: float) -> void:
	super._process(delta)
	attack_cd_left = maxf(0.0, attack_cd_left - delta)
	special_cd_left = maxf(0.0, special_cd_left - delta)
	_refresh_cooldowns()


func get_effective() -> EffectiveStats:
	var eff := EffectiveStats.compute(stats, equipment.all_equipped())
	if upgrade_table != null and not battle_upgrades.is_empty():
		upgrade_table.apply(eff, battle_upgrades)
	if has_meta("match_item_table") and has_meta("match_item_levels") and stats != null:
		var table = get_meta("match_item_table")
		var levels = get_meta("match_item_levels")
		if table != null and levels is Dictionary and table.has_method("apply_to_unit"):
			table.call("apply_to_unit", eff, levels, stats)
	return eff


func set_battle_upgrades(levels: Dictionary, table: UnitUpgradeTable) -> void:
	battle_upgrades = levels.duplicate()
	upgrade_table = table
	if not is_inside_tree():
		return
	# Preserve HP ratio when permanent upgrades refresh mid-fight.
	var ratio := 1.0 if max_hp <= 0 else float(hp) / float(max_hp)
	_apply_effective_to_combatant(false)
	if not is_dead:
		hp = clampi(int(round(float(max_hp) * ratio)), 1, max_hp)
		hp_changed.emit(hp, max_hp)
	_refresh_hud()


func set_selected(value: bool) -> void:
	_selected = value
	_refresh_select_visual()
	if battle_mode:
		if stat_panel:
			stat_panel.visible = false
		if cooldown_label:
			cooldown_label.visible = false
		if name_label:
			name_label.visible = false
		_update_battle_chrome()
	else:
		if stat_panel:
			stat_panel.visible = value
		if cooldown_label:
			cooldown_label.visible = value
		if name_label:
			name_label.visible = value
	selected_changed.emit(value)


func is_selected() -> bool:
	return _selected


func play_anim(anim_name: String) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	if not sprite.sprite_frames.has_animation(anim_name):
		push_warning("Missing animation: %s on %s" % [anim_name, name])
		return
	sprite.play(anim_name)


func set_facing(face_right: bool) -> void:
	_facing_right = face_right
	sprite.flip_h = not face_right


func is_facing_right() -> bool:
	return _facing_right


func toggle_facing() -> void:
	set_facing(not _facing_right)


func equip_item(item: ItemData) -> String:
	var err := equipment.equip(item, stats)
	return err


func unequip_slot(slot_key: String) -> void:
	equipment.unequip_slot(slot_key)


func unequip_all() -> void:
	equipment.unequip_all()


func use_consumable(item: ItemData) -> String:
	if item == null or not item.is_consumable():
		return "not a consumable"
	if is_dead:
		return "dead"
	var effect := item.consumable_effect
	var params: Dictionary = item.consumable_params
	match effect:
		"heal":
			var amt := int(params.get("amount", 40))
			heal(amt)
			_spawn_float("+%d HP" % amt, Color(0.45, 1.0, 0.55), self)
		"restore_special":
			special_cd_left = 0.0
			_spawn_float("Special ready", Color(0.55, 0.85, 1.0), self)
		"buff_attack":
			apply_attack_bonus(int(params.get("amount", 6)), float(params.get("duration", 8.0)))
			_spawn_float("+ATK buff", Color(1.0, 0.8, 0.4), self)
		"buff_defence":
			apply_defence_bonus(int(params.get("amount", 8)), float(params.get("duration", 8.0)))
			_spawn_float("+DEF buff", Color(0.7, 0.85, 1.0), self)
		"regen":
			var amt := int(params.get("amount", 25))
			heal(amt)
			_spawn_float("Regen +%d" % amt, Color(0.5, 1.0, 0.65), self)
		"cure":
			# Demo has no poison state; treat as small heal.
			heal(int(params.get("amount", 15)))
			_spawn_float("Cured", Color(0.6, 1.0, 0.7), self)
		_:
			return "unknown consumable effect"
	_refresh_hud()
	return ""


func can_basic_attack() -> bool:
	return not is_dead and not is_stunned() and attack_cd_left <= 0.0 and stats != null


func can_special() -> bool:
	var eff := get_effective()
	return not is_dead and not is_stunned() and special_cd_left <= 0.0 and eff.special != null


func try_basic_attack(target: Combatant) -> Dictionary:
	if not can_basic_attack():
		return {"ok": false, "notes": "on cooldown" if attack_cd_left > 0.0 else "cannot act"}
	var eff := get_effective()
	play_anim("attack")
	var result := AbilityRunner.basic_attack(self, target, eff)
	if result.ok:
		attack_cd_left = eff.attack_cooldown
		_spawn_float("-%d" % result.damage, Color(1.0, 0.75, 0.35), target)
		if result.healed > 0:
			_spawn_float("+%d" % result.healed, Color(0.45, 1.0, 0.55), self)
	return result


func try_special(target: Combatant) -> Dictionary:
	if not can_special():
		return {"ok": false, "notes": "on cooldown" if special_cd_left > 0.0 else "cannot act"}
	var eff := get_effective()
	play_anim("attack")
	var result := AbilityRunner.execute(self, target, eff)
	if result.ok:
		special_cd_left = eff.special.cooldown * eff.special_cooldown_mult
		var color := Color(0.55, 0.85, 1.0) if result.is_special else Color(1.0, 0.55, 0.35)
		_spawn_float("-%d" % result.damage, color, target)
		if result.healed > 0:
			_spawn_float("+%d" % result.healed, Color(0.45, 1.0, 0.55), self)
		if str(result.notes) != "":
			_spawn_float(str(result.notes), Color(0.85, 0.9, 1.0), self)
	return result


func consume_first_hit_bonus() -> float:
	if not _first_hit_ready:
		return 0.0
	_first_hit_ready = false
	return _first_hit_bonus


func apply_thorns(source: Node, incoming_damage: int) -> void:
	var eff := get_effective()
	for item in eff.passives:
		if item.passive_id != "thorns":
			continue
		var ratio := float(item.passive_params.get("ratio", 0.25))
		var reflect := maxi(1, int(round(float(incoming_damage) * ratio)))
		if source != null and source.has_method("take_damage"):
			source.take_damage(reflect, false, null)
			_spawn_float("thorns %d" % reflect, Color(0.7, 1.0, 0.55), source)


func reset_combat() -> void:
	_apply_effective_to_combatant(true)
	super.reset_combat()
	attack_cd_left = 0.0
	special_cd_left = 0.0
	_refresh_first_hit_state()
	play_anim("idle")
	_refresh_hud()


func _on_equipment_changed() -> void:
	var ratio := 1.0 if max_hp <= 0 else float(hp) / float(max_hp)
	_apply_effective_to_combatant(false)
	hp = clampi(int(round(float(max_hp) * ratio)), 1 if not is_dead else 0, max_hp)
	if is_dead:
		hp = 0
	_refresh_first_hit_state()
	_refresh_hud()
	hp_changed.emit(hp, max_hp)
	equipment_changed.emit()


func _apply_effective_to_combatant(reset_hp: bool) -> void:
	var eff := get_effective()
	display_name = eff.display_name
	max_hp = eff.max_hp
	defence = eff.defence
	special_defence = eff.special_defence
	if reset_hp:
		hp = max_hp


func _refresh_first_hit_state() -> void:
	_first_hit_ready = false
	_first_hit_bonus = 0.0
	var eff := get_effective()
	for item in eff.passives:
		if item.passive_id == "first_hit_bonus":
			_first_hit_ready = true
			_first_hit_bonus = float(item.passive_params.get("bonus_mult", 0.35))
			break


func _on_hp_changed(current: int, maximum: int) -> void:
	if hp_bar:
		hp_bar.max_value = maximum
		hp_bar.value = current
	_refresh_hud()
	_update_battle_chrome()
	if current <= 0:
		play_anim("death")


func _update_battle_chrome() -> void:
	if not battle_mode:
		return
	if hp_bar:
		hp_bar.visible = _selected or (hp < max_hp and hp > 0)
	if select_ring:
		select_ring.visible = _selected


func _on_damaged(_amount: int, _is_special: bool) -> void:
	pass


func _refresh_hud() -> void:
	var eff := get_effective()
	if hp_bar:
		hp_bar.max_value = max_hp
		hp_bar.value = hp
	if name_label:
		name_label.text = eff.display_name
	if stat_panel:
		var range_tag := "Ranged" if eff.is_ranged else "Melee"
		var special_name := eff.special.display_name if eff.special else "-"
		stat_panel.text = "HP %d/%d  Cost %d\nATK %d  BLD %d  DEF %d\n%s %dpx  SPD %.0f\nAtkCD %.2fs  %s" % [
			hp, max_hp, eff.cost,
			eff.attack, eff.building_damage, eff.defence,
			range_tag, int(eff.range_px), eff.speed,
			eff.attack_cooldown, special_name,
		]
	_refresh_cooldowns()


func _refresh_cooldowns() -> void:
	if cooldown_label == null:
		return
	var atk := "ready" if attack_cd_left <= 0.0 else "%.1fs" % attack_cd_left
	var spec := "ready" if special_cd_left <= 0.0 else "%.1fs" % special_cd_left
	if is_stunned():
		cooldown_label.text = "STUNNED %.1fs" % stun_time
	else:
		cooldown_label.text = "Atk %s | Spc %s" % [atk, spec]


func _refresh_select_visual() -> void:
	if battle_mode:
		if select_ring:
			select_ring.visible = _selected
			select_ring.color = TeamColors.selection if _selected else Color(0.95, 0.85, 0.35, 0.55)
		# Team tint lives on sprite (enemy blue); don't wash the whole node.
		return
	if select_ring:
		select_ring.visible = _selected
	modulate = Color(1.15, 1.2, 0.95) if _selected else Color.WHITE


func _spawn_float(text: String, color: Color, at: Node2D) -> void:
	var parent: Node = get_tree().current_scene
	if parent == null:
		parent = get_parent()
	var pool: RefCounted = null
	if parent != null and parent.get("combat_pool") != null:
		pool = parent.get("combat_pool")
	var floater: Node2D
	if pool != null and pool.has_method("acquire_float"):
		floater = pool.call("acquire_float", parent) as Node2D
		floater.call("setup", text, color, pool)
	else:
		var floater_script: Script = load("res://scripts/ui/floating_text.gd")
		floater = floater_script.new() as Node2D
		floater.call("setup", text, color)
		parent.add_child(floater)
	floater.global_position = at.global_position + Vector2(0, -90)


func _unhandled_input(event: InputEvent) -> void:
	if battle_mode:
		return
	# Click-to-select for the gallery demo.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var local := to_local(get_global_mouse_position())
		# Approximate body hitbox around the sprite.
		if Rect2(-70, -140, 140, 200).has_point(local):
			get_tree().call_group("demo_units", "set_selected", false)
			set_selected(true)
			get_viewport().set_input_as_handled()
