## CwState — the canonical, host-only game state (ports CodewordGameState).
## The two secret words live in `word_pair` and are NEVER projected; only each player's own
## role/secret_word reaches that player. Plain data — no logic (that lives in the FSM/context).
class_name CwState
extends RefCounted

var phase: String = CW.PHASE_LOBBY
var host_id: String = ""
var is_joinable: bool = true

var settings: Dictionary = CW.DEFAULT_SETTINGS.duplicate(true)

# Roster + game players (id -> CwPlayerState), insertion order mirrors the KnockBox roster.
var players: Dictionary = {}     # id:String -> CwPlayerState

# Turn order (ids) and whose clue turn it is.
var turn_order: Array = []
var current_player_index: int = 0

var current_game_number: int = 1
var current_elimination_cycle: int = 0

var word_pair: Array = []        # [agent_word, insider_word] — SECRET
var used_word_groups: Array = []  # indices already consumed this session

var used_clues: Dictionary = {}          # lower(clue) -> player_name
var current_round_clues: Array = []      # [{player_id, player_name, clue}]
var current_round_votes: Array = []      # [{voter_id, voter_name, target_id, target_name}]

var last_elimination = null              # {player_id, player_name, role, was_tie} | null
var last_informant_guess = null          # {player_id, player_name, guessed_word, was_correct} | null
var awaiting_informant_guess: bool = false

var win_result = null                    # {winning_team, reason} | null

var end_game_voters: Dictionary = {}     # id -> true
var skip_time_voters: Dictionary = {}    # id -> true

var game_scores: Dictionary = {}         # id -> int (cumulative across games this session)

# Phase timing: monotonic deadline in Time.get_ticks_msec(); 0 = no active timer.
var phase_ends_at_ticks: int = 0
var phase_duration_seconds: float = 0.0

var seq: int = 0                         # monotonically increasing; stamped on every view


func get_player(id: String) -> CwPlayerState:
	return players.get(id, null)


func ordered_players() -> Array:
	# Players in turn order if a game is running, else roster insertion order.
	if not turn_order.is_empty():
		var out: Array = []
		for pid in turn_order:
			if players.has(pid):
				out.append(players[pid])
		return out
	return players.values()


func alive_players() -> Array:
	var out: Array = []
	for p in players.values():
		if p.is_playing and not p.is_eliminated and p.connected:
			out.append(p)
	return out


func current_player_id() -> String:
	if current_player_index >= 0 and current_player_index < turn_order.size():
		return turn_order[current_player_index]
	return ""
