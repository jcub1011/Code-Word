## ContinueOrEndPhase — after an elimination, alive players choose to continue or end the game.
## Toggle buttons; shows the tally toward the end-game majority. Ports ContinueOrEndRoundPhase.razor.
extends PhasePanel

const FG := Color(0.6, 1.0, 0.7)
const DIM := Color(0.35, 0.6, 0.42)
const SEL := Color(1.0, 0.55, 0.45)

var _prompt: Label
var _continue_btn: Button
var _end_btn: Button
var _status: Label


func _build() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	col.add_theme_constant_override("separation", 14)
	col.custom_minimum_size = Vector2(360, 0)
	add_child(col)

	_prompt = Label.new()
	_prompt.add_theme_color_override("font_color", FG)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.text = "Continue the mission, or end it here?"
	col.add_child(_prompt)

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

	_status = Label.new()
	_status.add_theme_color_override("font_color", DIM)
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
	_continue_btn.add_theme_color_override("font_color", SEL if my_vote == false else FG)
	_end_btn.add_theme_color_override("font_color", SEL if my_vote == true else FG)

	var alive := 0
	for p in players():
		if not bool(p.get("is_eliminated", false)):
			alive += 1
	_status.text = "%d alive   |   END votes: %d / %d needed" % [
		alive, int(view.get("end_game_vote_count", 0)), int(view.get("required_majority", 0))]
