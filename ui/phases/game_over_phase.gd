## GameOverPhase — winning team, reason, scoreboard (roles revealed), and host controls to start the
## next game or return to the lobby. Ports GameOverPhase.razor / .ctc-leaderboard.
extends PhasePanel

var _headline: Label
var _reason: Label
var _board: VBoxContainer
var _host_row: HBoxContainer
var _next_btn: Button
var _lobby_btn: Button


func _build() -> void:
	var col := mount_card(CWStyle.PURPLE, false, 540)

	_headline = Label.new()
	_headline.add_theme_font_override("font", CWStyle.font_tracked(3))
	_headline.add_theme_font_size_override("font_size", 34)
	_headline.add_theme_color_override("font_color", CWStyle.PURPLE)
	_headline.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_headline.add_theme_constant_override("shadow_offset_x", 3)
	_headline.add_theme_constant_override("shadow_offset_y", 3)
	_headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_headline)

	_reason = Label.new()
	_reason.add_theme_color_override("font_color", CWStyle.FG)
	_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_reason)

	col.add_child(caption("// FINAL SCORES"))
	_board = VBoxContainer.new()
	_board.add_theme_constant_override("separation", 5)
	col.add_child(_board)

	_host_row = HBoxContainer.new()
	_host_row.add_theme_constant_override("separation", 6)
	col.add_child(_host_row)
	_next_btn = Button.new()
	_next_btn.text = "START NEXT GAME"
	CWStyle.style_button(_next_btn, CWStyle.PURPLE)
	_next_btn.pressed.connect(func(): send(CW.INTENT_START_NEXT_GAME))
	_host_row.add_child(_next_btn)
	_lobby_btn = Button.new()
	_lobby_btn.text = "RETURN TO LOBBY"
	_lobby_btn.pressed.connect(func(): send(CW.INTENT_RETURN_TO_LOBBY))
	_host_row.add_child(_lobby_btn)


func render(p_view: Dictionary) -> void:
	super.render(p_view)
	var win = view.get("win_result", null)
	if win != null:
		var failed := str(win.get("winning_team", "")).to_lower().contains("informant")
		_headline.text = "%s WIN" % str(win.get("winning_team", "?")).to_upper()
		_headline.add_theme_color_override("font_color", CWStyle.RED if failed else CWStyle.PURPLE)
		_reason.text = str(win.get("reason", ""))
	else:
		_headline.text = "GAME OVER"
		_reason.text = ""

	_rebuild_board()

	var game_no := int(view.get("current_game_number", 1))
	var total := int(view.get("settings", {}).get("total_games", 1))
	_host_row.visible = am_host()
	_next_btn.disabled = game_no >= total
	_next_btn.text = "START NEXT GAME (%d/%d)" % [game_no, total]


func _rebuild_board() -> void:
	for c in _board.get_children():
		c.queue_free()
	var scores: Dictionary = view.get("game_scores", {})
	# Sort players by cumulative score, descending.
	var rows: Array = players().duplicate()
	rows.sort_custom(func(a, b):
		return int(scores.get(str(a.get("id", "")), 0)) > int(scores.get(str(b.get("id", "")), 0)))

	for i in rows.size():
		var p: Dictionary = rows[i]
		var pid := str(p.get("id", ""))
		var is_self := pid == my_id()
		var is_winner := i == 0 and rows.size() > 1
		var eliminated := bool(p.get("is_eliminated", false))

		var accent := CWStyle.GOLD if is_winner else (CWStyle.PURPLE if is_self else CWStyle.WHITE)
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", CWStyle.row_box(accent, 0.12 if (is_winner or is_self) else 0.05, 1.0 if is_winner else 0.6))
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		row.add_child(hbox)

		var rank := Label.new()
		rank.add_theme_font_override("font", CWStyle.font_mono())
		rank.add_theme_color_override("font_color", CWStyle.GOLD if is_winner else CWStyle.DIM)
		rank.text = "%d." % (i + 1)
		hbox.add_child(rank)

		var name_lbl := Label.new()
		name_lbl.text = str(p.get("display_name", "?"))
		name_lbl.add_theme_color_override("font_color", CWStyle.PURPLE if is_self else CWStyle.FG)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(name_lbl)

		var role := str(p.get("revealed_role", ""))
		if role != "":
			hbox.add_child(_role_badge(role))

		var score_lbl := Label.new()
		score_lbl.add_theme_font_override("font", CWStyle.font_mono())
		score_lbl.add_theme_color_override("font_color", CWStyle.HOT if is_winner else CWStyle.FG)
		score_lbl.text = "%4d" % int(scores.get(pid, 0))
		hbox.add_child(score_lbl)

		if eliminated:
			row.modulate.a = 0.55
		_board.add_child(row)


## Small tinted role pill (agent=green, insider=blue, informant=red).
func _role_badge(role: String) -> Control:
	var color := CWStyle.badge_color(role)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", CWStyle.row_box(color, 0.2, 0.8))
	var lbl := Label.new()
	lbl.add_theme_font_override("font", CWStyle.font_mono())
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", color)
	lbl.text = role.to_upper()
	badge.add_child(lbl)
	return badge
