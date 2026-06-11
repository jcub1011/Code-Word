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

const BG := Color(0.02, 0.05, 0.03)
const FG := Color(0.6, 1.0, 0.7)
const DIM := Color(0.35, 0.6, 0.42)
const URGENT := Color(1.0, 0.45, 0.4)

var _content: Control
var _header: Label
var _clock: Label
var _toast: Label

var _panels: Dictionary = {}      # phase -> PhasePanel
var _active: PhasePanel = null
var _view: Dictionary = {}

var _clock_deadline_ms: int = -1  # local monotonic deadline; -1 = no timer
var _clock_duration_s: float = 0.0
var _toast_remaining: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = _make_theme()
	_build_chrome()
	_build_crt_overlay()
	GameClient.view_updated.connect(_on_view)
	GameClient.error_received.connect(_on_error)


## A terminal-green theme applied at the root so it cascades to every panel.
func _make_theme() -> Theme:
	var t := Theme.new()
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "DejaVu Sans Mono", "Courier New", "monospace"])
	t.default_font = mono
	t.default_font_size = 16

	t.set_color("font_color", "Label", FG)
	t.set_color("font_color", "Button", FG)
	t.set_color("font_color", "LineEdit", FG)
	t.set_color("font_pressed_color", "Button", Color(0.85, 1.0, 0.9))
	t.set_color("font_hover_color", "Button", Color(0.85, 1.0, 0.9))
	t.set_color("font_disabled_color", "Button", Color(0.25, 0.4, 0.3))

	for cls in ["Button", "LineEdit"]:
		t.set_stylebox("normal", cls, _box(Color(0.04, 0.11, 0.07), DIM))
	t.set_stylebox("hover", "Button", _box(Color(0.07, 0.18, 0.11), FG))
	t.set_stylebox("pressed", "Button", _box(Color(0.10, 0.24, 0.15), FG))
	t.set_stylebox("disabled", "Button", _box(Color(0.03, 0.07, 0.05), Color(0.2, 0.32, 0.24)))
	t.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), FG))
	t.set_stylebox("focus", "LineEdit", _box(Color(0.04, 0.11, 0.07), FG))
	return t


func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.set_border_width_all(1)
	b.border_color = border
	b.set_corner_radius_all(2)
	b.content_margin_left = 8
	b.content_margin_right = 8
	b.content_margin_top = 4
	b.content_margin_bottom = 4
	return b


func _build_crt_overlay() -> void:
	var overlay := ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://ui/theme/crt.gdshader")
	overlay.material = mat
	add_child(overlay)  # added last -> on top of everything


func _build_chrome() -> void:
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 16)
	add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	margin.add_child(col)

	_header = Label.new()
	_header.add_theme_color_override("font_color", DIM)
	_header.text = "CODE WORD // connecting..."
	col.add_child(_header)

	_clock = Label.new()
	_clock.add_theme_color_override("font_color", FG)
	_clock.visible = false
	col.add_child(_clock)

	_toast = Label.new()
	_toast.add_theme_color_override("font_color", URGENT)
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.visible = false
	col.add_child(_toast)

	_content = Control.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(_content)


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
	_clock.add_theme_color_override("font_color", URGENT if secs <= 5 else FG)
	_clock.visible = true


func _on_view(view: Dictionary) -> void:
	_view = view
	# Header.
	var phase := str(view.get("phase", ""))
	var game_no := int(view.get("current_game_number", 1))
	var cycle := int(view.get("current_elimination_cycle", 0))
	_header.text = "CODE WORD // GAME %d // %s" % [game_no, phase.to_upper()]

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
	lbl.add_theme_color_override("font_color", DIM)
	lbl.text = "[ %s ]\n(panel not implemented yet)" % phase.to_upper()
	lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.add_child(lbl)
	return p
