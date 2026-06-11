## PhasePanel — base class for every phase screen. A panel is a pure function of the latest view:
## `render(view)` updates its widgets; user actions bubble up as the `intent` signal, which
## GameRoot forwards to GameClient.send_intent. Panels never touch the network directly.
class_name PhasePanel
extends Control

signal intent(kind: String, payload: Dictionary)

var view: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


## Override: construct child widgets once.
func _build() -> void:
	pass


## Override: update widgets from the latest view. Always stores `view` first via render().
func render(p_view: Dictionary) -> void:
	view = p_view


func send(kind: String, payload: Dictionary = {}) -> void:
	intent.emit(kind, payload)


# ── Shared UI builders (consistent CRT-card look across phases; see CWStyle) ──

## A tracked uppercase mono heading (phase / card titles).
static func heading(text: String, size: int = 22, color: Color = CWStyle.PURPLE, tracking: int = 2) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", CWStyle.font_tracked(tracking))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.text = text
	return l

## A dim "// SECTION" caption in mono.
static func caption(text: String) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", CWStyle.font_mono())
	l.add_theme_color_override("font_color", CWStyle.DIM)
	l.text = text
	return l

## Mount the standard bordered/rounded/shadowed card and return its content VBox. `centered`
## vertically centres a short card; otherwise it sits at the top. `width` is the card's MAX width:
## via CWMaxWidth the card fills a narrow screen (and shrinks below `width`), but caps + centres on
## a wide one — the responsive `width:100%; max-width:N; margin:auto` pattern.
func mount_card(border: Color = CWStyle.PURPLE, centered: bool = false, width: int = 480) -> VBoxContainer:
	var outer := VBoxContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.alignment = BoxContainer.ALIGNMENT_CENTER if centered else BoxContainer.ALIGNMENT_BEGIN
	add_child(outer)

	var capper := CWMaxWidth.new()
	capper.max_width = width
	capper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(capper)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", CWStyle.panel_box(border))
	capper.add_child(card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	card.add_child(col)
	return col


# ── Shared helpers ──
func my_id() -> String:
	return str(view.get("recipient_id", ""))


func am_host() -> bool:
	return bool(view.get("am_host", false))


func players() -> Array:
	return view.get("players", [])


func find_player(pid: String) -> Dictionary:
	for p in players():
		if str(p.get("id", "")) == pid:
			return p
	return {}


func my_player() -> Dictionary:
	return find_player(my_id())
