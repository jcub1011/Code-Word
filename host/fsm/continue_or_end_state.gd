## CwContinueOrEndRoundPhaseState — after a non-Informant elimination (game not auto-ended), alive
## players vote to continue another clue round or end the game now. Majority "end" -> game over;
## otherwise (including timeout) -> next clue round. Ports ContinueOrEndRoundPhaseState.
class_name CwContinueOrEndRoundPhaseState
extends CwPhaseState


func on_enter(ctx) -> Variant:
	ctx.state.phase = CW.PHASE_CONTINUE_OR_END
	ctx.state.end_game_voters.clear()
	for p in ctx.alive_players():
		p.continue_or_end_vote = null
	set_timer(ctx, int(ctx.state.settings.get("continue_or_end_ms", 30000)))
	return null


func handle(ctx, from_id: String, kind: String, intent: Dictionary) -> Variant:
	if kind != CW.INTENT_CONTINUE_OR_END_ROUND:
		return null
	var voter: CwPlayerState = ctx.state.get_player(from_id)
	if voter == null or voter.is_eliminated:
		return "Only alive players may vote."
	var vote_to_end := bool(intent.get("vote_to_end", false))
	# Toggle: same option again rescinds.
	if voter.continue_or_end_vote == vote_to_end:
		voter.continue_or_end_vote = null
		ctx.state.end_game_voters.erase(from_id)
		return ""
	voter.continue_or_end_vote = vote_to_end
	if vote_to_end:
		ctx.state.end_game_voters[from_id] = true
	else:
		ctx.state.end_game_voters.erase(from_id)
	if ctx.state.end_game_voters.size() >= ctx.required_majority():
		return _to_game_over(ctx)
	if _all_alive_decided(ctx):
		return _tally(ctx)
	return ""


func tick(ctx, now: int) -> Variant:
	if not expired(ctx, now):
		return null
	# Non-voters default to "continue".
	for p in ctx.alive_players():
		if p.continue_or_end_vote == null:
			p.continue_or_end_vote = false
	return _tally(ctx)


func on_player_left(ctx, _pid: String) -> Variant:
	if not ctx.alive_players().is_empty() and _all_alive_decided(ctx):
		return _tally(ctx)
	return null


func _all_alive_decided(ctx) -> bool:
	for p in ctx.alive_players():
		if p.continue_or_end_vote == null:
			return false
	return true


func _tally(ctx) -> Variant:
	if ctx.state.end_game_voters.size() >= ctx.required_majority():
		return _to_game_over(ctx)
	return CwCluePhaseState.new()


func _to_game_over(ctx) -> Variant:
	ctx.state.win_result = ctx.check_win_conditions()
	return CwGameOverState.new()
