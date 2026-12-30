extends RefCounted
## Drive the same stage clock as the film, including the frames when the blade stands still.
const NEEDS_TREE: bool = true
const MODELS: Dictionary = {
	"sword": "rowan", "axe": "thrain", "greataxe": "brigand_1", "spear": "boneguard",
	"lantern": "draven", "pike": "knight_boss", "halberd": "rhaska", "dragoon": "vargan",
	"bow": "lyra", "shortbow": "talia", "crossbow": "dolgrim", "tome": "amara",
	"grimoire": "malakor", "staff": "maren", "rod": "draven", "rider": "aldric",
	"rider_sword": "aldric_sword", "wyvern": "vexis",
}


func run_tests(t: TestContext) -> void:
	t.run_case("cut_at_contact", func() -> void: _cut(t))
	t.run_case("all_styles", func() -> void:
		for style: String in DuelStyles.TABLE:
			_play(t, style)
		_play(t, "axe", 2)
	)
	t.run_case("calm_and_skip", func() -> void:
		DuelCritShow.calm = true
		_play(t, "staff", 2)
		DuelCritShow.calm = false
		_play(t, "sword", 1, 1)
		_play(t, "staff", 2, 1)
		_play(t, "greataxe", 1, 2)
	)


func _play(t: TestContext, style: String, distance: int = 1, skip: int = 0) -> void:
	var theatre: DuelTheatre = DuelTheatre.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(theatre)
	theatre.set_anchors_preset(Control.PRESET_TOP_LEFT)
	theatre.size = Vector2(1280, 720)
	var fighters: Array[Dictionary] = [
		{"model": MODELS[style], "style": style, "terrain": "road", "faction": "player", "strikes": true},
		{"model": "rowan", "style": "sword", "terrain": "plains", "faction": "enemy"},
	]
	var speed: float = 2.0 if distance == 2 else 1.0
	t.assert_true(theatre.set_up(fighters, DuelCasting.PLAIN_MOOD, speed, distance), style)
	t.assert_eq(theatre._actors[0].style, style, "Exercise the fitted style")
	var show: DuelCritShow = theatre._show
	var mask: int = theatre._camera.cull_mask
	var contacts: Array[int] = [0]
	var frames: int = 0
	var flashes: int = 0
	var lit: int = 0
	var previous: bool = false
	var kicked: bool = false
	var lifted: bool = false
	theatre.strike(true, "hit", true, false, 7, func() -> void:
		contacts[0] += 1
		t.assert_false(show.panel.visible, "No panel at contact")
	)
	var peak: int = 0
	var frame: int = 0
	for i: int in range(240):
		var start: int = Time.get_ticks_usec()
		theatre._process(1.0 / 60.0)
		var elapsed: int = Time.get_ticks_usec() - start
		if elapsed > peak:
			peak = elapsed
			frame = i
		if DuelCritShow.calm:
			t.assert_true(theatre._picture.material == null, "No drawn flash")
		if show.panel.visible:
			frames += 1
			t.assert_true(theatre._exchange.time() < theatre._exchange.contact and contacts[0] == 0, style)
			t.assert_true(theatre._stage._sun.light_energy < theatre._stage._day, "Sun down")
		t.assert_eq(theatre._camera.cull_mask, mask, "Ground stays visible")
		t.assert_true(theatre._camera.environment == null, "Keep the field through hit-stop")
		if show.lamp.visible:
			if not previous:
				flashes += 1
			lit += 1
			t.assert_true(contacts[0] == 1 and show._frames <= 3, style)
		previous = show.lamp.visible
		kicked = kicked or theatre._camera.punch != Vector2.ZERO
		lifted = lifted or show.wake._loose.visible_instance_count > 0
		if (skip == 1 and frames == 6) or (skip == 2 and lifted):
			theatre.skip()
			theatre._process(1.0 / 60.0)
			break
		if show._plan == null:
			break
	print("Peak %s %dx at %d = %d us" % [style, speed, frame, peak])
	t.assert_eq(contacts[0], 1, "One result")
	if skip == 0:
		t.assert_true(frames * speed >= 27 and frames * speed <= 33, "%s panel %d frames" % [style, frames])
		t.assert_eq(lit, 0 if DuelCritShow.calm else (2 if speed == 2.0 else 3), style)
		t.assert_eq(flashes, 0 if DuelCritShow.calm else 1, style)
		t.assert_true(lit <= 3 and lifted and kicked != DuelCritShow.calm, style)
	t.assert_true(show._plan == null and not show.panel.visible and not show.lamp.visible, "Show over")
	t.assert_eq(show.wake._loose.visible_instance_count + show.wake._faults.visible_instance_count, 0, "Clean ground")
	if show.wake._powder != null:
		t.assert_eq(show.wake._powder.visible_instance_count, 0, "Clear powder")
	t.assert_eq(theatre._stage._sun.light_energy, theatre._stage._day, "Daylight")
	t.assert_eq(theatre._camera.cull_mask, mask, "Scenery restored")
	t.assert_true(theatre._camera.environment == null, "Original sky")
	t.assert_eq(theatre._camera.punch, Vector2.ZERO, "Still")
	for actor: DuelActor in theatre._actors:
		t.assert_eq(actor.rig.updraft, 0.0, "No gust")
	t.assert_eq(theatre._camera.h_offset, 0.0, "No horizontal offset")
	t.assert_eq(theatre._camera.v_offset, 0.0, "No vertical offset")
	t.assert_true(theatre._picture.material == null, "Ink cleared")
	t.assert_true(theatre._slow <= 0.0 and theatre._freeze <= 0.0, "Normal clock")
	theatre.close()
	t.assert_true(theatre._viewport == null and theatre._shown.is_empty(), "Stage released")
	theatre.free()


## Interrupt an actual spell freeze. A cut keeps the set and its permanent lights.
## Closing releases the complete world on the next deletion pass.
func _cut(t: TestContext) -> void:
	var theatre: DuelTheatre = DuelTheatre.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(theatre)
	theatre.set_anchors_preset(Control.PRESET_TOP_LEFT)
	theatre.size = Vector2(1280, 720)
	var fighters: Array[Dictionary] = [
		{"model": "maren", "style": "staff", "terrain": "snow", "faction": "player", "strikes": true},
		{"model": "rowan", "style": "sword", "terrain": "road", "faction": "enemy"},
	]
	t.assert_true(theatre.set_up(fighters, DuelCasting.PLAIN_MOOD, 1.0), "Build set")
	theatre.strike(true, "hit", true, false, 18, func() -> void: pass)
	for frame: int in range(120):
		theatre._process(1.0 / 60.0)
		if theatre._picture.material != null:
			break
	t.assert_true(theatre._show.lamp.visible and theatre._freeze > 0.0, "Cut on impact")
	var show: DuelCritShow = theatre._show
	var world: Node3D = theatre._world
	var lights: int = world.find_children("*", "Light3D", true, false).size()
	theatre._clear_effects()
	t.assert_eq(world.find_children("*", "Light3D", true, false).size(), lights, "No new lights")
	t.assert_true(not show.lamp.visible and not show.panel.visible, "Strip and lamp off")
	t.assert_eq(theatre._stage._sun.light_energy, theatre._stage._day, "Sun restored")
	t.assert_eq(theatre._camera.punch, Vector2.ZERO, "No impulse")
	t.assert_true(theatre._picture.material == null and show._plan == null, "No print")
	t.assert_true(theatre._slow == 0.0 and theatre._freeze == 0.0, "Clock restored")
	for lamp: Node in theatre._magic[0].find_children("*", "OmniLight3D", true, false):
		t.assert_false((lamp as OmniLight3D).visible, "No spell light")
	theatre.close()
	t.assert_true(world.get_parent().is_queued_for_deletion(), "Viewport queued")
	t.assert_false(is_instance_valid(show.panel), "Extra viewport gone")
	theatre.free()
	t.assert_false(is_instance_valid(world), "World gone")
