extends Node2D
## Side-by-side demo: anims, stats HUD, and dummy combat test.

@onready var characters_root: Node2D = $Characters
@onready var status_label: Label = $UI/StatusLabel
@onready var combat_log: Label = $UI/CombatLog
@onready var dummy: Combatant = $TargetDummy

var _facing_right: bool = true
var _current_anim: String = "idle"
var _log_lines: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_play_all("idle")
	_update_status()
	_push_log("Ready. A = basic attack dummy, Q = specials, R = reset.")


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
		for child in characters_root.get_children():
			if child.has_method("set_facing"):
				child.set_facing(_facing_right)
		_update_status()
	elif event.is_action_pressed("basic_attack"):
		_all_basic_attack()
	elif event.is_action_pressed("use_special"):
		_all_special()
	elif event.is_action_pressed("reset_combat"):
		_reset_combat()


func _play_all(anim_name: String) -> void:
	_current_anim = anim_name
	for child in characters_root.get_children():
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
	for child in characters_root.get_children():
		if child.has_method("try_basic_attack"):
			var result: Dictionary = child.try_basic_attack(dummy)
			if result.get("ok", false):
				total += int(result.get("damage", 0))
				_push_log("%s basic: %d dmg" % [child.display_name, result.damage])
			else:
				_push_log("%s basic: %s" % [child.display_name, result.get("notes", "blocked")])
	_push_log("Dummy HP %d/%d (wave total %d)" % [dummy.hp, dummy.max_hp, total])
	_update_status()


func _all_special() -> void:
	if dummy == null:
		return
	if dummy.is_dead:
		_push_log("Dummy is down — press R to reset.")
		return
	var total := 0
	for child in characters_root.get_children():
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


func _reset_combat() -> void:
	if dummy and dummy.has_method("reset_combat"):
		dummy.reset_combat()
	for child in characters_root.get_children():
		if child.has_method("reset_combat"):
			child.reset_combat()
	_push_log("Combat reset.")
	_update_status()


func _update_status() -> void:
	var facing := "right" if _facing_right else "left"
	var dummy_hp := "%d/%d" % [dummy.hp, dummy.max_hp] if dummy else "-"
	status_label.text = "Anim: %s | Facing: %s | Dummy HP: %s" % [_current_anim, facing, dummy_hp]


func _push_log(line: String) -> void:
	_log_lines.append(line)
	while _log_lines.size() > 8:
		_log_lines.remove_at(0)
	if combat_log:
		combat_log.text = "\n".join(_log_lines)
