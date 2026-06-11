## CWStyle — the central visual kit for Code Word. Palette + StyleBox / font / animation builders,
## ported from the original Blazor `codeword.css` so the Godot UI reads as the same CRT-terminal /
## cyberpunk game. Referenced statically everywhere (CWStyle.PURPLE, CWStyle.panel_box(), ...) by the
## root theme (game_root.gd) and the phase panels. This replaces the per-file duplicated colour
## constants the port used to carry.
class_name CWStyle
extends RefCounted

# ── Palette (hex values lifted straight from codeword.css) ──
const PURPLE    := Color("a78bfa")   # primary accent — headers, primary buttons, self-highlight
const PURPLE_DK := Color("7c3aed")
const GREEN     := Color("32cd32")   # CRT terminal green — base buttons, secret-word banner
const RED       := Color("e74c3c")   # danger / elimination / informant
const RED_DK    := Color("c0392b")
const ORANGE    := Color("e67e22")   # warning
const SUCCESS   := Color("2ecc71")   # confirmed / agent badge / correct guess
const GOLD       := Color("f7d547")  # winner highlight
const BLUE       := Color("3498db")  # insider badge
const WHITE      := Color("ffffff")

# Backgrounds (page gradient runs BG_TOP -> BG_BOT, matching #1a1a2e -> #0f0f1a)
const BG_TOP    := Color("1a1a2e")
const BG_BOT    := Color("0f0f1a")
const BLACK     := Color("000000")
const PANEL_FILL := Color(0, 0, 0, 0.4)   # rgba(0,0,0,0.4) translucent card fill

# Text
const FG  := Color(0.92, 0.92, 0.97)   # near-white body text (Outfit), like the web build
const DIM := Color(0.62, 0.6, 0.72)    # muted secondary text
const HOT := GOLD                       # active/highlight callouts

# ── Fonts ──
# Body = Outfit (the platform's real --font-primary, bundled). It's a VARIABLE font: loaded raw it
# renders at the axis default (~Thin), which looks washed-out — so body/bold are FontVariations with
# the weight pinned. Mono = the system monospace stack: the original codeword.css names 'Share Tech
# Mono' but never loads it, so the deployed Blazor game falls back to the browser default monospace
# (Consolas on Windows) — we mirror that rather than bundle the literal (much wider) Share Tech Mono.
const BODY_WEIGHT := 500
const BOLD_WEIGHT := 700

static var _mono: SystemFont
static var _outfit: FontFile
static var _body: FontVariation
static var _bold: FontVariation

static func font_mono() -> SystemFont:
	if _mono == null:
		_mono = SystemFont.new()
		_mono.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "DejaVu Sans Mono", "Courier New", "monospace"])
	return _mono

static func _outfit_at(weight: int) -> FontVariation:
	if _outfit == null:
		_outfit = load("res://assets/fonts/Outfit-Variable.ttf")
	var fv := FontVariation.new()
	fv.base_font = _outfit
	fv.set_variation_opentype({TextServerManager.get_primary_interface().name_to_tag("weight"): weight})
	return fv

static func font_body() -> FontVariation:
	if _body == null:
		_body = _outfit_at(BODY_WEIGHT)
	return _body

static func font_bold() -> FontVariation:
	if _bold == null:
		_bold = _outfit_at(BOLD_WEIGHT)
	return _bold

## Mono font with extra glyph tracking — for the wide uppercase headers (CSS letter-spacing).
static func font_tracked(extra: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = font_mono()
	fv.set_spacing(TextServer.SPACING_GLYPH, extra)
	return fv


# ── StyleBox builders ──

## Rounded, bordered, drop-shadowed translucent card — the workhorse panel (lobby table, clue/vote
## /discussion panels, game-over board). Mirrors `.ctc-clue-panel` et al.
static func panel_box(border: Color = PURPLE, border_w: int = 3, radius: int = 16, fill: Color = PANEL_FILL, pad: int = 24) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.set_border_width_all(border_w)
	b.border_color = border
	b.set_corner_radius_all(radius)
	b.shadow_size = 8
	b.shadow_color = Color(0, 0, 0, 0.5)
	b.content_margin_left = pad + 4
	b.content_margin_right = pad + 4
	b.content_margin_top = pad
	b.content_margin_bottom = pad
	return b

## The "word card" shown at setup / in banners — solid accent fill, thick white border, big radius.
## Purple for a normal role, red for the informant (matches `.ctc-word-card` / `.informant`).
static func card_box(informant: bool) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = RED_DK if informant else PURPLE_DK
	b.set_border_width_all(3)
	b.border_color = WHITE
	b.set_corner_radius_all(16)
	b.shadow_size = 12
	b.shadow_color = Color(RED.r, RED.g, RED.b, 0.4) if informant else Color(PURPLE.r, PURPLE.g, PURPLE.b, 0.4)
	b.content_margin_left = 40
	b.content_margin_right = 40
	b.content_margin_top = 28
	b.content_margin_bottom = 28
	return b

## Secret-word banner — green-tinted (normal) or red (compromised). Mirrors `.ctc-secret-banner`.
static func banner_box(compromised: bool) -> StyleBoxFlat:
	var accent := RED if compromised else GREEN
	var b := StyleBoxFlat.new()
	b.bg_color = Color(accent.r, accent.g, accent.b, 0.12)
	b.set_border_width_all(2)
	b.border_color = accent
	b.set_corner_radius_all(6)
	b.content_margin_left = 18
	b.content_margin_right = 18
	b.content_margin_top = 10
	b.content_margin_bottom = 10
	return b

## Small pill behind a player row — tinted by state (self / eliminated / voted / neutral).
static func row_box(accent: Color, fill_alpha: float = 0.08, border_alpha: float = 0.6) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = Color(accent.r, accent.g, accent.b, fill_alpha)
	b.set_border_width_all(1)
	b.border_color = Color(accent.r, accent.g, accent.b, border_alpha)
	b.set_corner_radius_all(8)
	b.content_margin_left = 14
	b.content_margin_right = 14
	b.content_margin_top = 8
	b.content_margin_bottom = 8
	return b

## Role-badge colour (agent green / insider blue / informant red / unknown dim).
static func badge_color(role: String) -> Color:
	match role:
		"agent": return SUCCESS
		"insider": return BLUE
		"informant": return RED
		_: return DIM


# ── Button variants — overrides on top of the green terminal base set in the root theme ──
static func style_button(btn: Button, accent: Color) -> void:
	btn.add_theme_color_override("font_color", accent)
	btn.add_theme_color_override("font_hover_color", BLACK)
	btn.add_theme_color_override("font_pressed_color", BLACK)
	btn.add_theme_color_override("font_focus_color", accent)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(accent.r, accent.g, accent.b, 0.06)
	normal.set_border_width_all(1)
	normal.border_color = accent
	normal.set_corner_radius_all(4)
	_btn_pad(normal)
	var hover := normal.duplicate()
	hover.bg_color = accent
	var pressed := normal.duplicate()
	pressed.bg_color = accent.darkened(0.15)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", normal.duplicate())

static func _btn_pad(b: StyleBoxFlat) -> void:
	b.content_margin_left = 16
	b.content_margin_right = 16
	b.content_margin_top = 8
	b.content_margin_bottom = 8


# ── Gradients ──

## Vertical (or horizontal) two-stop gradient texture — used for the full-screen page background.
static func gradient_texture(top: Color, bottom: Color, vertical: bool = true) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, top)
	g.set_color(1, bottom)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_LINEAR
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(0, 1) if vertical else Vector2(1, 0)
	return t


# ── Animation helpers (looping tweens; node must be inside the tree) ──

## Blink a node's alpha (header cursor, urgent markers).
static func blink(node: CanvasItem, period: float = 1.0) -> Tween:
	var tw := node.create_tween().set_loops()
	tw.tween_property(node, "modulate:a", 0.15, period * 0.5)
	tw.tween_property(node, "modulate:a", 1.0, period * 0.5)
	return tw

## Soft pulse of a node's scale/alpha — the "your turn" badge.
static func pulse(node: CanvasItem, period: float = 1.5) -> Tween:
	var tw := node.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tw.tween_property(node, "modulate:a", 0.55, period * 0.5)
	tw.tween_property(node, "modulate:a", 1.0, period * 0.5)
	return tw

## Reveal text one glyph at a time — phase titles ("typewriter" entry).
static func typewriter(label: Label, text: String, cps: float = 40.0) -> Tween:
	label.text = ""
	var tw := label.create_tween()
	for i in text.length():
		tw.tween_callback(func(): label.text = text.substr(0, i + 1)).set_delay(1.0 / cps)
	return tw
