class_name PhaseTurnScheduler
extends TurnScheduler
## Default Fire Emblem-style faction phase scheduler (player -> enemy -> optional ally).
## Pure RefCounted simulation model for headless execution.

var _faction_order: Array[String] = []
var _current_faction_index: int = 0
var _turn_number: int = 1
## Factions whose phase must not be skipped even when they currently have zero
## living units (e.g. scheduled reinforcements that spawn on phase start).
var pending_reinforcement_factions: Array[String] = []


func set_protected_factions(factions: Array[String]) -> void:
	pending_reinforcement_factions.clear()
	for faction: String in factions:
		if faction != "" and not pending_reinforcement_factions.has(faction):
			pending_reinforcement_factions.append(faction)


func initialize(units: Array[UnitInstance], faction_order: Array[String]) -> void:
	_faction_order.clear()
	for faction: String in faction_order:
		if faction != "" and not _faction_order.has(faction):
			_faction_order.append(faction)

	if _faction_order.is_empty():
		_faction_order = ["player", "enemy"]

	_turn_number = 1

	for unit: UnitInstance in units:
		if unit != null:
			unit.has_acted = false
			unit.has_moved = false

	_current_faction_index = 0
	for i: int in range(_faction_order.size()):
		if _has_living_units(units, _faction_order[i]):
			_current_faction_index = i
			break


func get_current_faction() -> String:
	if _faction_order.is_empty():
		return ""
	if _current_faction_index < 0 or _current_faction_index >= _faction_order.size():
		return ""
	return _faction_order[_current_faction_index]


func get_turn_number() -> int:
	return _turn_number


func get_faction_order() -> Array[String]:
	var copy: Array[String] = []
	for faction: String in _faction_order:
		copy.append(faction)
	return copy


func can_unit_act(unit: UnitInstance) -> bool:
	if unit == null:
		return false
	return unit.alive and unit.faction == get_current_faction() and not unit.has_acted


func on_unit_acted(unit: UnitInstance) -> void:
	if unit != null:
		unit.has_acted = true


func advance_if_needed(units: Array[UnitInstance]) -> Array[Dictionary]:
	var current_faction: String = get_current_faction()
	if current_faction == "":
		return []

	for unit: UnitInstance in units:
		if unit != null and unit.alive and unit.faction == current_faction and not unit.has_acted:
			return []

	return force_end_phase(units)


func force_end_phase(units: Array[UnitInstance]) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if _faction_order.is_empty():
		return events

	var prev_faction: String = get_current_faction()
	var prev_turn: int = _turn_number
	var faction_count: int = _faction_order.size()

	var next_index: int = -1
	var wrapped_turn: bool = false
	for step: int in range(1, faction_count + 1):
		var raw_index: int = _current_faction_index + step
		var candidate_index: int = raw_index % faction_count
		var candidate_faction: String = _faction_order[candidate_index]
		if _is_faction_active(units, candidate_faction):
			next_index = candidate_index
			wrapped_turn = raw_index >= faction_count
			break

	if next_index < 0:
		return events

	events.append({
		"type": "phase_ended",
		"faction": prev_faction,
		"turn": prev_turn,
	})

	_current_faction_index = next_index
	if wrapped_turn:
		_turn_number += 1

	var next_faction: String = get_current_faction()
	for unit: UnitInstance in units:
		if unit != null and unit.faction == next_faction:
			unit.has_acted = false
			unit.has_moved = false

	events.append({
		"type": "phase_started",
		"faction": next_faction,
		"turn": _turn_number,
	})

	return events


func serialize() -> Dictionary:
	var order_copy: Array[String] = []
	for faction: String in _faction_order:
		order_copy.append(faction)

	return {
		"scheduler_type": "phase",
		"faction_order": order_copy,
		"current_faction_index": _current_faction_index,
		"turn_number": _turn_number,
	}


func deserialize(data: Dictionary) -> void:
	_faction_order.clear()
	var raw_order: Variant = data.get("faction_order", [])
	if raw_order is Array:
		for entry: Variant in raw_order:
			var faction: String = String(entry)
			if faction != "" and not _faction_order.has(faction):
				_faction_order.append(faction)

	_current_faction_index = int(data.get("current_faction_index", 0))
	if _faction_order.is_empty():
		_current_faction_index = 0
	else:
		_current_faction_index = clampi(_current_faction_index, 0, _faction_order.size() - 1)

	_turn_number = maxi(1, int(data.get("turn_number", 1)))


func _is_faction_active(units: Array[UnitInstance], faction: String) -> bool:
	if _has_living_units(units, faction):
		return true
	return pending_reinforcement_factions.has(faction)


func _has_living_units(units: Array[UnitInstance], faction: String) -> bool:
	for unit: UnitInstance in units:
		if unit != null and unit.alive and unit.faction == faction:
			return true
	return false
