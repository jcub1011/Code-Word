## SetupPhase — brief "dealing" screen while roles/words are assigned. Shows the big role word card
## (purple for a normal role, red for the informant). Ports SetupPhase.razor / .ctc-word-card.
extends PhasePanel

var _title: Label
var _card: PanelContainer
var _role_lbl: Label
var _word_lbl: Label


func _build() -> void:
	# Vertically centre a capped, full-bleed column (fills a narrow phone, caps + centres on desktop).
	var outer := VBoxContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(outer)

	var capper := CWMaxWidth.new()
	capper.max_width = 440
	capper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(capper)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 20)
	capper.add_child(col)

	_title = heading("[ ESTABLISHING SECURE CHANNEL ]", 18, CWStyle.PURPLE, 2)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_title)
	CWStyle.typewriter(_title, "[ ESTABLISHING SECURE CHANNEL ]")

	_card = PanelContainer.new()
	col.add_child(_card)
	var cardcol := VBoxContainer.new()
	cardcol.add_theme_constant_override("separation", 10)
	_card.add_child(cardcol)

	_role_lbl = Label.new()
	_role_lbl.add_theme_font_override("font", CWStyle.font_tracked(2))
	_role_lbl.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	_role_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cardcol.add_child(_role_lbl)

	_word_lbl = Label.new()
	_word_lbl.add_theme_font_override("font", CWStyle.font_mono())
	_word_lbl.add_theme_font_size_override("font_size", 38)
	_word_lbl.add_theme_color_override("font_color", CWStyle.WHITE)
	_word_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_word_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cardcol.add_child(_word_lbl)


func render(p_view: Dictionary) -> void:
	super.render(p_view)
	var role := str(view.get("my_role", ""))
	var word := str(view.get("my_secret_word", ""))
	var informant := role == CW.ROLE_INFORMANT
	_card.add_theme_stylebox_override("panel", CWStyle.card_box(informant))
	if informant:
		_role_lbl.text = "ROLE: INFORMANT"
		_word_lbl.text = "[ COMPROMISED ]"
	elif role != "":
		_role_lbl.text = "ROLE: %s" % role.to_upper()
		_word_lbl.text = word.to_upper()
	else:
		_role_lbl.text = "ASSIGNING ROLES..."
		_word_lbl.text = ""
