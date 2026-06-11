## CluePhase — turn-based clue submission. The active player gets a client-owned LineEdit (never
## written from render(), so incoming views don't clobber typing); others see a transmission board.
## Ports CluePhase.razor.
extends PhasePanel

const FG := Color(0.6, 1.0, 0.7)
const DIM := Color(0.35, 0.6, 0.42)
const HOT := Color(1.0, 0.9, 0.5)

var _banner: Label
var _board: VBoxContainer
var _input_row: HBoxContainer
var _clue_edit: LineEdit
var _archive: Label
var _was_my_turn := false


func _build() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 10)
	add_child(col)

	_banner = Label.new()
	_banner.add_theme_color_override("font_color", HOT)
	col.add_child(_banner)

	var board_title := Label.new()
	board_title.add_theme_color_override("font_color", DIM)
	board_title.text = "// TRANSMISSION BOARD"
	col.add_child(board_title)

	_board = VBoxContainer.new()
	_board.add_theme_constant_override("separation", 2)
	col.add_child(_board)

	_input_row = HBoxContainer.new()
	_input_row.add_theme_constant_override("separation", 6)
	col.add_child(_input_row)

	_clue_edit = LineEdit.new()
	_clue_edit.placeholder_text = "one-word clue"
	_clue_edit.max_length = CW.MAX_CLUE_LEN
	_clue_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clue_edit.text_submitted.connect(func(_t): _submit())
	_input_row.add_child(_clue_edit)

	var submit_btn := Button.new()
	submit_btn.text = "TRANSMIT"
	submit_btn.pressed.connect(_submit)
	_input_row.add_child(submit_btn)

	var arch_title := Label.new()
	arch_title.add_theme_color_override("font_color", DIM)
	arch_title.text = "// INTERCEPTED THIS ROUND"
	col.add_child(arch_title)

	_archive = Label.new()
	_archive.add_theme_color_override("font_color", DIM)
	_archive.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_archive)


func render(p_view: Dictionary) -> void:
	super.render(p_view)
	# Secret-word banner.
	var role := str(view.get("my_role", ""))
	var word := str(view.get("my_secret_word", ""))
	if role == CW.ROLE_INFORMANT:
		_banner.text = "INTEL: [COMPROMISED] — you have no code word"
	elif role != "":
		_banner.text = "YOUR CODE WORD: %s" % word.to_upper()
	else:
		_banner.text = ""

	var me := my_player()
	var eliminated := bool(me.get("is_eliminated", false))
	var current_id := str(view.get("current_player_id", ""))
	var is_my_turn := (not eliminated) and current_id == my_id()

	_rebuild_board(current_id)

	# Client-owned input: never write _clue_edit.text from a view. Only clear it when it stops
	# being our turn (so a fresh turn starts empty without clobbering in-progress typing).
	_input_row.visible = is_my_turn
	if _was_my_turn and not is_my_turn:
		_clue_edit.text = ""
	if is_my_turn and not _was_my_turn:
		_clue_edit.text = ""
		if is_inside_tree() and not DisplayServer.is_touchscreen_available():
			_clue_edit.call_deferred("grab_focus")
	_was_my_turn = is_my_turn

	# Archive of clues submitted this round.
	var lines: Array = []
	for c in view.get("current_round_clues", []):
		lines.append("> %s: %s" % [str(c.get("player_name", "?")), str(c.get("clue", ""))])
	_archive.text = "\n".join(lines) if not lines.is_empty() else "(no transmissions yet)"


func _rebuild_board(current_id: String) -> void:
	for c in _board.get_children():
		c.queue_free()
	for p in players():
		var lbl := Label.new()
		var pid := str(p.get("id", ""))
		var status := ""
		if bool(p.get("is_eliminated", false)):
			status = "[TERMINATED]"
		elif bool(p.get("has_submitted_clue", false)):
			status = "[SENT]"
		elif pid == current_id:
			status = "[TRANSMITTING...]"
		else:
			status = "[STANDBY]"
		lbl.text = "%-16s %s" % [str(p.get("display_name", "?")), status]
		lbl.add_theme_color_override("font_color", HOT if pid == current_id else FG)
		_board.add_child(lbl)


func _submit() -> void:
	var clue := _clue_edit.text.strip_edges()
	if clue == "":
		return
	send(CW.INTENT_SUBMIT_CLUE, {"clue": clue})
	_clue_edit.text = ""
