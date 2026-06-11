## RevealPhase — shows the vote result + role; if the eliminated player was the Informant, that
## player gets a one-shot word-guess input. Ports RevealPhase.razor.
extends PhasePanel

const FG := Color(0.6, 1.0, 0.7)
const DIM := Color(0.35, 0.6, 0.42)
const HOT := Color(1.0, 0.9, 0.5)

var _result: Label
var _guess_row: HBoxContainer
var _guess_edit: LineEdit
var _guess_info: Label


func _build() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	col.add_theme_constant_override("separation", 12)
	col.custom_minimum_size = Vector2(420, 0)
	add_child(col)

	var title := Label.new()
	title.add_theme_color_override("font_color", DIM)
	title.text = "[ DECRYPTING RESULT ]"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)

	_result = Label.new()
	_result.add_theme_color_override("font_color", HOT)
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
	btn.pressed.connect(_submit_guess)
	_guess_row.add_child(btn)

	_guess_info = Label.new()
	_guess_info.add_theme_color_override("font_color", FG)
	_guess_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_guess_info)


func render(p_view: Dictionary) -> void:
	super.render(p_view)
	var elim = view.get("last_elimination", null)
	if elim == null:
		_result.text = "..."
	elif bool(elim.get("was_tie", false)):
		_result.text = "VOTE TIED — no one was eliminated."
	else:
		_result.text = "%s was eliminated.\nThey were: %s" % [
			str(elim.get("player_name", "?")), str(elim.get("role", "?")).to_upper()]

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
			var verdict := "CORRECT — Informant wins!" if bool(g.get("was_correct", false)) else "WRONG."
			_guess_info.text = "Informant guessed \"%s\" — %s" % [str(g.get("guessed_word", "")), verdict]
		else:
			_guess_info.text = ""


func _submit_guess() -> void:
	var g := _guess_edit.text.strip_edges()
	if g == "":
		return
	send(CW.INTENT_INFORMANT_GUESS, {"guess": g})
	_guess_edit.text = ""
