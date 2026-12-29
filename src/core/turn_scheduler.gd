class_name TurnScheduler
extends RefCounted
## Pluggable base turn-order scheduler contract for BattleState.
## Subclass (e.g. PhaseTurnScheduler, InitiativeTurnScheduler) to swap turn models.
## Pure RefCounted simulation model for headless execution.


func initialize(_units: Array[UnitInstance], _faction_order: Array[String]) -> void:
	push_error("TurnScheduler.initialize() must be overridden by a subclass.")


func get_current_faction() -> String:
	return ""


func get_turn_number() -> int:
	return 1


func can_unit_act(_unit: UnitInstance) -> bool:
	return false


func on_unit_acted(_unit: UnitInstance) -> void:
	pass


func advance_if_needed(_units: Array[UnitInstance]) -> Array[Dictionary]:
	return []


func force_end_phase(_units: Array[UnitInstance]) -> Array[Dictionary]:
	return []


func serialize() -> Dictionary:
	return {}


func deserialize(_data: Dictionary) -> void:
	pass
