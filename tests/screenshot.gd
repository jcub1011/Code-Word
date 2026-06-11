## Visual harness (windowed, NOT headless): drives a real game through every phase, renders each
## phase panel under the real root theme + gradient background + CRT overlay, and saves a PNG per
## phase to res://_shots/. Run:
##   Godot_v4.6.3-stable_win64.exe --path <project> --script res://tests/screenshot.gd
## (no --headless — it needs a GPU to capture pixels). Self-terminates.
extends SceneTree

var _root_ctrl: Control
var _content: MarginContainer


func _initialize() -> void:
	_shoot_all()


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
	ctx.state.phase_ends_at_ticks = 1
	ctx.tick(Time.get_ticks_msec())


func _build_root() -> void:
	get_root().size = Vector2i(720, 1280)
	var gr = load("res://ui/game_root.gd").new()
	var theme = gr._make_theme()
	gr.free()

	_root_ctrl = Control.new()
	_root_ctrl.theme = theme
	_root_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_root().add_child(_root_ctrl)

	var bg := TextureRect.new()
	bg.texture = CWStyle.gradient_texture(CWStyle.BG_TOP, CWStyle.BG_BOT)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	_root_ctrl.add_child(bg)

	_content = MarginContainer.new()
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		_content.add_theme_constant_override(side, 16)
	_root_ctrl.add_child(_content)

	var overlay := ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://ui/theme/crt.gdshader")
	overlay.material = mat
	_root_ctrl.add_child(overlay)


func _shoot(path: String, view: Dictionary, name: String) -> void:
	for c in _content.get_children():
		c.queue_free()
	var panel = load(path).new()
	_content.add_child(panel)   # _ready -> _build
	panel.render(view)
	for i in 40:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := get_root().get_texture().get_image()
	img.save_png("res://_shots/%s.png" % name)
	print("  shot: ", name)


func _shoot_all() -> void:
	DirAccess.make_dir_recursive_absolute("res://_shots")
	_build_root()
	await process_frame

	var ctx := _make_ctx(["h", "a", "b", "c"])
	ctx.state.settings["total_games"] = 1
	await _shoot("res://ui/phases/lobby_phase.gd", CwProjector.project_for(ctx.state, "h"), "1_lobby")

	ctx.start_game()
	await _shoot("res://ui/phases/setup_phase.gd", CwProjector.project_for(ctx.state, ctx.state.turn_order[0]), "2_setup")

	_force_expire(ctx)  # -> clue
	await _shoot("res://ui/phases/clue_phase.gd", CwProjector.project_for(ctx.state, ctx.state.current_player_id()), "3_clue")

	var g := 0
	while ctx.state.phase == CW.PHASE_CLUE and g < 20:
		ctx.handle_intent(ctx.state.current_player_id(), CW.INTENT_SUBMIT_CLUE, {"clue": "uiclue%d" % g}); g += 1
	await _shoot("res://ui/phases/discussion_phase.gd", CwProjector.project_for(ctx.state, ctx.state.turn_order[0]), "4_discussion")

	var alive: Array = ctx.alive_players()
	var v: String = alive[0].id
	var o: String = alive[1].id
	for p in alive:
		ctx.handle_intent(p.id, CW.INTENT_CAST_VOTE, {"target_id": (o if p.id == v else v)})
	for p in alive:
		ctx.handle_intent(p.id, CW.INTENT_LOCK_IN_VOTE, {})
	await _shoot("res://ui/phases/reveal_phase.gd", CwProjector.project_for(ctx.state, v), "5_reveal")

	_force_expire(ctx)
	if ctx.state.phase == CW.PHASE_CONTINUE_OR_END:
		await _shoot("res://ui/phases/continue_or_end_phase.gd", CwProjector.project_for(ctx.state, ctx.alive_players()[0].id), "6_continue_or_end")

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
	await _shoot("res://ui/phases/game_over_phase.gd", CwProjector.project_for(ctx.state, "h"), "7_game_over")

	print("[SHOTS] done")
	quit(0)
