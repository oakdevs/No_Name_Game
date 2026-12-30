extends RefCounted
## Hand axes and javelins at a distance: the weapon itself is thrown.

const THROWN: Array[String] = ["hand_axe", "javelin"]
const MOOD: Dictionary = DuelCasting.PLAIN_MOOD
## One of each kind: two hands, shield, long shaft, on a horse, on a wyvern.
const WHO: Array[Array] = [
	["bram", "axe", ""], ["thrain", "axe", ""], ["knight_boss", "lance", ""], ["boneguard", "lance", ""],
	["vargan", "lance", "dragoon"], ["aldric", "lance", ""], ["vexis", "axe", ""],
]

var _registry: DataRegistry = null


func run_tests(t: TestContext) -> void:
	_registry = DataRegistry.new()
	t.assert_empty(_registry.load_all(), "The data load")
	t.run_case("every_thrower_fights_in_3d", func() -> void: _test_everybody(t))
	t.run_case("thrown_weapons_meet_their_mark", func() -> void: _test_flights(t))
	t.run_case("the_hand_is_empty_until_the_next_weapon", func() -> void: _test_hand(t))
	t.run_case("close_by_nobody_throws", func() -> void: _test_close(t))
	t.run_case("another_class_still_fights_in_3d", func() -> void: _test_classes(t))


func _theatre(t: TestContext, left: Dictionary, right: Dictionary, distance: int) -> DuelTheatre:
	var theatre: DuelTheatre = DuelTheatre.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(theatre)
	var fighters: Array[Dictionary] = [left, right]
	t.assert_true(theatre.set_up(fighters, MOOD, 1.0, distance), "%s and %s can be played at %d" % [left["model"], right["model"], distance])
	return theatre


func _fighter(who: Array, faction: String) -> Dictionary:
	return {"model": who[0], "faction": faction, "style": DuelStyles.named(who[1], who[2]), "terrain": "plains", "strikes": true}


func _test_everybody(t: TestContext) -> void:
	var seen: int = 0
	for id: String in _registry.list_ids("characters"):
		var unit: UnitInstance = UnitInstance.create_from_spawn({"unit_id": id, "character_id": id}, _registry)
		var carried: Array[ItemInstance] = unit.bag.duplicate()
		carried.append(unit.get_equipped_weapon())
		for carries: ItemInstance in carried:
			if carries == null or not THROWN.has(carries.item_id):
				continue
			var item: ItemDef = _registry.get_item_def(carries.item_id)
			var fighter: Dictionary = DuelCasting.fighter(unit, _registry, item.weapon_category, "plains")
			t.assert_false(fighter.is_empty(), "%s with a %s has a model and a style" % [id, carries.item_id])
			if fighter.is_empty():
				continue
			seen += 1
			fighter["strikes"] = true
			var theatre: DuelTheatre = _theatre(t, _fighter(WHO[0], "player"), fighter, 2)
			theatre.close()
			theatre.free()
	t.assert_gt(seen, 10, "There are units with thrown weapons")


func _test_flights(t: TestContext) -> void:
	for who: Array in WHO:
		for other: Array in WHO:
			var theatre: DuelTheatre = _theatre(t, _fighter(who, "player"), _fighter(other, "enemy"), 2)
			for from: int in [0, 1]:
				for what: Array in [["hit", false], ["hit", true], ["block", false], ["miss", false]]:
					_measure(t, theatre._actors[from], theatre._actors[1 - from], what[0], what[1])
			theatre.close()
			theatre.free()


func _measure(t: TestContext, a: DuelActor, b: DuelActor, outcome: String, crit: bool) -> void:
	var label: String = "%s at %s, %s%s" % [a.rig.key, b.rig.key, outcome, " critical" if crit else ""]
	var plan: DuelExchange = DuelExchange.new(a, b, outcome, crit, false)
	t.assert_true(plan.shot, label + ": is thrown")
	t.assert_gt(plan.contact, plan.release + 0.10, label + ": it can be seen flying")
	if not crit and outcome == "hit" and a.rig.key in ["bram", "thrain"] and b.rig.key == "knight_boss":
		var room: float = INF
		for frame: int in range(ceili(plan.release * 120.0)):
			plan.solve(frame / 120.0)
			for point: Vector3 in a.rig.outline(["weapon"]):
				for part: String in ["chest", "head", "hips"]:
					room = minf(room, a.rig.distance_to(part, point))
		t.assert_gt(room, 0.0, label + ": the butt passes outside the body")
	plan.solve(plan.release)
	var hand: Transform3D = a.arrow_at(a.current_pose())
	var leaves: Transform3D = plan.arrow_at(plan.release)
	t.assert_lt(hand.origin.distance_to(leaves.origin), 0.03, label + ": it leaves from the hand")
	t.assert_gt(hand.basis.y.dot(leaves.basis.y), 0.99, label + ": as it was held")
	t.assert_gt(leaves.basis.determinant(), 0.99, label + ": and is not mirrored")
	var low: float = INF
	for i: int in range(21):
		var way: Transform3D = plan.arrow_at(lerpf(plan.release, plan.contact, i / 20.0))
		low = minf(low, minf(way.origin.y, (way * Vector3(0.0, plan.long, 0.0)).y))
	t.assert_gt(low, 0.0, label + ": stays above the ground")
	plan.solve(plan.contact)
	var gap: float = INF
	var at: Transform3D = plan.arrow_at(plan.contact)
	var parts: Array[String] = ["head", "chest", "hips"]
	if outcome == "block":
		parts.assign(["shield"] if b.rig.has_shield else ["weapon", "hand_l", "hand_r", "chest"])
	for i: int in range(21):
		for part: String in parts:
			gap = minf(gap, b.rig.distance_to(part, b.transform.affine_inverse() * (at * Vector3(0.0, plan.long * i / 20.0, 0.0))))
	# The edge, which is what strikes when it turns over.
	for part: String in parts:
		gap = minf(gap, b.rig.distance_to(part, b.transform.affine_inverse() * (at * Vector3(0.0, plan.long * DuelExchange.HEAD_OF_IT, a.rig.blade_width * 0.5 if plan.tumbles else 0.0))))
	if outcome == "miss":
		t.assert_gt(gap, 0.0, label + ": passes over the body")
	else:
		t.assert_lt(gap, 0.15, label + ": meets its mark")
	a.restore()
	b.restore()


func _test_hand(t: TestContext) -> void:
	for who: Array in WHO:
		var theatre: DuelTheatre = _theatre(t, _fighter(who, "player"), _fighter(WHO[0], "enemy"), 2)
		var a: DuelActor = theatre._actors[0]
		var plan: DuelExchange = DuelExchange.new(a, theatre._actors[1], "hit", false, false)
		a.play(plan.attack)
		var gone: int = 0
		while a.is_playing(plan.attack):
			a.advance(1.0 / 60.0)
			var time: float = a.clip_time()
			if time < plan.release - 0.001:
				t.assert_false(a.empty_handed, "%s: still holds it at %.2f" % [who[0], time])
			gone += 1 if a.empty_handed else 0
		t.assert_gt(gone, 10, "%s: the hand is empty for a while" % who[0])
		t.assert_false(a.empty_handed, "%s: has a weapon again at the end" % who[0])
		var flies: MeshInstance3D = a.rig.weapon_model()
		t.assert_gt(flies.mesh.get_surface_count(), 0, "%s: there is something to be seen in the air" % who[0])
		var box: AABB = flies.get_aabb()
		t.assert_true(absf(box.position.y) < 0.03 and absf(box.end.y - a.arrow_long) < 0.06, "%s: as long as it is taken to be (%s, %.2f)" % [who[0], box, a.arrow_long])
		flies.free()
		theatre.close()
		theatre.free()


func _test_close(t: TestContext) -> void:
	var theatre: DuelTheatre = _theatre(t, _fighter(WHO[0], "player"), _fighter(WHO[2], "enemy"), 1)
	t.assert_false(theatre._actors[0].shoots() or theatre._actors[1].shoots(), "Side by side they strike")
	theatre.close()
	theatre.free()


## A new class without a figure of its own leaves the unit its figure, and whatever weapon it may take is played.
func _test_classes(t: TestContext) -> void:
	var seen: int = 0
	for map_id: String in _registry.list_ids("maps"):
		var state: BattleState = BattleState.new()
		state.setup(_registry, map_id, 1)
		for unit: UnitInstance in state.get_faction_units("player", true):
			for class_id: String in state.get_allowed_class_ids(unit.unit_id):
				var changed: UnitInstance = UnitInstance.deserialize(unit.serialize())
				changed.active_class_id = class_id
				for category: String in _registry.get_class_def(class_id).weapon_categories:
					var fighter: Dictionary = DuelCasting.fighter(changed, _registry, category, "plains")
					t.assert_false(fighter.is_empty(), "%s as %s with a %s has a figure" % [unit.character_id, class_id, category])
					seen += 1
	t.assert_gt(seen, 100, "There are many ways to change")
