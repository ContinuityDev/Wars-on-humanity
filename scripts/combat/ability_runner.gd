class_name AbilityRunner
extends RefCounted
## Maps special.ability_id → gameplay effect. Combat reads EffectiveStats.


static func execute(attacker: Node, target: Combatant, eff: EffectiveStats) -> Dictionary:
	var result := {
		"ok": false,
		"damage": 0,
		"healed": 0,
		"notes": "",
		"is_special": true,
	}
	if eff == null or eff.special == null or target == null:
		result.notes = "missing stats/target"
		return result
	if attacker.has_method("is_stunned") and attacker.is_stunned():
		result.notes = "stunned"
		return result
	if target.is_dead:
		result.notes = "target dead"
		return result

	var ability: SpecialAbility = eff.special
	var params: Dictionary = ability.params
	match ability.ability_id:
		"cleave":
			result = _cleave(attacker, target, eff, ability, params)
		"soul_siphon":
			result = _soul_siphon(attacker, target, eff, ability, params)
		"piercing_bolt":
			result = _piercing_bolt(attacker, target, eff, ability, params)
		"parry_riposte":
			result = _parry_riposte(attacker, target, eff, ability, params)
		"backstab":
			result = _backstab(attacker, target, eff, ability, params)
		"stone_slam":
			result = _stone_slam(attacker, target, eff, ability, params)
		"armor_break":
			result = _armor_break(attacker, target, eff, ability, params)
		"spirit_blessing":
			result = _spirit_blessing(attacker, target, eff, ability, params)
		"aimed_shot":
			result = _aimed_shot(attacker, target, eff, ability, params)
		"wolf_pounce":
			result = _wolf_pounce(attacker, target, eff, ability, params)
		"cannon_blast":
			result = _cannon_blast(attacker, target, eff, ability, params)
		"crystal_barrage":
			result = _crystal_barrage(attacker, target, eff, ability, params)
		"skewering_thrust":
			result = _skewering_thrust(attacker, target, eff, ability, params)
		"holy_mend":
			result = _holy_mend(attacker, target, eff, ability, params)
		"rampage":
			result = _rampage(attacker, target, eff, ability, params)
		"lance_charge":
			result = _lance_charge(attacker, target, eff, ability, params)
		_:
			result.notes = "unknown ability_id: %s" % ability.ability_id
	return result


static func basic_attack(attacker: Node, target: Combatant, eff: EffectiveStats) -> Dictionary:
	var result := {"ok": false, "damage": 0, "healed": 0, "notes": "", "is_special": false}
	if eff == null or target == null or target.is_dead:
		result.notes = "invalid"
		return result
	if attacker.has_method("is_stunned") and attacker.is_stunned():
		result.notes = "stunned"
		return result

	var mult := 1.0
	var notes := "basic hit"
	if attacker.has_method("consume_first_hit_bonus"):
		var bonus := float(attacker.call("consume_first_hit_bonus"))
		if bonus > 0.0:
			mult += bonus
			notes = "first-hit basic"
	mult *= _banner_mult(attacker)

	var atk := float(_offense_stat(eff, target, attacker))
	var dmg := DamageFormula.physical_damage(atk, target.get_defence(), mult)
	target.take_damage(dmg, false, attacker)
	result.ok = true
	result.damage = dmg
	result.notes = notes

	var leech: float = float(_passive_param(eff, "lifesteal_basic", "ratio", 0.0))
	if leech > 0.0 and attacker.has_method("heal"):
		var healed: int = int(round(float(dmg) * leech))
		if healed > 0:
			attacker.heal(healed)
			result.healed = healed
			result.notes += " +%d HP" % healed
	return result


static func _attack_bonus(attacker: Node) -> int:
	if attacker != null and attacker.has_method("get_attack_bonus"):
		return int(attacker.call("get_attack_bonus"))
	return 0


static func _is_structure(target: Combatant) -> bool:
	return target is BattleBuilding or target is BattleBase


static func _offense_stat(eff: EffectiveStats, target: Combatant, attacker: Node = null) -> int:
	## Buildings/bases take building_damage; units take attack.
	## IMPORTANT: never recurse — unit-vs-unit must return attack (+ bonus).
	if eff == null:
		return 1
	if _is_structure(target):
		return maxi(1, eff.building_damage)
	return maxi(1, eff.attack + _attack_bonus(attacker))


## Regression guard for the 83bc658 unit-vs-unit stack overflow.
static func self_test_offense_routing() -> bool:
	var eff := EffectiveStats.new()
	eff.attack = 17
	eff.building_damage = 29
	var vs_unit := _offense_stat(eff, null, null)
	if vs_unit != 17:
		push_error("offense_stat unit path expected 17, got %d" % vs_unit)
		return false
	return true


static func _deal(attacker: Node, target: Combatant, eff: EffectiveStats, dmg: int, is_special: bool) -> int:
	dmg = maxi(1, int(round(float(dmg) * _banner_mult(attacker))))
	target.take_damage(dmg, is_special, attacker)
	return dmg


## Banner of War: bonus damage while fighting near own keep.
static func _banner_mult(attacker: Node) -> float:
	if attacker == null:
		return 1.0
	if not attacker.has_meta("match_item_table") or not attacker.has_meta("match_item_levels"):
		return 1.0
	var table = attacker.get_meta("match_item_table")
	var levels = attacker.get_meta("match_item_levels")
	if table == null or not (levels is Dictionary) or not table.has_method("banner_damage_mult"):
		return 1.0
	var mult: float = float(table.call("banner_damage_mult", levels))
	if mult <= 1.001:
		return 1.0
	if not attacker.has_meta("match_item_keep_pos"):
		return 1.0
	var keep: Vector2 = attacker.get_meta("match_item_keep_pos")
	if attacker is Node2D and (attacker as Node2D).global_position.distance_to(keep) > 300.0:
		return 1.0
	return mult


static func _allies_of(attacker: Node) -> Array:
	var out: Array = []
	if attacker == null or attacker.get_tree() == null:
		return out
	# Lane battle: same team among battle_units.
	if attacker.is_in_group("battle_units") and attacker.get("team") != null:
		var my_team: int = int(attacker.get("team"))
		for n in attacker.get_tree().get_nodes_in_group("battle_units"):
			if n == null or n == attacker:
				continue
			if int(n.get("team")) != my_team:
				continue
			if n is Combatant and not (n as Combatant).is_dead:
				out.append(n)
		return out
	for n in attacker.get_tree().get_nodes_in_group("demo_units"):
		if n == null or n == attacker:
			continue
		if n is Combatant and not (n as Combatant).is_dead:
			out.append(n)
	return out


static func _target_is_mounted(target: Combatant) -> bool:
	if target == null:
		return false
	if target.has_method("get_effective"):
		var eff: EffectiveStats = target.call("get_effective")
		if eff != null:
			return eff.has_tag("mounted")
	return false


static func _cleave(attacker: Node, target: Combatant, eff: EffectiveStats, _ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var mult := float(params.get("damage_mult", 1.4))
	var stun := float(params.get("stun_duration", 1.25))
	var dmg := DamageFormula.physical_damage(_offense_stat(eff, target, attacker), target.get_defence(), mult)
	dmg = _deal(attacker, target, eff, dmg, false)
	target.apply_stun(stun)
	return {"ok": true, "damage": dmg, "healed": 0, "notes": "Cleave + stun %.1fs" % stun, "is_special": false}


static func _soul_siphon(attacker: Node, target: Combatant, eff: EffectiveStats, ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var heal_ratio := float(params.get("heal_ratio", 0.5))
	var dmg := DamageFormula.special_damage(ability.power, target.get_special_defence())
	dmg = _deal(attacker, target, eff, dmg, true)
	var healed := int(round(dmg * heal_ratio))
	if attacker.has_method("heal"):
		attacker.heal(healed)
	return {"ok": true, "damage": dmg, "healed": healed, "notes": "Soul Siphon +%d HP" % healed, "is_special": true}


static func _piercing_bolt(attacker: Node, target: Combatant, eff: EffectiveStats, ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var pierce := float(params.get("pierce", 0.5))
	var dmg := DamageFormula.special_damage(ability.power, target.get_special_defence(), 1.0, pierce)
	dmg = _deal(attacker, target, eff, dmg, true)
	return {"ok": true, "damage": dmg, "healed": 0, "notes": "Piercing Bolt (%.0f%% pierce)" % (pierce * 100.0), "is_special": true}


static func _parry_riposte(attacker: Node, target: Combatant, eff: EffectiveStats, _ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var def_bonus := int(params.get("defence_bonus", 12))
	var buff_time := float(params.get("buff_duration", 2.5))
	var riposte_mult := float(params.get("riposte_mult", 1.25))
	if attacker.has_method("apply_defence_bonus"):
		attacker.apply_defence_bonus(def_bonus, buff_time)
	var dmg := DamageFormula.physical_damage(_offense_stat(eff, target, attacker), target.get_defence(), riposte_mult)
	dmg = _deal(attacker, target, eff, dmg, false)
	return {"ok": true, "damage": dmg, "healed": 0, "notes": "Parry (+%d DEF) + Riposte" % def_bonus, "is_special": false}


static func _backstab(attacker: Node, target: Combatant, eff: EffectiveStats, _ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var mult := float(params.get("damage_mult", 1.75))
	if target.is_stunned():
		mult += float(params.get("stun_bonus", 0.35))
	var dmg := DamageFormula.physical_damage(_offense_stat(eff, target, attacker), target.get_defence(), mult)
	dmg = _deal(attacker, target, eff, dmg, false)
	return {"ok": true, "damage": dmg, "healed": 0, "notes": "Backstab x%.2f" % mult, "is_special": false}


static func _stone_slam(attacker: Node, target: Combatant, eff: EffectiveStats, _ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var mult := float(params.get("damage_mult", 1.3))
	var stun := float(params.get("stun_duration", 1.5))
	var dmg := DamageFormula.physical_damage(_offense_stat(eff, target, attacker), target.get_defence(), mult)
	dmg = _deal(attacker, target, eff, dmg, false)
	target.apply_stun(stun)
	return {"ok": true, "damage": dmg, "healed": 0, "notes": "Stone Slam stun %.1fs" % stun, "is_special": false}


static func _armor_break(attacker: Node, target: Combatant, eff: EffectiveStats, _ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var mult := float(params.get("damage_mult", 1.2))
	var shred := int(params.get("defence_shred", 10))
	var duration := float(params.get("shred_duration", 4.0))
	var dmg := DamageFormula.physical_damage(_offense_stat(eff, target, attacker), target.get_defence(), mult)
	dmg = _deal(attacker, target, eff, dmg, false)
	target.apply_defence_penalty(shred, duration)
	return {"ok": true, "damage": dmg, "healed": 0, "notes": "Armor Break -%d DEF" % shred, "is_special": false}


static func _spirit_blessing(attacker: Node, target: Combatant, eff: EffectiveStats, ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var heal_amt := int(params.get("heal", 28))
	var atk_buff := int(params.get("attack_buff", 4))
	var buff_time := float(params.get("buff_duration", 4.0))
	var healed_total := 0
	# Heal self + allies; still poke the dummy lightly with special damage.
	if attacker.has_method("heal"):
		attacker.heal(heal_amt)
		healed_total += heal_amt
	for ally in _allies_of(attacker):
		if ally.has_method("heal"):
			ally.heal(heal_amt)
			healed_total += heal_amt
		if ally.has_method("apply_attack_bonus"):
			ally.apply_attack_bonus(atk_buff, buff_time)
	if attacker.has_method("apply_attack_bonus"):
		attacker.apply_attack_bonus(atk_buff, buff_time)
	var dmg := DamageFormula.special_damage(ability.power, target.get_special_defence(), 0.6)
	dmg = _deal(attacker, target, eff, dmg, true)
	return {
		"ok": true,
		"damage": dmg,
		"healed": healed_total,
		"notes": "Spirit Blessing heal %d / +%d ATK" % [heal_amt, atk_buff],
		"is_special": true,
	}


static func _aimed_shot(attacker: Node, target: Combatant, eff: EffectiveStats, _ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var mult := float(params.get("damage_mult", 1.55))
	var pierce := float(params.get("pierce", 0.25))
	var dmg := DamageFormula.physical_damage(_offense_stat(eff, target, attacker), target.get_defence(), mult, pierce)
	dmg = _deal(attacker, target, eff, dmg, false)
	return {"ok": true, "damage": dmg, "healed": 0, "notes": "Aimed Shot", "is_special": false}


static func _wolf_pounce(attacker: Node, target: Combatant, eff: EffectiveStats, _ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var mult := float(params.get("damage_mult", 1.5))
	var dmg := DamageFormula.physical_damage(_offense_stat(eff, target, attacker), target.get_defence(), mult)
	dmg = _deal(attacker, target, eff, dmg, false)
	return {"ok": true, "damage": dmg, "healed": 0, "notes": "Wolf Pounce", "is_special": false}


static func _cannon_blast(attacker: Node, target: Combatant, eff: EffectiveStats, _ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var mult := float(params.get("damage_mult", 1.6))
	var splash := float(params.get("splash_mult", 0.45))
	var main := DamageFormula.physical_damage(_offense_stat(eff, target, attacker), target.get_defence(), mult)
	var splash_dmg := DamageFormula.physical_damage(_offense_stat(eff, target, attacker), target.get_defence(), splash)
	var dealt := _deal(attacker, target, eff, main + splash_dmg, false)
	return {
		"ok": true,
		"damage": dealt,
		"healed": 0,
		"notes": "Cannon Blast %d+%d splash" % [main, splash_dmg],
		"is_special": false,
	}


static func _crystal_barrage(attacker: Node, target: Combatant, eff: EffectiveStats, ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var pierce := float(params.get("pierce", 0.65))
	var dmg := DamageFormula.special_damage(ability.power, target.get_special_defence(), 1.0, pierce)
	dmg = _deal(attacker, target, eff, dmg, true)
	return {"ok": true, "damage": dmg, "healed": 0, "notes": "Crystal Barrage (%.0f%% pierce)" % (pierce * 100.0), "is_special": true}


static func _skewering_thrust(attacker: Node, target: Combatant, eff: EffectiveStats, _ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var mult := float(params.get("damage_mult", 1.25))
	if _target_is_mounted(target):
		mult += float(params.get("mounted_bonus", 0.5))
	var dmg := DamageFormula.physical_damage(_offense_stat(eff, target, attacker), target.get_defence(), mult)
	dmg = _deal(attacker, target, eff, dmg, false)
	var note := "Skewer"
	if _target_is_mounted(target):
		note = "Skewer (vs mounted)"
	return {"ok": true, "damage": dmg, "healed": 0, "notes": note, "is_special": false}


static func _holy_mend(attacker: Node, target: Combatant, eff: EffectiveStats, ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var heal_amt := int(params.get("heal", 35))
	var healed_total := 0
	if attacker.has_method("heal"):
		attacker.heal(heal_amt)
		healed_total += heal_amt
	# Also mend the most wounded ally.
	var lowest: Combatant = null
	var lowest_ratio := 2.0
	for ally in _allies_of(attacker):
		var c: Combatant = ally
		var ratio := float(c.hp) / float(maxi(1, c.max_hp))
		if ratio < lowest_ratio:
			lowest_ratio = ratio
			lowest = c
	if lowest != null and lowest.has_method("heal"):
		lowest.heal(heal_amt)
		healed_total += heal_amt
	var dmg := DamageFormula.special_damage(ability.power, target.get_special_defence(), 0.75)
	dmg = _deal(attacker, target, eff, dmg, true)
	return {
		"ok": true,
		"damage": dmg,
		"healed": healed_total,
		"notes": "Holy Mend +%d HP" % healed_total,
		"is_special": true,
	}


static func _rampage(attacker: Node, target: Combatant, eff: EffectiveStats, _ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var mult := float(params.get("damage_mult", 1.45))
	var atk_buff := int(params.get("attack_buff", 8))
	var buff_time := float(params.get("buff_duration", 5.0))
	if attacker.has_method("apply_attack_bonus"):
		attacker.apply_attack_bonus(atk_buff, buff_time)
	var dmg := DamageFormula.physical_damage(_offense_stat(eff, target, attacker), target.get_defence(), mult)
	dmg = _deal(attacker, target, eff, dmg, false)
	return {"ok": true, "damage": dmg, "healed": 0, "notes": "Rampage +%d ATK" % atk_buff, "is_special": false}


static func _lance_charge(attacker: Node, target: Combatant, eff: EffectiveStats, _ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var mult := float(params.get("damage_mult", 1.9))
	var dmg := DamageFormula.physical_damage(_offense_stat(eff, target, attacker), target.get_defence(), mult)
	dmg = _deal(attacker, target, eff, dmg, false)
	return {"ok": true, "damage": dmg, "healed": 0, "notes": "Lance Charge", "is_special": false}


static func _passive_param(eff: EffectiveStats, passive_id: String, key: String, default_value: Variant) -> Variant:
	for item in eff.passives:
		if item.passive_id == passive_id:
			return item.passive_params.get(key, default_value)
	return default_value
