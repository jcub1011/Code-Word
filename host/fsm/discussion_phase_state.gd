## CwDiscussionPhaseState — combined discussion + voting. Players cast/lock votes; may vote to end
## the game or skip remaining time (toggle, once per cycle); host may force advance. On end
## (all locked, skip majority, host advance, or timeout) tallies and moves to reveal. End-game
## majority jumps straight to game over. Ports DiscussionPhaseState.
class_name CwDiscussionPhaseState
extends CwPhaseState


func on_enter(ctx) -> Variant:
	ctx.state.phase = CW.PHASE_DISCUSSION
	ctx.state.end_game_voters.clear()
	ctx.state.skip_time_voters.clear()
	set_timer(ctx, int(ctx.state.settings.get("discussion_ms", 120000)))
	return null


func handle(ctx, from_id: String, kind: String, intent: Dictionary) -> Variant:
	match kind:
		CW.INTENT_VOTE_END_GAME:
			return _vote_end_game(ctx, from_id)
		CW.INTENT_SKIP_TIME:
			return _skip_time(ctx, from_id)
		CW.INTENT_ADVANCE_TO_VOTE:
			return _tally_and_transition(ctx)  # host-only (guarded by GameHost)
		CW.INTENT_CAST_VOTE:
			return _cast_vote(ctx, from_id, str(intent.get("target_id", "")))
		CW.INTENT_LOCK_IN_VOTE:
			return _lock_in(ctx, from_id)
		_:
			return null


func tick(ctx, now: int) -> Variant:
	if not expired(ctx, now):
		return null
	return _tally_and_transition(ctx)


# ── Handlers ──
func _vote_end_game(ctx, from_id: String) -> Variant:
	var p: CwPlayerState = ctx.state.get_player(from_id)
	if p == null or p.is_eliminated:
		return "Only alive players may vote to end the game."
	if p.has_voted_to_end_game:
		p.has_voted_to_end_game = false
		ctx.state.end_game_voters.erase(from_id)
		return ""
	p.has_voted_to_end_game = true
	ctx.state.end_game_voters[from_id] = true
	if ctx.state.end_game_voters.size() >= ctx.required_majority():
		ctx.state.win_result = ctx.check_win_conditions()
		return CwGameOverState.new()
	return ""


func _skip_time(ctx, from_id: String) -> Variant:
	var p: CwPlayerState = ctx.state.get_player(from_id)
	if p == null or p.is_eliminated:
		return "Only alive players may vote to skip time."
	if p.has_voted_to_skip_time:
		p.has_voted_to_skip_time = false
		ctx.state.skip_time_voters.erase(from_id)
		return ""
	p.has_voted_to_skip_time = true
	ctx.state.skip_time_voters[from_id] = true
	if ctx.state.skip_time_voters.size() >= ctx.required_majority():
		return _tally_and_transition(ctx)
	return ""


func _cast_vote(ctx, from_id: String, target_id: String) -> Variant:
	var voter: CwPlayerState = ctx.state.get_player(from_id)
	if voter == null or voter.is_eliminated:
		return "Only alive players may vote."
	if voter.has_voted:
		return "You have already locked in your vote."
	if target_id == from_id:
		return "You cannot vote for yourself."
	var target: CwPlayerState = ctx.state.get_player(target_id)
	if target == null or target.is_eliminated:
		return "You cannot vote for an eliminated player."
	# Toggle.
	voter.vote_target_id = "" if voter.vote_target_id == target_id else target_id
	return ""


func _lock_in(ctx, from_id: String) -> Variant:
	var voter: CwPlayerState = ctx.state.get_player(from_id)
	if voter == null or voter.is_eliminated:
		return "Only alive players may lock in a vote."
	if voter.has_voted:
		return "You have already locked in your vote."
	if voter.vote_target_id == "":
		return "You must select a target before locking in."
	var target: CwPlayerState = ctx.state.get_player(voter.vote_target_id)
	if target == null or target.is_eliminated:
		return "Your selected target is no longer valid."
	voter.has_voted = true
	ctx.state.current_round_votes.append({
		"voter_id": voter.id, "voter_name": voter.display_name,
		"target_id": target.id, "target_name": target.display_name,
	})
	if ctx.all_alive_voted():
		return _tally_and_transition(ctx)
	return ""


func on_player_left(ctx, _pid: String) -> Variant:
	# If the leaver was the last alive player who hadn't voted, resolve the round.
	if not ctx.alive_players().is_empty() and ctx.all_alive_voted():
		return _tally_and_transition(ctx)
	return null


func _tally_and_transition(ctx) -> Variant:
	# Abstain non-voters.
	for p in ctx.alive_players():
		if not p.has_voted:
			p.has_voted = true
			p.vote_target_id = ""
	var eliminated_id: String = ctx.tally_votes()
	if eliminated_id != "":
		var e: CwPlayerState = ctx.state.get_player(eliminated_id)
		e.is_eliminated = true
		ctx.state.last_elimination = {
			"player_id": e.id, "player_name": e.display_name, "role": e.role, "was_tie": false,
		}
	else:
		ctx.state.last_elimination = {
			"player_id": "", "player_name": "", "role": "", "was_tie": true,
		}
	return CwRevealPhaseState.new()
