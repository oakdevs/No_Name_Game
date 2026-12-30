class_name DuelModels
extends RefCounted
## The figures and animals of the duels. The last few stay in memory, and those of a fight that is about to come can be
## read in the background, so that the fight starts without a pause.

const DIR: String = "res://assets/models/duel/"
## Two fighters with their animals make four; this holds two such fights.
const KEPT: int = 8

## Path -> PackedScene, the longest unused first.
static var _kept: Dictionary = {}
## Paths that are being read in the background.
static var _coming: Array[String] = []


## The model `name` (as in "duel_rowan", "beast_warhorse"), or null.
static func fetch(name: String) -> PackedScene:
	var path: String = "%s%s.glb" % [DIR, name]
	var scene: PackedScene = _kept.get(path) as PackedScene
	if scene == null and _coming.has(path):
		_coming.erase(path)
		scene = ResourceLoader.load_threaded_get(path) as PackedScene
	if scene == null:
		scene = load(path) as PackedScene
	if scene != null:
		_keep(path, scene)
	return scene


## Starts to read what the fighter `key` needs, without waiting for it.
static func expect(key: String) -> void:
	_collect()
	if not DuelRig.has_model(key):
		return
	var names: Array[String] = ["duel_" + key]
	var beast: String = DuelMount.beast_of(key)
	if beast != "":
		names.append("beast_" + beast)
	for name: String in names:
		var path: String = "%s%s.glb" % [DIR, name]
		if not _kept.has(path) and not _coming.has(path) and ResourceLoader.load_threaded_request(path) == OK:
			_coming.append(path)


static func forget() -> void:
	for path: String in _coming:
		ResourceLoader.load_threaded_get(path)
	_coming.clear()
	_kept.clear()


## Takes over what has arrived for a fight that was called off.
static func _collect() -> void:
	for path: String in _coming.duplicate():
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_coming.erase(path)
			var scene: PackedScene = ResourceLoader.load_threaded_get(path) as PackedScene
			if scene != null:
				_keep(path, scene)


static func _keep(path: String, scene: PackedScene) -> void:
	_kept.erase(path)
	_kept[path] = scene
	while _kept.size() > KEPT:
		_kept.erase(_kept.keys()[0])
