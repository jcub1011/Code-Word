## CwRevealPhaseState — shows the vote result, applies per-cycle scoring, and (if the Informant was
## eliminated) waits for their word guess. Then checks win conditions: game over, or continue to
## the next cycle. Ports RevealPhaseState.
##
## NOTE (vertical slice): on "continue" this returns straight to CwCluePhaseState. Phase 2 inserts
## CwContinueOrEndRoundPhaseState for the non-tie case.
class_name CwRevealPhaseState
extends CwPhaseState


func on_enter(ctx) -> Variant:
	var s = ctx.state
	s.phase = CW.PHASE_REVEAL
	var elim = s.last_elimination
	var had_elim := elim != null and not bool(elim.get("was_tie", false))
	var eliminated_id := str(elim.get("player_id", "")) if had_elim else ""
	ctx.apply_cycle_scoring(eliminated_id)

	if had_elim:
		var eliminated: CwPlayerState = s.get_player(eliminated_id)
		if eliminated != null and eliminated.role == CW.ROLE_INFORMANT:
			s.awaiting_informant_guess = true
			set_timer(ctx, int(s.settings.get("informant_guess_ms", 30000)))
			return null
		var win: Dictionary = ctx.check_win_conditions()
		if win.get("game_over", false):
			s.win_result = win
			return CwGameOverState.new()
	set_timer(ctx, int(s.settings.get("reveal_ms", 10000)))
	return null


func handle(ctx, from_id: String, kind: String, intent: Dictionary) -> Variant:
	if kind != CW.INTENT_INFORMANT_GUESS:
		return null
	var s = ctx.state
	if not s.awaiting_informant_guess:
		return "No Informant guess is expected right now."
	var elim = s.last_elimination
	if elim == null or from_id != str(elim.get("player_id", "")):
		return "Only the eliminated Informant may guess."
	var player: CwPlayerState = s.get_player(from_id)
	if player == null or player.role != CW.ROLE_INFORMANT:
		return "Only the Informant may guess."

	var guess := str(intent.get("guess", ""))
	var agent_word: String = s.word_pair[0] if s.word_pair.size() > 0 else ""
	var is_correct := guess.strip_edges().to_lower() == agent_word.to_lower() and agent_word != ""
	s.awaiting_informant_guess = false
	s.last_informant_guess = {
		"player_id": player.id, "player_name": player.display_name,
		"guessed_word": guess, "was_correct": is_correct,
	}
	if is_correct:
		s.win_result = {"game_over": true, "winning_team": CW.ROLE_INFORMANT,
			"reason": "Informant correctly guessed the Agent word."}
		return CwGameOverState.new()
	var win: Dictionary = ctx.check_win_conditions()
	if win.get("game_over", false):
		s.win_result = win
		return CwGameOverState.new()
	set_timer(ctx, int(s.settings.get("reveal_ms", 10000)))
	return ""


func tick(ctx, now: int) -> Variant:
	if not expired(ctx, now):
		return null
	var s = ctx.state
	if s.awaiting_informant_guess:
		# Informant forfeited (timed out) — treat as a wrong guess.
		s.awaiting_informant_guess = false
		var elim = s.last_elimination
		if elim != null:
			s.last_informant_guess = {
				"player_id": str(elim.get("player_id", "")),
				"player_name": str(elim.get("player_name", "")),
				"guessed_word": "", "was_correct": false,
			}
		var win: Dictionary = ctx.check_win_conditions()
		if win.get("game_over", false):
			s.win_result = win
			return CwGameOverState.new()
		set_timer(ctx, int(s.settings.get("reveal_ms", 10000)))
		return true
	# After a real elimination, ask whether to continue or end. On a tie, skip to next clue round.
	var last = s.last_elimination
	if last != null and not bool(last.get("was_tie", false)):
		return CwContinueOrEndRoundPhaseState.new()
	return CwCluePhaseState.new()
