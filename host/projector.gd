## CwProjector — builds a per-recipient view Dictionary from the canonical CwState (ports
## CodewordStateProjector). DEFAULT-DENY: start from public data and add a recipient's own
## secret (role/word) only for that recipient. The word pair NEVER appears in any view; other
## players' roles appear only once revealed (eliminated, or game over).
class_name CwProjector
extends RefCounted


static func project_for(state: CwState, recipient_id: String) -> Dictionary:
	var now := Time.get_ticks_msec()
	var remaining_ms := -1
	if state.phase_ends_at_ticks > 0:
		remaining_ms = max(0, state.phase_ends_at_ticks - now)

	var me: CwPlayerState = state.get_player(recipient_id)
	var reveal_all := state.phase == CW.PHASE_GAME_OVER

	var pub_players: Array = []
	for p in state.ordered_players():
		var revealed_role := ""
		if reveal_all or p.is_eliminated:
			revealed_role = p.role
		pub_players.append({
			"id": p.id,
			"display_name": p.display_name,
			"connected": p.connected,
			"is_playing": p.is_playing,
			"is_host": p.id == state.host_id,
			"is_eliminated": p.is_eliminated,
			"has_submitted_clue": p.has_submitted_clue,
			"has_voted": p.has_voted,
			"vote_target_id": p.vote_target_id,
			"continue_or_end_vote": p.continue_or_end_vote,
			"has_voted_to_end_game": p.has_voted_to_end_game,
			"has_voted_to_skip_time": p.has_voted_to_skip_time,
			"score": p.score,
			"clue_history": p.clue_history.duplicate(),
			"revealed_role": revealed_role,
		})

	var alive := state.alive_players()
	var required_majority := int(floor(alive.size() / 2.0)) + 1

	return {
		"kind": CW.MSG_VIEW,
		"v": CW.PROTOCOL_VERSION,
		"seq": state.seq,
		"phase": state.phase,
		"host_id": state.host_id,
		"recipient_id": recipient_id,
		"am_host": recipient_id == state.host_id,
		"is_joinable": state.is_joinable,
		"current_game_number": state.current_game_number,
		"current_elimination_cycle": state.current_elimination_cycle,
		"current_player_id": state.current_player_id(),

		# Recipient-only secrets.
		"my_role": me.role if me != null else "",
		"my_secret_word": me.secret_word if me != null else "",
		"my_is_playing": me.is_playing if me != null else false,

		# Lobby helpers (the UI never re-implements the rule).
		"min_players": CW.MIN_PLAYERS,
		"can_start": _can_start(state),

		"players": pub_players,
		"current_round_clues": state.current_round_clues.duplicate(true),
		"current_round_votes": state.current_round_votes.duplicate(true),
		"used_clues": state.used_clues.duplicate(true),

		"last_elimination": state.last_elimination,
		"last_informant_guess": state.last_informant_guess,
		"awaiting_informant_guess": state.awaiting_informant_guess,
		"win_result": state.win_result,

		"end_game_vote_count": state.end_game_voters.size(),
		"skip_time_vote_count": state.skip_time_voters.size(),
		"required_majority": required_majority,
		"i_voted_to_end_game": state.end_game_voters.has(recipient_id),
		"i_voted_to_skip_time": state.skip_time_voters.has(recipient_id),

		"game_scores": state.game_scores.duplicate(true),
		"settings": state.settings.duplicate(true),

		"phase_remaining_ms": remaining_ms,
		"phase_duration_seconds": state.phase_duration_seconds,
	}


static func _can_start(state: CwState) -> bool:
	if state.phase != CW.PHASE_LOBBY:
		return false
	var count := 0
	for p in state.players.values():
		if p.connected and p.is_playing:
			count += 1
	return count >= CW.MIN_PLAYERS
