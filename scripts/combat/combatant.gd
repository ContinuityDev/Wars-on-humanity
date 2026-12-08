class_name Combatant
extends Node2D
## Anything that can take damage in the demo (units + target dummy).

signal hp_changed(current: int, maximum: int)
signal died
signal damaged(amount: int, is_special: bool)

@export var max_hp: int = 100
@export var defence: int = 8
@export var special_defence: int = 8
@export var display_name: String = "Target"

var hp: int = 100
var is_dead: bool = false
## Seconds remaining where this combatant cannot act (stun).
var stun_time: float = 0.0
## Temporary defence bonus from parry / buffs.
var defence_bonus: int = 0
var defence_bonus_time: float = 0.0
## Temporary defence shred (armor break).
var defence_penalty: int = 0
var defence_penalty_time: float = 0.0
## Temporary attack buff (rampage etc.).
var attack_bonus: int = 0
var attack_bonus_time: float = 0.0


func _ready() -> void:
	hp = max_hp
	hp_changed.emit(hp, max_hp)


func _process(delta: float) -> void:
	if stun_time > 0.0:
		stun_time = maxf(0.0, stun_time - delta)
	if defence_bonus_time > 0.0:
		defence_bonus_time = maxf(0.0, defence_bonus_time - delta)
		if defence_bonus_time <= 0.0:
			defence_bonus = 0
	if defence_penalty_time > 0.0:
		defence_penalty_time = maxf(0.0, defence_penalty_time - delta)
		if defence_penalty_time <= 0.0:
			defence_penalty = 0
	if attack_bonus_time > 0.0:
		attack_bonus_time = maxf(0.0, attack_bonus_time - delta)
		if attack_bonus_time <= 0.0:
			attack_bonus = 0


func is_stunned() -> bool:
	return stun_time > 0.0


func get_defence() -> int:
	return maxi(0, defence + defence_bonus - defence_penalty)


func get_special_defence() -> int:
	return special_defence


func get_attack_bonus() -> int:
	return attack_bonus


func apply_stun(duration: float) -> void:
	stun_time = maxf(stun_time, duration)


func apply_defence_bonus(amount: int, duration: float) -> void:
	defence_bonus = amount
	defence_bonus_time = duration


func apply_defence_penalty(amount: int, duration: float) -> void:
	defence_penalty = amount
	defence_penalty_time = duration


func apply_attack_bonus(amount: int, duration: float) -> void:
	attack_bonus = amount
	attack_bonus_time = duration


func heal(amount: int) -> void:
	if is_dead or amount <= 0:
		return
	hp = mini(max_hp, hp + amount)
	hp_changed.emit(hp, max_hp)


func take_damage(amount: int, is_special: bool = false, source: Node = null) -> int:
	if is_dead or amount <= 0:
		return 0
	## Early-game structure grace / other damage scales via meta.
	if has_meta("structure_damage_mult"):
		amount = maxi(1, int(round(float(amount) * float(get_meta("structure_damage_mult")))))
	hp = maxi(0, hp - amount)
	damaged.emit(amount, is_special)
	hp_changed.emit(hp, max_hp)
	if not is_special and source != null and has_method("apply_thorns"):
		call("apply_thorns", source, amount)
	if hp <= 0:
		is_dead = true
		died.emit()
	return amount


func reset_combat() -> void:
	is_dead = false
	hp = max_hp
	stun_time = 0.0
	defence_bonus = 0
	defence_bonus_time = 0.0
	defence_penalty = 0
	defence_penalty_time = 0.0
	attack_bonus = 0
	attack_bonus_time = 0.0
	hp_changed.emit(hp, max_hp)
