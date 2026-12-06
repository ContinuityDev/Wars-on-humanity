extends Combatant
## Reusable character actor: sprite anims + stats-driven combat.

@export var stats: UnitStats

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var name_label: Label = $Label
@onready var hp_bar: ProgressBar = $HUD/HPBar
@onready var stat_panel: Label = $HUD/StatPanel
@onready var cooldown_label: Label = $HUD/CooldownLabel

var attack_cd_left: float = 0.0
var special_cd_left: float = 0.0
var _facing_right: bool = true


func _ready() -> void:
	if stats != null:
		display_name = stats.display_name
		max_hp = stats.max_hp
		defence = stats.defence
		special_defence = stats.special_defence
	super._ready()
	if name_label:
		name_label.text = display_name
	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation("idle"):
		play_anim("idle")
	_refresh_hud()
	hp_changed.connect(_on_hp_changed)
	damaged.connect(_on_damaged)


func _process(delta: float) -> void:
	super._process(delta)
	attack_cd_left = maxf(0.0, attack_cd_left - delta)
	special_cd_left = maxf(0.0, special_cd_left - delta)
	_refresh_cooldowns()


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


func toggle_facing() -> void:
	set_facing(not _facing_right)


func can_basic_attack() -> bool:
	return not is_dead and not is_stunned() and attack_cd_left <= 0.0 and stats != null


func can_special() -> bool:
	return not is_dead and not is_stunned() and special_cd_left <= 0.0 and stats != null and stats.special != null


func try_basic_attack(target: Combatant) -> Dictionary:
	if not can_basic_attack():
		return {"ok": false, "notes": "on cooldown" if attack_cd_left > 0.0 else "cannot act"}
	play_anim("attack")
	var result := AbilityRunner.basic_attack(self, target, stats)
	if result.ok:
		attack_cd_left = stats.attack_cooldown
		_spawn_float("-%d" % result.damage, Color(1.0, 0.75, 0.35), target)
	return result


func try_special(target: Combatant) -> Dictionary:
	if not can_special():
		return {"ok": false, "notes": "on cooldown" if special_cd_left > 0.0 else "cannot act"}
	play_anim("attack")
	var result := AbilityRunner.execute(self, target, stats)
	if result.ok:
		special_cd_left = stats.special.cooldown
		var color := Color(0.55, 0.85, 1.0) if result.is_special else Color(1.0, 0.55, 0.35)
		_spawn_float("-%d" % result.damage, color, target)
		if result.healed > 0:
			_spawn_float("+%d" % result.healed, Color(0.45, 1.0, 0.55), self)
		if str(result.notes) != "":
			_spawn_float(str(result.notes), Color(0.85, 0.9, 1.0), self)
	return result


func reset_combat() -> void:
	super.reset_combat()
	attack_cd_left = 0.0
	special_cd_left = 0.0
	if stats != null:
		max_hp = stats.max_hp
		defence = stats.defence
		special_defence = stats.special_defence
		hp = max_hp
	play_anim("idle")
	_refresh_hud()


func _on_hp_changed(current: int, maximum: int) -> void:
	if hp_bar:
		hp_bar.max_value = maximum
		hp_bar.value = current
	_refresh_hud()
	if current <= 0:
		play_anim("death")


func _on_damaged(_amount: int, _is_special: bool) -> void:
	pass


func _refresh_hud() -> void:
	if hp_bar:
		hp_bar.max_value = max_hp
		hp_bar.value = hp
	if stat_panel and stats != null:
		var range_tag := "Ranged" if stats.is_ranged else "Melee"
		var special_name := stats.special.display_name if stats.special else "-"
		stat_panel.text = "HP %d/%d\nATK %d  DEF %d  SDEF %d\n%s %dpx  SPD %.0f\nSpecial: %s" % [
			hp, max_hp,
			stats.attack, stats.defence, stats.special_defence,
			range_tag, int(stats.range_px), stats.move_speed,
			special_name,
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


func _spawn_float(text: String, color: Color, at: Node2D) -> void:
	var floater_script: Script = load("res://scripts/ui/floating_text.gd")
	var floater: Node2D = floater_script.new()
	floater.setup(text, color)
	var parent: Node = get_tree().current_scene
	if parent == null:
		parent = get_parent()
	parent.add_child(floater)
	floater.global_position = at.global_position + Vector2(0, -90)
