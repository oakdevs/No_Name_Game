extends RefCounted
## Test the stage-space outline at the planned sizes without changing the assets.
const Rigs = preload("res://tests/test_duel_rigs.gd")


func run_tests(t: TestContext) -> void:
	t.run_case("critical_target_heights", func() -> void: _sizes(t))


func _sizes(t: TestContext) -> void:
	var rigs: Rigs = Rigs.new()
	var heights: Dictionary = {"goblin_raider:bow": 0.8, "rowan:sword": 1.15, "orc_warlord:axe": 1.4, "ice_king:sword": 1.6}
	for foe: String in heights:
		var b: DuelActor = rigs._actor(foe.get_slice(":", 0), foe.get_slice(":", 1), false)
		var factor: float = heights[foe] / b.rig.height
		b.transform.basis = b.transform.basis.scaled(Vector3.ONE * factor)
		b.rig.height = heights[foe]
		b.advance(0.0)
		for key: String in ["rowan", "leona", "samira", "brigand_1", "thrain", "brigand"]:
			var a: DuelActor = rigs._actor(key, "axe" if key in ["brigand_1", "thrain", "brigand"] else "sword", true)
			a.advance(0.0)
			var plan: DuelExchange = DuelExchange.new(a, b, "hit", true, false)
			plan.solve(plan.contact)
			var gap: float = plan._along_the_blade() * factor
			t.assert_lt(gap, 0.06, "%s against %s at %.2f m, gap %.3f m" % [key, foe, b.rig.height, gap])
			a.free()
		b.free()
