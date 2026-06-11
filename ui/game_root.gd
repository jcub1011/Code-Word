## GameRoot — the main scene. Owns the only connection to GameClient, builds the persistent chrome
## (header, countdown clock, error toast), and routes the latest view to the matching phase panel
## (one visible at a time). Mirrors the old GameRoot.razor router.
extends Control

# phase value -> panel script path. Unmapped phases fall back to a stub.
const PANEL_SCRIPTS := {
	CW.PHASE_LOBBY: "res://ui/phases/lobby_phase.gd",
	CW.PHASE_SETUP: "res://ui/phases/setup_phase.gd",
	CW.PHASE_CLUE: "res://ui/phases/clue_phase.gd",
	CW.PHASE_DISCUSSION: "res://ui/phases/discussion_phase.gd",
	CW.PHASE_REVEAL: "res://ui/phases/reveal_phase.gd",
	CW.PHASE_CONTINUE_OR_END: "res://ui/phases/continue_or_end_phase.gd",
	CW.PHASE_GAME_OVER: "res://ui/phases/game_over_phase.gd",
}

var _content: Control
var _header: Label
var _clock: Label
var _toast: Label
var _cursor: Label

var _panels: Dictionary = {}      # phase -> PhasePanel
var _active: PhasePanel = null
var _view: Dictionary = {}

var _clock_deadline_ms: int = -1  # local monotonic deadline; -1 = no timer
var _clock_duration_s: float = 0.0
var _toast_remaining: float = 0.0
var _urgent_tween: Tween = null   # blinks the clock in the final seconds
var _crt_mat: ShaderMaterial = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = _make_theme()
	_build_chrome()
	_build_crt_overlay()
	GameClient.view_updated.connect(_on_view)
	GameClient.error_received.connect(_on_error)


## Root theme (cascades to every panel): Outfit body text + Share Tech Mono buttons, a green
## terminal button base, purple-focused inputs. Ports the base rules of codeword.css. Accent
## variants (primary/danger) are applied per-button via CWStyle.style_button().
func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = CWStyle.font_body()
	t.default_font_size = 16

	t.set_color("font_color", "Label", CWStyle.FG)
	t.set_color("font_color", "LineEdit", CWStyle.FG)
	t.set_color("font_placeholder_color", "LineEdit", CWStyle.DIM)
	t.set_color("font_color", "CheckButton", CWStyle.FG)
	t.set_color("font_pressed_color", "CheckButton", CWStyle.PURPLE)
	# Keep the toggle switch but drop any button fill, so the row stays readable when on.
	for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		t.set_stylebox(s, "CheckButton", StyleBoxEmpty.new())

	# Buttons: green terminal base (mono, fills green on hover/press like .ctc-btn).
	var g := CWStyle.GREEN
	t.set_font("font", "Button", CWStyle.font_mono())
	t.set_color("font_color", "Button", g)
	t.set_color("font_hover_color", "Button", CWStyle.BLACK)
	t.set_color("font_pressed_color", "Button", CWStyle.BLACK)
	t.set_color("font_focus_color", "Button", g)
	t.set_color("font_disabled_color", "Button", Color(g.r, g.g, g.b, 0.35))
	t.set_stylebox("normal", "Button", _btn_box(Color(0, 0, 0, 0), g))
	t.set_stylebox("hover", "Button", _btn_box(g, g))
	t.set_stylebox("pressed", "Button", _btn_box(g.darkened(0.2), g))
	t.set_stylebox("disabled", "Button", _btn_box(Color(0, 0, 0, 0), Color(g.r, g.g, g.b, 0.3)))
	t.set_stylebox("focus", "Button", _btn_box(Color(0, 0, 0, 0), g))

	# LineEdit: translucent white field, purple border on focus (.ctc-clue-input).
	t.set_stylebox("normal", "LineEdit", _le_box(false))
	t.set_stylebox("focus", "LineEdit", _le_box(true))
	return t


func _btn_box(bg: Color, border: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.set_border_width_all(1)
	b.border_color = border
	b.set_corner_radius_all(4)
	b.content_margin_left = 16
	b.content_margin_right = 16
	b.content_margin_top = 8
	b.content_margin_bottom = 8
	return b


func _le_box(focused: bool) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = Color(1, 1, 1, 0.08)
	b.set_border_width_all(2)
	b.border_color = CWStyle.PURPLE if focused else Color(1, 1, 1, 0.2)
	b.set_corner_radius_all(8)
	b.content_margin_left = 14
	b.content_margin_right = 14
	b.content_margin_top = 10
	b.content_margin_bottom = 10
	return b


func _build_crt_overlay() -> void:
	var overlay := ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crt_mat = ShaderMaterial.new()
	_crt_mat.shader = load("res://ui/theme/crt.gdshader")
	overlay.material = _crt_mat
	add_child(overlay)  # added last -> on top of everything


func _build_chrome() -> void:
	var bg := TextureRect.new()
	bg.texture = CWStyle.gradient_texture(CWStyle.BG_TOP, CWStyle.BG_BOT)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 16)
	add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	col.add_child(_build_header_bar())

	_header = Label.new()
	_header.add_theme_font_override("font", CWStyle.font_mono())
	_header.add_theme_color_override("font_color", CWStyle.DIM)
	_header.text = "CODE WORD // connecting..."
	col.add_child(_header)

	_clock = Label.new()
	_clock.add_theme_font_override("font", CWStyle.font_mono())
	_clock.add_theme_color_override("font_color", CWStyle.FG)
	_clock.visible = false
	col.add_child(_clock)

	_toast = Label.new()
	_toast.add_theme_color_override("font_color", CWStyle.RED)
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.visible = false
	col.add_child(_toast)

	_content = Control.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(_content)


## The persistent top brand bar: purple "> CODEWORD" with a blinking cursor, dark fill, purple
## underline + drop shadow. Mirrors `.ctc-header-container` / `.ctc-brand`.
func _build_header_bar() -> Control:
	var bar := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = CWStyle.BG_BOT
	box.border_width_bottom = 1
	box.border_color = Color(CWStyle.PURPLE.r, CWStyle.PURPLE.g, CWStyle.PURPLE.b, 0.3)
	box.set_corner_radius_all(2)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	box.shadow_size = 6
	box.shadow_color = Color(0, 0, 0, 0.6)
	bar.add_theme_stylebox_override("panel", box)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	bar.add_child(row)

	var prompt := Label.new()
	prompt.add_theme_font_override("font", CWStyle.font_mono())
	prompt.add_theme_font_size_override("font_size", 20)
	prompt.add_theme_color_override("font_color", CWStyle.PURPLE)
	prompt.text = ">"
	row.add_child(prompt)

	var brand := Label.new()
	brand.add_theme_font_override("font", CWStyle.font_tracked(3))
	brand.add_theme_font_size_override("font_size", 18)
	brand.add_theme_color_override("font_color", CWStyle.WHITE)
	brand.text = " CODEWORD"
	row.add_child(brand)

	_cursor = Label.new()
	_cursor.add_theme_font_override("font", CWStyle.font_mono())
	_cursor.add_theme_font_size_override("font_size", 18)
	_cursor.add_theme_color_override("font_color", CWStyle.PURPLE)
	_cursor.text = "_"
	row.add_child(_cursor)
	CWStyle.blink(_cursor)
	return bar


func _process(delta: float) -> void:
	if _toast_remaining > 0.0:
		_toast_remaining -= delta
		if _toast_remaining <= 0.0:
			_toast.visible = false

	if _clock_deadline_ms < 0:
		_clock.visible = false
		return
	var remaining_ms: int = max(0, _clock_deadline_ms - Time.get_ticks_msec())
	var secs := int(ceil(remaining_ms / 1000.0))
	var total := maxi(1, int(_clock_duration_s))
	var filled := 0
	if _clock_duration_s > 0.0:
		filled = clampi(int(round(20.0 * remaining_ms / (_clock_duration_s * 1000.0))), 0, 20)
	_clock.text = "[%s%s] %ds" % ["#".repeat(filled), ".".repeat(20 - filled), secs]
	var urgent := secs <= 5
	_clock.add_theme_color_override("font_color", CWStyle.RED if urgent else CWStyle.FG)
	# Blink the clock in the final seconds; clear the tween (and reset alpha) once out of the red.
	if urgent and _urgent_tween == null:
		_urgent_tween = CWStyle.blink(_clock, 0.6)
	elif not urgent and _urgent_tween != null:
		_urgent_tween.kill()
		_urgent_tween = null
		_clock.modulate.a = 1.0
	_clock.visible = true


func _on_view(view: Dictionary) -> void:
	_view = view
	# Header.
	var phase := str(view.get("phase", ""))
	var game_no := int(view.get("current_game_number", 1))
	var cycle := int(view.get("current_elimination_cycle", 0))
	_header.text = "// GAME %d // %s" % [game_no, phase.to_upper()]

	# Informant dread: red CRT heartbeat while the local player is the informant and still in play.
	var is_informant := str(view.get("my_role", "")) == CW.ROLE_INFORMANT and not bool(my_player_eliminated(view))
	if _crt_mat != null:
		_crt_mat.set_shader_parameter("informant_dread", 1.0 if is_informant else 0.0)

	# Countdown: arm from host-provided remaining (monotonic local clock, no wall-clock sync).
	var remaining_ms := int(view.get("phase_remaining_ms", -1))
	if remaining_ms >= 0:
		_clock_deadline_ms = Time.get_ticks_msec() + remaining_ms
		_clock_duration_s = float(view.get("phase_duration_seconds", 0.0))
	else:
		_clock_deadline_ms = -1

	# Route to the right panel (lobby when joinable).
	var target := CW.PHASE_LOBBY if bool(view.get("is_joinable", false)) else phase
	_show_panel(target)
	if _active != null:
		_active.render(view)


## True if the local recipient is present in the view's player list and flagged eliminated.
func my_player_eliminated(view: Dictionary) -> bool:
	var mid := str(view.get("recipient_id", ""))
	for p in view.get("players", []):
		if str(p.get("id", "")) == mid:
			return bool(p.get("is_eliminated", false))
	return false


func _on_error(message: String) -> void:
	if message == "":
		return
	_toast.text = "! " + message
	_toast.visible = true
	_toast_remaining = 3.0


func _show_panel(phase: String) -> void:
	var panel := _panel_for(phase)
	if panel == _active:
		return
	if _active != null:
		_active.visible = false
	_active = panel
	if _active != null:
		_active.visible = true


func _panel_for(phase: String) -> PhasePanel:
	if _panels.has(phase):
		return _panels[phase]
	var panel: PhasePanel
	if PANEL_SCRIPTS.has(phase):
		panel = load(PANEL_SCRIPTS[phase]).new()
	else:
		panel = _make_stub(phase)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.visible = false
	panel.intent.connect(_on_panel_intent)
	_content.add_child(panel)
	_panels[phase] = panel
	return panel


func _on_panel_intent(kind: String, payload: Dictionary) -> void:
	GameClient.send_intent(kind, payload)


func _make_stub(phase: String) -> PhasePanel:
	var p := PhasePanel.new()
	var lbl := Label.new()
	lbl.name = "StubLabel"
	lbl.add_theme_color_override("font_color", CWStyle.DIM)
	lbl.text = "[ %s ]\n(panel not implemented yet)" % phase.to_upper()
	lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.add_child(lbl)
	return p
