extends RefCounted
## The store that keeps the last figures in memory and reads those of a coming fight ahead.


func run_tests(t: TestContext) -> void:
	t.run_case("a_figure_is_read_ahead_and_kept", func() -> void: _test_ahead(t))
	t.run_case("only_the_last_ones_stay", func() -> void: _test_limit(t))
	t.run_case("missing_figures_do_no_harm", func() -> void: _test_missing(t))
	t.run_case("small_folk_are_small_and_giants_are_tall", func() -> void: _test_sizes(t))


func _path(name: String) -> String:
	return "%s%s.glb" % [DuelModels.DIR, name]


func _test_ahead(t: TestContext) -> void:
	DuelModels.forget()
	DuelModels.expect("aldric")
	DuelModels.expect("aldric")
	t.assert_eq(DuelModels._coming.size(), 2, "The rider and the horse are on their way, once each")
	var scene: PackedScene = DuelModels.fetch("duel_aldric")
	t.assert_true(scene != null, "A figure read ahead arrives")
	t.assert_eq(DuelModels._coming.size(), 1, "It is no longer on its way")
	t.assert_true(DuelModels.fetch("duel_aldric") == scene, "The second time it comes from memory")
	DuelModels.forget()
	t.assert_true(DuelModels._coming.is_empty() and DuelModels._kept.is_empty(), "Everything can be let go, also what is still on its way")


func _test_limit(t: TestContext) -> void:
	DuelModels.forget()
	var names: Array[String] = ["bram", "rowan", "lyra", "maren", "neris", "cedric", "corvin", "leona", "oswin"]
	for name: String in names:
		DuelModels.fetch("duel_" + name)
		DuelModels.fetch("duel_bram")
	t.assert_eq(DuelModels._kept.size(), DuelModels.KEPT, "Memory holds the last %d" % DuelModels.KEPT)
	t.assert_true(DuelModels._kept.has(_path("duel_bram")), "Whoever fights again and again stays")
	t.assert_false(DuelModels._kept.has(_path("duel_rowan")), "The longest unused one goes")
	DuelModels.forget()


func _test_missing(t: TestContext) -> void:
	DuelModels.forget()
	DuelModels.expect("")
	DuelModels.expect("nobody_of_this_name")
	t.assert_true(DuelModels._coming.is_empty(), "Nothing is asked for that does not exist")
	DuelCasting.expect([null], null)
	t.assert_true(DuelModels._coming.is_empty(), "A unit that is gone is no reason to stop")


## From the smallest to the tallest, in the duels and on the board. Everybody stands with both feet in their places.
func _test_sizes(t: TestContext) -> void:
	var rows: Array[Array] = [["goblin_raider", "archer_1", "zogzog", "thrain", "dolgrim"], ["rowan", "cedric"], ["orc_warlord", "brigand_1", "krex"], ["highland_scaleblade"], ["ice_king"]]
	var tallest_before: float = 0.0
	for row: Array in rows:
		var lowest: float = INF
		var highest: float = 0.0
		for key: String in row:
			var actor: DuelActor = DuelActor.new()
			t.assert_true(actor.setup(key, "enemy", DuelStyles.CROSSBOW if key == "dolgrim" else DuelClips.SWORD, true, 0.8), key)
			# Hats, horns and crowns do not count.
			var eyes: float = actor.rig.rest_position("head").y
			lowest = minf(lowest, eyes)
			highest = maxf(highest, eyes)
			for side: String in ["l", "r"]:
				t.assert_lt(absf(actor.bone("foot_" + side).y - actor.rig.rest_position("foot_" + side).y), 0.01, "%s stands on the ground" % key)
			actor.free()
		t.assert_gt(lowest, tallest_before, "%s are taller than those before" % [row])
		tallest_before = highest
	for table: String in ["duel", "board"]:
		for key: String in FigureSizes._tables[table]:
			var path: String = _path("duel_" + key) if table == "duel" else UnitView.get_mini_glb_path(key)
			t.assert_true(ResourceLoader.exists(path), "%s has a figure" % path)
	t.assert_lt(FigureSizes.board("goblin_raider"), FigureSizes.board("thrain"))
	t.assert_gt(FigureSizes.board("ice_king"), FigureSizes.board("orc_warlord"))
	t.assert_eq(FigureSizes.board("rowan"), 1.0)
