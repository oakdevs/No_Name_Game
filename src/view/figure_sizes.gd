class_name FigureSizes
extends RefCounted
## How tall the figures stand against each other: a goblin reaches a knight to the chest, an orc looks down on him.
## The table is assets/models/sizes.json. The figures of the duels already have their size; those of the board get it here.

const PATH: String = "res://assets/models/sizes.json"

static var _tables: Dictionary = {}


## Factor for the board figure mini_<key>.glb.
static func board(key: String) -> float:
	return _of("board", key)


## How tall duel_<key>.glb was built. Its bones are already that size; the poses follow, see DuelRig.
static func duel(key: String) -> float:
	return _of("duel", key)


## How big the animal beast_<beast>.glb is against its model; see DuelMount.
static func beast(key: String) -> float:
	return _of("beast", key)


static func _of(where: String, key: String) -> float:
	if _tables.is_empty():
		_tables = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return float((_tables[where] as Dictionary).get(key, 1.0))
