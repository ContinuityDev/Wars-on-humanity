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
	# First-hit bonus passive
	if attacker.has_method("consume_first_hit_bonus"):
		var bonus := float(attacker.call("consume_first_hit_bonus"))
		if bonus > 0.0:
			mult += bonus
			notes = "first-hit basic"

	var dmg := DamageFormula.physical_damage(eff.attack, target.get_defence(), mult)
	target.take_damage(dmg, false, attacker)
	result.ok = true
	result.damage = dmg
	result.notes = notes

	# Lifesteal on basic attacks
	var leech: float = float(_passive_param(eff, "lifesteal_basic", "ratio", 0.0))
	if leech > 0.0 and attacker.has_method("heal"):
		var healed: int = int(round(float(dmg) * leech))
		if healed > 0:
			attacker.heal(healed)
			result.healed = healed
			result.notes += " +%d HP" % healed
	return result


static func _cleave(attacker: Node, target: Combatant, eff: EffectiveStats, _ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var mult := float(params.get("damage_mult", 1.4))
	var stun := float(params.get("stun_duration", 1.25))
	var dmg := DamageFormula.physical_damage(eff.attack, target.get_defence(), mult)
	target.take_damage(dmg, false, attacker)
	target.apply_stun(stun)
	return {
		"ok": true,
		"damage": dmg,
		"healed": 0,
		"notes": "Cleave + stun %.1fs" % stun,
		"is_special": false,
	}


static func _soul_siphon(attacker: Node, target: Combatant, _eff: EffectiveStats, ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var heal_ratio := float(params.get("heal_ratio", 0.5))
	var dmg := DamageFormula.special_damage(ability.power, target.get_special_defence())
	target.take_damage(dmg, true, attacker)
	var healed := int(round(dmg * heal_ratio))
	if attacker.has_method("heal"):
		attacker.heal(healed)
	return {
		"ok": true,
		"damage": dmg,
		"healed": healed,
		"notes": "Soul Siphon +%d HP" % healed,
		"is_special": true,
	}


static func _piercing_bolt(attacker: Node, target: Combatant, _eff: EffectiveStats, ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var pierce := float(params.get("pierce", 0.5))
	var dmg := DamageFormula.special_damage(ability.power, target.get_special_defence(), 1.0, pierce)
	target.take_damage(dmg, true, attacker)
	return {
		"ok": true,
		"damage": dmg,
		"healed": 0,
		"notes": "Piercing Bolt (%.0f%% pierce)" % (pierce * 100.0),
		"is_special": true,
	}


static func _parry_riposte(attacker: Node, target: Combatant, eff: EffectiveStats, _ability: SpecialAbility, params: Dictionary) -> Dictionary:
	var def_bonus := int(params.get("defence_bonus", 12))
	var buff_time := float(params.get("buff_duration", 2.5))
	var riposte_mult := float(params.get("riposte_mult", 1.25))
	if attacker.has_method("apply_defence_bonus"):
		attacker.apply_defence_bonus(def_bonus, buff_time)
	var dmg := DamageFormula.physical_damage(eff.attack, target.get_defence(), riposte_mult)
	target.take_damage(dmg, false, attacker)
	return {
		"ok": true,
		"damage": dmg,
		"healed": 0,
		"notes": "Parry (+%d DEF) + Riposte" % def_bonus,
		"is_special": false,
	}


static func _passive_param(eff: EffectiveStats, passive_id: String, key: String, default_value: Variant) -> Variant:
	for item in eff.passives:
		if item.passive_id == passive_id:
			return item.passive_params.get(key, default_value)
	return default_value
