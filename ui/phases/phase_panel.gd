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
