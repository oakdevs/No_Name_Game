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

	func _look() -> RIGS._Shot:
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
	t.run_case("magic_hands_stay_on_the_staff", func() -> void: _test_hands(t))
	t.run_case("magic_clear_windup", func() -> void: _test_windup(t))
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
