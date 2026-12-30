extends RefCounted
## Headless checks of the fighters who cast: whole duels are played and measured frame by frame. The light gathers where
## the caster holds it, leaves from there, stays in the picture and arrives in the very frame in which the target reacts;
## hands stay on the staff, feet keep their place, and a replay is the same duel again.

const NEEDS_TREE: bool = true
const RIGS = preload("res://tests/test_duel_rigs.gd")
const PICTURE: Vector2 = Vector2(1920, 1080)
## [left model:weapon:spell, right one, blows, fields between them]; a blow is [left attacks, outcome, critical, lethal].
const DUELS: Array[Array] = [
	["maren:tome:fire", "amara:tome:thunder", [[true, "hit", false, false], [false, "hit", false, false], [true, "hit", true, false], [false, "hit", false, false], [true, "hit", false, true]], 2],
	["amara:tome:firestorm", "maren:tome:meteor", [[true, "hit", false, false], [false, "hit", true, false], [true, "miss", false, false], [false, "miss", false, false], [true, "hit", true, true]], 1],
	# The book in the other hand, a short staff on short legs.
	["zogzog:tome:wind", "malakor:tome:dark", [[true, "hit", true, false], [false, "block", false, false], [true, "block", false, false], [false, "hit", true, false], [true, "hit", false, true]], 2],
	["trial_hexer:tome:dusk", "armory_acolyte:tome:radiant", [[true, "hit", false, false], [false, "hit", false, false], [true, "block", true, false], [false, "miss", true, false], [true, "hit", true, true]], 2],
	["armory_acolyte:tome:starlight", "zogzog:tome:miasma", [[true, "miss", false, false], [false, "miss", false, false], [true, "hit", false, false], [false, "hit", false, true]], 1],
	["malakor:tome:tempest", "trial_hexer:tome:aether", [[false, "miss", false, false], [true, "hit", false, false], [false, "hit", true, false], [true, "hit", false, true]], 2],
	["frost_caster:tome:frost", "maren:tome:gale", [[true, "hit", false, false], [false, "hit", false, false], [true, "hit", true, false], [false, "block", false, false], [true, "hit", false, true]], 2],
	["amara:tome:witchfire", "frost_caster:tome:frost", [[true, "hit", true, false], [false, "miss", true, false], [true, "block", false, false], [false, "block", true, false], [true, "hit", false, true]], 1],
	# With a lantern, with flasks, and somebody with a spear and a lantern who has taken up a book.
	["neris:tome:dark", "fizzik:tome:fire", [[true, "hit", false, false], [false, "hit", false, false], [true, "hit", true, false], [false, "block", false, false], [true, "hit", false, true]], 2],
	["fizzik:tome:fire", "neris:tome:dark", [[true, "miss", false, false], [false, "miss", false, false], [true, "block", false, false], [false, "hit", true, false], [true, "hit", true, true]], 1],
	["draven:tome:dark", "akane:staff", [[true, "hit", false, false], [true, "miss", false, false], [true, "block", false, false], [true, "hit", true, false], [true, "hit", false, true]], 2],
	["akane:tome:radiant", "draven:tome:thunder", [[true, "hit", false, false], [false, "hit", false, false], [true, "hit", true, false], [false, "block", false, false], [true, "hit", false, true]], 1],
	# Two long veils and a cloak of leaves.
	["veil_queen:tome:dark", "wren:tome:wind", [[true, "hit", false, false], [false, "hit", false, false], [true, "hit", true, false], [false, "block", false, false], [true, "miss", false, false], [false, "hit", true, true]], 2],
	["wren:tome:gale", "veil_queen:tome:dusk", [[true, "hit", false, false], [false, "miss", false, false], [true, "block", false, false], [false, "hit", true, false], [true, "hit", false, true]], 1],
	["veil_queen:tome:dark", "rowan:sword", [[true, "hit", false, false], [false, "hit", false, false], [false, "block", false, false], [true, "miss", false, false], [false, "hit", true, true]], 1],
	# Against those who fight with steel, close by and from afar, on foot and on horseback.
	["maren:tome:fire", "brigand_1:greataxe", [[true, "hit", false, false], [false, "hit", false, false], [true, "hit", true, false], [false, "block", false, false], [true, "hit", false, true]], 1],
	["rowan:sword", "amara:tome:thunder", [[true, "hit", false, false], [false, "hit", false, false], [true, "miss", false, false], [false, "block", false, false], [true, "hit", true, true]], 1],
	["cedric:lance", "malakor:tome:dark", [[false, "hit", false, false], [false, "block", false, false], [false, "miss", false, false], [false, "hit", true, true]], 2],
	["lyra:bow", "zogzog:tome:miasma", [[true, "hit", false, false], [false, "hit", false, false], [true, "block", false, false], [false, "miss", false, false], [true, "hit", true, true]], 2],
	["trial_hexer:tome:fire", "aldric:rider", [[true, "hit", false, false], [false, "hit", false, false], [true, "block", false, false], [false, "miss", false, false], [true, "hit", true, true]], 1],
	["neris:tome:dark", "aldric:rider", [[true, "hit", false, false], [true, "miss", false, false], [true, "hit", false, true]], 2],
]


## What the magic did in one frame.
class _Glow:
	## Of the one who casts: the light, and how far it is from where it is held.
	var state: int = DuelMagic.IDLE
	var at: Vector3 = Vector3.ZERO
	var off_hand: float = 0.0
	var on_picture: Vector2 = Vector2(-1.0, -1.0)
	## How far the light is outside the target's body, and whether the target already reacts.
	var to_body: float = INF
	var reacts: bool = false
	## Whether the spell goes straight from the hand to the target, and whether that one's ward is up.
	var flies: bool = true
	var warded: bool = false
	## How far the second hand is from the shaft while it should be on it.
	var off_shaft: Array[float] = [0.0, 0.0]


class _Cast extends RIGS._Play:
	var glows: Array[_Glow] = []
	var peak_draws: int = 0
	var peak_vertices: int = 0
	var frozen_frames: int = 0
	var drift: bool = false
	var _last_clock: float = -1.0
	var _last_magic: float = -1.0
	var volumes_at_guard: bool = false
	var peak_volumes: int = 0
	var dispersed: bool = false
	var original: Material
	var _mesh_sizes: Dictionary = {}
	var gathered: int = 0
	var reflected: int = 0
	var passed: int = 0
	var clearance: float = 0.0
	var ward_core: bool = false
	var lit_cell: bool = false
	var restored: bool = false
	var miss_hidden: bool = false
	var miss_visible: bool = false
	var early_wave: bool = false
	var pressed: bool = false
	var jaws: int = 0
	var snapped: bool = false
	var late_orbits: int = 0
	var after_hit: int = 0
	var after_critical: int = 0

	func _vertices(mesh: Mesh) -> int:
		if not _mesh_sizes.has(mesh):
			var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			_mesh_sizes[mesh] = points.size()
		return _mesh_sizes[mesh]

	## Sum both fighters. A live batch submits one surface for all its instances.
	func _measure() -> void:
		var draws: int = 0
		var vertices: int = 0
		var elapsed: float = 0.0
		for magic: DuelMagic in theatre._magic:
			if magic == null:
				continue
			elapsed += magic.clock
			for batch: MultiMesh in [magic._sprite_mm, magic._glow_mm, magic._solid_mm]:
				if batch == null:
					continue
				var count: int = batch.visible_instance_count
				if count > 0:
					draws += 1
					vertices += count * (_vertices(batch.mesh) if batch == magic._solid_mm else 4)
			if magic._plume_mm != null and magic._plume_mm.visible_instance_count > 0:
				draws += 1
				vertices += magic._plume_mm.visible_instance_count * _vertices(magic._plume_mm.mesh)
			if magic.spell.get("form") in ["shards", "rings"]:
				var pieces: int = magic._solid_mm.visible_instance_count
				if magic._state == DuelMagic.GATHERING:
					gathered = maxi(gathered, pieces)
				elif magic._state == DuelMagic.PASSING:
					passed = maxi(passed, pieces)
					if not theatre._shown.is_empty():
						var box: Control = theatre._shown.back()["box"]
						if magic._since < 0.09:
							miss_hidden = miss_hidden or not box.visible
						elif magic._since > 0.18:
							miss_visible = miss_visible or box.visible
					var line: Vector3 = magic._plan.struck + magic._speed * magic._since
					clearance = maxf(clearance, magic.place().y - line.y)
				elif magic._state == DuelMagic.IDLE:
					for act: Dictionary in magic._acts:
						if act["name"] == "rebound":
							reflected = maxi(reflected, pieces)
							ward_core = ward_core or magic._plume_mm.visible_instance_count >= 3
						elif act["name"] == "wave" and act.get("critical", false):
							after_critical = maxi(after_critical, pieces)
							snapped = snapped or act.has("snap")
							if float(act["age"]) > 0.33:
								late_orbits = maxi(late_orbits, pieces)
						elif act["name"] == "wave":
							if float(act["age"]) < 0.04:
								early_wave = early_wave or pieces > 0
								pressed = pressed or magic._plume_mm.visible_instance_count == 3
							after_hit = maxi(after_hit, pieces)
						elif act.get("critical", false):
							if act["name"] == "crystals" and float(act["age"]) < 0.045:
								jaws = maxi(jaws, pieces)
							after_critical = maxi(after_critical, pieces)
						else:
							after_hit = maxi(after_hit, pieces)
			if magic._plume_mm != null:
				peak_volumes = maxi(peak_volumes, magic._plume_mm.visible_instance_count)
				for act: Dictionary in magic._acts:
					if act["name"] == "disperse" and magic._state == DuelMagic.IDLE and magic._plume_mm.visible_instance_count > 0:
						dispersed = true
			if magic._ward.visible:
				var mat: ShaderMaterial = magic._ward.material_override
				var hit: float = mat.get_shader_parameter("hit")
				lit_cell = lit_cell or (hit > 0.0 and hit < 0.4 and mat == original)
				restored = restored or (lit_cell and hit >= 0.95 and mat == original)
			if magic._circle.visible:
				draws += 1
				vertices += 4
			if magic._ward.visible:
				draws += 1
				vertices += (magic._ward.mesh as ArrayMesh).surface_get_array_len(0)
			if magic.volume != null:
				for mm: MultiMesh in magic.volume.batches:
					if mm.visible_instance_count > 0:
						peak_volumes = maxi(peak_volumes, mm.visible_instance_count)
						vertices += _vertices(mm.mesh) * mm.visible_instance_count
						draws += 1
		peak_draws = maxi(draws, peak_draws)
		peak_vertices = maxi(vertices, peak_vertices)
		if theatre._clock == _last_clock:
			frozen_frames += 1
			drift = drift or elapsed != _last_magic
		_last_clock = theatre._clock
		_last_magic = elapsed

	func start(duel: Array) -> void:
		super.start(duel)
		for i: int in range(2):
			var spell: String = String(duel[i]).get_slice(":", 2)
			if theatre._magic[i] == null or spell == "":
				continue
			theatre._magic[i].free()
			theatre._magic[i] = DuelMagic.new()
			theatre._world.add_child(theatre._magic[i])
			theatre._actors[i].spell = spell
			theatre._magic[i].begin(theatre._actors[i], spell)

		original = theatre._magic[1]._ward.material_override if theatre._magic[1] != null else null

	func _look() -> RIGS._Shot:
		_measure()
		var shot: RIGS._Shot = super._look()
		var g: _Glow = _Glow.new()
		for i: int in range(2):
			var actor: DuelActor = theatre._actors[i]
			if actor.style == DuelStyles.STAFF and actor._pose.two_hand > 0.98:
				var fist: Vector3 = actor.bone("hand_r")
				var way: Vector3 = (actor.bone("weapon_tip") - fist).normalized()
				var from: Vector3 = actor.bone("hand_l") - fist
				g.off_shaft[i] = (from - way * from.dot(way)).length()
		var plan: DuelExchange = theatre._exchange
		if plan != null and not plan.spell.is_empty():
			var magic: DuelMagic = theatre._magic[theatre._actors.find(plan.attacker)]
			g.state = magic._state
			g.at = magic.place()
			g.off_hand = g.at.distance_to(plan.attacker.focus())
			g.on_picture = theatre._camera.picture_position(g.at) * PICTURE
			g.reacts = plan.reaction != null and plan.target.is_playing(plan.reaction)
			for part: String in ["head", "chest", "hips"]:
				g.to_body = minf(g.to_body, _gap(plan.target, part, g.at if plan._flies() else plan.struck))
			g.flies = plan._flies()
			# Whoever has no magic stops a spell with what they hold.
			var shield: DuelMagic = theatre._magic[theatre._actors.find(plan.target)]
			g.warded = shield == null or shield._ward.visible
			if shot.beat == 2 and absf(shot.since) < 0.0001 and g.warded and magic._plume_mm != null:
				volumes_at_guard = volumes_at_guard or magic._plume_mm.visible_instance_count > 0
		glows.append(g)
		return shot

	## Who is in the picture is the same as with an arrow; what flies is looked at above.
	func _look_at_arrow(shot: RIGS._Shot, plan: DuelExchange) -> void:
		if plan.spell.is_empty():
			super._look_at_arrow(shot, plan)
			return
		var who: int = theatre._actors.find(plan.attacker)
		if not plan.wide:
			shot.watched[who] = plan.time() <= plan.release
			shot.watched[1 - who] = plan.time() >= maxf(plan.first_look(), plan.contact - DuelExchange.FIRST_LOOK)
		elif theatre._real_clock < theatre._wide_from + DuelTheatre.WIDENING:
			shot.watched[who] = false


var _rigs: RefCounted = null


func _duels() -> RefCounted:
	if _rigs == null:
		_rigs = RIGS.new()
		for duel: Array in DUELS:
			if not DuelRig.has_model(RIGS._Play.model_of(duel[0])) or not DuelRig.has_model(RIGS._Play.model_of(duel[1])):
				continue
			var play: _Cast = _Cast.new()
			play.run(duel)
			_rigs._cast.append(duel)
			_rigs._played.append(play)
	return _rigs


## Without the riders: how those sit, fall and stand in the stirrups is looked at in test_duel_mounts.
func _on_foot() -> RefCounted:
	var out: RefCounted = RIGS.new()
	for d: int in range(_duels()._played.size()):
		var play: _Cast = _duels()._played[d]
		if not DuelStyles.is_mounted(play.styles[0]) and not DuelStyles.is_mounted(play.styles[1]):
			out._cast.append(_duels()._cast[d])
			out._played.append(play)
	return out


func run_tests(t: TestContext) -> void:
	t.run_case("magic_styles_suit_what_is_held", func() -> void: _test_styles(t))
	t.run_case("magic_for_everybody_who_casts", func() -> void: _test_casting(t))
	t.run_case("magic_of_every_tome", func() -> void: _test_table(t))
	t.run_case("magic_arrives_when_the_target_reacts", func() -> void: _test_spells(t))
	t.run_case("magic_clears_on_cut_and_skip", func() -> void: _test_clear(t))
	t.run_case("magic_clear_windup", func() -> void: _test_windup(t))
	t.run_case("magic_shadow_shells", func() -> void: _test_shadow(t))
	t.run_case("magic_shadow_contact", func() -> void: _test_shadow_contact(t))
	t.run_case("magic_shadow_timing", func() -> void: _test_shadow_timing(t))
	t.run_case("wind_volumes_follow_the_duel_clock", func() -> void: _test_wind(t))
	t.run_case("wind_contact_and_ward", func() -> void: _test_wind_contact(t))
	t.run_case("wind_critical_lift_and_landing", func() -> void: _test_airborne(t))
	t.run_case("magic_light_contact", func() -> void: _test_light_contact(t))
	t.run_case("magic_light_fades_and_repeats", func() -> void: _test_light(t))
	t.run_case("magic_fills_space", func() -> void: _test_volume(t))
	t.run_case("magic_brushes_fade_and_repeat", func() -> void: _test_brushes(t))
	t.run_case("magic_freezes_and_fits_one_figure", func() -> void: _test_cost(t))
	t.run_case("magic_hands_stay_on_the_staff", func() -> void: _test_hands(t))
	t.run_case("magic_replay_is_the_same", func() -> void: _test_replay(t))
	t.run_case("magic_stays_in_the_picture", func() -> void: _duels()._test_framing(t))
	t.run_case("magic_nothing_goes_under_the_ground", func() -> void: _duels()._test_ground(t))
	t.run_case("magic_fallen_do_not_get_up", func() -> void: _on_foot()._test_fall(t))
	t.run_case("magic_numbers_keep_clear", func() -> void: _duels()._test_numbers(t))
	t.run_case("magic_numbers_stay_inside", func() -> void: _duels()._test_number_edges(t))
	t.run_case("magic_feet_hold_their_place", func() -> void: _on_foot()._test_soles(t))
	t.run_case("magic_capes_stay_out_of_the_body", func() -> void: _on_foot()._test_capes(t))


## What lies in which hand is read from the model.
func _test_styles(t: TestContext) -> void:
	t.assert_eq(DuelStyles.named("tome"), DuelStyles.TOME, "A tome has its usual style")
	t.assert_eq(DuelStyles.named("staff"), DuelStyles.STAFF, "and so has a staff")
	var held: Dictionary = {"maren": DuelStyles.STAFF, "zogzog": DuelStyles.STAFF, "amara": DuelStyles.TOME, "malakor": DuelStyles.GRIMOIRE, "neris": DuelStyles.TOME, "fizzik": DuelStyles.TOME, "akane": DuelStyles.STAFF, "draven": DuelStyles.ROD, "trial_hexer": DuelStyles.GRIMOIRE, "armory_acolyte": DuelStyles.GRIMOIRE}
	for key: String in held:
		if not DuelRig.has_model(key):
			continue
		var actor: DuelActor = DuelActor.new()
		actor.setup(key, "enemy", DuelStyles.TOME, true, DuelTheatre.HOME)
		t.assert_eq(actor.style, held[key], "%s casts the way that suits the model" % key)
		actor.free()


## Whoever starts with a tome or a staff, or can take one, fights in 3D once there is a model.
func _test_casting(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	t.assert_empty(reg.load_all(), "The data load")
	var seen: int = 0
	for id: String in ["akane", "amara", "armory_acolyte", "draven", "fizzik", "frost_caster", "ice_king", "malakor", "maren", "neris", "trial_hexer", "veil_queen", "wren", "zogzog"]:
		if not DuelRig.has_model(id):
			continue
		var unit: UnitInstance = UnitInstance.create_from_spawn({"unit_id": id, "character_id": id}, reg)
		for category: String in ["tome", "staff"]:
			var cast: Dictionary = DuelCasting.fighter(unit, reg, category, "plains")
			t.assert_eq(cast.get("model", ""), id, "%s with a %s has the own model" % [id, category])
			t.assert_true(DuelStyles.is_magic(cast.get("style", "")), "%s with a %s casts" % [id, category])
			cast["strikes"] = true
			cast["spell"] = DuelSpells.USUAL
			for distance: int in [1, 2]:
				var theatre: DuelTheatre = DuelTheatre.new()
				(Engine.get_main_loop() as SceneTree).root.add_child(theatre)
				t.assert_true(theatre.set_up([cast, cast.duplicate()] as Array[Dictionary], DuelCasting.PLAIN_MOOD, 1.0, distance), "%s with a %s can be shown %d apart" % [id, category, distance])
				theatre.free()
		seen += 1
	t.assert_true(seen >= 9, "All of those who have models are there (%d)" % seen)


func _test_spells(t: TestContext) -> void:
	for d: int in range(_duels()._played.size()):
		var play: _Cast = _duels()._played[d]
		var blows: Array = _duels()._cast[d][2]
		for b: int in range(blows.size()):
			if String(_duels()._cast[d][0 if blows[b][0] else 1]).get_slice_count(":") < 3:
				continue
			var name: String = "Duel %d spell %d (%s)" % [d, b, blows[b][1]]
			var gathers: int = 0
			var flies: int = 0
			var off_hand: float = 0.0
			var leaves: float = INF
			var edge: float = INF
			var early: bool = false
			var arrival: float = INF
			var reacts: bool = false
			var straight: bool = true
			var warded: bool = false
			var passes: float = INF
			for i: int in range(play.shots.size()):
				var shot: RIGS._Shot = play.shots[i]
				var g: _Glow = play.glows[i]
				if shot.beat != b:
					continue
				if g.state == DuelMagic.GATHERING:
					gathers += 1
					off_hand = maxf(off_hand, g.off_hand)
				elif g.state == DuelMagic.FLYING or g.state == DuelMagic.PASSING:
					passes = minf(passes, g.to_body)
					straight = g.flies
					if flies == 0:
						leaves = g.off_hand
					flies += 1
				if g.state in [DuelMagic.GATHERING, DuelMagic.FLYING]:
					edge = minf(edge, minf(minf(g.on_picture.x, PICTURE.x - g.on_picture.x), g.on_picture.y))
				early = early or g.reacts and shot.since < -0.001
				# Time stops exactly on the contact at any frame rate.
				if flies > 0 and shot.since >= -0.0001 and arrival == INF:
					arrival = g.to_body
					warded = g.warded
					reacts = g.reacts
			t.assert_true(gathers >= 15, "%s: the light gathers for a while (%d frames)" % [name, gathers])
			t.assert_true(off_hand < 0.02, "%s: it stays where it is held (%.3f m off)" % [name, off_hand])
			t.assert_true(leaves < 0.20 or not straight, "%s: it leaves from there (%.3f m off in its first frame)" % [name, leaves])
			t.assert_true(flies >= (8 if int(_duels()._cast[d][3]) > 1 else 4), "%s: its way can be seen (%d frames)" % [name, flies])
			t.assert_true(edge > 0.0, "%s: it is in the picture all the way (%.0f px)" % [name, edge])
			t.assert_true(not early, "%s: nobody is thrown back before it arrives" % name)
			if blows[b][1] == "miss" and straight:
				t.assert_true(passes > 0.0, "%s: it goes past the body (%.3f m)" % [name, passes])
			if blows[b][1] == "block":
				t.assert_true(warded, "%s: the ward is up when it arrives" % name)
			if blows[b][1] == "hit":
				t.assert_true(arrival < 0.12, "%s: it bursts on the body (%.3f m off)" % [name, arrival])
				t.assert_true(reacts, "%s: the target reacts in the same frame" % name)


func _test_hands(t: TestContext) -> void:
	for d: int in range(_duels()._played.size()):
		var play: _Cast = _duels()._played[d]
		var off: float = 0.0
		var grip: float = 0.0
		for i: int in range(play.shots.size()):
			for who: int in range(2):
				off = maxf(off, play.glows[i].off_shaft[who])
				grip = maxf(grip, play.shots[i].grip[who])
		t.assert_true(off < 0.05, "Duel %d: both hands stay on the staff (%.3f m off)" % [d, off])
		t.assert_true(grip < 0.03, "Duel %d: whatever is held stays in the hand (%.3f m off)" % [d, grip])


func _test_replay(t: TestContext) -> void:
	var first: _Cast = _duels()._played[0]
	var again: _Cast = _Cast.new()
	again.run(_duels()._cast[0])
	t.assert_eq(again.shots.size(), first.shots.size(), "A replay takes as long")
	var off: float = 0.0
	for i: int in range(mini(again.shots.size(), first.shots.size())):
		off = maxf(off, again.glows[i].at.distance_to(first.glows[i].at))
		for who: int in range(2):
			off = maxf(off, again.shots[i].weapon_tip[who].distance_to(first.shots[i].weapon_tip[who]))
	t.assert_true(off < 0.0001, "and looks the same (%.5f m apart)" % off)


## Every tome in the game and its mods has a spell of its own; every spell is complete, and none leaves red on a body.
func _test_table(t: TestContext) -> void:
	var wanted: Dictionary = {
		"fire_tome": DuelSpells.FIRE, "firestorm_tome": DuelSpells.FIRESTORM, "frost_tome": DuelSpells.FROST, "gale_tome": DuelSpells.GALE,
		"wind_tome": DuelSpells.WIND, "thunder_tome": DuelSpells.THUNDER, "tempest_tome": DuelSpells.TEMPEST, "meteor_tome": DuelSpells.METEOR,
		"radiant_tome": DuelSpells.RADIANT, "starlight_tome": DuelSpells.STARLIGHT, "aether_tome": DuelSpells.AETHER, "dark_tome": DuelSpells.DARK,
		"dusk_tome": DuelSpells.DUSK, "miasma_tome": DuelSpells.MIASMA, "witch_lantern": DuelSpells.WITCHFIRE,
	}
	for id: String in wanted:
		t.assert_eq(DuelSpells.of(_weapon({"id": id})), wanted[id], "%s has its spell" % id)
	t.assert_eq(DuelSpells.of(_weapon({"id": "old_book", "terrain_tags": ["ice"]})), DuelSpells.FROST, "The ground it changes tells a spell")
	t.assert_eq(DuelSpells.of(_weapon({"id": "old_book", "inflicts_status": {"id": "poison"}})), DuelSpells.MIASMA, "and so does what it inflicts")
	t.assert_eq(DuelSpells.of(null), DuelSpells.USUAL, "Nothing in the hand is no error")
	var magic: DuelMagic = DuelMagic.new()
	var forms: Dictionary = {}
	for spell: String in DuelSpells.TABLE:
		var row: Dictionary = DuelSpells.TABLE[spell]
		for key: String in ["path", "form", "blow", "size", "shake", "core", "main", "deep", "smoke", "light", "solid"]:
			t.assert_true(row.has(key), "%s has %s" % [spell, key])
		t.assert_true(row.has("takes") if row["path"] == DuelSpells.SKY else row.has("speed") and row.has("speed_critical"), "%s says how fast it is" % spell)
		t.assert_true(magic.has_method("_form_" + String(row["form"])) and magic.has_method("_blow_" + String(row["blow"])), "%s can be played" % spell)
		forms[String(row["form"]) + str(row.get("count", 1))] = true
		for key: String in ["core", "main", "deep", "smoke", "solid"]:
			var c: Color = row[key]
			var red: bool = (c.h < 0.04 or c.h > 0.93) and c.s > 0.5 and c.v > 0.25
			t.assert_true(not red, "%s: %s does not look like blood" % [spell, key])
	t.assert_eq(forms.size(), DuelSpells.TABLE.size(), "No two spells have the same shape")
	magic.free()


static func _weapon(d: Dictionary) -> ItemDef:
	return ItemDef.from_dict(d)


func _test_cost(t: TestContext) -> void:
	var actor: DuelActor = DuelActor.new()
	actor.setup("maren", "player", DuelStyles.TOME, true, DuelTheatre.HOME)
	var mesh: Mesh = actor.rig._mesh.mesh
	var surfaces: int = mesh.get_surface_count()
	var vertices: int = 0
	for i: int in range(surfaces):
		var points: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		vertices += points.size()
	actor.free()
	var frames: int = 0
	var draws: int = 0
	var peak: int = 0
	for play: _Cast in _duels()._played:
		frames += play.frozen_frames
		t.assert_true(not play.drift, "The spell waits through hit-stop")
		draws = maxi(draws, play.peak_draws)
		peak = maxi(peak, play.peak_vertices)
	# The same four exchanges as in the daylight films, including a ward at the end of each path.
	for spell: String in DuelSpells.TABLE:
		var reel: _Cast = _Cast.new()
		reel.run(["maren:tome:" + spell, "malakor:tome:dark", [[true, "hit", false, false], [true, "miss", false, false], [true, "block", false, false], [true, "hit", true, false]], 2])
		var guarded: bool = false
		var miss_end: Vector3 = Vector3.ZERO
		var hit_end: Vector3 = Vector3.ZERO
		var first_drop: float = -1.0
		var last_drop: float = 0.0
		for i: int in range(reel.shots.size()):
			if reel.glows[i].state == DuelMagic.FLYING:
				if reel.shots[i].beat == 0:
					var at: Vector3 = reel.glows[i].at
					if hit_end.y > 0.0 and hit_end.y > at.y:
						last_drop = hit_end.y - at.y
						if first_drop < 0.0:
							first_drop = last_drop
					hit_end = at
				if reel.shots[i].beat == 1:
					miss_end = reel.glows[i].at
			if reel.shots[i].beat == 2 and absf(reel.shots[i].since) < 0.0001 and reel.glows[i].warded:
				guarded = true
		if spell == DuelSpells.FIRE:
			t.assert_true(miss_end.y > hit_end.y + 0.10, "The missed fireball passes high over the duck")
		elif spell in [DuelSpells.METEOR, DuelSpells.FIRESTORM]:
			t.assert_true(miss_end.x < hit_end.x - 0.20, "%s falls short on a miss" % spell)
		if spell == DuelSpells.METEOR:
			t.assert_true(hit_end.y < 0.36, "Meteor reaches the boots before the stop")
			t.assert_true(first_drop > 0.0 and last_drop > 2.0 * first_drop, "The fall accelerates into contact")
		if spell in [DuelSpells.METEOR, DuelSpells.FIRESTORM]:
			t.assert_true(hit_end.x - miss_end.x < 0.49, "The dodge clears the edge of the strike")
		if spell in [DuelSpells.FROST, DuelSpells.AETHER]:
			t.assert_true(reel.gathered >= 3, "%s forms three solid pieces" % spell)
			t.assert_true(reel.passed >= 3, "%s remains whole on a miss" % spell)
			t.assert_true(reel.clearance > 0.12, "%s lifts the lower edge over the duck" % spell)
			t.assert_true(reel.lit_cell and reel.restored, "%s lights the ward and keeps its original glass throughout recovery" % spell)
			t.assert_true(reel.miss_hidden and reel.miss_visible, "%s delays the number through the pass" % spell)
			if spell == DuelSpells.FROST:
				t.assert_true(reel.jaws > reel.after_hit, "Both banks of ice rise on contact")
			if spell == DuelSpells.AETHER:
				t.assert_true(reel.pressed and not reel.early_wave, "The pearl compresses before the wave")
				t.assert_true(reel.ward_core, "The pearl survives at the ward")
				t.assert_true(reel.snapped, "The orbits close on the critical")
				t.assert_eq(reel.late_orbits, 0, "No hoops remain at recovery")
				t.assert_eq(reel.after_hit, 1, "One wave follows an ordinary hit")
			t.assert_true(reel.reflected > 0, "%s breaks on the ward" % spell)
			t.assert_true(reel.after_critical > reel.after_hit and reel.after_hit > 0, "%s has a separate critical burst" % spell)
		if spell in [DuelSpells.DARK, DuelSpells.DUSK, DuelSpells.MIASMA, DuelSpells.WITCHFIRE]:
			t.assert_true(reel.dispersed, spell + " breaks on the ward")
		if spell in [DuelSpells.THUNDER, DuelSpells.RADIANT, DuelSpells.STARLIGHT]:
			t.assert_true(reel.volumes_at_guard, "%s breaks on the ward during the stop" % spell)
			t.assert_true(reel.peak_draws <= 4 and reel.peak_vertices <= 2224, "%s fits the meteor reel" % spell)
		t.assert_true(reel.peak_volumes > 0, "%s has a solid body" % spell)
		t.assert_true(guarded, "%s meets the raised ward" % spell)
		t.assert_true(reel.frozen_frames > 0 and not reel.drift, "%s holds still at the blow" % spell)
		draws = maxi(draws, reel.peak_draws)
		peak = maxi(peak, reel.peak_vertices)
		frames += reel.frozen_frames
		print("%s peak %d draws, %d vertices" % [spell, reel.peak_draws, reel.peak_vertices])
	t.assert_true(frames > 0, "The duels include a stop")
	t.assert_true(draws > 0 and draws <= surfaces, "Magic fits the figure's surface count")
	t.assert_true(peak > 0 and peak <= vertices, "Magic fits the figure's vertex count")
	print("Magic peak %d draws, %d vertices. Maren %d surfaces, %d vertices. %d stopped frames." % [draws, peak, surfaces, vertices, frames])


func _test_brushes(t: TestContext) -> void:
	var samples: Array[Vector3] = []
	for pass_no: int in range(2):
		var m: DuelMagic = DuelMagic.new()
		m.begin(null, DuelSpells.METEOR)
		m.puff(DuelMagicSprites.Shape.SPARK, Vector3.UP, m.anywhere(), 0.12, 0.3)
		m.volume.begin(0.05, Vector3.ZERO)
		m.volume.tongue(Vector3.ZERO, Vector3.UP, 1.0, 0.1, 0.1, 0.0)
		m.volume.finish()
		for shape: int in [DuelMagicSprites.Shape.CRACK, DuelMagicSprites.Shape.DUST, DuelMagicSprites.Shape.SCORCH]:
			m.mark(shape, Vector3.ZERO, 0.5, 0.0)
		m.draw(0.05)
		t.assert_eq(m._sprite_mm.visible_instance_count, 4, "A spark and three ground marks share a surface")
		t.assert_eq(m.volume.batches[DuelMagicVolume.FIRE].visible_instance_count, 1, "The flame has a solid volume")
		samples.append(m._puffs[0]["at"])
		m.volume.begin(0.36, Vector3.ZERO)
		m.volume.finish()
		m.draw(0.31)
		t.assert_eq(m._sprite_mm.visible_instance_count, 0, "The last wisp has gone")
		t.assert_eq(m.volume.batches[DuelMagicVolume.FIRE].visible_instance_count, 0, "No old flame is left")
		m.free()
	t.assert_eq(samples[0], samples[1], "The same cast sends smoke the same way")


func _test_volume(t: TestContext) -> void:
	var m: DuelMagic = DuelMagic.new()
	m.begin(null, DuelSpells.FIRE)
	var v: DuelMagicVolume = m.volume
	v.begin(0.5, Vector3.ZERO)
	v.burn(Vector3.ZERO, 0.2, 1.0)
	v.tongue(Vector3.ZERO, Vector3.LEFT, 0.9, 0.08, 0.18, 1.0)
	v.smoke(Vector3.LEFT, 0.21, 1.0, 0.8, 0.3)
	v.rock(Vector3.ZERO, Vector3.ONE, 0.5, 1.0, Vector3.DOWN, true)
	v.rock(Vector3.UP, Vector3.ONE * 0.1, 0.7, 0.5)
	v.lamp(Vector3.ZERO, 0.8)
	v.finish()
	t.assert_eq(v.batches[DuelMagicVolume.FIRE].visible_instance_count, 4, "Three nested shells and a curling tail")
	for mm: MultiMesh in v.batches:
		t.assert_true(mm.visible_instance_count > 0 and mm.mesh.get_aabb().has_volume(), "Every brush has depth")
	t.assert_true(v._lamps[0].visible, "Fire on the ground lights the field")
	var points: PackedVector3Array = m._ward.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	t.assert_true(absf(points[0].z - points[-1].z) > 0.05, "The two faces of the glass stand apart")
	v.begin(0.6, Vector3.ONE)
	v.finish()
	for mm: MultiMesh in v.batches:
		t.assert_eq(mm.visible_instance_count, 0, "No old volume remains")
	t.assert_true(not v._lamps[0].visible, "No light remains after the jet dies")
	m.free()


## An orb may pass beside the hood in depth and still disappear behind it
## in the side view. Keep it ahead of the face as the arm draws back.
func _test_windup(t: TestContext) -> void:
	for key: String in ["malakor", "zogzog"]:
		var a: DuelActor = DuelActor.new()
		a.setup(key, "enemy", DuelStyles.TOME, false, 1.3)
		for other: bool in [false, true]:
			var c: DuelClip = DuelMagicClips.attack(a.style, false, 0.2, Vector2.ZERO, other)
			var forward: float = INF
			var face: float = INF
			var belt: float = INF
			var hand: float = -INF
			for frame: int in range(ceili(c.length * 60.0)):
				var time: float = frame / 60.0
				a.solve_clip(c, time)
				var grip: float = INF
				for point: Vector3 in a.rig.outline(["weapon"]):
					face = minf(face, a.rig.distance_to("head", point))
					belt = minf(belt, a.rig.distance_to("hips", point))
					if key == "malakor":
						grip = minf(grip, a.rig.distance_to("hand_r", point))
				hand = maxf(hand, grip)
				if time >= c.time_of(&"charge") and time <= c.time_of(&"release"):
					forward = minf(forward, (a.focus() - a.bone("head")).dot(a.facing()))
			t.assert_gt(face, 0.0, key + " keeps the weapon outside the face")
			t.assert_gt(belt, -0.005, key + " keeps the butt outside the belt")
			if key == "malakor":
				t.assert_gt(forward, 0.05, "the gathering light stays in front of the hood")
				t.assert_lt(hand, 0.005, "the book rests on the palm")
		var win: DuelClip = DuelMagicClips.victory(a.style, -1.0)
		var room: float = INF
		for frame: int in range(36):
			a.solve_clip(win, frame / 60.0)
			for point: Vector3 in a.rig.outline(["weapon"]):
				for part: String in ["head", "chest"]:
					room = minf(room, a.rig.distance_to(part, point))
		t.assert_gt(room, 0.0, key + " lifts the weapon clear in victory")
		a.free()


func _test_shadow(t: TestContext) -> void:
	for name: String in [DuelSpells.DARK, DuelSpells.DUSK, DuelSpells.MIASMA, DuelSpells.WITCHFIRE]:
		var samples: Array[Transform3D] = []
		for attempt: int in range(2):
			var m: DuelMagic = DuelMagic.new()
			var actor: DuelActor = DuelActor.new()
			actor.setup("maren", "player", DuelStyles.TOME, true, DuelTheatre.HOME)
			m.begin(actor, name)
			var blow: Dictionary = {"at": Vector3.ZERO, "start": Vector3.LEFT, "hit": Vector3.UP, "who": null, "crit": true, "way": Vector3.RIGHT, "power": 1.5}
			m._act(m.spell["blow"], blow, 0.84)
			blow["crit"] = false
			t.assert_true(m._acts[0]["crit"], name + " keeps its critical")
			for frame: int in range(84):
				m.advance(1.0 / 60.0)
				if frame == 9:
					t.assert_true(m._plume_mm != null and m._plume_mm.visible_instance_count >= 3, name + " has several moving skins")
					samples.append(m._plume_mm.get_instance_transform(0))
					t.assert_true(samples.back().is_finite(), name + " has a finite transform")
			t.assert_eq(m._plume_mm.visible_instance_count, 0, name + " leaves no volume behind")
			t.assert_empty(m._acts, name + " has finished")
			t.assert_empty(m._puffs, name + " leaves no particles behind")
			actor.free()
			m.free()
		t.assert_eq(samples[0], samples[1], name + " repeats the same movement")


## Check the shapes during the held frame and once the defender has come back down.
func _test_shadow_contact(t: TestContext) -> void:
	var actor: DuelActor = DuelActor.new()
	actor.setup("maren", "player", DuelStyles.STAFF, true, DuelTheatre.HOME)
	for name: String in [DuelSpells.DARK, DuelSpells.DUSK, DuelSpells.MIASMA, DuelSpells.WITCHFIRE]:
		var m: DuelMagic = DuelMagic.new()
		m.begin(actor, name)
		var blow: Dictionary = {"who": actor, "crit": true, "hit": Vector3.UP, "at": Vector3.ZERO, "way": Vector3.RIGHT, "start": Vector3.LEFT}
		m._act(m.spell["blow"], blow, 0.84)
		m.advance(0.01)
		var batch: MultiMesh = m._plume_mm
		var height: float = 0.0
		var faces: int = 0
		for i: int in range(batch.visible_instance_count):
			var at: Transform3D = batch.get_instance_transform(i)
			height = maxf(height, at.origin.y + absf(at.basis.y.y))
			if int(batch.get_instance_custom_data(i).r) == preload("res://src/ui/duel/duel_magic_shadow.gd").LAMP:
				faces += 1
		if name == DuelSpells.DUSK:
			t.assert_true(height > 0.68, "The claws reach the flash at contact")
		if name == DuelSpells.WITCHFIRE:
			t.assert_eq(faces, 0, "No faces cover the held hit")
		m.advance(0.30)
		if name == DuelSpells.DARK:
			t.assert_eq(batch.visible_instance_count, 0, "The eclipse has folded away before landing")
		if name == DuelSpells.MIASMA:
			m._acts.clear()
			blow["crit"] = false
			blow["who"] = null
			m._act(m.spell["blow"], blow, 0.67)
			m.advance(0.43)
			t.assert_eq(batch.visible_instance_count, 0, "No new bubbles when the dodger returns")
		m.free()
	actor.free()


## Sample the breaks between phases on the same clock as the blow.
func _test_shadow_timing(t: TestContext) -> void:
	const Shadow = preload("res://src/ui/duel/duel_magic_shadow.gd")
	var m: DuelMagic = DuelMagic.new()
	m.begin(null, DuelSpells.WITCHFIRE)
	var guard: Dictionary = {}
	for i: int in range(3):
		Shadow._ricochet(m, Vector3.UP, Vector3.RIGHT, 0.01 + 0.052 * i, guard)
		t.assert_eq(m._flashes.size(), i + 1, "One new flash per arriving lantern")
		m.draw(0.016)
	m.free()
	m = DuelMagic.new()
	m.begin(null, DuelSpells.DUSK)
	var blow: Dictionary = {"who": null, "hit": Vector3.UP, "at": Vector3.ZERO, "start": Vector3.LEFT, "way": Vector3.RIGHT, "crit": false}
	for u: float in [0.02, 0.13, 0.25]:
		Shadow.tendrils(m, blow, u, 0.016)
		m.draw(0.016)
		t.assert_eq(m._plume_mm.visible_instance_count, 9, "Only four pool layers and five claws in the empty trap")
	m.free()
	m = DuelMagic.new()
	m.begin(null, DuelSpells.DARK)
	var spans: Array[float] = []
	for u: float in [0.01, 0.134, 0.26]:
		Shadow._implode(m, blow, Vector3.UP, u)
		m.draw(0.016)
		# The headless renderer has no transform buffer. Check the positions submitted to it.
		var phase: Vector2 = Shadow._implosion_phase(u)
		var span: float = 0.0
		for i: int in range(13):
			var a: float = i * 2.4 + phase.x * 1.41 + phase.y * 0.25
			span = maxf(span, Shadow._fragment(i, a, phase.x, phase.y).length())
		spans.append(span)
	t.assert_true(spans[0] > 0.53 and spans[1] < 0.05 and spans[2] > 0.63, "Fragments fall to the pin before scattering")
	m.free()


func _test_wind(t: TestContext) -> void:
	for name: String in [DuelSpells.WIND, DuelSpells.GALE, DuelSpells.TEMPEST]:
		var m: DuelMagic = DuelMagic.new()
		var caster: DuelActor = DuelActor.new()
		caster.rotation.y = PI * 0.5
		m.begin(caster, name)
		m._state = DuelMagic.GATHERING
		m._size = m.spell["size"]
		m.call("_form_" + String(m.spell["form"]), 0.016, 1.0)
		m.draw(0.016)
		var count: int = m._plume_mm.visible_instance_count
		t.assert_true(count >= 3 and count <= DuelMagic.MAX_PLUMES, "%s has nested volumes in one batch" % name)
		if name != DuelSpells.TEMPEST:
			t.assert_eq(count, 3 * int(m.spell["count"]) + (1 if name == DuelSpells.WIND else 0), "%s has a heart, blade and veil per edge" % name)
		m.advance(0.0)
		t.assert_eq(m._plume_mm.visible_instance_count, count, "%s holds the form through a stop" % name)
		m.draw(0.016)
		t.assert_eq(m._plume_mm.visible_instance_count, 0, "%s clears unused volumes on the next step" % name)
		caster.free()
		m.free()


func _test_wind_contact(t: TestContext) -> void:
	const Wind = preload("res://src/ui/duel/duel_magic_wind.gd")
	t.assert_true(Wind._lag(0.0) == 0.0 and Wind._lag(1.0) > 0.016 and Wind._lag(-1.0) > Wind._lag(1.0) + 0.016, "The middle hook leads two separate bites")
	for direction: float in [-1.0, 1.0]:
		var blade: Basis = Wind._edge(direction, false, 0.0, 0.0)
		t.assert_true(blade.y.x * direction > 0.0 and blade.y.y > 0.0 and blade.y.z < 0.0, "Wind cuts up and away through the spark")
		t.assert_true(absf(Wind._offset(0.0, false).y) < 0.04, "The blade centre stays on the flash")
		for side: float in [-1.0, 0.0, 1.0]:
			var start: Basis = Wind._edge(direction, true, side, 0.0)
			var end: Basis = Wind._edge(direction, true, side, 1.0)
			t.assert_true(start.x.dot(end.x) > 0.0 and end.y.z < start.y.z, "Each hook turns behind the target without flipping")
	t.assert_true(Wind._push(0.045) > Wind._push(0.0) and Wind._push(0.14) == 0.0, "The ward yields and returns before the fragments fade")


func _test_airborne(t: TestContext) -> void:
	const Wind = preload("res://src/ui/duel/duel_magic_wind.gd")
	for height: float in [0.13, 0.23]:
		var clip: DuelClip = DuelMagicClips.heavy_hit(DuelStyles.STAFF)
		var duration: float = clip.length
		Wind._lift(clip, height)
		var guard: DuelPose = DuelPose.new()
		var pose: DuelPose = DuelPose.new()
		clip.sample(0.13, guard, guard, pose)
		t.assert_true(pose.hips.y >= height - 0.001 and minf(pose.foot_l.y, pose.foot_r.y) > height, "Both soles clear the turf at the apex")
		clip.sample(0.30, guard, guard, pose)
		t.assert_true(pose.hips.y < 0.0 and maxf(pose.foot_l.y, pose.foot_r.y) <= 0.001, "The drop ends in a planted crouch")
		t.assert_eq(clip.length, duration, "The lift keeps the original recovery")


func _test_light(t: TestContext) -> void:
	for spell: String in [DuelSpells.THUNDER, DuelSpells.RADIANT, DuelSpells.STARLIGHT]:
		var samples: Array[Array] = []
		for replay: int in range(2):
			var m: DuelMagic = DuelMagic.new()
			var caster: DuelActor = DuelActor.new()
			var who: DuelActor = DuelActor.new()
			caster.setup("maren", "player", DuelStyles.TOME, true, DuelTheatre.HOME)
			who.setup("malakor", "enemy", DuelStyles.TOME, false, DuelTheatre.HOME)
			caster.spell = spell
			m.begin(caster, spell)
			m._plan = DuelExchange.new(caster, who, "hit", true, false)
			m.call("_blow_" + String(m.spell["blow"]), {"who": who, "at": Vector3.ZERO, "way": Vector3.RIGHT, "hit": Vector3.UP * 0.64, "power": 1.5})
			m._plan.crit = false
			var act: Dictionary = m._acts[0]
			t.assert_true(act["crit"], "%s remembers the critical" % spell)
			var sample: Array = []
			for frame: int in range(60):
				m.advance(1.0 / 60.0)
				var count: int = m._plume_mm.visible_instance_count
				sample.append(count)
				if count > 0:
					sample.append(m._plume_mm.get_instance_transform(count - 1))
			t.assert_eq(m._plume_mm.visible_instance_count, 0, "%s has no lingering mesh" % spell)
			samples.append(sample)
			who.free()
			caster.free()
			m.free()
		t.assert_eq(samples[0], samples[1], "%s repeats on the same clock" % spell)


func _test_light_contact(t: TestContext) -> void:
	const Light = preload("res://src/ui/duel/duel_magic_light.gd")
	for distance: float in [0.0, 0.06, 0.41, 1.16, 2.0]:
		t.assert_true(Light._reach(distance) <= distance, "The star train stays ahead of the release")
	var caster: DuelActor = DuelActor.new()
	var queen: DuelActor = DuelActor.new()
	caster.setup("maren", "player", DuelStyles.TOME, true, DuelTheatre.HOME)
	queen.setup("veil_queen", "enemy", DuelStyles.TOME, false, DuelTheatre.HOME)
	caster.spell = DuelSpells.RADIANT
	for outcome: String in ["hit", "miss"]:
		var plan: DuelExchange = DuelExchange.new(caster, queen, outcome, outcome == "hit", false)
		Light._receive(plan)
		var clip: DuelClip = plan.brace if outcome == "miss" else plan.reaction
		var step: Array = clip.tracks[&"foot_l"].back()
		var hips: Array = clip.tracks[&"hips"].back()
		t.assert_true(absf(float(hips[0]) - float(step[0])) < 0.025, "The hem keeps up with the returning foot")
		var swing: Array = clip.tracks[&"foot_l"][-2]
		var raised: Vector3 = swing[1]
		t.assert_true(raised.y > 0.03 and float(swing[3]) < 0.03, "Lift before the low swing under the gown")
		if outcome == "hit":
			var hand: Vector3 = clip.tracks[&"hand_r"][0][1]
			t.assert_true(hand.z < -0.4, "The open book swings behind the shoulder")
			t.assert_true((clip.tracks[&"hips"][1][1] as Vector3).y < -0.30, "Radiant drives the hips down")
			for key: Array in clip.tracks[&"hips"]:
				if key[1] is Vector3:
					t.assert_true((key[1] as Vector3).y <= 0.0, "The knee drop stays below standing height")
	var block: DuelExchange = DuelExchange.new(caster, queen, "block", false, false)
	Light._receive(block)
	var wrist: Array = block.brace.tracks[&"hand_l"]
	t.assert_true((wrist[1][1] as Vector3).y < -0.15 and (wrist[2][1] as Vector3).y > 0.1, "The ward arm yields and pushes back")
	caster.spell = DuelSpells.THUNDER
	var bolt: DuelExchange = DuelExchange.new(caster, queen, "hit", true, false)
	Light._receive(bolt)
	var twist: Array = bolt.reaction.tracks[&"chest"]
	t.assert_true((twist[0][1] as Vector3).z * (twist[2][1] as Vector3).z < -200.0, "The two shocks turn opposite shoulders")
	t.assert_true(not bolt.reaction.tracks.has(&"foot_l") and not bolt.reaction.tracks.has(&"foot_r"), "The current grounds through planted feet")
	var bank: Vector3 = Light._bank(Vector3.ZERO, 1.0, 0.54) - Light._bank(Vector3.ZERO, -1.0, 0.54)
	t.assert_true(absf(bank.y) > 0.15 and absf(bank.z) > 0.30, "Storm banks differ in depth and height")
	t.assert_eq(Light.SKY.size(), 6, "Six stars close around the target")
	for point: Vector2 in Light.SKY:
		t.assert_true(point.length() > 0.40, "The stars leave room for the fighter")
	caster.free()
	queen.free()


## Stop a duel while a jet is lit and the other fighter is behind glass.
func _test_clear(t: TestContext) -> void:
	var play: _Cast = _Cast.new()
	play.start(["maren:tome:firestorm", "malakor:tome:dark", [], 2])
	var stage: DuelTheatre = play.theatre
	var caster: DuelMagic = stage._magic[0]
	var guard: DuelMagic = stage._magic[1]
	var glass: Material = guard._ward.material_override
	for skip: bool in [false, true]:
		caster.volume.begin(0.1, Vector3.ZERO)
		caster.volume.lamp(Vector3.ZERO, 1.0)
		caster.volume.burn(Vector3.ZERO, 0.1, 0.2)
		caster.volume.finish()
		caster._draw_light(0.01, 1.0)
		caster.draw(0.01)
		guard.ward(Vector3.UP, Vector3.LEFT, 0.4, 1.0, 0.2)
		stage._struck = guard.actor
		guard.actor.rig.set_flash(0.12)
		caster.actor.rig.updraft = 0.9
		t.assert_true(caster._pool > 0.0 and caster._lamp.visible and guard._ward.visible, "The spell and ward are live")
		if skip:
			stage.skip()
		else:
			stage._clear_picture()
		t.assert_true(not caster._lamp.visible and not caster.volume._lamps[0].visible, "Both lights go out")
		t.assert_true(caster._pool == 0.0 and caster._glow_mm.visible_instance_count == 0, "No pool remains")
		t.assert_true(not guard._ward.visible and guard._ward.material_override == glass, "The same glass comes down")
		t.assert_true(guard.actor.rig._mesh.material_overlay == null and caster.actor.rig.updraft == 0.0, "No flash or draught remains")
		t.assert_eq(caster.volume.batches[DuelMagicVolume.FIRE].visible_instance_count, 0, "The jet disappears")
	t.assert_true(caster.is_queued_for_deletion() and guard.is_queued_for_deletion(), "A skip retires both sets of batches")
	stage.close()
	t.assert_empty(stage._magic, "The theatre has released both spells")
	stage.free()
