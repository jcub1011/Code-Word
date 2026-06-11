## Headless FSM integration test. Run:
##   godot --headless --path <project> --script res://tests/test_game.gd
## Exercises CwContext/CwState directly (no network/UI): start -> setup -> clue -> discussion ->
## reveal -> ... -> game over, asserting transitions and basic scoring.
extends SceneTree

var _fail := 0


func _initialize() -> void:
	print("OS.has_feature('editor') = ", OS.has_feature("editor"))
	test_full_game()
	test_role_distribution()
	test_clue_validation()
	test_disconnect()
	test_ui_render()
	if _fail == 0:
		print("\n[TEST] ALL PASSED")
	else:
		printerr("\n[TEST] %d FAILURE(S)" % _fail)
	quit(0 if _fail == 0 else 1)


func ok(cond: bool, msg: String) -> void:
	if cond:
		print("  ok: ", msg)
	else:
		_fail += 1
		printerr("  FAIL: ", msg)


func _make_ctx(ids: Array) -> CwContext:
	var state := CwState.new()
	state.host_id = ids[0]
	for pid in ids:
		var p := CwPlayerState.new()
		p.id = pid
		p.display_name = pid.to_upper()
		p.is_playing = true
		p.connected = true
		state.players[pid] = p
		state.game_scores[pid] = 0
	var ctx := CwContext.new(state)
	ctx.rng.seed = 424242
	return ctx


func _force_expire(ctx: CwContext) -> void:
	ctx.state.phase_ends_at_ticks = 1  # in the past relative to get_ticks_msec()
	ctx.tick(Time.get_ticks_msec())


func test_full_game() -> void:
	print("\n[TEST] full game (4 players)")
	var ctx := _make_ctx(["h", "a", "b", "c"])
	ctx.state.settings["total_games"] = 1

	ok(ctx.start_game() == "", "start_game accepted")
	ok(ctx.state.phase == CW.PHASE_SETUP, "phase == setup")
	ok(ctx.state.turn_order.size() == 4, "4 participants in turn order")
	# roles dealt: 3 agents + 1 insider for 4p
	var roles := {}
	for p in ctx.game_players():
		roles[p.role] = int(roles.get(p.role, 0)) + 1
	ok(roles.get(CW.ROLE_AGENT, 0) == 3 and roles.get(CW.ROLE_INSIDER, 0) == 1, "3 agents + 1 insider dealt")
	ok(ctx.state.word_pair.size() == 2, "word pair selected")

	_force_expire(ctx)  # setup -> clue
	ok(ctx.state.phase == CW.PHASE_CLUE, "phase == clue after setup timeout")

	# Submit clues in turn order until discussion.
	var guard := 0
	var i := 0
	while ctx.state.phase == CW.PHASE_CLUE and guard < 20:
		var cur: String = ctx.state.current_player_id()
		var err: String = ctx.handle_intent(cur, CW.INTENT_SUBMIT_CLUE, {"clue": "cluexx%d" % i})
		ok(err == "", "clue accepted from %s" % cur)
		i += 1
		guard += 1
	ok(ctx.state.phase == CW.PHASE_DISCUSSION, "phase == discussion after all clues")
	ok(ctx.state.current_round_clues.size() == 4, "4 clues recorded")

	# Everyone votes for the same victim (alive[0]); victim votes someone else -> clean elimination.
	var alive: Array = ctx.alive_players()
	var victim: String = alive[0].id
	var other: String = alive[1].id
	for p in alive:
		var target: String = other if p.id == victim else victim
		ok(ctx.handle_intent(p.id, CW.INTENT_CAST_VOTE, {"target_id": target}) == "", "vote cast by %s" % p.id)
	for p in alive:
		ctx.handle_intent(p.id, CW.INTENT_LOCK_IN_VOTE, {})
	ok(ctx.state.phase == CW.PHASE_REVEAL, "phase == reveal after all locked in")
	ok(ctx.state.last_elimination != null and not ctx.state.last_elimination.was_tie, "an elimination occurred")
	ok(ctx.state.get_player(victim).is_eliminated, "victim eliminated")

	# Drive ticks until the game ends (reveal -> clue -> ... -> game over).
	guard = 0
	while ctx.state.phase != CW.PHASE_GAME_OVER and guard < 200:
		match ctx.state.phase:
			CW.PHASE_CLUE:
				var cur: String = ctx.state.current_player_id()
				ctx.handle_intent(cur, CW.INTENT_SUBMIT_CLUE, {"clue": "kx%d" % guard})
			CW.PHASE_DISCUSSION:
				var al: Array = ctx.alive_players()
				var v: String = al[0].id
				var o: String = al[1].id
				for p in al:
					ctx.handle_intent(p.id, CW.INTENT_CAST_VOTE, {"target_id": (o if p.id == v else v)})
				for p in al:
					ctx.handle_intent(p.id, CW.INTENT_LOCK_IN_VOTE, {})
			_:
				_force_expire(ctx)
		guard += 1
	ok(ctx.state.phase == CW.PHASE_GAME_OVER, "reached game over")
	ok(ctx.state.win_result != null, "win result set")
	var total := 0
	for pid in ctx.state.game_scores:
		total += int(ctx.state.game_scores[pid])
	ok(ctx.state.game_scores.size() == 4, "cumulative scores recorded for all players")
	print("  win_result=", ctx.state.win_result, " scores=", ctx.state.game_scores)


func test_role_distribution() -> void:
	print("\n[TEST] role distribution")
	ok(CwContext.get_role_distribution(4) == [3, 1, 0], "4p = 3A/1I/0Inf")
	ok(CwContext.get_role_distribution(5) == [3, 1, 1], "5p = 3A/1I/1Inf")
	ok(CwContext.get_role_distribution(8) == [5, 2, 1], "8p = 5A/2I/1Inf")


func _leave(ctx: CwContext, pid: String) -> void:
	# Mirror GameHost.on_player_left's marking before delegating to the context.
	var p: CwPlayerState = ctx.state.get_player(pid)
	if p != null:
		p.connected = false
		p.is_eliminated = true
	ctx.handle_player_left(pid)


func test_disconnect() -> void:
	print("\n[TEST] disconnect handling")
	var ctx := _make_ctx(["h", "a", "b", "c"])
	ctx.start_game()
	_force_expire(ctx)  # -> clue
	var g := 0
	while ctx.state.phase == CW.PHASE_CLUE and g < 20:
		ctx.handle_intent(ctx.state.current_player_id(), CW.INTENT_SUBMIT_CLUE, {"clue": "dc%d" % g}); g += 1
	ok(ctx.state.phase == CW.PHASE_DISCUSSION, "in discussion with 4 alive")

	# One alive player casts a vote for 'a', then 'a' disconnects -> that vote is voided.
	var voter := "b" if ctx.state.get_player("b") != null else "c"
	ctx.handle_intent(voter, CW.INTENT_CAST_VOTE, {"target_id": "a"})
	_leave(ctx, "a")
	ok(not ctx.state.turn_order.has("a"), "leaver removed from turn order")
	ok(ctx.state.get_player(voter).vote_target_id == "", "vote targeting the leaver was voided")
	ok(ctx.state.phase != CW.PHASE_GAME_OVER, "3 alive -> game continues")

	# A second disconnect drops to 2 alive -> game auto-ends.
	_leave(ctx, "b")
	ok(ctx.state.phase == CW.PHASE_GAME_OVER, "<=2 alive -> game over")


func _render_panel(path: String, view: Dictionary) -> void:
	var panel = load(path).new()
	panel._build()        # create widgets without needing the SceneTree
	panel.render(view)    # exercise the real render path against a real projected view
	panel.free()


func test_ui_render() -> void:
	print("\n[TEST] ui render (real projected views)")
	var ctx := _make_ctx(["h", "a", "b", "c"])
	ctx.state.settings["total_games"] = 1
	_render_panel("res://ui/phases/lobby_phase.gd", CwProjector.project_for(ctx.state, "h"))

	ctx.start_game()
	_render_panel("res://ui/phases/setup_phase.gd", CwProjector.project_for(ctx.state, ctx.state.turn_order[0]))

	_force_expire(ctx)  # -> clue
	_render_panel("res://ui/phases/clue_phase.gd", CwProjector.project_for(ctx.state, ctx.state.current_player_id()))
	_render_panel("res://ui/phases/clue_phase.gd", CwProjector.project_for(ctx.state, "h"))  # spectator

	var g := 0
	while ctx.state.phase == CW.PHASE_CLUE and g < 20:
		ctx.handle_intent(ctx.state.current_player_id(), CW.INTENT_SUBMIT_CLUE, {"clue": "uiclue%d" % g}); g += 1
	_render_panel("res://ui/phases/discussion_phase.gd", CwProjector.project_for(ctx.state, ctx.state.turn_order[0]))

	var alive: Array = ctx.alive_players()
	var v: String = alive[0].id
	var o: String = alive[1].id
	for p in alive:
		ctx.handle_intent(p.id, CW.INTENT_CAST_VOTE, {"target_id": (o if p.id == v else v)})
	for p in alive:
		ctx.handle_intent(p.id, CW.INTENT_LOCK_IN_VOTE, {})
	_render_panel("res://ui/phases/reveal_phase.gd", CwProjector.project_for(ctx.state, v))

	# Reveal -> continue_or_end (non-tie elimination), then render that panel.
	_force_expire(ctx)
	if ctx.state.phase == CW.PHASE_CONTINUE_OR_END:
		_render_panel("res://ui/phases/continue_or_end_phase.gd", CwProjector.project_for(ctx.state, ctx.alive_players()[0].id))

	g = 0
	while ctx.state.phase != CW.PHASE_GAME_OVER and g < 200:
		match ctx.state.phase:
			CW.PHASE_CLUE:
				ctx.handle_intent(ctx.state.current_player_id(), CW.INTENT_SUBMIT_CLUE, {"clue": "z%d" % g})
			CW.PHASE_DISCUSSION:
				var al: Array = ctx.alive_players()
				var vv: String = al[0].id
				var oo: String = al[1].id
				for p in al:
					ctx.handle_intent(p.id, CW.INTENT_CAST_VOTE, {"target_id": (oo if p.id == vv else vv)})
				for p in al:
					ctx.handle_intent(p.id, CW.INTENT_LOCK_IN_VOTE, {})
			_:
				_force_expire(ctx)
		g += 1
	_render_panel("res://ui/phases/game_over_phase.gd", CwProjector.project_for(ctx.state, "h"))
	ok(ctx.state.phase == CW.PHASE_GAME_OVER, "all phase panels rendered without crashing")


func test_clue_validation() -> void:
	print("\n[TEST] clue validation")
	var ctx := _make_ctx(["h", "a", "b", "c"])
	ctx.start_game()
	_force_expire(ctx)  # -> clue
	var cur: String = ctx.state.current_player_id()
	ok(ctx.handle_intent(cur, CW.INTENT_SUBMIT_CLUE, {"clue": ""}) != "", "empty clue rejected")
	ok(ctx.handle_intent(cur, CW.INTENT_SUBMIT_CLUE, {"clue": "x".repeat(60)}) != "", "too-long clue rejected")
	var not_turn := "a" if cur != "a" else "b"
	ok(ctx.handle_intent(not_turn, CW.INTENT_SUBMIT_CLUE, {"clue": "nope"}) != "", "out-of-turn clue rejected")
	ok(ctx.handle_intent(cur, CW.INTENT_SUBMIT_CLUE, {"clue": "valid1"}) == "", "valid clue accepted")
	var nxt: String = ctx.state.current_player_id()
	ok(ctx.handle_intent(nxt, CW.INTENT_SUBMIT_CLUE, {"clue": "valid1"}) != "", "duplicate clue rejected")
