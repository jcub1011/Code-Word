## GameHost — the authoritative game, instantiated only on the host client by GameClient.
## Owns the canonical CwState, drives timed transitions via a tick Timer, validates every
## intent, and after each accepted mutation re-projects a tailored view to every player.
##
## The single-threaded main loop serializes all mutations, so the old server lock is implicit:
## every change funnels through handle_intent / tick -> _broadcast.
class_name GameHost
extends Node

const TICK_HZ := 10.0

var _net: Node = null
var _client: Node = null          # GameClient (for local view delivery to the host itself)
var _state: CwState = null
var _context = null               # CwContext (FSM driver) — wired in Phase 1

var _tick_timer: Timer = null

# ── Editor-only debug bots (NEVER active in a web export; OS "editor" is false there) ──
const ENABLE_DEBUG_BOTS := true
const DEBUG_BOT_COUNT := 4
var _debug := false
var _autostart := false
var _bot_ids: Array = []
var _bot_cooldown := 0.0
var _bot_clue_n := 0


func setup(net: Node, client: Node, host_id: String) -> void:
	_net = net
	_client = client
	_state = CwState.new()
	_state.host_id = host_id
	# CwContext owns the FSM; harmless in lobby (no active phase timer).
	_context = CwContext.new(_state)

	var args := OS.get_cmdline_user_args()
	_debug = (ENABLE_DEBUG_BOTS and OS.has_feature("editor")) or args.has("--debugbots") \
		or OS.get_environment("CW_DEBUGBOTS") == "1"
	_autostart = _debug and (args.has("--autostart") or OS.get_environment("CW_AUTOSTART") == "1")

	_tick_timer = Timer.new()
	_tick_timer.wait_time = 1.0 / TICK_HZ
	_tick_timer.autostart = true
	_tick_timer.timeout.connect(_on_tick)
	add_child(_tick_timer)


# ── Session / roster ──
func on_session(host_id: String, roster: Array) -> void:
	_state.host_id = host_id
	reconcile_roster(roster)
	if _debug and _bot_ids.is_empty():
		_add_debug_bots()
	_broadcast()
	if _autostart:
		for k in ["setup_ms", "clue_ms", "discussion_ms", "vote_ms", "reveal_ms", "continue_or_end_ms", "informant_guess_ms"]:
			_state.settings[k] = 600
		handle_intent(_state.host_id, {"kind": CW.INTENT_START_GAME, "v": CW.PROTOCOL_VERSION})


func _add_debug_bots() -> void:
	for i in DEBUG_BOT_COUNT:
		var pid := "bot-%d" % i
		_bot_ids.append(pid)
		var p := CwPlayerState.new()
		p.id = pid
		p.display_name = "BOT-%d" % (i + 1)
		p.is_playing = true
		p.connected = true
		_state.players[pid] = p
		_state.game_scores[pid] = 0


func on_player_joined(_player: Dictionary) -> void:
	reconcile_roster(_net.players)
	_broadcast()


func on_player_left(pid: String) -> void:
	if _state.phase == CW.PHASE_LOBBY:
		_state.players.erase(pid)
		_state.game_scores.erase(pid)
	else:
		# Mid-game: keep the slot but mark gone, then let the FSM clean up turn/votes/wins.
		var p: CwPlayerState = _state.get_player(pid)
		if p != null:
			p.connected = false
			p.is_eliminated = true
		_context.handle_player_left(pid)
	reconcile_roster(_net.players)
	_broadcast()


## Mirror the KnockBox transport roster into game state (authoritative for membership + order).
## During lobby, add/remove freely; once a game is running, only mark connected/disconnected.
func reconcile_roster(roster: Array) -> void:
	var seen := {}
	for entry in roster:
		var pid := str(entry.get("id", ""))
		if pid == "":
			continue
		seen[pid] = true
		var p: CwPlayerState = _state.get_player(pid)
		if p == null:
			if _state.phase == CW.PHASE_LOBBY:
				p = CwPlayerState.new()
				p.id = pid
				p.display_name = str(entry.get("displayName", "Player"))
				# The host slot honours the HostPlays setting; guests always play.
				if pid == _state.host_id:
					p.is_playing = bool(_state.settings.get("host_plays", false))
				_state.players[pid] = p
				_state.game_scores[pid] = 0
			# A non-lobby join with no existing slot is handled defensively (ignored here;
			# the lobby is closed on game start so this is rare).
		else:
			p.display_name = str(entry.get("displayName", p.display_name))
			p.connected = true
	# Drop lobby members no longer present in the transport roster (keep debug bots).
	if _state.phase == CW.PHASE_LOBBY:
		for pid in _state.players.keys():
			if not seen.has(pid) and not _bot_ids.has(pid):
				_state.players.erase(pid)
				_state.game_scores.erase(pid)


# ── Intent handling ──
func handle_intent(from_id: String, intent: Dictionary) -> void:
	var kind := str(intent.get("kind", ""))

	# sync is special: re-project this player's view only.
	if kind == CW.INTENT_SYNC:
		_send_view(from_id)
		return

	# Host-only guard.
	if kind in CW.HOST_ONLY_INTENTS and from_id != _state.host_id:
		_send_error(from_id, "Only the host can do that.")
		return

	var err := _apply_intent(from_id, kind, intent)
	if err != "":
		_send_error(from_id, err)
		# Re-project so the offender's UI snaps back to truth.
		_send_view(from_id)
		return
	_broadcast()


## Returns "" on success, or an error message. Phase-1 FSM intents are delegated to _context.
func _apply_intent(from_id: String, kind: String, intent: Dictionary) -> String:
	match kind:
		CW.INTENT_SET_HOST_PLAYS:
			if _state.phase != CW.PHASE_LOBBY:
				return "Can only change while in the lobby."
			var plays := bool(intent.get("value", false))
			_state.settings["host_plays"] = plays
			var hp: CwPlayerState = _state.get_player(_state.host_id)
			if hp != null:
				hp.is_playing = plays
			return ""
		CW.INTENT_UPDATE_SETTINGS:
			if _state.phase != CW.PHASE_LOBBY:
				return "Can only change settings in the lobby."
			var incoming = intent.get("settings", {})
			if incoming is Dictionary:
				for k in incoming.keys():
					if _state.settings.has(k):
						_state.settings[k] = incoming[k]
			return ""
		CW.INTENT_KICK_PLAYER:
			if _state.phase != CW.PHASE_LOBBY:
				return "Can only kick in the lobby."
			var target := str(intent.get("target_id", ""))
			if target == _state.host_id:
				return "Can't kick the host."
			# Ask the platform to evict + bar the player (their GamePlayerLeft echo drives the
			# authoritative removal via on_player_left). Also remove locally so the host UI updates
			# immediately and the editor loopback (no platform echo) still works.
			if _net.has_method("kick_player"):
				_net.kick_player(target)
			_state.players.erase(target)
			_state.game_scores.erase(target)
			return ""
		_:
			# All gameplay intents (start_game, submit_clue, cast_vote, ...) route to the FSM.
			return _context.handle_intent(from_id, kind, intent)


# ── Tick (timed phase transitions) ──
func _on_tick() -> void:
	if _state.phase != CW.PHASE_LOBBY and bool(_state.settings.get("enable_timers", true)):
		if _context.tick(Time.get_ticks_msec()):
			_broadcast()
	if _debug:
		_drive_bots()
	if _autostart and _state.phase == CW.PHASE_GAME_OVER:
		print("[AUTOSTART] reached game over: ", _state.win_result)
		get_tree().quit()


## Editor-only: bots auto-submit clues, vote, and forfeit informant guesses so a full game can be
## played solo. Paced by a cooldown. Each bot action goes through handle_intent (which broadcasts).
func _drive_bots() -> void:
	if _bot_ids.is_empty() or _context.fsm == null:
		return
	_bot_cooldown -= 1.0 / TICK_HZ
	if _bot_cooldown > 0.0:
		return
	# Fast in headless autostart (must beat the phase timeout); paced for visible editor play.
	_bot_cooldown = 0.05 if _autostart else 0.6
	match _state.phase:
		CW.PHASE_CLUE:
			var cur: String = _state.current_player_id()
			if _bot_ids.has(cur):
				var p: CwPlayerState = _state.get_player(cur)
				if p != null and not p.has_submitted_clue:
					_bot_clue_n += 1
					handle_intent(cur, {"kind": CW.INTENT_SUBMIT_CLUE, "clue": "intel%d" % _bot_clue_n})
		CW.PHASE_DISCUSSION:
			for bot_id in _bot_ids:
				var p: CwPlayerState = _state.get_player(bot_id)
				if p == null or p.is_eliminated or p.has_voted:
					continue
				var target := _pick_bot_target(bot_id)
				if target != "":
					handle_intent(bot_id, {"kind": CW.INTENT_CAST_VOTE, "target_id": target})
					handle_intent(bot_id, {"kind": CW.INTENT_LOCK_IN_VOTE})
				return  # one bot per cooldown for visible pacing
		CW.PHASE_CONTINUE_OR_END:
			for bot_id in _bot_ids:
				var p: CwPlayerState = _state.get_player(bot_id)
				if p != null and not p.is_eliminated and p.continue_or_end_vote == null:
					handle_intent(bot_id, {"kind": CW.INTENT_CONTINUE_OR_END_ROUND, "vote_to_end": false})
					return
		CW.PHASE_REVEAL:
			if bool(_state.awaiting_informant_guess):
				var elim = _state.last_elimination
				if elim != null and _bot_ids.has(str(elim.get("player_id", ""))):
					handle_intent(str(elim.get("player_id", "")),
						{"kind": CW.INTENT_INFORMANT_GUESS, "guess": "???"})


func _pick_bot_target(bot_id: String) -> String:
	for p in _context.alive_players():
		if p.id != bot_id:
			return p.id
	return ""


# ── Projection / delivery ──
func _broadcast() -> void:
	_sync_lobby_open()
	_state.seq += 1
	for entry in _net.players:
		var pid := str(entry.get("id", ""))
		if pid == "":
			continue
		var view := CwProjector.project_for(_state, pid)
		if pid == _state.host_id:
			_client.deliver_local_view(view)
		else:
			_net.send_to(pid, view)


func _send_view(pid: String) -> void:
	var view := CwProjector.project_for(_state, pid)
	if pid == _state.host_id:
		_client.deliver_local_view(view)
	else:
		_net.send_to(pid, view)


var _lobby_open_state: int = -1  # -1 unknown, 0 closed, 1 open

func _sync_lobby_open() -> void:
	var open := 1 if _state.is_joinable else 0
	if open == _lobby_open_state:
		return
	_lobby_open_state = open
	if _net.has_method("set_lobby_open"):
		_net.set_lobby_open(_state.is_joinable)


func _send_error(pid: String, message: String) -> void:
	var payload := {"kind": CW.MSG_ERROR, "v": CW.PROTOCOL_VERSION, "message": message}
	if pid == _state.host_id:
		_client.error_received.emit(message)
	else:
		_net.send_to(pid, payload)
