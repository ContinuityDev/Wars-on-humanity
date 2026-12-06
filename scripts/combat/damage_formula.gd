class_name DamageFormula
extends RefCounted
## Shared damage math for basic attacks and specials.
##
## Physical (basic attacks, physical abilities):
##   damage = max(1, round(attack - defence * 0.5)) * multiplier
##
## Special / magic:
##   damage = max(1, round(power - special_defence * 0.5)) * multiplier
##
## Optional pierce (0..1) ignores that fraction of the relevant defence.

static func physical_damage(attack: float, defence: float, multiplier: float = 1.0, pierce: float = 0.0) -> int:
	var effective_def := defence * (1.0 - clampf(pierce, 0.0, 1.0))
	return maxi(1, int(round((attack - effective_def * 0.5) * multiplier)))


static func special_damage(power: float, special_defence: float, multiplier: float = 1.0, pierce: float = 0.0) -> int:
	var effective_sdef := special_defence * (1.0 - clampf(pierce, 0.0, 1.0))
	return maxi(1, int(round((power - effective_sdef * 0.5) * multiplier)))
