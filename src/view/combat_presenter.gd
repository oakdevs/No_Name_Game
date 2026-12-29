class_name CombatPresenter
extends Node
## Pluggable presentation base class for tactical battle & combat event playback.
## Matches docs/ARCHITECTURE.md §3.6. Subclasses (such as OnMapCombatPresenter or
## a future DuelStageCombatPresenter) override play_events() to present BattleEvents
## asynchronously without ever mutating BattleState or UnitInstance.

var fast_mode: bool = false

var _bound_state: BattleState = null
var _bound_board: BoardView = null
var _bound_sfx: SfxBank = null


func bind_context(state: BattleState, board: BoardView, sfx: SfxBank = null) -> void:
	_bound_state = state
	_bound_board = board
	_bound_sfx = sfx


func play_combat(events: Array[Dictionary]) -> void:
	await play_events(events, _bound_state, _bound_board, _bound_sfx)


func play_events(
	_events: Array[Dictionary],
	state: BattleState,
	board: BoardView,
	sfx: SfxBank = null
) -> void:
	bind_context(state, board, sfx)
	if board != null and state != null:
		board.sync_units(state, true)
