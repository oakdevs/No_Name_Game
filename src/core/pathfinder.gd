class_name Pathfinder
extends RefCounted
## Pure Dijkstra pathfinding, path validation, and range queries on TacticalGrid.
## Decoupled from UnitInstance via occupied_factions: Dictionary (Vector2i -> String).


static func get_reachable_tiles(
	grid: TacticalGrid,
	start: Vector2i,
	mov: int,
	movement_type: String,
	mover_faction: String,
	occupied_factions: Dictionary
) -> Dictionary:
	var reachable: Dictionary = {}
	if grid == null or not grid.is_in_bounds(start) or mov < 0:
		return reachable

	var search: Dictionary = _dijkstra(
		grid,
		start,
		mov,
		movement_type,
		mover_faction,
		occupied_factions,
		Vector2i(-1, -1)
	)
	var best_cost: Dictionary = search["best_cost"] as Dictionary

	for key: Variant in best_cost.keys():
		var pos: Vector2i = key as Vector2i
		if pos != start and occupied_factions.has(pos):
			continue
		reachable[pos] = mov - int(best_cost[pos])

	return reachable


static func find_path(
	grid: TacticalGrid,
	start: Vector2i,
	goal: Vector2i,
	mov: int,
	movement_type: String,
	mover_faction: String,
	occupied_factions: Dictionary
) -> Array[Vector2i]:
	var empty_path: Array[Vector2i] = []
	if grid == null or not grid.is_in_bounds(start) or not grid.is_in_bounds(goal) or mov < 0:
		return empty_path

	if start == goal:
		var stay_path: Array[Vector2i] = [start]
		return stay_path

	if occupied_factions.has(goal):
		return empty_path

	if grid.get_move_cost(goal, movement_type) < 0:
		return empty_path

	var search: Dictionary = _dijkstra(
		grid,
		start,
		mov,
		movement_type,
		mover_faction,
		occupied_factions,
		goal
	)
	var best_cost: Dictionary = search["best_cost"] as Dictionary
	if not best_cost.has(goal):
		return empty_path

	var parents: Dictionary = search["parents"] as Dictionary
	var reversed_path: Array[Vector2i] = []
	var cursor: Vector2i = goal
	reversed_path.append(cursor)
	while cursor != start:
		if not parents.has(cursor):
			return empty_path
		cursor = parents[cursor] as Vector2i
		reversed_path.append(cursor)

	reversed_path.reverse()
	return reversed_path


static func validate_path(
	grid: TacticalGrid,
	path: Array[Vector2i],
	mov: int,
	movement_type: String,
	mover_faction: String,
	occupied_factions: Dictionary
) -> Dictionary:
	if grid == null:
		return { "ok": false, "error": "Grid is null.", "cost": 0 }
	if path.is_empty():
		return { "ok": false, "error": "Path is empty.", "cost": 0 }
	if mov < 0:
		return { "ok": false, "error": "Movement budget cannot be negative.", "cost": 0 }

	var start: Vector2i = path[0]
	if not grid.is_in_bounds(start):
		return {
			"ok": false,
			"error": "Start tile %s is out of bounds." % str(start),
			"cost": 0,
		}

	if path.size() == 1:
		return { "ok": true, "error": "", "cost": 0 }

	var total_cost: int = 0
	for i: int in range(1, path.size()):
		var prev: Vector2i = path[i - 1]
		var curr: Vector2i = path[i]

		if not grid.is_in_bounds(curr):
			return {
				"ok": false,
				"error": "Tile %s at step %d is out of bounds." % [str(curr), i],
				"cost": total_cost,
			}

		if TacticalGrid.manhattan(prev, curr) != 1:
			return {
				"ok": false,
				"error": "Non-adjacent step from %s to %s." % [str(prev), str(curr)],
				"cost": total_cost,
			}

		var step_cost: int = grid.get_move_cost(curr, movement_type)
		if step_cost < 0:
			return {
				"ok": false,
				"error": "Tile %s is impassable for movement type '%s'." % [str(curr), movement_type],
				"cost": total_cost,
			}

		if curr != start and occupied_factions.has(curr):
			var occ_faction: String = String(occupied_factions[curr])
			if occ_faction != mover_faction:
				return {
					"ok": false,
					"error": "Tile %s is blocked by hostile unit (%s)." % [str(curr), occ_faction],
					"cost": total_cost,
				}

		total_cost += step_cost
		if total_cost > mov:
			return {
				"ok": false,
				"error": "Path cost %d exceeds movement budget %d." % [total_cost, mov],
				"cost": total_cost,
			}

	var dest: Vector2i = path[path.size() - 1]
	if dest != start and occupied_factions.has(dest):
		return {
			"ok": false,
			"error": "Destination tile %s is occupied." % str(dest),
			"cost": total_cost,
		}

	return { "ok": true, "error": "", "cost": total_cost }


static func get_tiles_in_range(
	grid: TacticalGrid,
	origin: Vector2i,
	min_range: int,
	max_range: int
) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if grid == null or not grid.is_in_bounds(origin):
		return result
	if max_range < 0 or min_range > max_range:
		return result

	var effective_min: int = maxi(0, min_range)
	var min_y: int = maxi(0, origin.y - max_range)
	var max_y: int = mini(grid.height - 1, origin.y + max_range)
	var min_x: int = maxi(0, origin.x - max_range)
	var max_x: int = mini(grid.width - 1, origin.x + max_range)

	for y: int in range(min_y, max_y + 1):
		for x: int in range(min_x, max_x + 1):
			var pos: Vector2i = Vector2i(x, y)
			var dist: int = TacticalGrid.manhattan(origin, pos)
			if dist >= effective_min and dist <= max_range:
				result.append(pos)

	return result


static func get_attackable_tiles_from_positions(
	grid: TacticalGrid,
	positions: Array[Vector2i],
	min_range: int,
	max_range: int
) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if grid == null or positions.is_empty():
		return result
	if max_range < 0 or min_range > max_range:
		return result

	var seen: Dictionary = {}
	for origin: Vector2i in positions:
		for tile: Vector2i in get_tiles_in_range(grid, origin, min_range, max_range):
			if not seen.has(tile):
				seen[tile] = true
				result.append(tile)

	result.sort_custom(_compare_pos)
	return result


static func _dijkstra(
	grid: TacticalGrid,
	start: Vector2i,
	mov: int,
	movement_type: String,
	mover_faction: String,
	occupied_factions: Dictionary,
	early_exit_goal: Vector2i
) -> Dictionary:
	var best_cost: Dictionary = { start: 0 }
	var parents: Dictionary = {}
	var heap_costs: Array[int] = []
	var heap_nodes: Array[Vector2i] = []

	_heap_push(heap_costs, heap_nodes, 0, start)

	while not heap_nodes.is_empty():
		var popped: Vector3i = _heap_pop(heap_costs, heap_nodes)
		var current: Vector2i = Vector2i(popped.x, popped.y)
		var curr_cost: int = popped.z

		if curr_cost > int(best_cost.get(current, mov + 1)):
			continue

		if current == early_exit_goal:
			break

		for next_pos: Vector2i in grid.get_neighbors(current):
			var step_cost: int = grid.get_move_cost(next_pos, movement_type)
			if step_cost < 0:
				continue

			if next_pos != start and occupied_factions.has(next_pos):
				var occ_faction: String = String(occupied_factions[next_pos])
				if occ_faction != mover_faction:
					continue

			var new_cost: int = curr_cost + step_cost
			if new_cost > mov:
				continue

			if not best_cost.has(next_pos) or new_cost < int(best_cost[next_pos]):
				best_cost[next_pos] = new_cost
				parents[next_pos] = current
				_heap_push(heap_costs, heap_nodes, new_cost, next_pos)

	return {
		"best_cost": best_cost,
		"parents": parents,
	}


static func _heap_less(costs: Array[int], nodes: Array[Vector2i], a: int, b: int) -> bool:
	if costs[a] != costs[b]:
		return costs[a] < costs[b]
	var na: Vector2i = nodes[a]
	var nb: Vector2i = nodes[b]
	if na.y != nb.y:
		return na.y < nb.y
	return na.x < nb.x


static func _heap_swap(costs: Array[int], nodes: Array[Vector2i], a: int, b: int) -> void:
	var tmp_cost: int = costs[a]
	costs[a] = costs[b]
	costs[b] = tmp_cost

	var tmp_node: Vector2i = nodes[a]
	nodes[a] = nodes[b]
	nodes[b] = tmp_node


static func _heap_push(costs: Array[int], nodes: Array[Vector2i], cost: int, node: Vector2i) -> void:
	costs.append(cost)
	nodes.append(node)
	var idx: int = nodes.size() - 1
	while idx > 0:
		var parent_idx: int = (idx - 1) >> 1
		if _heap_less(costs, nodes, idx, parent_idx):
			_heap_swap(costs, nodes, idx, parent_idx)
			idx = parent_idx
		else:
			break


static func _heap_pop(costs: Array[int], nodes: Array[Vector2i]) -> Vector3i:
	var top_cost: int = costs[0]
	var top_node: Vector2i = nodes[0]
	var last: int = nodes.size() - 1

	if last == 0:
		costs.pop_back()
		nodes.pop_back()
		return Vector3i(top_node.x, top_node.y, top_cost)

	costs[0] = costs[last]
	nodes[0] = nodes[last]
	costs.pop_back()
	nodes.pop_back()

	var size: int = nodes.size()
	var idx: int = 0
	while true:
		var left: int = (idx << 1) + 1
		var right: int = left + 1
		var smallest: int = idx
		if left < size and _heap_less(costs, nodes, left, smallest):
			smallest = left
		if right < size and _heap_less(costs, nodes, right, smallest):
			smallest = right
		if smallest == idx:
			break
		_heap_swap(costs, nodes, idx, smallest)
		idx = smallest

	return Vector3i(top_node.x, top_node.y, top_cost)


static func _compare_pos(a: Vector2i, b: Vector2i) -> bool:
	if a.y != b.y:
		return a.y < b.y
	return a.x < b.x
