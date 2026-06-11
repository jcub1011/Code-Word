## LobbyPhase — pre-game roster + host controls. Ports LobbyPhase.razor.
extends PhasePanel

const FG := Color(0.6, 1.0, 0.7)
const DIM := Color(0.35, 0.6, 0.42)

var _status: Label
var _roster_box: VBoxContainer
var _host_controls: VBoxContainer
var _host_plays_check: CheckButton
var _timers_check: CheckButton
var _games_value: Label
var _start_btn: Button


func _build() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 10)
	add_child(col)

	var title := Label.new()
	title.add_theme_color_override("font_color", FG)
	title.text = "[ LOBBY ]"
	col.add_child(title)

	_status = Label.new()
	_status.add_theme_color_override("font_color", DIM)
	col.add_child(_status)

	_roster_box = VBoxContainer.new()
	_roster_box.add_theme_constant_override("separation", 4)
	col.add_child(_roster_box)

	_host_controls = VBoxContainer.new()
	_host_controls.add_theme_constant_override("separation", 6)
	col.add_child(_host_controls)

	_host_plays_check = CheckButton.new()
	_host_plays_check.text = "Host plays this game"
	_host_plays_check.toggled.connect(_on_host_plays_toggled)
	_host_controls.add_child(_host_plays_check)

	_timers_check = CheckButton.new()
	_timers_check.text = "Auto-advance timers"
	_timers_check.toggled.connect(func(p): send(CW.INTENT_UPDATE_SETTINGS, {"settings": {"enable_timers": p}}))
	_host_controls.add_child(_timers_check)

	var games_row := HBoxContainer.new()
	games_row.add_theme_constant_override("separation", 8)
	_host_controls.add_child(games_row)
	var games_lbl := Label.new()
	games_lbl.text = "Games this session:"
	games_lbl.add_theme_color_override("font_color", DIM)
	games_row.add_child(games_lbl)
	var minus := Button.new()
	minus.text = "-"
	minus.pressed.connect(func(): _adjust_games(-1))
	games_row.add_child(minus)
	_games_value = Label.new()
	_games_value.custom_minimum_size = Vector2(28, 0)
	_games_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	games_row.add_child(_games_value)
	var plus := Button.new()
	plus.text = "+"
	plus.pressed.connect(func(): _adjust_games(1))
	games_row.add_child(plus)

	_start_btn = Button.new()
	_start_btn.text = "START TRANSMISSION"
	_start_btn.pressed.connect(func(): send(CW.INTENT_START_GAME))
	_host_controls.add_child(_start_btn)


func render(p_view: Dictionary) -> void:
	super.render(p_view)
	_rebuild_roster()

	var can_start := bool(view.get("can_start", false))
	var min_players := int(view.get("min_players", CW.MIN_PLAYERS))
	var playing := 0
	for p in players():
		if bool(p.get("is_playing", true)) and bool(p.get("connected", true)):
			playing += 1
	if can_start:
		_status.text = "%d players ready. Awaiting host." % playing
	else:
		_status.text = "Need %d players to begin (%d ready)." % [min_players, playing]

	_host_controls.visible = am_host()
	if am_host():
		_start_btn.disabled = not can_start
		var settings: Dictionary = view.get("settings", {})
		_host_plays_check.set_pressed_no_signal(bool(settings.get("host_plays", false)))
		_timers_check.set_pressed_no_signal(bool(settings.get("enable_timers", true)))
		_games_value.text = str(int(settings.get("total_games", 5)))


func _rebuild_roster() -> void:
	for c in _roster_box.get_children():
		c.queue_free()
	for p in players():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)

		var name_lbl := Label.new()
		var tags := []
		if bool(p.get("is_host", false)):
			tags.append("HOST")
		if not bool(p.get("is_playing", true)):
			tags.append("SPECTATOR")
		if not bool(p.get("connected", true)):
			tags.append("OFFLINE")
		var suffix := ""
		if not tags.is_empty():
			suffix = "  <" + ", ".join(tags) + ">"
		name_lbl.text = "> " + str(p.get("display_name", "?")) + suffix
		name_lbl.add_theme_color_override("font_color", FG)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_lbl)

		if am_host() and str(p.get("id", "")) != my_id():
			var kick := Button.new()
			kick.text = "KICK"
			var target_id := str(p.get("id", ""))
			kick.pressed.connect(func(): send(CW.INTENT_KICK_PLAYER, {"target_id": target_id}))
			row.add_child(kick)

		_roster_box.add_child(row)


func _on_host_plays_toggled(pressed: bool) -> void:
	send(CW.INTENT_SET_HOST_PLAYS, {"value": pressed})


func _adjust_games(delta: int) -> void:
	var cur := int(view.get("settings", {}).get("total_games", 5))
	send(CW.INTENT_UPDATE_SETTINGS, {"settings": {"total_games": clampi(cur + delta, 1, 20)}})
