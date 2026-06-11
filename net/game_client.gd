## GameClient — the single network seam, autoloaded on every client.
##
## It owns the only connection to the `Net` (KBNet) transport. On the host it instantiates and
## drives a `GameHost` (the authoritative FSM); on every client it receives projected views and
## re-emits them as `view_updated` for the UI. The UI never touches `Net` directly — it reads
## `view_updated` and calls `send_intent(...)`.
##
## Host vs guest is identical UI code: the host's own view is delivered locally (no wire round
## trip) via `deliver_local_view`, so `view_updated` is the one entry point for rendering.
extends Node

signal view_updated(view: Dictionary)
signal error_received(message: String)
signal session_changed  # player_id / players / is_host updated (lobby roster UI)

var player_id: String = ""
var players: Array = []
var is_host: bool = false

var _net: Node = null
var _host: GameHost = null
var _last_seq: int = -1


func _ready() -> void:
	_net = get_node_or_null("/root/Net")
	if _net == null:
		push_error("[GameClient] Net autoload not found — is the KnockBox addon present?")
		return
	_net.session_ready.connect(_on_session_ready)
	_net.message_received.connect(_on_message)
	_net.player_joined.connect(_on_player_joined)
	_net.player_left.connect(_on_player_left)
	if _net.has_signal("resumed"):
		_net.resumed.connect(_on_resumed)
	if _net.has_signal("closed"):
		_net.closed.connect(_on_closed)


# ── Outbound: the UI calls this; never touches Net itself ──
func send_intent(kind: String, payload: Dictionary = {}) -> void:
	var intent := payload.duplicate(true)
	intent["kind"] = kind
	intent["v"] = CW.PROTOCOL_VERSION
	if is_host and _host != null:
		# Host's own intents short-circuit the wire and apply locally.
		_host.handle_intent(player_id, intent)
	else:
		_net.send_to_host(intent)


# ── Net signal handlers ──
func _on_session_ready(pid: String, roster: Array, host: bool) -> void:
	player_id = pid
	players = roster
	is_host = host
	_last_seq = -1
	if is_host:
		if _host == null:
			_host = GameHost.new()
			_host.name = "GameHost"
			add_child(_host)
			_host.setup(_net, self, pid)
		_host.on_session(pid, roster)
	else:
		_net.send_to_host({"kind": CW.INTENT_SYNC, "v": CW.PROTOCOL_VERSION})
	session_changed.emit()


func _on_resumed() -> void:
	# A reconnect re-establishes the session: guests re-sync, host re-broadcasts.
	if is_host and _host != null:
		_host.on_session(player_id, players)
	elif not is_host:
		_net.send_to_host({"kind": CW.INTENT_SYNC, "v": CW.PROTOCOL_VERSION})


func _on_message(from_id: String, payload) -> void:
	if not (payload is Dictionary):
		return
	var kind := str(payload.get("kind", ""))
	match kind:
		CW.MSG_VIEW:
			_handle_view(payload)
		CW.MSG_ERROR:
			error_received.emit(str(payload.get("message", "")))
		_:
			# Anything else is a guest intent; only the host acts on it.
			if is_host and _host != null:
				_host.handle_intent(from_id, payload)


func _on_player_joined(player: Dictionary) -> void:
	players = _net.players
	if is_host and _host != null:
		_host.on_player_joined(player)
	session_changed.emit()


func _on_player_left(pid: String) -> void:
	players = _net.players
	if is_host and _host != null:
		_host.on_player_left(pid)
	session_changed.emit()


func _on_closed(terminal: bool) -> void:
	if terminal:
		error_received.emit("Session ended.")
		# Tell the host shell the session ended terminally (kicked / ticket expired / lobby gone) so
		# it can leave the game view even if the control-plane push was missed. The shell validates
		# the message origin before acting.
		if OS.has_feature("web"):
			JavaScriptBridge.eval("window.parent && window.parent.postMessage({ kb: 'session-ended' }, '*')", true)


# ── Local delivery: host hands itself its own projected view ──
func deliver_local_view(view: Dictionary) -> void:
	_handle_view(view)


func _handle_view(view: Dictionary) -> void:
	var seq := int(view.get("seq", 0))
	if seq < _last_seq:
		return  # stale (out-of-order delivery) — drop it
	_last_seq = seq
	view_updated.emit(view)
