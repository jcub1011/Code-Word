## CwPlayerState — per-player mutable state on the host (ports CodewordPlayerState).
## `role` and `secret_word` are SECRET and only ever leave the host via that player's own
## projected view (see CwProjector).
class_name CwPlayerState
extends RefCounted

var id: String = ""
var display_name: String = ""
var connected: bool = true
var is_playing: bool = true  # the host slot may opt out (HostPlays=false); guests are always true

# Per-game (cleared on deal)
var role: String = ""            # CW.ROLE_* once dealt, else ""
var secret_word: String = ""     # "" for informant or before deal
var is_eliminated: bool = false
var score: int = 0               # per-game score

# Per-clue-phase
var has_submitted_clue: bool = false
var current_clue: String = ""
var clue_history: Array = []     # words this player submitted this game

# Per-vote
var has_voted: bool = false      # locked in
var vote_target_id: String = ""  # selection (may be unlocked)

# Per-cycle flags
var has_voted_to_end_game: bool = false
var has_voted_to_skip_time: bool = false
var continue_or_end_vote = null  # null=not voted, false=continue, true=end


func reset_for_new_game() -> void:
	role = ""
	secret_word = ""
	is_eliminated = false
	score = 0
	clue_history.clear()
	reset_for_cycle()


func reset_for_cycle() -> void:
	has_submitted_clue = false
	current_clue = ""
	has_voted = false
	vote_target_id = ""
	has_voted_to_end_game = false
	has_voted_to_skip_time = false
	continue_or_end_vote = null
