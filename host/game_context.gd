## CwContext — owns the FSM and the helpers that operate on CwState (ports CodewordGameContext +
## the FSM driver). All gameplay logic funnels through handle_intent / tick, which the single
## host calls; the single-threaded main loop serializes them (the old server lock is implicit).
class_name CwContext
extends RefCounted

var state: CwState
var rng := RandomNumberGenerator.new()
var word_bank: WordBank = null
var fsm: CwPhaseState = null  # current phase state (null in lobby)

func _init(p_state: CwState) -> void:
	state = p_state
	rng.randomize()
	word_bank = WordBank.new()


# ── Intent / tick entry points ────────────────────────────────────────────────

## Returns "" on success, or an error message (rejected intent).
func handle_intent(from_id: String, kind: String, intent: Dictionary) -> String:
	if kind == CW.INTENT_START_GAME:
		return start_game()
	if kind == CW.INTENT_RETURN_TO_LOBBY:
		if fsm == null:
			return "Not in a game."
		return_to_lobby()
		return ""
	if fsm == null:
		return "Not allowed right now."
	var result = fsm.handle(self, from_id, kind, intent)
	if result is CwPhaseState:
		transition_to(result)
		return ""
	if result is String:
		return result  # "" success, else error
	return ""


## Returns true if state changed and the host should re-broadcast.
func tick(now: int) -> bool:
	if fsm == null:
		return false
	var result = fsm.tick(self, now)
	if result is CwPhaseState:
		transition_to(result)
		return true
	if result is bool:
		return result
	return false


func transition_to(next: CwPhaseState) -> void:
	while next != null:
		if fsm != null:
			fsm.on_exit(self)
		fsm = next
		next = fsm.on_enter(self)


# ── Lobby <-> game ──────────────────────────────────────────────────────────
func start_game() -> String:
	if fsm != null or state.phase != CW.PHASE_LOBBY:
		return "Game already started."
	# Participants = playing + connected players (host included only if host_plays).
	state.turn_order.clear()
	for pid in state.players.keys():
		var p: CwPlayerState = state.players[pid]
		if p.is_playing and p.connected:
			state.turn_order.append(pid)
	if state.turn_order.size() < CW.MIN_PLAYERS:
		state.turn_order.clear()
		return "Need at least %d players to start." % CW.MIN_PLAYERS
	state.current_player_index = 0
	state.current_game_number = 1
	state.current_elimination_cycle = 0
	state.is_joinable = false
	for pid in state.turn_order:
		state.players[pid].reset_for_new_game()
	transition_to(CwSetupState.new())
	return ""


func return_to_lobby() -> void:
	fsm = null
	state.phase = CW.PHASE_LOBBY
	state.is_joinable = true
	state.turn_order.clear()
	state.current_player_index = 0
	state.current_elimination_cycle = 0
	state.word_pair = []
	state.current_round_clues.clear()
	state.current_round_votes.clear()
	state.used_clues.clear()
	state.last_elimination = null
	state.last_informant_guess = null
	state.awaiting_informant_guess = false
	state.win_result = null
	state.end_game_voters.clear()
	state.skip_time_voters.clear()
	state.phase_ends_at_ticks = 0
	state.phase_duration_seconds = 0.0
	for p in state.players.values():
		p.reset_for_new_game()
		p.score = 0


# ── Participants / queries ────────────────────────────────────────────────────
func game_players() -> Array:
	var out: Array = []
	for pid in state.turn_order:
		if state.players.has(pid):
			out.append(state.players[pid])
	return out


func alive_players() -> Array:
	var out: Array = []
	for p in game_players():
		if not p.is_eliminated and p.connected:
			out.append(p)
	return out


func required_majority() -> int:
	return int(floor(alive_players().size() / 2.0)) + 1


func all_alive_submitted_clue() -> bool:
	for p in alive_players():
		if not p.has_submitted_clue:
			return false
	return true


func all_alive_voted() -> bool:
	for p in alive_players():
		if not p.has_voted:
			return false
	return true


func next_turn() -> void:
	if state.turn_order.is_empty():
		return
	state.current_player_index = (state.current_player_index + 1) % state.turn_order.size()


## Advance current_player_index to the next alive player who hasn't submitted. Returns false if
## none exists (index restored). Ports CluePhaseState.AdvanceToNextEligibleClueGiver.
func advance_to_next_eligible_clue_giver() -> bool:
	var n := state.turn_order.size()
	if n == 0:
		return false
	if state.current_player_index >= n:
		state.current_player_index = 0
	var start := state.current_player_index
	for i in n:
		var pid: String = state.turn_order[state.current_player_index]
		var p: CwPlayerState = state.get_player(pid)
		if p != null and not p.is_eliminated and p.connected and not p.has_submitted_clue:
			return true
		next_turn()
	state.current_player_index = start
	return false


# ── Role assignment ───────────────────────────────────────────────────────────
func assign_roles() -> void:
	var ids := state.turn_order.duplicate()
	shuffle(ids)
	var dist := get_role_distribution(ids.size())
	state.word_pair = word_bank.select_word_pair(rng, state.used_word_groups)
	var idx := 0
	for i in dist[0]:
		var p: CwPlayerState = state.get_player(ids[idx]); idx += 1
		p.role = CW.ROLE_AGENT
		p.secret_word = state.word_pair[0]
	for i in dist[1]:
		var p: CwPlayerState = state.get_player(ids[idx]); idx += 1
		p.role = CW.ROLE_INSIDER
		p.secret_word = state.word_pair[1]
	for i in dist[2]:
		var p: CwPlayerState = state.get_player(ids[idx]); idx += 1
		p.role = CW.ROLE_INFORMANT
		p.secret_word = ""


## Returns [agents, insiders, informants] for the given player count (4-8).
static func get_role_distribution(count: int) -> Array:
	match count:
		4: return [3, 1, 0]
		5: return [3, 1, 1]
		6: return [4, 1, 1]
		7: return [4, 2, 1]
		8: return [5, 2, 1]
		_:
			# Defensive fallback (min/max enforced elsewhere): mostly agents, 1 insider.
			return [maxi(1, count - 1), 1, 0]


# ── Vote tallying ───────────────────────────────────────────────────────────
## Returns the eliminated player's id, or "" on a tie / no votes.
func tally_votes() -> String:
	var counts := {}
	for p in alive_players():
		if p.has_voted and p.vote_target_id != "":
			counts[p.vote_target_id] = int(counts.get(p.vote_target_id, 0)) + 1
	if counts.is_empty():
		return ""
	var best_id := ""
	var best := -1
	var tie := false
	for tid in counts.keys():
		var c: int = counts[tid]
		if c > best:
			best = c; best_id = tid; tie = false
		elif c == best:
			tie = true
	if tie:
		return ""
	return best_id


# ── Win conditions ───────────────────────────────────────────────────────────
func check_win_conditions() -> Dictionary:
	var alive := alive_players()
	var alive_count := alive.size()
	var too_few := alive_count <= 2
	var majority_end := state.end_game_voters.size() > 0 and state.end_game_voters.size() >= required_majority()
	if not too_few and not majority_end:
		return {"game_over": false, "winning_team": "", "reason": "Game continues."}
	var reason := ("Only %d player(s) remain." % alive_count) if too_few else "Majority voted to end the game."
	for p in alive:
		if p.role == CW.ROLE_INFORMANT:
			return {"game_over": true, "winning_team": CW.ROLE_INFORMANT, "reason": reason}
	for p in alive:
		if p.role == CW.ROLE_INSIDER:
			return {"game_over": true, "winning_team": CW.ROLE_INSIDER, "reason": reason}
	return {"game_over": true, "winning_team": CW.ROLE_AGENT, "reason": reason}


# ── Cycle reset ───────────────────────────────────────────────────────────────
func reset_elimination_cycle_state() -> void:
	for p in alive_players():
		p.reset_for_cycle()
	state.current_round_clues.clear()
	state.current_round_votes.clear()
	state.last_elimination = null
	state.last_informant_guess = null
	state.awaiting_informant_guess = false
	state.end_game_voters.clear()
	state.skip_time_voters.clear()


# ── Scoring ────────────────────────────────────────────────────────────────
## Per-cycle. Call BEFORE reset_elimination_cycle_state, after marking the eliminated player.
func apply_cycle_scoring(eliminated_id: String) -> void:
	for voter in alive_players():
		if voter.role == CW.ROLE_AGENT and voter.has_voted and voter.vote_target_id != "":
			var target: CwPlayerState = state.get_player(voter.vote_target_id)
			if target != null:
				if target.role == CW.ROLE_AGENT:
					voter.score -= 1
				elif target.role == CW.ROLE_INSIDER or target.role == CW.ROLE_INFORMANT:
					voter.score += 1
	for p in alive_players():
		if p.role == CW.ROLE_INSIDER or p.role == CW.ROLE_INFORMANT:
			if p.id == eliminated_id:
				p.score -= 1
			else:
				p.score += 1


## End of game: +2 surviving, +1 winning team, +3 informant correct guess. Then persist cumulative.
func apply_end_of_game_scoring(win_result: Dictionary) -> void:
	var team := str(win_result.get("winning_team", ""))
	for p in game_players():
		if not p.is_eliminated:
			p.score += 2
		if team != "" and p.role == team:
			p.score += 1
	if state.last_informant_guess != null and bool(state.last_informant_guess.get("was_correct", false)):
		var inf: CwPlayerState = state.get_player(str(state.last_informant_guess.get("player_id", "")))
		if inf != null:
			inf.score += 3
	for p in game_players():
		state.game_scores[p.id] = int(state.game_scores.get(p.id, 0)) + p.score


# ── Disconnect cleanup (Phase 2 deepens; basic turn/vote fixups here) ──────────
func handle_player_left(pid: String) -> void:
	if fsm == null:
		return
	var left_index := state.turn_order.find(pid)
	if left_index >= 0:
		state.turn_order.remove_at(left_index)
		if left_index < state.current_player_index:
			state.current_player_index -= 1
		if state.current_player_index >= state.turn_order.size():
			state.current_player_index = 0
	# Void votes targeting the departed player.
	for p in state.players.values():
		if p.vote_target_id == pid:
			p.vote_target_id = ""
	state.end_game_voters.erase(pid)
	state.skip_time_voters.erase(pid)
	# Re-check win conditions first; end the game if it collapsed.
	var win := check_win_conditions()
	if win.get("game_over", false):
		state.win_result = win
		transition_to(CwGameOverState.new())
		return
	# Let the current phase re-evaluate completion (e.g. the leaver was the last to act).
	var next = fsm.on_player_left(self, pid)
	if next is CwPhaseState:
		transition_to(next)


# ── Utility ────────────────────────────────────────────────────────────────
func shuffle(arr: Array) -> void:
	var n := arr.size()
	while n > 1:
		n -= 1
		var k := rng.randi_range(0, n)
		var tmp = arr[n]; arr[n] = arr[k]; arr[k] = tmp
