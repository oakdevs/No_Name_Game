class_name ActionStaging
extends RefCounted
## What the player gets to see of the orders one unit is about to carry out. Worked out before
## the first order changes the battle, so that the camera can show the whole action in one move.
## Holds nothing that fog hides. Reads the battle, never changes it.

## Orders that do something to somebody. Walking, waiting and changing gear do not.
const ACTIONS: PackedStringArray = ["attack", "attack_terrain", "heal", "use_item", "assist"]
## Events that need no picture when the unit they belong to is out of sight.
const QUIET_EVENTS: PackedStringArray = [
	"unit_moved", "unit_waited", "weapon_equipped", "gear_equipped", "gear_unequipped",
]

var actor_id: String = ""
## The part of the walk in sight, with the tile the unit starts from. One tile if it stays.
var path: Array[Vector2i] = []
## Tiles of those the unit acts on.
var goals: Array[Vector2i] = []
## True when the player sees the unit act, or sees what it acts on.
var acts: bool = false


static func plan(state: BattleState, unit_id: String, commands: Array[BattleCommand]) -> ActionStaging:
	var staging: ActionStaging = ActionStaging.new()
	staging.actor_id = unit_id
	var actor: UnitInstance = state.get_unit(unit_id)
	if actor == null:
		return staging

	var walk: Array[Vector2i] = [actor.pos]
	for command: BattleCommand in commands:
		if command.type == "move":
			var steps: Array[Vector2i] = []
			steps.assign(command.payload.get("path", []) as Array)
			if not steps.is_empty():
				walk = steps
	staging.path = get_path_in_sight(state, actor, walk)
	var end_in_sight: bool = not staging.path.is_empty() and staging.path[-1] == walk[-1]

	for command: BattleCommand in commands:
		if not ACTIONS.has(command.type):
			continue
		if end_in_sight:
			staging.acts = true
		var goal: Vector2i = _get_goal(state, command)
		if goal != BoardView.INVALID_TILE:
			staging.acts = true
			if goal != actor.pos and not staging.goals.has(goal):
				staging.goals.append(goal)
	return staging


## The steps from the first tile in sight to the last one. Everyone on the player's side is
## always in sight.
static func get_path_in_sight(
	state: BattleState, unit: UnitInstance, walk: Array[Vector2i]
) -> Array[Vector2i]:
	if not state.is_fog_enabled() or BattleState.are_factions_allied(unit.faction, "player"):
		return walk.duplicate()
	var first: int = -1
	var last: int = -1
	for i: int in range(walk.size()):
		if state.is_tile_visible(walk[i], "player"):
			first = i if first < 0 else first
			last = i
	return walk.slice(first, last + 1) if first >= 0 else ([] as Array[Vector2i])


## True when nothing in the events has to be shown for a unit out of sight.
static func are_events_quiet(events: Array[Dictionary]) -> bool:
	for event: Dictionary in events:
		if not QUIET_EVENTS.has(String(event.get("type", ""))):
			return false
	return true


## Tiles the camera should show together: the walk and what it leads to.
func get_tiles() -> Array[Vector2i]:
	return path + goals


## Where the unit acts, with what it acts on.
func get_end_tiles() -> Array[Vector2i]:
	var tiles: Array[Vector2i] = goals.duplicate()
	if not path.is_empty():
		tiles.push_front(path[-1])
	return tiles


func is_in_sight() -> bool:
	return not path.is_empty()


static func _get_goal(state: BattleState, command: BattleCommand) -> Vector2i:
	if command.type == "attack_terrain":
		var tile: Vector2i = command.payload.get("target_pos", BoardView.INVALID_TILE)
		return tile if state.is_tile_visible(tile, "player") else BoardView.INVALID_TILE
	var target: UnitInstance = state.get_unit(String(command.payload.get("target_id", "")))
	if target == null or not state.is_unit_visible_to_player(target.unit_id):
		return BoardView.INVALID_TILE
	return target.pos
