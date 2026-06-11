## DiscussionPhase — discuss clues, select + lock a vote, optionally vote to end/skip; host may
## force advance. Ports DiscussionPhase.razor.
extends PhasePanel

var _banner_panel: PanelContainer
var _banner_lbl: Label
var _clues: Label
var _vote_grid: GridContainer
var _lock_btn: Button
var _end_btn: Button
var _skip_btn: Button
var _advance_btn: Button
var _status: Label


func _build() -> void:
	var col := mount_card(CWStyle.WHITE, false, 560)

	_banner_panel = PanelContainer.new()
	_banner_lbl = Label.new()
	_banner_lbl.add_theme_font_override("font", CWStyle.font_mono())
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_panel.add_child(_banner_lbl)
	col.add_child(_banner_panel)

	col.add_child(caption("// CLUES"))
	_clues = Label.new()
	_clues.add_theme_color_override("font_color", CWStyle.FG)
	_clues.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_clues)

	col.add_child(caption("// VOTE TO ELIMINATE"))
	# Vote targets reflow into 1–3 columns by width (Blazor's `auto-fill minmax(140px)`).
	_vote_grid = GridContainer.new()
	_vote_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vote_grid.add_theme_constant_override("h_separation", 6)
	_vote_grid.add_theme_constant_override("v_separation", 5)
	_vote_grid.resized.connect(_update_vote_columns)
	col.add_child(_vote_grid)

	# HFlowContainer so the action buttons wrap onto extra rows on a narrow phone instead of forcing
	# the card wider than the screen.
	var btn_row := HFlowContainer.new()
	btn_row.add_theme_constant_override("h_separation", 6)
	btn_row.add_theme_constant_override("v_separation", 6)
	col.add_child(btn_row)
	_lock_btn = Button.new()
	_lock_btn.text = "LOCK IN"
	CWStyle.style_button(_lock_btn, CWStyle.PURPLE)
	_lock_btn.pressed.connect(func(): send(CW.INTENT_LOCK_IN_VOTE))
	btn_row.add_child(_lock_btn)
	_end_btn = Button.new()
	_end_btn.toggle_mode = true
	_end_btn.text = "END GAME"
	CWStyle.style_button(_end_btn, CWStyle.ORANGE)
	_end_btn.pressed.connect(func(): send(CW.INTENT_VOTE_END_GAME))
	btn_row.add_child(_end_btn)
	_skip_btn = Button.new()
	_skip_btn.toggle_mode = true
	_skip_btn.text = "SKIP TIME"
	_skip_btn.pressed.connect(func(): send(CW.INTENT_SKIP_TIME))
	btn_row.add_child(_skip_btn)
	_advance_btn = Button.new()
	_advance_btn.text = "FORCE VOTE"
	CWStyle.style_button(_advance_btn, CWStyle.RED)
	_advance_btn.pressed.connect(func(): send(CW.INTENT_ADVANCE_TO_VOTE))
	btn_row.add_child(_advance_btn)

	_status = caption("")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_status)


func render(p_view: Dictionary) -> void:
	super.render(p_view)
	var role := str(view.get("my_role", ""))
	var word := str(view.get("my_secret_word", ""))
	var compromised := role == CW.ROLE_INFORMANT
	_banner_panel.add_theme_stylebox_override("panel", CWStyle.banner_box(compromised))
	if compromised:
		_banner_lbl.text = "INTEL: [COMPROMISED]"
		_banner_lbl.add_theme_color_override("font_color", CWStyle.RED)
	elif role != "":
		_banner_lbl.text = "YOUR CODE WORD: %s" % word.to_upper()
		_banner_lbl.add_theme_color_override("font_color", CWStyle.GREEN)
	else:
		_banner_lbl.text = ""

	var lines: Array = []
	for c in view.get("current_round_clues", []):
		lines.append("> %s: %s" % [str(c.get("player_name", "?")), str(c.get("clue", ""))])
	_clues.text = "\n".join(lines)

	var me := my_player()
	var i_locked := bool(me.get("has_voted", false))
	var eliminated := bool(me.get("is_eliminated", false))
	var my_target := str(me.get("vote_target_id", ""))

	_rebuild_votes(my_target, i_locked or eliminated)

	_lock_btn.disabled = i_locked or eliminated or my_target == ""
	_end_btn.disabled = eliminated
	_skip_btn.disabled = eliminated
	_end_btn.set_pressed_no_signal(bool(view.get("i_voted_to_end_game", false)))
	_skip_btn.set_pressed_no_signal(bool(view.get("i_voted_to_skip_time", false)))
	_advance_btn.visible = am_host()

	var locked := 0
	var alive := 0
	for p in players():
		if not bool(p.get("is_eliminated", false)):
			alive += 1
			if bool(p.get("has_voted", false)):
				locked += 1
	_status.text = "Votes locked: %d/%d   |   End-game: %d   Skip: %d   (majority %d)" % [
		locked, alive, int(view.get("end_game_vote_count", 0)),
		int(view.get("skip_time_vote_count", 0)), int(view.get("required_majority", 0))]


## Column count by viewport breakpoint (phone 1 / tablet 2 / desktop 3). Driving this off the
## viewport — not the grid's own width — avoids a feedback loop where a multi-column grid inflates
## the card's min width past a narrow screen and prevents it from shrinking.
func _update_vote_columns() -> void:
	if _vote_grid == null:
		return
	var vw := get_viewport_rect().size.x
	var cols := 1
	if vw >= 700.0:
		cols = 3
	elif vw >= 480.0:
		cols = 2
	_vote_grid.columns = cols


func _rebuild_votes(my_target: String, locked: bool) -> void:
	_update_vote_columns()
	for c in _vote_grid.get_children():
		c.queue_free()
	for p in players():
		if bool(p.get("is_eliminated", false)):
			continue
		var pid := str(p.get("id", ""))
		if pid == my_id():
			continue
		var btn := Button.new()
		btn.toggle_mode = true
		# Vote tally for this target.
		var votes_for := 0
		for q in players():
			if str(q.get("vote_target_id", "")) == pid and bool(q.get("has_voted", false)):
				votes_for += 1
		btn.text = "%s   (%d)" % [str(p.get("display_name", "?")), votes_for]
		btn.set_pressed_no_signal(pid == my_target)
		btn.disabled = locked
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# A selected target glows red (elimination); others keep the green terminal base.
		if pid == my_target:
			CWStyle.style_button(btn, CWStyle.RED)
		btn.pressed.connect(func(): send(CW.INTENT_CAST_VOTE, {"target_id": pid}))
		_vote_grid.add_child(btn)
