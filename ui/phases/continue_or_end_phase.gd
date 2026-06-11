## ContinueOrEndPhase — after an elimination, alive players choose to continue or end the game.
## Toggle buttons; shows the tally toward the end-game majority. Ports ContinueOrEndRoundPhase.razor.
extends PhasePanel

var _continue_btn: Button
var _end_btn: Button
var _status: Label


func _build() -> void:
	var outer := VBoxContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(outer)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", CWStyle.panel_box(CWStyle.PURPLE))
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.custom_minimum_size = Vector2(380, 0)
	outer.add_child(card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	card.add_child(col)

	var prompt := Label.new()
	prompt.add_theme_color_override("font_color", CWStyle.FG)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt.text = "Continue the mission, or end it here?"
	col.add_child(prompt)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	_continue_btn = Button.new()
	_continue_btn.toggle_mode = true
	_continue_btn.text = "CONTINUE"
	_continue_btn.pressed.connect(func(): send(CW.INTENT_CONTINUE_OR_END_ROUND, {"vote_to_end": false}))
	row.add_child(_continue_btn)
	_end_btn = Button.new()
	_end_btn.toggle_mode = true
	_end_btn.text = "END GAME"
	_end_btn.pressed.connect(func(): send(CW.INTENT_CONTINUE_OR_END_ROUND, {"vote_to_end": true}))
	row.add_child(_end_btn)

	_status = caption("")
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_status)


func render(p_view: Dictionary) -> void:
	super.render(p_view)
	var me := my_player()
	var eliminated := bool(me.get("is_eliminated", false))
	var my_vote = me.get("continue_or_end_vote", null)
	_continue_btn.disabled = eliminated
	_end_btn.disabled = eliminated
	_continue_btn.set_pressed_no_signal(my_vote == false)
	_end_btn.set_pressed_no_signal(my_vote == true)
	# Highlight the chosen side (continue=green, end=red); the other stays the green terminal base.
	CWStyle.style_button(_continue_btn, CWStyle.SUCCESS if my_vote == false else CWStyle.GREEN)
	CWStyle.style_button(_end_btn, CWStyle.RED if my_vote == true else CWStyle.GREEN)

	var alive := 0
	for p in players():
		if not bool(p.get("is_eliminated", false)):
			alive += 1
	_status.text = "%d alive   |   END votes: %d / %d needed" % [
		alive, int(view.get("end_game_vote_count", 0)), int(view.get("required_majority", 0))]
