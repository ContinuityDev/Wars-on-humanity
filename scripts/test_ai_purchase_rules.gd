extends SceneTree
## Headless: AI cannot spawn over supply or without gold; gold never goes negative.


func _gs() -> Node:
	return root.get_node_or_null("GameState")


func _initialize() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	push_error("FAIL: " + msg)
	print("TEST_AI_PURCHASE_RULES FAIL: ", msg)
	quit(1)


func _ok(msg: String) -> void:
	print("OK: ", msg)


func _run() -> void:
	await process_frame
	var gs := _gs()
	if gs == null:
		_fail("GameState missing")
		return
	gs.call("set_match_mode", "1v1")
	gs.call("set_difficulty", "medium")
	if change_scene_to_file("res://scenes/battle.tscn") != OK:
		_fail("battle scene")
		return
	await process_frame
	await create_timer(0.6).timeout
	var battle := root.get_child(root.get_child_count() - 1)
	if battle == null:
		_fail("no battle")
		return
	battle.set("paused", true) # freeze AI ticks while we poke purchases

	# --- Supply cap: fill team 1 to cap with free forced wolves, then purchases must fail ---
	var cap: int = int(battle.call("team_supply_cap", 1))
	if cap < 1:
		_fail("cap < 1")
		return
	var spawned := 0
	while int(battle.call("team_supply_used", 1)) < cap:
		var before_used: int = int(battle.call("team_supply_used", 1))
		# force=true bypasses supply gate so we can fill to exact cap for the test.
		var ok_force: bool = bool(battle.call("_spawn_unit", "goblin_wolf_rider", 1, [], 0, true))
		if not ok_force:
			_fail("force spawn failed while filling (used=%d cap=%d)" % [before_used, cap])
			return
		spawned += 1
		if spawned > cap + 5:
			_fail("spawn loop runaway")
			return
	_ok("filled AI to supply %d/%d with %d wolves" % [
		int(battle.call("team_supply_used", 1)), cap, spawned
	])

	# Give plenty of gold — still must not spawn over cap.
	battle.call("spend_team_gold", 1, -5000.0)
	var gold_at_cap: float = float(battle.call("team_gold", 1))
	if bool(battle.call("can_buy_unit", 1, "goblin_wolf_rider")):
		_fail("can_buy_unit true at full supply")
		return
	if bool(battle.call("try_buy_unit", 1, "goblin_wolf_rider", [], 0)):
		_fail("try_buy_unit succeeded at full supply")
		return
	if bool(battle.call("ai_try_spawn", 1, 5.0)):
		_fail("ai_try_spawn succeeded at full supply")
		return
	if float(battle.call("team_gold", 1)) + 0.01 < gold_at_cap:
		_fail("gold deducted on rejected supply-capped buy")
		return
	if int(battle.call("team_supply_used", 1)) > cap:
		_fail("supply used exceeded cap")
		return
	_ok("AI at cap cannot spawn (gold untouched)")

	# --- Insufficient gold: clear some supply room by killing units conceptually via free gold=0 ---
	# Reset team 1 money to near-zero and free one supply by not needed — set gold to 3.
	# Kill isn't easy; instead spend down to 3g and try a 9g wolf with supply remaining.
	# Free one slot: force-spawn is full; upgrade keep wouldn't free slots. Despawn one unit.
	var freed := false
	for u in battle.get_tree().get_nodes_in_group("battle_units"):
		if u is CharacterActor and int(u.get("team")) == 1 and not (u as CharacterActor).is_dead:
			(u as CharacterActor).is_dead = true
			(u as CharacterActor).hp = 0
			u.queue_free()
			freed = true
			break
	await process_frame
	await process_frame
	if not freed:
		_fail("could not free a unit for gold test")
		return
	# Drain gold to 3.
	var g: float = float(battle.call("team_gold", 1))
	battle.call("spend_team_gold", 1, g - 3.0)
	if absf(float(battle.call("team_gold", 1)) - 3.0) > 0.5:
		# spend may clamp; set directly
		var tm = battle.get("team_money")
		tm[1] = 3.0
		battle.set("team_money", tm)
		battle.set("enemy_money", 3.0)
	if bool(battle.call("can_buy_unit", 1, "goblin_wolf_rider")):
		_fail("can_buy_unit true with only 3 gold")
		return
	if bool(battle.call("try_buy_unit", 1, "goblin_wolf_rider", [], 0)):
		_fail("try_buy_unit succeeded with 3 gold")
		return
	if float(battle.call("team_gold", 1)) < -0.01:
		_fail("gold went negative")
		return
	if float(battle.call("team_gold", 1)) + 0.01 < 2.5:
		_fail("gold reduced on rejected poor buy")
		return
	_ok("AI with insufficient gold cannot spawn; gold stays >= 0")

	# Direct overspend refusal
	var tm2 = battle.get("team_money")
	tm2[1] = 5.0
	battle.set("team_money", tm2)
	if bool(battle.call("spend_team_gold", 1, 9.0)):
		_fail("spend_team_gold allowed overspend")
		return
	if float(battle.call("team_gold", 1)) < -0.01:
		_fail("gold negative after refused spend")
		return
	_ok("spend_team_gold refuses overspend")

	# Successful paid buy deducts exact cost
	tm2 = battle.get("team_money")
	tm2[1] = 50.0
	battle.set("team_money", tm2)
	var before := float(battle.call("team_gold", 1))
	if not bool(battle.call("try_buy_unit", 1, "goblin_wolf_rider", [], 0)):
		_fail("expected successful wolf buy")
		return
	var after := float(battle.call("team_gold", 1))
	if absf((before - after) - 9.0) > 0.1:
		_fail("wolf buy did not deduct 9g (before=%.1f after=%.1f)" % [before, after])
		return
	if after < -0.01:
		_fail("gold negative after buy")
		return
	_ok("successful buy deducts real cost")

	print("TEST_AI_PURCHASE_RULES PASS")
	quit(0)
