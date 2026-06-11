## RevealPhase — shows the vote result + role; if the eliminated player was the Informant, that
## player gets a one-shot word-guess input. Ports RevealPhase.razor / .ctc-result-card.
extends PhasePanel

var _outer: VBoxContainer
var _card: PanelContainer
var _title: Label
var _result: Label
var _guess_row: HBoxContainer
var _guess_edit: LineEdit
var _guess_info: Label


func _build() -> void:
	_outer = VBoxContainer.new()
	_outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outer.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_outer)

	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", CWStyle.panel_box(CWStyle.WHITE))
	_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_card.custom_minimum_size = Vector2(440, 0)
	_outer.add_child(_card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	_card.add_child(col)

	_title = heading("[ DECRYPTING RESULT ]", 18, CWStyle.DIM, 2)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_title)
	CWStyle.typewriter(_title, "[ DECRYPTING RESULT ]")

	_result = Label.new()
	_result.add_theme_font_override("font", CWStyle.font_mono())
	_result.add_theme_font_size_override("font_size", 20)
	_result.add_theme_color_override("font_color", CWStyle.HOT)
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_result)

	_guess_row = HBoxContainer.new()
	_guess_row.add_theme_constant_override("separation", 6)
	_guess_row.visible = false
	col.add_child(_guess_row)
	_guess_edit = LineEdit.new()
	_guess_edit.placeholder_text = "guess the Agent code word"
	_guess_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_guess_edit.text_submitted.connect(func(_t): _submit_guess())
	_guess_row.add_child(_guess_edit)
	var btn := Button.new()
	btn.text = "GUESS"
	CWStyle.style_button(btn, CWStyle.RED)
	btn.pressed.connect(_submit_guess)
	_guess_row.add_child(btn)

	_guess_info = Label.new()
	_guess_info.add_theme_color_override("font_color", CWStyle.FG)
	_guess_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_guess_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_guess_info)


func render(p_view: Dictionary) -> void:
	super.render(p_view)
	var elim = view.get("last_elimination", null)
	var border := CWStyle.WHITE
	if elim == null:
		_result.text = "..."
	elif bool(elim.get("was_tie", false)):
		_result.text = "VOTE TIED — no one was eliminated."
		border = Color(1, 1, 1, 0.3)
	else:
		_result.text = "%s was eliminated.\nThey were: %s" % [
			str(elim.get("player_name", "?")), str(elim.get("role", "?")).to_upper()]
		border = CWStyle.RED

	var awaiting := bool(view.get("awaiting_informant_guess", false))
	var i_am_eliminated_informant := (awaiting and elim != null
		and str(elim.get("player_id", "")) == my_id())
	_guess_row.visible = i_am_eliminated_informant
	if i_am_eliminated_informant:
		_guess_info.text = "You are the Informant. Guess the Agent code word to win!"
	elif awaiting:
		_guess_info.text = "The eliminated Informant is making a guess..."
	else:
		var g = view.get("last_informant_guess", null)
		if g != null:
			var correct := bool(g.get("was_correct", false))
			var verdict := "CORRECT — Informant wins!" if correct else "WRONG."
			_guess_info.text = "Informant guessed \"%s\" — %s" % [str(g.get("guessed_word", "")), verdict]
			_guess_info.add_theme_color_override("font_color", CWStyle.SUCCESS if correct else CWStyle.RED)
			border = CWStyle.SUCCESS if correct else CWStyle.RED
		else:
			_guess_info.text = ""

	_card.add_theme_stylebox_override("panel", CWStyle.panel_box(border))


func _submit_guess() -> void:
	var g := _guess_edit.text.strip_edges()
	if g == "":
		return
	send(CW.INTENT_INFORMANT_GUESS, {"guess": g})
	_guess_edit.text = ""
