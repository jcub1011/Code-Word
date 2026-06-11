## CwPhaseState — base class for FSM phase states (ports the ITimedCodewordGameState contract).
##
## Return-value contract (interpreted by CwContext):
##   on_enter(ctx)  -> CwPhaseState (chain-transition) | null
##   handle(...)    -> CwPhaseState (transition) | String ("" success, else error) | null
##   tick(ctx, now) -> CwPhaseState (transition) | true (changed) | null/false (no change)
class_name CwPhaseState
extends RefCounted


func on_enter(_ctx) -> Variant:
	return null


func on_exit(_ctx) -> void:
	pass


func handle(_ctx, _from_id: String, _kind: String, _intent: Dictionary) -> Variant:
	return null


func tick(_ctx, _now: int) -> Variant:
	return null


## May return a CwPhaseState to transition (e.g. the leaver completed the round), else null.
func on_player_left(_ctx, _pid: String) -> Variant:
	return null


# ── Shared timer helpers (write the deadline the projector exposes) ──
func set_timer(ctx, ms: int) -> void:
	ctx.state.phase_ends_at_ticks = Time.get_ticks_msec() + ms
	ctx.state.phase_duration_seconds = ms / 1000.0


func expired(ctx, now: int) -> bool:
	return ctx.state.phase_ends_at_ticks > 0 and now >= ctx.state.phase_ends_at_ticks
