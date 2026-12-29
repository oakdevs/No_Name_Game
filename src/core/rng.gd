class_name BattleRng
extends RefCounted
## Deterministic, serializable RNG wrapper for tactical combat and rollback replay.
## Restoring both seed and internal state reproduces identical future rolls.

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(seed_value: int = 1337) -> void:
	set_seed(seed_value)


func set_seed(seed_value: int) -> void:
	_rng.seed = seed_value


func randi_range(from_val: int, to_val: int) -> int:
	return _rng.randi_range(from_val, to_val)


func roll_100() -> int:
	return _rng.randi_range(0, 99)


func roll_2rn() -> int:
	var first: int = roll_100()
	var second: int = roll_100()
	return (first + second) >> 1


func serialize() -> Dictionary:
	return {
		"seed": _rng.seed,
		"state": _rng.state,
	}


func deserialize(data: Dictionary) -> void:
	_rng.seed = int(data.get("seed", 1337))
	if data.has("state"):
		_rng.state = int(data["state"])
