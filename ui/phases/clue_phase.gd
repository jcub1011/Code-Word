## CluePhase — turn-based clue submission. The active player gets a client-owned LineEdit (never
## written from render(), so incoming views don't clobber typing); others see a transmission board.
## Ports CluePhase.razor.
extends PhasePanel

var _banner_panel: PanelContainer
var _banner_lbl: Label
var _board: VBoxContainer
var _turn_badge: PanelContainer
var _input_row: HBoxContainer
var _clue_edit: LineEdit
var _archive: Label
var _was_my_turn := false


func _build() -> void:
	var col := mount_card(CWStyle.WHITE, false, 560)

	_banner_panel = PanelContainer.new()
	_banner_lbl = Label.new()
	_banner_lbl.add_theme_font_override("font", CWStyle.font_mono())
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_panel.add_child(_banner_lbl)
	col.add_child(_banner_panel)

	col.add_child(caption("// TRANSMISSION BOARD"))

	_board = VBoxContainer.new()
	_board.add_theme_constant_override("separation", 5)
	col.add_child(_board)

	_turn_badge = PanelContainer.new()
	_turn_badge.add_theme_stylebox_override("panel", CWStyle.row_box(CWStyle.PURPLE, 0.12, 1.0))
	_turn_badge.visible = false
	var badge_lbl := Label.new()
	badge_lbl.add_theme_font_override("font", CWStyle.font_tracked(1))
	badge_lbl.add_theme_color_override("font_color", CWStyle.PURPLE)
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_lbl.text = "▶ YOUR TURN — TRANSMIT A ONE-WORD CLUE"
	_turn_badge.add_child(badge_lbl)
	col.add_child(_turn_badge)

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
	CWStyle.style_button(submit_btn, CWStyle.PURPLE)
	submit_btn.pressed.connect(_submit)
	_input_row.add_child(submit_btn)

	col.add_child(caption("// INTERCEPTED THIS ROUND"))

	_archive = Label.new()
	_archive.add_theme_color_override("font_color", CWStyle.DIM)
	_archive.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_archive)


func render(p_view: Dictionary) -> void:
	super.render(p_view)
	# Secret-word banner (green) or compromised (red).
	var role := str(view.get("my_role", ""))
	var word := str(view.get("my_secret_word", ""))
	var compromised := role == CW.ROLE_INFORMANT
	_banner_panel.add_theme_stylebox_override("panel", CWStyle.banner_box(compromised))
	if compromised:
		_banner_lbl.text = "INTEL: [COMPROMISED] — you have no code word"
		_banner_lbl.add_theme_color_override("font_color", CWStyle.RED)
	elif role != "":
		_banner_lbl.text = "YOUR CODE WORD: %s" % word.to_upper()
		_banner_lbl.add_theme_color_override("font_color", CWStyle.GREEN)
	else:
		_banner_lbl.text = ""

	var me := my_player()
	var eliminated := bool(me.get("is_eliminated", false))
	var current_id := str(view.get("current_player_id", ""))
	var is_my_turn := (not eliminated) and current_id == my_id()

	_rebuild_board(current_id)

	# Turn badge with a soft pulse while it's our turn.
	if is_my_turn and not _turn_badge.visible:
		_turn_badge.visible = true
		CWStyle.pulse(_turn_badge)
	elif not is_my_turn:
		_turn_badge.visible = false

	# Client-owned input: never write _clue_edit.text from a view. Only clear it when it stops being
	# our turn (so a fresh turn starts empty without clobbering in-progress typing).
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
		var pid := str(p.get("id", ""))
		var is_current := pid == current_id
		var terminated := bool(p.get("is_eliminated", false))
		var status := ""
		var accent := CWStyle.FG
		if terminated:
			status = "[TERMINATED]"
			accent = CWStyle.RED
		elif bool(p.get("has_submitted_clue", false)):
			status = "[SENT]"
			accent = CWStyle.SUCCESS
		elif is_current:
			status = "[TRANSMITTING...]"
			accent = CWStyle.PURPLE
		else:
			status = "[STANDBY]"
			accent = CWStyle.DIM

		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", CWStyle.row_box(CWStyle.PURPLE if is_current else CWStyle.WHITE, 0.10 if is_current else 0.05))
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		row.add_child(hbox)
		var name_lbl := Label.new()
		name_lbl.text = str(p.get("display_name", "?"))
		name_lbl.add_theme_color_override("font_color", CWStyle.PURPLE if is_current else CWStyle.FG)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(name_lbl)
		var status_lbl := Label.new()
		status_lbl.add_theme_font_override("font", CWStyle.font_mono())
		status_lbl.text = status
		status_lbl.add_theme_color_override("font_color", accent)
		hbox.add_child(status_lbl)
		if terminated:
			row.modulate.a = 0.6
		_board.add_child(row)


func _submit() -> void:
	var clue := _clue_edit.text.strip_edges()
	if clue == "":
		return
	send(CW.INTENT_SUBMIT_CLUE, {"clue": clue})
	_clue_edit.text = ""
