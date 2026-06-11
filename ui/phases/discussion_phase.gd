## DiscussionPhase — discuss clues, select + lock a vote, optionally vote to end/skip; host may
## force advance. Ports DiscussionPhase.razor.
extends PhasePanel

const FG := Color(0.6, 1.0, 0.7)
const DIM := Color(0.35, 0.6, 0.42)
const HOT := Color(1.0, 0.9, 0.5)
const SEL := Color(1.0, 0.55, 0.45)

var _banner: Label
var _clues: Label
var _vote_grid: VBoxContainer
var _lock_btn: Button
var _end_btn: Button
var _skip_btn: Button
var _advance_btn: Button
var _status: Label


func _build() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 8)
	add_child(col)

	_banner = Label.new()
	_banner.add_theme_color_override("font_color", HOT)
	col.add_child(_banner)

	var clues_title := Label.new()
	clues_title.add_theme_color_override("font_color", DIM)
	clues_title.text = "// CLUES"
	col.add_child(clues_title)
	_clues = Label.new()
	_clues.add_theme_color_override("font_color", FG)
	_clues.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_clues)

	var vote_title := Label.new()
	vote_title.add_theme_color_override("font_color", DIM)
	vote_title.text = "// VOTE TO ELIMINATE"
	col.add_child(vote_title)
	_vote_grid = VBoxContainer.new()
	_vote_grid.add_theme_constant_override("separation", 3)
	col.add_child(_vote_grid)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	col.add_child(btn_row)
	_lock_btn = Button.new()
	_lock_btn.text = "LOCK IN"
	_lock_btn.pressed.connect(func(): send(CW.INTENT_LOCK_IN_VOTE))
	btn_row.add_child(_lock_btn)
	_end_btn = Button.new()
	_end_btn.toggle_mode = true
	_end_btn.text = "END GAME"
	_end_btn.pressed.connect(func(): send(CW.INTENT_VOTE_END_GAME))
	btn_row.add_child(_end_btn)
	_skip_btn = Button.new()
	_skip_btn.toggle_mode = true
	_skip_btn.text = "SKIP TIME"
	_skip_btn.pressed.connect(func(): send(CW.INTENT_SKIP_TIME))
	btn_row.add_child(_skip_btn)
	_advance_btn = Button.new()
	_advance_btn.text = "FORCE VOTE"
	_advance_btn.pressed.connect(func(): send(CW.INTENT_ADVANCE_TO_VOTE))
	btn_row.add_child(_advance_btn)

	_status = Label.new()
	_status.add_theme_color_override("font_color", DIM)
	col.add_child(_status)


func render(p_view: Dictionary) -> void:
	super.render(p_view)
	var role := str(view.get("my_role", ""))
	var word := str(view.get("my_secret_word", ""))
	_banner.text = ("INTEL: [COMPROMISED]" if role == CW.ROLE_INFORMANT
		else ("YOUR CODE WORD: %s" % word.to_upper()) if role != "" else "")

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


func _rebuild_votes(my_target: String, locked: bool) -> void:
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
		btn.pressed.connect(func(): send(CW.INTENT_CAST_VOTE, {"target_id": pid}))
		if pid == my_target:
			btn.add_theme_color_override("font_color", SEL)
		_vote_grid.add_child(btn)
