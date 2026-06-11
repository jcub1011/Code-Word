## CwCluePhaseState — each alive player submits a one-word clue in turn order. Validates the clue,
## advances the turn, auto-submits "..." on timeout, and moves to discussion when all have
## submitted. Ports CluePhaseState.
class_name CwCluePhaseState
extends CwPhaseState


func on_enter(ctx) -> Variant:
	ctx.reset_elimination_cycle_state()
	ctx.state.phase = CW.PHASE_CLUE
	if not ctx.advance_to_next_eligible_clue_giver():
		return CwGameOverState.new()
	set_timer(ctx, int(ctx.state.settings.get("clue_ms", 30000)))
	return null


func handle(ctx, from_id: String, kind: String, _intent: Dictionary) -> Variant:
	if kind != CW.INTENT_SUBMIT_CLUE:
		return null
	var s = ctx.state
	if from_id != s.current_player_id():
		return "It is not your turn to submit a clue."
	var player: CwPlayerState = s.get_player(from_id)
	if player == null:
		return "Player not found."
	if player.has_submitted_clue:
		return "You have already submitted a clue."
	var clue := str(_intent.get("clue", "")).strip_edges()
	if clue == "":
		return "Clue cannot be empty."
	if clue.length() > CW.MAX_CLUE_LEN:
		return "Clue must be %d characters or less." % CW.MAX_CLUE_LEN
	if player.secret_word != "" and clue.to_lower() == player.secret_word.to_lower():
		return "You cannot use your own secret word as a clue."
	if s.used_clues.has(clue.to_lower()):
		return "This clue has already been used in the current game."

	_record_clue(s, player, clue)
	if ctx.all_alive_submitted_clue():
		return CwDiscussionPhaseState.new()
	ctx.next_turn()
	ctx.advance_to_next_eligible_clue_giver()
	set_timer(ctx, int(s.settings.get("clue_ms", 30000)))
	return ""


func tick(ctx, now: int) -> Variant:
	if not expired(ctx, now):
		return null
	var s = ctx.state
	var player: CwPlayerState = s.get_player(s.current_player_id())
	if player != null and not player.has_submitted_clue:
		_record_clue(s, player, "...")
	if ctx.all_alive_submitted_clue():
		return CwDiscussionPhaseState.new()
	ctx.next_turn()
	ctx.advance_to_next_eligible_clue_giver()
	set_timer(ctx, int(s.settings.get("clue_ms", 30000)))
	return true


func on_player_left(ctx, _pid: String) -> Variant:
	# The leaver may have been the active clue-giver, or the last needed submission.
	if ctx.all_alive_submitted_clue():
		return CwDiscussionPhaseState.new()
	ctx.advance_to_next_eligible_clue_giver()
	return null


static func _record_clue(s, player, clue: String) -> void:
	player.has_submitted_clue = true
	player.current_clue = clue
	player.clue_history.append(clue)
	if not s.used_clues.has(clue.to_lower()):
		s.used_clues[clue.to_lower()] = player.display_name
	s.current_round_clues.append({
		"player_id": player.id, "player_name": player.display_name, "clue": clue,
	})
