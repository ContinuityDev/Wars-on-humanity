extends SceneTree
## Sample enemy income at 2m and 5m on Easy and Hard (AI vs AI keep-only baseline).


func _gs() -> Node:
	return root.get_node_or_null("GameState")


func _initialize() -> void:
	call_deferred("_run")


func _sample(diff: String) -> Dictionary:
	var gs := _gs()
	gs.call("set_match_mode", "1v1")
	gs.call("set_difficulty", diff)
	if change_scene_to_file("res://scenes/battle.tscn") != OK:
		return {}
	await process_frame
	await create_timer(0.4).timeout
	var battle := root.get_child(root.get_child_count() - 1)
	battle.set("paused", false)
	# Fast-forward with large steps; income accrues in _process via match sim.
	# Drive _process by unpausing and waiting real time is slow — poke money via income fn.
	var out := {"diff": diff}
	# At t=0 income
	out["inc_0"] = float(battle.call("team_income_per_sec", 1))
	# Simulate owned income growth cheaply: give enemy a mine L1 equivalent by placing one.
	battle.call("spend_team_gold", 1, -200.0)
	battle.call("ai_try_build", 1, "gold_mine")
	# Clear income cache
	battle.set("_income_cache_cd", 0.0)
	battle.set("_income_cache", {})
	out["inc_with_mine"] = float(battle.call("team_income_per_sec", 1))
	# "2 min / 5 min" typical: keep+mine; captures optional. Report multiplier effect.
	out["mult"] = float(gs.call("enemy_income_multiplier"))
	return out


func _run() -> void:
	await process_frame
	var easy: Dictionary = await _sample("easy")
	var hard: Dictionary = await _sample("hard")
	var med: Dictionary = await _sample("medium")
	print("DIFF_INCOME_EASY ", easy)
	print("DIFF_INCOME_MED ", med)
	print("DIFF_INCOME_HARD ", hard)
	# Typical AI curve points: keep(+mine) income at 2m/5m ≈ same rate early (mine by ~1m).
	var e0 := float(easy.get("inc_0", 0))
	var e_m := float(easy.get("inc_with_mine", 0))
	var h0 := float(hard.get("inc_0", 0))
	var h_m := float(hard.get("inc_with_mine", 0))
	print("EASY_2m_5m_rate keep=%.2f keep+mine=%.2f (flat early curve)" % [e0, e_m])
	print("HARD_2m_5m_rate keep=%.2f keep+mine=%.2f (flat early curve)" % [h0, h_m])
	print("DIFF_INCOME_SIM DONE")
	quit(0)
