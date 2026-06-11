## SetupPhase — brief "dealing" screen while roles/words are assigned. Ports SetupPhase.razor.
extends PhasePanel

const FG := Color(0.6, 1.0, 0.7)
const DIM := Color(0.35, 0.6, 0.42)

var _title: Label
var _word: Label


func _build() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	add_child(col)

	_title = Label.new()
	_title.add_theme_color_override("font_color", FG)
	_title.text = "[ ESTABLISHING SECURE CHANNEL... ]"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_title)

	_word = Label.new()
	_word.add_theme_color_override("font_color", DIM)
	_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_word)


func render(p_view: Dictionary) -> void:
	super.render(p_view)
	var role := str(view.get("my_role", ""))
	var word := str(view.get("my_secret_word", ""))
	if role == CW.ROLE_INFORMANT:
		_word.text = "ROLE: INFORMANT\nINTEL: [COMPROMISED]"
	elif role != "":
		_word.text = "ROLE: %s\nCODE WORD: %s" % [role.to_upper(), word.to_upper()]
	else:
		_word.text = "assigning roles..."
