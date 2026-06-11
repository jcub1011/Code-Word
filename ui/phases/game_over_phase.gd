## GameOverPhase — winning team, reason, scoreboard (roles revealed), and host controls to start the
## next game or return to the lobby. Ports GameOverPhase.razor.
extends PhasePanel

const FG := Color(0.6, 1.0, 0.7)
const DIM := Color(0.35, 0.6, 0.42)
const HOT := Color(1.0, 0.9, 0.5)

var _headline: Label
var _board: VBoxContainer
var _host_row: HBoxContainer
var _next_btn: Button
var _lobby_btn: Button


func _build() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 10)
	add_child(col)

	_headline = Label.new()
	_headline.add_theme_color_override("font_color", HOT)
	_headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_headline)

	var board_title := Label.new()
	board_title.add_theme_color_override("font_color", DIM)
	board_title.text = "// FINAL SCORES"
	col.add_child(board_title)
	_board = VBoxContainer.new()
	_board.add_theme_constant_override("separation", 3)
	col.add_child(_board)

	_host_row = HBoxContainer.new()
	_host_row.add_theme_constant_override("separation", 6)
	col.add_child(_host_row)
	_next_btn = Button.new()
	_next_btn.text = "START NEXT GAME"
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
		_headline.text = "%s WIN\n%s" % [
			str(win.get("winning_team", "?")).to_upper(), str(win.get("reason", ""))]
	else:
		_headline.text = "GAME OVER"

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
	for p in rows:
		var pid := str(p.get("id", ""))
		var lbl := Label.new()
		var role := str(p.get("revealed_role", ""))
		lbl.text = "%-16s %4d   %s" % [
			str(p.get("display_name", "?")), int(scores.get(pid, 0)),
			("(%s)" % role.to_upper()) if role != "" else ""]
		lbl.add_theme_color_override("font_color", FG)
		_board.add_child(lbl)
