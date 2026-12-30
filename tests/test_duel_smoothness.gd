extends RefCounted
## What keeps the picture from stopping: every effect is drawn once behind the curtain, and the planning of a blow may
## take several frames. Neither may leave a trace in the duel.
const NEEDS_TREE: bool = true


func run_tests(t: TestContext) -> void:
	t.run_case("warm_up_shows_everything_and_restores", func() -> void: _warm_up(t))
	t.run_case("warm_up_ends_with_a_skip", func() -> void: _skipped(t))
	t.run_case("gradual_plan_is_the_same_blow", func() -> void: _same_plan(t))
	t.run_case("leaving_during_the_planning", func() -> void: _leave(t))


func _theatre(model: String, style: String, spell: String = "") -> DuelTheatre:
	var theatre: DuelTheatre = DuelTheatre.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(theatre)
	theatre.set_anchors_preset(Control.PRESET_TOP_LEFT)
	theatre.size = Vector2(1280, 720)
	var fighters: Array[Dictionary] = [
		{"model": model, "style": style, "terrain": "snow", "faction": "player", "strikes": true, "spell": spell},
		{"model": "orc_warlord", "style": "axe", "terrain": "plains", "faction": "enemy"},
	]
	theatre.set_up(fighters, DuelCasting.PLAIN_MOOD, 1.0, 2 if spell != "" else 1)
	return theatre


## Everything that can be seen or not: which nodes are visible, how many pieces, how far the lamps reach.
func _state(theatre: DuelTheatre) -> Dictionary:
	var out: Dictionary = {}
	for root: Node in [theatre._world, theatre._show.panel.view]:
		for node: Node in root.find_children("*", "Node3D", true, false):
			var entry: Array = [(node as Node3D).visible]
			if node is MultiMeshInstance3D:
				entry.append((node as MultiMeshInstance3D).multimesh.visible_instance_count)
			if node is OmniLight3D:
				entry.append((node as OmniLight3D).omni_range)
			out[node] = entry
	return out


func _warm_up(t: TestContext) -> void:
	for spell: String in ["", DuelSpells.FIRESTORM, DuelSpells.THUNDER, DuelSpells.FROST, DuelSpells.DUSK, DuelSpells.GALE]:
		var theatre: DuelTheatre = _theatre("rowan" if spell == "" else "amara", "sword" if spell == "" else "tome", spell)
		theatre._furnish()
		theatre._process(1.0 / 60.0)
		var before: Dictionary = _state(theatre)
		var children: int = theatre.get_child_count()
		theatre._warm_up = DuelWarmUp.new(theatre)
		for lit: bool in [true, false]:
			theatre._process(0.0)
			for node: Node in before:
				if node is OmniLight3D:
					t.assert_true((node as OmniLight3D).visible == lit or bool(before[node][0]), "Lamps on, then off")
				elif node is MultiMeshInstance3D:
					t.assert_true((node as MultiMeshInstance3D).multimesh.visible_instance_count != 0, "Every batch is drawn")
				else:
					t.assert_true((node as Node3D).visible, "Everything is shown")
			t.assert_eq(theatre._fx._trail_mesh.get_surface_count(), 1, "The trail too")
			t.assert_true(theatre._actors[0].rig._mesh.material_overlay != null, "And the flash on a struck figure")
		theatre._process(0.0)
		t.assert_true(theatre._warm_up == null, "Over after two pictures")
		t.assert_eq(_state(theatre), before, "Nothing stays behind: %s" % spell)
		t.assert_eq(theatre._fx._trail_mesh.get_surface_count(), 0, "No trail")
		t.assert_true(theatre._actors[0].rig._mesh.material_overlay == null, "No flash")
		t.assert_eq(theatre._show.panel.view.render_target_update_mode, SubViewport.UPDATE_DISABLED, "The portrait rests")
		t.assert_true(theatre.get_child(0).is_queued_for_deletion(), "Letters gone")
		t.assert_eq(theatre.get_child_count(), children + 1, "Nothing else was added")
		theatre.close()
		theatre.free()


func _skipped(t: TestContext) -> void:
	var theatre: DuelTheatre = _theatre("amara", "tome", DuelSpells.FIRESTORM)
	theatre._furnish()
	theatre._process(1.0 / 60.0)
	var before: Dictionary = _state(theatre)
	theatre._warm_up = DuelWarmUp.new(theatre)
	theatre._process(0.0)
	theatre.skip()
	t.assert_true(theatre._warm_up == null, "No warm-up after a skip")
	for node: Variant in before:
		if is_instance_valid(node) and node is OmniLight3D and not (node as Node).is_queued_for_deletion():
			t.assert_eq((node as OmniLight3D).visible, before[node][0], "Lamps as before")
	theatre.close()
	theatre.free()


## Plays the same blow planned at once and one fitting per frame.
func _same_plan(t: TestContext) -> void:
	for pair: Array in [["vexis", "wyvern"], ["aldric", "rider"], ["aldric_sword", "rider_sword"], ["rowan", "sword"]]:
		for outcome: String in ["hit", "block", "miss"]:
			for crit: bool in [false, true]:
				var found: Array[Array] = []
				for gradually: bool in [false, true]:
					var theatre: DuelTheatre = _theatre(pair[0], pair[1])
					theatre._watched = gradually
					theatre._planning_limit = 0
					var hits: Array[int] = [0]
					theatre.strike(true, outcome, crit, false, 9, func() -> void: hits[0] += 1)
					var waited: int = 0
					# A frame of no length: the guard stands still while the planning goes on.
					while theatre._exchange == null and waited < 60:
						theatre._process(0.0)
						waited += 1
					var plan: DuelExchange = theatre._exchange
					t.assert_true(plan != null, "Planned")
					if gradually:
						t.assert_gt(waited, 0, "It took more than one frame")
						t.assert_lt(waited, 20, "But not many")
					plan.solve(plan.contact)
					found.append([plan.contact, plan.attacker.bone("weapon_tip"), plan.target.bone("chest")])
					plan.stand_again()
					for i: int in range(400):
						if hits[0] > 0:
							break
						theatre._process(1.0 / 60.0)
					t.assert_eq(hits[0], 1, "%s lands once" % pair[1])
					theatre.close()
					theatre.free()
				var what: String = "%s %s%s" % [pair[1], outcome, " critical" if crit else ""]
				t.assert_lt(absf(found[0][0] - found[1][0]), 0.0001, "Same moment: " + what)
				t.assert_lt((found[0][1] as Vector3).distance_to(found[1][1]), 0.0005, "Same place: " + what)
				t.assert_lt((found[0][2] as Vector3).distance_to(found[1][2]), 0.0005, "Same target: " + what)


## Whoever leaves before the blow is planned still gets its result, and only once.
func _leave(t: TestContext) -> void:
	for closing: bool in [false, true]:
		var theatre: DuelTheatre = _theatre("vexis", "wyvern")
		theatre._watched = true
		theatre._planning_limit = 0
		var hits: Array[int] = [0]
		var done: Array[bool] = [false]
		var perform: Callable = func() -> void:
			await theatre.strike(true, "hit", false, false, 9, func() -> void: hits[0] += 1)
			done[0] = true
		perform.call()
		theatre._process(1.0 / 60.0)
		t.assert_true(theatre._exchange == null and hits[0] == 0, "Still planning")
		if closing:
			theatre.close()
		else:
			theatre.skip()
			theatre._process(1.0 / 60.0)
		t.assert_eq(hits[0], 1, "One result")
		t.assert_true(done[0], "Nobody goes on waiting")
		theatre.close()
		theatre.free()
