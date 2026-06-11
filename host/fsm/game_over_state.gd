## CwGameOverState — terminal state for a single game. Applies end-of-game scoring, and handles
## starting the next game or returning to the lobby (both host-only, guarded by GameHost).
## return_to_lobby is handled by CwContext directly; here we cover start_next_game. Ports GameOverState.
class_name CwGameOverState
extends CwPhaseState


func on_enter(ctx) -> Variant:
	var s = ctx.state
	if s.win_result == null:
		s.win_result = ctx.check_win_conditions()
	ctx.apply_end_of_game_scoring(s.win_result)
	s.phase = CW.PHASE_GAME_OVER
	s.awaiting_informant_guess = false
	s.phase_ends_at_ticks = 0
	s.phase_duration_seconds = 0.0
	return null


func handle(ctx, _from_id: String, kind: String, _intent: Dictionary) -> Variant:
	if kind != CW.INTENT_START_NEXT_GAME:
		return null
	var s = ctx.state
	if s.current_game_number >= int(s.settings.get("total_games", 5)):
		return "All games have been played."
	s.current_game_number += 1
	s.current_elimination_cycle = 0
	s.current_player_index = 0
	s.word_pair = []
	s.current_round_clues.clear()
	s.current_round_votes.clear()
	s.used_clues.clear()
	s.last_elimination = null
	s.last_informant_guess = null
	s.awaiting_informant_guess = false
	s.win_result = null
	s.end_game_voters.clear()
	s.skip_time_voters.clear()
	for p in ctx.game_players():
		p.reset_for_new_game()  # clears role/word/eliminated/clue/vote and resets score to 0
	ctx.shuffle(s.turn_order)
	return CwSetupState.new()
