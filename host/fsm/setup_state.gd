## CwSetupState — timed setup (5s). Increments the cycle, assigns roles + word pair, randomizes
## clue order on the first cycle, then auto-advances to the clue phase. Ports SetupState.
class_name CwSetupState
extends CwPhaseState


func on_enter(ctx) -> Variant:
	var s = ctx.state
	s.current_elimination_cycle += 1
	ctx.assign_roles()
	if s.current_elimination_cycle == 1:
		ctx.shuffle(s.turn_order)
		s.current_player_index = 0
	s.phase = CW.PHASE_SETUP
	set_timer(ctx, int(s.settings.get("setup_ms", 5000)))
	return null


func tick(ctx, now: int) -> Variant:
	if not expired(ctx, now):
		return null
	return CwCluePhaseState.new()
