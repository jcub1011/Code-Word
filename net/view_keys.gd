## CW — shared string constants for the wire protocol, phases, roles, and intent kinds.
##
## Both the host (which builds views + parses intents) and every client (which reads views +
## builds intents) reference THIS file, so the two ends can never drift. All wire payloads are
## plain snake_case Dictionaries of JSON-safe values (Dictionary/Array/String/float/bool/null).
class_name CW
extends RefCounted

const PROTOCOL_VERSION := 1

# ── Phases (value of view["phase"]) ──
const PHASE_LOBBY := "lobby"
const PHASE_SETUP := "setup"
const PHASE_CLUE := "clue"
const PHASE_DISCUSSION := "discussion"
const PHASE_VOTING := "voting"
const PHASE_REVEAL := "reveal"
const PHASE_CONTINUE_OR_END := "continue_or_end"
const PHASE_GAME_OVER := "game_over"

# ── Roles ──
const ROLE_AGENT := "agent"
const ROLE_INSIDER := "insider"
const ROLE_INFORMANT := "informant"

# ── Message kinds (envelope discriminator, payload["kind"]) ──
# Host -> client
const MSG_VIEW := "view"
const MSG_ERROR := "error"
# Client -> host intents
const INTENT_SYNC := "sync"
const INTENT_START_GAME := "start_game"
const INTENT_UPDATE_SETTINGS := "update_settings"
const INTENT_SET_HOST_PLAYS := "set_host_plays"
const INTENT_KICK_PLAYER := "kick_player"
const INTENT_SUBMIT_CLUE := "submit_clue"
const INTENT_CAST_VOTE := "cast_vote"
const INTENT_LOCK_IN_VOTE := "lock_in_vote"
const INTENT_INFORMANT_GUESS := "informant_guess"
const INTENT_ADVANCE_TO_VOTE := "advance_to_vote"
const INTENT_SKIP_TIME := "skip_time"
const INTENT_VOTE_END_GAME := "vote_end_game"
const INTENT_CONTINUE_OR_END_ROUND := "continue_or_end_round"
const INTENT_START_NEXT_GAME := "start_next_game"
const INTENT_RETURN_TO_LOBBY := "return_to_lobby"

# Intents only the host may issue (lobby/admin/flow control).
const HOST_ONLY_INTENTS := [
	INTENT_START_GAME,
	INTENT_UPDATE_SETTINGS,
	INTENT_SET_HOST_PLAYS,
	INTENT_KICK_PLAYER,
	INTENT_SKIP_TIME,
	INTENT_ADVANCE_TO_VOTE,
	INTENT_START_NEXT_GAME,
	INTENT_RETURN_TO_LOBBY,
]

# ── Game rules ──
const MIN_PLAYERS := 4
const MAX_PLAYERS := 8
const MAX_CLUE_LEN := 50

# ── Default settings (ms timeouts mirror the old CodewordSettings) ──
const DEFAULT_SETTINGS := {
	"host_plays": false,
	"enable_timers": true,
	"total_games": 5,
	"setup_ms": 5000,
	"clue_ms": 30000,
	"discussion_ms": 120000,
	"vote_ms": 15000,
	"reveal_ms": 10000,
	"continue_or_end_ms": 30000,
	"informant_guess_ms": 30000,
}
