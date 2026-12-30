extends RefCounted
## Headless checks of the 3D duel's models and clips: every rig is complete, blows arrive where they should,
## planted feet stay planted, and without a display the combat screen keeps its 2D presentation.

## Labels only know the size of their text inside the tree.
const NEEDS_TREE: bool = true
const STEP: float = 1.0 / 120.0
const FRAME: float = 1.0 / 60.0
## The picture the played duels are measured in, and where DuelCamera expects the unit cards if there are none.
const PICTURE: Vector2 = Vector2(1920, 1080)
const CARDS_TOP: float = 842.4
## Every kind of blow, and both sides in both places: [left model, right model, blows]. A blow is
## [left attacks, outcome, critical, lethal]. A model may name its style ("vargan:dragoon"); duels whose models do not
## exist (yet) are left out.
const DUELS: Array[Array] = [
	["rowan", "brigand_1", [[true, "hit", false, false], [false, "hit", false, false]]],
	["rowan", "brigand_1", [[true, "miss", false, false], [false, "hit", true, false]]],
	["rowan", "brigand_1", [[true, "block", false, false], [false, "block", false, false]]],
	["rowan", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["rowan", "brigand_1", [[true, "hit", false, false], [false, "hit", false, true]]],
	["brigand_1", "rowan", [[true, "miss", true, false], [false, "miss", true, false], [true, "hit", true, true]]],
	["brigand_1", "rowan", [[true, "hit", false, false], [false, "hit", false, true]]],
	["cedric", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["cedric", "brigand_1", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["brigand_1", "cedric", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["thrain", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["thrain", "brigand_1", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["brigand_1", "thrain", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["vargan:dragoon", "knight_boss:pike", [[true, "hit", false, false], [false, "hit", false, false]]],
	["vargan:dragoon", "knight_boss:pike", [[true, "hit", true, false], [false, "hit", true, false]]],
	["vargan:dragoon", "knight_boss:pike", [[true, "block", false, false], [false, "block", false, false]]],
	["knight_boss:pike", "vargan:dragoon", [[true, "miss", true, false], [false, "miss", true, false], [true, "hit", false, true]]],
	["rhaska:halberd", "boneguard:spear", [[true, "hit", true, false], [false, "hit", true, false]]],
	["rhaska:halberd", "boneguard:spear", [[true, "block", false, false], [false, "block", false, false]]],
	["boneguard:spear", "rhaska:halberd", [[true, "miss", false, false], [false, "miss", true, false], [true, "hit", true, true]]],
	["draven:lantern", "brigand_1", [[true, "hit", false, false], [false, "hit", false, false]]],
	["draven:lantern", "brigand_1", [[true, "miss", false, false], [false, "block", false, false]]],
	["draven:lantern", "brigand_1", [[true, "hit", true, false], [false, "hit", true, true]]],
	["rowan", "knight_boss:pike", [[true, "hit", true, false], [false, "block", false, false]]],
	["rowan", "knight_boss:pike", [[true, "miss", false, false], [false, "miss", false, false], [true, "hit", false, true]]],
	# Two ordinary blows of the same fighter: the second one is another attack.
	["rowan", "brigand_1", [[true, "hit", false, false], [true, "hit", false, false], [false, "hit", false, false], [false, "hit", false, false]]],
	["thrain", "draven:lantern", [[true, "miss", false, false], [true, "block", false, false], [false, "miss", false, false], [false, "hit", false, false]]],
	# A long robe hangs around the legs and must not hold up the body when it falls.
	["oswin", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "block", false, false], [false, "hit", false, true]]],
	["brigand_1", "oswin", [[true, "hit", true, true]]],
	["rowan", "armory_reaver", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["rowan", "armory_reaver", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["armory_reaver", "rowan", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["rowan", "brug_chieftain", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["rowan", "brug_chieftain", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["torgal", "rowan", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["torgal", "brigand_1", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["rowan", "torgal", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["brug_chieftain", "rowan", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["rowan", "orc_warlord", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["orc_warlord", "rowan", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["rowan", "trial_reaver", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["rowan", "trial_reaver", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["trial_reaver", "rowan", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["ishiro:sword", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, false]]],
	["trial_commander:spear", "brigand_1", [[true, "hit", false, false], [false, "block", false, false], [true, "hit", true, false]]],
	["draven:lantern", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, false]]],
	["garrison_captain:sword", "brigand_1", [[true, "hit", false, false], [false, "block", false, false], [true, "hit", true, false]]],
	["citadel_warden:pike", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, false]]],
	["gauntlet_champion:pike", "brigand_1", [[true, "hit", false, false], [false, "hit", false, false], [true, "hit", true, false]]],
	["leona:sword", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, false]]],
	["brigand_1", "leona:sword", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["knight_boss:pike", "brigand_1", [[true, "hit", false, false], [false, "hit", false, false], [true, "hit", true, false]]],
	["brigand_1", "knight_boss:pike", [[false, "hit", true, false], [true, "hit", true, false], [false, "block", false, false]]],
	["glacier_castellan:pike", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, false]]],
	["brigand_1", "glacier_castellan:pike", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["krex:spear", "brigand_1", [[true, "hit", false, false], [false, "block", false, false], [true, "hit", true, false]]],
	["brigand_1", "krex:spear", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["rattlebones:sword", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, false]]],
	["brigand_1", "rattlebones:sword", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["rattlebones:sword", "rowan", [[true, "miss", false, false], [false, "block", false, false], [false, "hit", true, true]]],
	["boneguard:spear", "brigand_1", [[true, "hit", false, false], [false, "block", false, false], [true, "hit", true, false]]],
	["brigand_1", "boneguard:spear", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["bram", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["bram", "brigand_1", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["brigand_1", "bram", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["rowan", "dune_duelist:sword", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["rowan", "dune_duelist:sword", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["dune_duelist:sword", "rowan", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["rowan", "crag", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["rowan", "crag", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["crag", "rowan", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["trial_sentinel:sword", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["trial_sentinel:sword", "brigand_1", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["brigand_1", "trial_sentinel:sword", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["brigand_1", "eira:pike", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["brigand_1", "sigrun:pike", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["rowan", "orc_warlord", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	# Archers across the stage (the last number is the distance in fields), first without an answer.
	["lyra:bow", "brigand_1", [[true, "hit", false, false], [true, "hit", false, false], [true, "hit", true, false], [true, "miss", false, false]], 2],
	["brigand_1", "archer_1:bow", [[false, "hit", false, false], [false, "block", false, false], [false, "hit", true, true]], 2],
	["talia:shortbow", "rowan", [[true, "hit", false, false], [true, "block", false, false], [true, "hit", true, false], [true, "miss", true, false]], 3],
	["goblin_raider:bow", "draven:lantern", [[true, "miss", false, false], [true, "block", false, false], [true, "hit", false, true]], 2],
	["archer_1:bow", "lyra:bow", [[true, "hit", false, false], [false, "hit", true, false], [true, "block", false, false], [false, "miss", false, false], [true, "hit", false, true]], 2],
	["talia:shortbow", "thrain", [[true, "hit", false, false], [false, "hit", false, false], [true, "hit", true, false], [true, "miss", false, false]], 1],
	["talia:shortbow", "goblin_raider:bow", [[false, "block", false, false], [true, "hit", true, true]], 3],
	["rowan", "wall_archer:bow", [[false, "hit", false, false], [false, "block", false, false], [false, "hit", true, false], [false, "miss", false, false]], 3],
	["thrain", "wall_archer:bow", [[true, "hit", false, false], [true, "miss", false, false], [true, "block", false, false], [true, "hit", false, true]]],
	# And taken by surprise at close quarters.
	["rowan", "lyra:bow", [[true, "hit", false, false], [true, "block", false, false], [true, "hit", false, true]]],
	["brigand_1", "talia:shortbow", [[true, "miss", false, false], [true, "hit", true, false], [true, "hit", true, true]]],
	["seren:bow", "brigand_1", [[true, "hit", false, false], [true, "hit", false, false], [true, "hit", true, false], [true, "miss", false, false]], 2],
	["rowan", "seren:bow", [[false, "hit", false, false], [false, "block", false, false], [false, "hit", true, false], [false, "miss", false, false]], 3],
	["brigand_1", "seren:bow", [[true, "miss", false, false], [true, "hit", true, false], [true, "hit", true, true]]],
	["samira:sword", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["samira:sword", "brigand_1", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["brigand_1", "samira:sword", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["sigrun:pike", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, true]]],
	["sigrun:pike", "brigand_1", [[true, "block", false, false], [false, "hit", true, false], [true, "miss", false, false]]],
	["brigand_1", "sigrun:pike", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["eira:pike", "brigand_1", [[true, "hit", false, false], [false, "hit", false, false], [true, "hit", true, false]]],
	["brigand_1", "eira:pike", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["rhaska:halberd", "brigand_1", [[true, "hit", false, false], [false, "hit", false, false], [true, "hit", true, false]]],
	["brigand_1", "rhaska:halberd", [[true, "block", false, false], [false, "miss", false, false], [true, "hit", false, true]]],
	["corvin:sword", "brigand_1", [[true, "hit", false, false], [false, "miss", false, false], [true, "hit", true, false]]],
	["brigand_1", "corvin:sword", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["ice_king:sword", "brigand_1", [[true, "hit", false, false], [false, "block", false, false], [true, "hit", true, false]]],
	["brigand_1", "ice_king:sword", [[true, "block", false, false], [false, "hit", false, false], [true, "hit", false, true]]],
	["knight_boss:pike", "archer_1:bow", [[true, "hit", false, false], [true, "miss", false, false], [true, "block", false, false], [true, "hit", true, true]]],
	["thrain", "goblin_raider:bow", [[true, "block", false, false], [true, "hit", true, false], [true, "hit", false, true]]],
	["highland_scaleblade:pike", "brigand_1", [[true, "hit", false, false], [false, "block", false, false], [true, "hit", true, false]]],
	["brigand_1", "highland_scaleblade:pike", [[true, "block", false, false], [false, "hit", false, false], [false, "miss", false, false], [true, "hit", false, true]]],
	["faye:bow", "brigand_1", [[true, "hit", false, false], [true, "block", false, false], [true, "hit", true, false], [true, "miss", false, false]], 2],
	["rowan", "faye:bow", [[true, "hit", false, false], [true, "block", false, false], [true, "hit", false, true]]],
	["silvan:bow", "brigand_1", [[true, "hit", false, false], [true, "block", false, false], [true, "hit", true, false], [true, "miss", false, false]], 2],
	["rowan", "silvan:bow", [[true, "hit", false, false], [true, "block", false, false], [true, "hit", false, true]]],
]


## One drawn frame of a played duel. Outlines are flattened onto the picture, in pixels.
class _Shot:
	var beat: int = -1
	var falling: bool = false
	## Time since the contact of the running blow.
	var since: float = INF
	var flat: Array[Dictionary] = [{}, {}]
	var lowest: Array[float] = [INF, INF]
	var lowest_part: Array[String] = ["", ""]
	var shoulder: Array[float] = [0.0, 0.0]
	## Where the point of the weapon that is stuck in the ground is, and where it went in.
	var stuck: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var hole: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var weapon_tip: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	## The middle of the blade in the picture.
	var blade: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
	var bitten: Array[bool] = [false, false]
	## The weapon is further from the camera than the body, so it can only be hidden and never hide anything.
	var beyond: Array[bool] = [false, false]
	var grip: Array[float] = [0.0, 0.0]
	var numbers: Array[Rect2] = []
	## Which of the numbers were already there before the blow began.
	var left_over: bool = false
	## How deep the cape goes into the body beyond the way it rests on it, and into which part.
	var cape_depth: Array[float] = [0.0, 0.0]
	var cape_part: Array[String] = ["", ""]
	## How high the hem of the cape is above the shoulder blades it hangs from (below is negative).
	var hem_rise: Array[float] = [-1.0, -1.0]
	## Outermost points of both feet, on the stage.
	var feet: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var cut: bool = false
	## Whether each fighter has to be in the picture: a shot is watched first at one end, then at the other.
	var watched: Array[bool] = [true, true]
	## The arrow of the running shot: nock and point in the picture, and how far its point is from the target's body and
	## from what the target holds up against it. `arrow` is empty while no arrow is on its way or has just arrived.
	var arrow: PackedVector2Array = PackedVector2Array()
	var in_the_air: bool = false
	## Between the take and the release, without an arrow to be seen in the hand that draws.
	var empty_handed: bool = false
	## The lowest point of all arrows that are held in a hand.
	var arrow_low: float = INF
	var to_body: float = INF
	var to_guard: float = INF
	## Least distance of the whole arrow from the target's body.
	var passes: float = INF
	## How far the string is drawn, how far the hand on it is from it, and where the arrow on it lies.
	var drawn: float = 0.0
	var off_string: float = 0.0
	var nocked: Transform3D = Transform3D.IDENTITY
	var flies: Transform3D = Transform3D.IDENTITY


## Corners of a cape, moved with the bones as the card does it, to see where the cloth really is.
class _Cape:
	const SAMPLES: int = 160
	var rig: DuelRig = null
	var corners: PackedVector3Array = PackedVector3Array()
	var pulls: Array[Dictionary] = []
	## For every corner: solid part -> how deep it lies in it when nobody moves.
	var rest: Array[Dictionary] = []

	func _init(of: DuelRig) -> void:
		rig = of
		var names: PackedStringArray = PackedStringArray()
		for i: int in range(rig._mesh.skin.get_bind_count()):
			var bone_name: String = rig._mesh.skin.get_bind_name(i)
			names.append(bone_name if bone_name != "" else rig._skel.get_bone_name(rig._mesh.skin.get_bind_bone(i)))
		var all: Array[Array] = []
		for s: int in range(rig._mesh.mesh.get_surface_count()):
			var arrays: Array = rig._mesh.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per: int = bones.size() / maxi(verts.size(), 1)
			for i: int in range(verts.size()):
				var pull: Dictionary = {}
				var cloth: float = 0.0
				for k: int in range(i * per, i * per + per):
					if weights[k] > 0.0:
						pull[rig._id[names[bones[k]]]] = weights[k]
						cloth += weights[k] if names[bones[k]].begins_with("cape_") else 0.0
				if cloth > 0.9:
					all.append([verts[i], pull])
		for i: int in range(0, all.size(), maxi(1, all.size() / SAMPLES)):
			var deep: Dictionary = {}
			for solid: DuelRig._Solid in rig._solids:
				deep[solid.bone] = minf(0.0, rig._distance(solid, rig._rest[solid.bone].affine_inverse() * (all[i][0] as Vector3)))
			corners.append(all[i][0])
			pulls.append(all[i][1])
			rest.append(deep)

	func measure(shot: _Shot, who: int) -> void:
		if corners.is_empty():
			return
		var moved: Dictionary = {}
		for pull: Dictionary in pulls:
			for b: int in pull:
				if not moved.has(b):
					moved[b] = rig._xf[b] * rig._rest[b].affine_inverse()
		var inverse: Dictionary = {}
		for solid: DuelRig._Solid in rig._solids:
			# What lies beneath a rider is not a part of the body.
			if not solid.is_arm and not solid.beneath:
				inverse[solid] = rig._xf[solid.bone].affine_inverse()
		for i: int in range(corners.size()):
			var at: Vector3 = Vector3.ZERO
			for b: int in pulls[i]:
				at += (moved[b] as Transform3D * corners[i]) * float(pulls[i][b])
			for solid: DuelRig._Solid in inverse:
				var q: Vector3 = inverse[solid] as Transform3D * at
				if solid.box.has_point(q):
					var deep: float = float(rest[i][solid.bone]) - rig._distance(solid, q)
					if deep > shot.cape_depth[who]:
						shot.cape_depth[who] = deep
						shot.cape_part[who] = rig._skel.get_bone_name(solid.bone)
		var last: int = 0
		while rig.has_bone("cape_l_%d" % (last + 1)):
			last += 1
		shot.hem_rise[who] = maxf(rig.bone_position("cape_l_%d" % last).y - rig.bone_position("cape_l_0").y, rig.bone_position("cape_r_%d" % last).y - rig.bone_position("cape_r_0").y)


## Plays a whole duel in a real DuelTheatre, frame by frame, without drawing anything.
class _Play:
	const PARTS: Array[String] = ["weapon", "shield", "head", "chest", "hips", "hand_l", "hand_r", "foot_l", "foot_r"]
	const BODY: Array[String] = ["head", "chest", "hips", "foot_l", "foot_r"]
	var shots: Array[_Shot] = []
	var styles: Array[String] = []
	var caped: Array[bool] = []
	var theatre: DuelTheatre = DuelTheatre.new()
	var blade_width: Array[float] = []
	var _capes: Array[_Cape] = []
	var _beat: int = -1
	var _falling: bool = false
	var _done: bool = false

	static func model_of(who: String) -> String:
		return who.get_slice(":", 0)

	static func style_of(who: String) -> String:
		if who.contains(":"):
			return who.get_slice(":", 1)
		return DuelClips.SWORD if who in ["rowan", "cedric"] else DuelClips.AXE

	func run(duel: Array) -> void:
		start(duel)
		_perform(duel[2])
		while not _done and shots.size() < 1500:
			step()
		theatre.close()
		theatre.free()

	func start(duel: Array) -> void:
		theatre.set_anchors_preset(Control.PRESET_TOP_LEFT)
		theatre.size = PICTURE
		theatre.theme = Theme.new()
		theatre.theme.set_font("font", "Label", TacticalUiTheme.font(TacticalUiTheme.FONT_BOLD, true))
		(Engine.get_main_loop() as SceneTree).root.add_child(theatre)
		var fighters: Array[Dictionary] = []
		for i: int in range(2):
			fighters.append({"model": model_of(duel[i]), "faction": "enemy" if model_of(duel[i]) in ["brigand_1", "armory_reaver", "brug_chieftain", "orc_warlord", "trial_reaver", "archer_1", "goblin_raider", "wall_archer"] else "player", "style": style_of(duel[i]), "terrain": "road"})
		theatre.set_up(fighters, DuelCasting.PLAIN_MOOD, 1.0, duel[3] if duel.size() > 3 else 1)
		for actor: DuelActor in theatre._actors:
			blade_width.append(actor.rig.blade_width)
			styles.append(actor.style)
			caped.append(actor.rig.has_bone("cape_l_0"))
			_capes.append(_Cape.new(actor.rig))

	func step() -> void:
		var eye: Vector3 = theatre._camera._eye
		theatre._process(FRAME)
		var shot: _Shot = _look()
		shot.cut = eye.distance_to(theatre._camera._eye) > 0.5
		shots.append(shot)

	func _perform(blows: Array) -> void:
		await theatre.intro()
		for blow: Array in blows:
			_beat += 1
			await theatre.strike(blow[0], blow[1], blow[2], blow[3], 7, func() -> void: _falling = _falling or bool(blow[3]))
			if blow[3]:
				await theatre.collapse(not blow[0])
				await theatre.finish(not blow[0])
		_done = true

	func _look() -> _Shot:
		var shot: _Shot = _Shot.new()
		shot.beat = _beat
		shot.falling = _falling
		if theatre._exchange != null:
			shot.since = theatre._exchange.time() - theatre._exchange.contact
		for i: int in range(2):
			var actor: DuelActor = theatre._actors[i]
			for part: String in PARTS:
				if not actor.rig.has_bone(part):
					continue
				var on_picture: PackedVector2Array = PackedVector2Array()
				for q: Vector3 in actor.outline([part]):
					on_picture.append(theatre._camera.picture_position(q) * PICTURE)
					if q.y < shot.lowest[i]:
						shot.lowest[i] = q.y
						shot.lowest_part[i] = part
				shot.flat[i][part] = Geometry2D.convex_hull(on_picture)
			shot.shoulder[i] = actor.bone("uarm_l").y
			shot.stuck[i] = actor.transform * (actor.rig._xf[actor.rig._id["weapon"]] * (actor._pose.plant_on * actor.rig.size))
			shot.hole[i] = actor.transform * (actor._pose.plant_at * actor.rig.size)
			shot.weapon_tip[i] = actor.bone("weapon_tip")
			shot.blade[i] = theatre._camera.picture_position(actor.bone("weapon_tip").lerp(actor.bone("weapon_base"), 0.5)) * PICTURE
			shot.beyond[i] = theatre._camera._eye.distance_to(actor.bone("weapon_tip").lerp(actor.bone("weapon_base"), 0.5)) > theatre._camera._eye.distance_to(actor.bone("chest")) + 0.05 and actor.rig.weapon_side == "l"
			shot.bitten[i] = actor._clip != null and actor._clip.moments.has(&"bite") and actor.clip_time() >= actor._clip.time_of(&"bite") and actor.clip_time() <= actor._clip.time_of(&"lift")
			shot.grip[i] = actor.rig.grip_gap(actor._pose)
			shot.feet[i * 2] = actor.outline(["foot_l"])
			shot.feet[i * 2 + 1] = actor.outline(["foot_r"])
			_capes[i].measure(shot, i)
		for number: Dictionary in theatre._shown:
			var box: Control = number["box"]
			var drawn: Vector2 = box.size * box.scale
			shot.numbers.append(Rect2(box.position + box.pivot_offset - drawn * 0.5, drawn))
			shot.left_over = shot.left_over or theatre._real_clock - float(number["since"]) > FRAME * 1.5
		for held: DuelArrow in theatre._held:
			if held != null and held.visible:
				shot.arrow_low = minf(shot.arrow_low, minf(held.point().y, held.transform.origin.y))
		var plan: DuelExchange = theatre._exchange
		if plan != null and plan.shot:
			_look_at_arrow(shot, plan)
		return shot

	func _look_at_arrow(shot: _Shot, plan: DuelExchange) -> void:
		var archer: DuelActor = plan.attacker
		var who: int = theatre._actors.find(archer)
		if not plan.wide:
			shot.watched[who] = plan.time() <= plan.release
			shot.watched[1 - who] = plan.time() >= plan.contact - DuelExchange.FIRST_LOOK
		elif theatre._real_clock < theatre._wide_from + DuelTheatre.WIDENING:
			shot.watched[who] = false
		if archer._pose.two_hand > 0.99:
			shot.drawn = archer._pose.draw
			shot.off_string = archer.bone("hand_r").distance_to(archer.bone("weapon_string"))
			shot.nocked = archer.arrow_at(archer._pose)
		var takes: float = plan.attack.time_of(&"take") if plan.attack.moments.has(&"take") else 0.0
		if plan.time() > takes + FRAME and plan.time() < plan.release - 0.001:
			var ready: DuelArrow = theatre._held[who]
			shot.empty_handed = ready == null or not ready.visible or absf(ready.scale.x) < 0.99 or ready.transform.origin.distance_to(archer.bone("hand_r")) > 0.12
		var arrow: DuelArrow = theatre._flying
		shot.in_the_air = arrow != null
		if arrow == null and shot.since >= -0.001 and shot.since < 0.02 and not theatre._spent.is_empty():
			arrow = theatre._spent.back()
		if arrow == null:
			return
		shot.flies = arrow.transform
		for q: Vector3 in [arrow.transform.origin, arrow.point()]:
			shot.arrow.append(theatre._camera.picture_position(q) * PICTURE)
		for part: String in ["head", "chest", "hips"]:
			shot.to_body = minf(shot.to_body, _gap(plan.target, part, arrow.point()))
			for i: int in range(11):
				shot.passes = minf(shot.passes, _gap(plan.target, part, arrow.transform.origin.lerp(arrow.point(), float(i) / 10.0)))
		if plan.target.rig.has_shield:
			shot.to_guard = _gap(plan.target, "shield", arrow.point())
		else:
			var fist: Vector3 = plan.target.bone("hand_" + plan.target.rig.weapon_side)
			shot.to_guard = Geometry3D.get_closest_point_to_segment(arrow.point(), fist, plan.target.bone("weapon_tip")).distance_to(arrow.point()) - 0.05

	static func _gap(who: DuelActor, part: String, at: Vector3) -> float:
		return who.rig.distance_to(part, who.transform.affine_inverse() * at)


var _played: Array[_Play] = []
var _cast: Array[Array] = []


## The duels whose fighters have models.
func _duels() -> Array[Array]:
	if _cast.is_empty():
		for duel: Array in DUELS:
			if DuelRig.has_model(_Play.model_of(duel[0])) and DuelRig.has_model(_Play.model_of(duel[1])):
				_cast.append(duel)
	return _cast


func _plays() -> Array[_Play]:
	if _played.is_empty():
		for duel: Array in _duels():
			var play: _Play = _Play.new()
			play.run(duel)
			_played.append(play)
	return _played


static func _overlap(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	return not Geometry2D.intersect_polygons(a, b).is_empty()


## Whether a weapon covers any part of a fighter in the picture, or comes closer than `margin` pixels.
static func _touches(weapon: PackedVector2Array, body: Dictionary, parts: Array[String], margin: float = 0.0) -> bool:
	var blade: PackedVector2Array = weapon
	if margin > 0.0:
		var wide: Array[PackedVector2Array] = Geometry2D.offset_polygon(weapon, margin)
		blade = wide[0] if not wide.is_empty() else weapon
	for part: String in parts:
		if body.has(part) and _overlap(blade, body[part]):
			return true
	return false


func run_tests(t: TestContext) -> void:
	t.run_case("duel_blades_and_bows_clear_the_body", func() -> void: _test_weapon_arc(t))
	t.run_case("duel_archers_keep_the_nock_in_hand", func() -> void: _test_draw(t))
	t.run_case("duel_pikes_ease_out_of_guard", func() -> void: _test_brace(t))
	t.run_case("duel_fallen_mesh_clears_the_floor", func() -> void: _test_floor(t))
	t.run_case("duel_weapon_returns_clear", func() -> void: _test_withdrawal(t))
	t.run_case("duel_salute_clears_the_face", func() -> void: _test_salute(t))
	t.run_case("duel_bow_returns_outside_knee", func() -> void: _test_bow_reset(t))
	t.run_case("duel_whole_shafts_clear_the_body", func() -> void: _test_whole_shaft(t))
	t.run_case("duel_rigs_are_complete", func() -> void: _test_rigs(t))
	t.run_case("duel_blows_reach_the_target", func() -> void: _test_reach(t))
	t.run_case("duel_planted_feet_do_not_slide", func() -> void: _test_feet(t))
	t.run_case("duel_needs_a_display_and_models", func() -> void: _test_fallback(t))
	t.run_case("duel_weapons_stay_in_the_picture", func() -> void: _test_framing(t))
	t.run_case("duel_first_touch_is_the_blow", func() -> void: _test_first_touch(t))
	t.run_case("duel_arrows_fly_from_the_string_to_the_target", func() -> void: _test_shots(t))
	t.run_case("duel_legs_do_not_wring", func() -> void: _test_legs(t))
	t.run_case("duel_arrows_vanish_into_what_holds_them", func() -> void: _test_spent_arrows(t))
	t.run_case("duel_miss_shows_daylight", func() -> void: _test_daylight(t))
	t.run_case("duel_nothing_goes_under_the_ground", func() -> void: _test_ground(t))
	t.run_case("duel_axe_stops_in_the_ground_and_leaves_from_there", func() -> void: _test_bite(t))
	t.run_case("duel_fallen_do_not_get_up", func() -> void: _test_fall(t))
	t.run_case("duel_numbers_keep_clear", func() -> void: _test_numbers(t))
	t.run_case("duel_numbers_are_worked_out_before_the_blow", func() -> void: _test_ready_numbers(t))
	t.run_case("duel_shafts_stay_out_of_their_owner", func() -> void: _test_own_shaft(t))
	t.run_case("duel_setup_stays_hidden", func() -> void: _test_curtain(t))
	t.run_case("duel_capes_hang_and_stay_out_of_the_body", func() -> void: _test_capes(t))
	t.run_case("duel_blocks_stop_clear_of_the_fist", func() -> void: _test_block_spot(t))
	t.run_case("duel_blocks_land_on_the_shield", func() -> void: _test_shields(t))
	t.run_case("duel_numbers_stay_inside_and_end_with_a_cut", func() -> void: _test_number_edges(t))
	t.run_case("duel_feet_on_the_ground_hold_their_place", func() -> void: _test_soles(t))
	t.run_case("duel_the_way_back_is_a_leap", func() -> void: _test_way_back(t))
	t.run_case("duel_faces", func() -> void: _test_faces(t))
	t.run_case("duel_styles_suit_the_weapon", func() -> void: _test_styles(t))
	t.run_case("duel_every_style_meets_every_other", func() -> void: _test_pairings(t))
	t.run_case("duel_no_weapon_goes_through_its_owner", func() -> void: _test_own_weapon(t))
	t.run_case("duel_a_stopped_blade_is_not_in_the_body", func() -> void: _test_stopped_blade(t))
	t.run_case("duel_a_lance_does_not_run_through_the_body", func() -> void: _test_lance_depth(t))
	t.run_case("duel_models_carry_the_key_of_a_unit", func() -> void: _test_model_keys(t))


## How deep the line of this fighter's weapon is in `body`, and how much of it, in the last solved pose.
static func _weapon_in(who: DuelActor, body: DuelActor, from_fist: float) -> Vector2:
	var back: Transform3D = body.transform.affine_inverse()
	var fist: Vector3 = who.bone("hand_" + who.rig.weapon_side)
	var tip: Vector3 = who.bone("weapon_tip")
	var start: Vector3 = fist + (tip - fist).normalized() * from_fist
	var deep: float = 0.0
	var inside: int = 0
	for i: int in range(25):
		var gap: float = INF
		for part: String in ["head", "chest", "hips"]:
			gap = minf(gap, body.rig.distance_to(part, back * start.lerp(tip, i / 24.0)))
		deep = maxf(deep, -gap)
		inside += 1 if gap < -0.02 else 0
	return Vector2(deep, start.distance_to(tip) * inside / 24.0)


func _test_own_weapon(t: TestContext) -> void:
	for name: String in ["rowan:sword", "cedric:sword", "corvin:sword", "samira:sword", "leona:sword", "eira:pike", "sigrun:pike",
			"knight_boss:pike", "glacier_castellan:pike", "highland_scaleblade:spear", "oswin:greataxe", "orc_warlord:greataxe", "archer_1:bow"]:
		var key: String = name.get_slice(":", 0)
		if not DuelRig.has_model(key):
			continue
		var who: DuelActor = _actor(key, name.get_slice(":", 1), true)
		who.advance(0.0)
		var clips: Dictionary = {"block": DuelClips.block(who.rig.has_shield, who.style), "duck": DuelClips.duck(who.style)}
		if not DuelStyles.is_far(who.style):
			clips["blow"] = DuelClips.attack(who.style, false, 0.6)
			clips["second blow"] = DuelClips.attack(who.style, false, 0.6, 0.0, true)
			clips["critical"] = DuelClips.attack(who.style, true, 0.6)
		for what: String in clips:
			var worst: float = 0.0
			for i: int in range(int(clips[what].length * 60.0)):
				who.solve_clip(clips[what], i / 60.0)
				worst = maxf(worst, _weapon_in(who, who, 0.14).x)
			t.assert_true(worst < 0.06, "%s: %s does not lead through the own body (%.3f m)" % [name, what, worst])
		who.free()


## The depth of the planned blow in the moment of the contact, both ways round.
func _planned(a: String, b: String, outcome: String, crit: bool, second: bool) -> Vector2:
	var one: DuelActor = _actor(a.get_slice(":", 0), a.get_slice(":", 1), true)
	var two: DuelActor = _actor(b.get_slice(":", 0), b.get_slice(":", 1), false)
	one.advance(0.0)
	two.advance(0.0)
	one.other_way = second
	var plan: DuelExchange = DuelExchange.new(one, two, outcome, crit, false)
	plan.solve(plan.contact)
	var found: Vector2 = _weapon_in(one, two, 0.0)
	one.free()
	two.free()
	return found


func _test_stopped_blade(t: TestContext) -> void:
	for pair: Array in [["rowan:sword", "orc_warlord:greataxe"], ["samira:sword", "orc_warlord:greataxe"], ["cedric:sword", "armory_reaver:axe"],
			["rhaska:halberd", "brug_chieftain:axe"], ["aldric_sword:rider_sword", "brug_chieftain:axe"], ["cavalier_1_sword:rider_sword", "corvin:sword"]]:
		if not DuelRig.has_model(pair[0].get_slice(":", 0)) or not DuelRig.has_model(pair[1].get_slice(":", 0)):
			continue
		for crit: bool in [false, true]:
			var found: Vector2 = _planned(pair[0], pair[1], "block", crit, false)
			t.assert_true(found.x < 0.045, "%s stopped by %s%s: the blade is not in the body (%.3f m)" % [pair[0], pair[1], ", critical" if crit else "", found.x])


func _test_lance_depth(t: TestContext) -> void:
	for pair: Array in [["glacier_castellan:pike", "eira:pike"], ["glacier_castellan:pike", "rowan:sword"], ["knight_boss:pike", "eira:pike"], ["eira:pike", "brigand_1:axe"]]:
		if not DuelRig.has_model(pair[0].get_slice(":", 0)) or not DuelRig.has_model(pair[1].get_slice(":", 0)):
			continue
		var one: DuelActor = _actor(pair[0].get_slice(":", 0), pair[0].get_slice(":", 1), true)
		var two: DuelActor = _actor(pair[1].get_slice(":", 0), pair[1].get_slice(":", 1), false)
		one.advance(0.0)
		two.advance(0.0)
		var plan: DuelExchange = DuelExchange.new(one, two, "hit", true, false)
		plan.solve(plan.contact)
		var past: float = (one.bone("weapon_tip") - two.bone("chest")).dot(one.facing())
		t.assert_true(past < 0.18, "%s sweeps at %s: the point does not stick out behind the body (%.2f m past the chest)" % [pair[0], pair[1], past])
		one.free()
		two.free()


## A model under any other name, such as that of a portrait, would never be shown.
func _test_model_keys(t: TestContext) -> void:
	var registry: DataRegistry = DataRegistry.new()
	registry.load_all()
	for file_key: String in _keys():
		# A rider with a sword is the same unit with another weapon.
		var key: String = file_key.trim_suffix(DuelMount.WITH_SWORD)
		var known: bool = registry.get_character_def(key) != null or registry.get_class_def(key) != null
		known = known or ResourceLoader.exists("res://assets/models/units/mini_%s.glb" % key)
		t.assert_true(known, "duel_%s.glb belongs to a character, a class or a figure of the board" % key)


func _keys() -> Array[String]:
	var keys: Array[String] = []
	for file: String in ResourceLoader.list_directory(DuelRig.MODEL_DIR):
		if not file.begins_with("duel_"):
			continue
		if file.ends_with(".glb"):
			keys.append(file.get_basename().trim_prefix("duel_"))
	return keys


func _actor(key: String, style: String, left: bool) -> DuelActor:
	var a: DuelActor = DuelActor.new()
	a.setup(key, "player" if left else "enemy", style, left, DuelMount.home(key, DuelTheatre.HOME))
	return a


func _test_rigs(t: TestContext) -> void:
	t.assert_true(_keys().size() > 0, "There are duel models")
	for key: String in _keys():
		var rig: DuelRig = DuelRig.new()
		t.assert_true(rig.setup(key, "player"), "%s loads" % key)
		for bone: String in ["hips", "chest", "head", "foot_l", "foot_r", "hand_l", "hand_r", "weapon", "weapon_tip", "weapon_base"]:
			t.assert_true(rig.has_bone(bone), "%s has %s" % [key, bone])
		rig.free()


func _test_reach(t: TestContext) -> void:
	for pair: Array in [["rowan", "brigand_1"], ["brigand_1", "rowan"], ["cedric", "brigand_1"], ["brigand_1", "cedric"], ["thrain", "brigand_1"], ["brigand_1", "thrain"], ["rowan", "orc_warlord"], ["orc_warlord", "rowan"], ["rowan", "trial_reaver"], ["trial_reaver", "rowan"], ["rowan", "armory_reaver"], ["armory_reaver", "rowan"], ["rowan", "brug_chieftain"], ["brug_chieftain", "rowan"], ["bram", "brigand_1"], ["brigand_1", "bram"], ["rowan", "crag"], ["crag", "rowan"], ["rowan", "dune_duelist:sword"], ["dune_duelist:sword", "rowan"], ["trial_sentinel:sword", "brigand_1"], ["brigand_1", "trial_sentinel:sword"]]:
		var left: bool = _Play.model_of(pair[0]) in ["rowan", "cedric", "thrain", "bram", "trial_sentinel"]
		for crit: bool in [true, false]:
			var a: DuelActor = _actor(_Play.model_of(pair[0]), _Play.style_of(pair[0]), left)
			var b: DuelActor = _actor(_Play.model_of(pair[1]), _Play.style_of(pair[1]), not left)
			var clip: DuelClip = a.fitted_attack(crit, Vector3(b.position.x - a.facing().x * b.rig.body_radius * 0.55, b.bone("chest").y + 0.1, 0.0))
			a.play(clip)
			a.advance(clip.time_of(&"contact"))
			var tip: Vector3 = a.bone("weapon_tip")
			var gap: float = absf(tip.x - b.position.x)
			t.assert_true(gap < 0.45, "%s against %s crit=%s: blade is at the target (%.2f m away)" % [pair[0], pair[1], crit, gap])
			t.assert_true(tip.y > 0.35 and tip.y < 1.3, "%s against %s crit=%s: blade is at body height (%.2f)" % [pair[0], pair[1], crit, tip.y])
			a.free()
			b.free()


func _test_feet(t: TestContext) -> void:
	for style: String in DuelStyles.TABLE:
		var clips: Dictionary = {
			"attack": DuelClips.attack(style, false, 0.6), "critical": DuelClips.attack(style, true, 0.6), "flinch": DuelClips.flinch(style),
			"heavy_hit": DuelClips.heavy_hit(style), "block": DuelClips.block(not DuelStyles.two_hands(style), style), "dodge": DuelClips.dodge(0.1, style),
		}
		for name: String in clips:
			var clip: DuelClip = clips[name]
			var guard: DuelPose = DuelPose.new()
			DuelClips.guard(style, 0.0, guard)
			var before: DuelPose = guard.duplicate_pose()
			var now: DuelPose = DuelPose.new()
			var worst: float = 0.0
			for i: int in range(1, int(clip.length / STEP) + 1):
				clip.sample(float(i) * STEP, guard, guard, now)
				for foot: StringName in [&"foot_l", &"foot_r"]:
					var p: Vector3 = now.get(foot)
					var q: Vector3 = before.get(foot)
					if p.y < 0.001 and q.y < 0.001:
						worst = maxf(worst, Vector2(p.x - q.x, p.z - q.z).length())
				before.copy_from(now)
			t.assert_true(worst < 0.004, "%s %s: a foot on the ground moved %.4f m in one step" % [style, name, worst])


func _test_fallback(t: TestContext) -> void:
	t.assert_true(not DuelRig.has_model("nobody_has_this_name"), "Unknown models are reported as missing")
	var theatre: DuelTheatre = DuelTheatre.new()
	var none: Array[Dictionary] = []
	t.assert_true(not theatre.prepare(none, DuelCasting.PLAIN_MOOD, 1.0), "Without a display the 3D duel declines")
	theatre.free()


func _test_framing(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var least: float = INF
		var over_cards: float = INF
		var shown: int = 0
		var giant: bool = maxf(FigureSizes.duel(String(_duels()[d][0]).get_slice(":", 0)), FigureSizes.duel(String(_duels()[d][1]).get_slice(":", 0))) > 1.0
		for shot: _Shot in _plays()[d].shots:
			if shot.beat < 0:
				continue
			shown += 1
			for i: int in range(2):
				if not shot.watched[i]:
					continue
				for part: String in shot.flat[i]:
					for q: Vector2 in shot.flat[i][part]:
						# What a giant swings over his head may leave the picture at the top for a moment, see DuelTheatre.BRIM.
						least = minf(least, minf(q.y + (0.12 * PICTURE.y if giant and part == "weapon" else 0.0), minf(q.x, PICTURE.x - q.x) * PICTURE.y / PICTURE.x) / PICTURE.y)
						over_cards = minf(over_cards, CARDS_TOP - q.y)
		t.assert_true(shown > 60, "Duel %d was played (%d frames)" % [d, shown])
		t.assert_true(least > 0.045, "Duel %d: everything stays inside the picture, the closest to its edge by %.1f %%" % [d, least * 100.0])
		t.assert_true(over_cards > 24.0, "Duel %d: everything stays above the unit cards by %.0f px" % [d, over_cards])


func _test_first_touch(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var blows: Array = _duels()[d][2]
		for b: int in range(blows.size()):
			var from: int = 0 if blows[b][0] else 1
			var what: String = blows[b][1]
			if DuelStyles.is_far(_plays()[d].styles[from]):
				continue
			# Two long shafts cross in the picture as soon as both stand on guard.
			var parts: Array[String] = _Play.BODY if DuelStyles.is_pole(_plays()[d].styles[1 - from]) and what != "block" else _Play.PARTS
			var early: float = 0.0
			var met: bool = false
			var shown: int = 0
			for shot: _Shot in _plays()[d].shots:
				if shot.beat != b:
					continue
				shown += 1
				# Still on guard in the first moments: a long lance may stand before the other weapon in the picture.
				var on_guard: bool = shown <= 3 and DuelStyles.is_pole(_plays()[d].styles[from])
				var touch: bool = _touches(shot.flat[from]["weapon"], shot.flat[1 - from], _Play.BODY if on_guard else parts)
				if touch and shot.since < -0.05:
					early = minf(early, shot.since)
				met = met or touch and absf(shot.since) < 0.02
			t.assert_true(early == 0.0, "Duel %d blow %d: the weapon does not cross the target before it lands (%.2f s early)" % [d, b, -early])
			t.assert_eq(met, what != "miss", "Duel %d blow %d (%s): the weapon meets the target only if it does not miss" % [d, b, what])


## How far a thigh is turned about its own length against the hips, in degrees.
static func _wring(rig: DuelRig, side: String) -> float:
	var thigh: int = rig._id["thigh_" + side]
	var by: Basis = rig._xf[rig._id["hips"]].basis.orthonormalized().inverse() * rig._xf[thigh].basis.orthonormalized()
	var along: Vector3 = (rig._rest[rig._id["shin_" + side]].origin - rig._rest[thigh].origin).normalized()
	var left: Quaternion = (Basis(Quaternion(along, (by * along).normalized())).inverse() * by).get_rotation_quaternion()
	return rad_to_deg(wrapf(2.0 * atan2(Vector3(left.x, left.y, left.z).dot(along), left.w), -PI, PI))


## Skirts and trousers hang on the thighs: in every style and movement, a spin as well, those stay with the hips.
func _test_legs(t: TestContext) -> void:
	for style: String in DuelStyles.TABLE:
		var who: String = {DuelStyles.RIDER: "aldric", DuelStyles.RIDER_SWORD: "aldric_sword", DuelStyles.GREATAXE: "brigand_1", DuelStyles.AXE: "brigand", DuelStyles.LANTERN: "draven", DuelStyles.CROSSBOW: "dolgrim", DuelStyles.BOW: "lyra", DuelStyles.SHORTBOW: "talia", DuelStyles.SWORD: "rowan"}.get(style, "knight_boss")
		if not DuelRig.has_model(who):
			continue
		var actor: DuelActor = _actor(who, style, true)
		var clips: Dictionary[String, DuelClip] = {
			"attack": DuelClips.attack(actor.style, false, 0.4), "other attack": DuelClips.attack(actor.style, false, 0.4, 0.0, true),
			"critical": DuelClips.attack(actor.style, true, 0.4), "rebound": DuelClips.rebound(actor.style, 0.4),
			"flinch": DuelClips.flinch(actor.style), "heavy hit": DuelClips.heavy_hit(actor.style),
			"block": DuelClips.block(actor.rig.has_shield, actor.style), "dodge": DuelClips.dodge(0.4, actor.style),
			"duck": DuelClips.duck(actor.style), "death": DuelClips.death(true, actor.style), "victory": DuelClips.victory(actor.style),
		}
		for what: String in clips:
			var most: float = 0.0
			var jump: float = 0.0
			for side: String in ["l", "r"]:
				var before: float = INF
				for k: int in range(int(minf(clips[what].length, 2.0) / FRAME) + 1):
					actor.solve_clip(clips[what], float(k) * FRAME)
					var now: float = _wring(actor.rig, side)
					most = maxf(most, absf(now))
					if before != INF:
						jump = maxf(jump, absf(now - before))
					before = now
			t.assert_true(most < 60.0, "%s, %s: the thighs stay with the hips (%.0f degrees)" % [style, what, most])
			t.assert_true(jump < 25.0, "%s, %s: no leg flips over (%.0f degrees in a frame)" % [style, what, jump])
		actor.free()


func _test_spent_arrows(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var least: float = INF
		for shot: _Shot in _plays()[d].shots:
			least = minf(least, shot.arrow_low)
		t.assert_true(least > 0.0, "Duel %d: no arrow in a hand goes into the ground (%.3f m)" % [d, least])
	var host: DuelActor = _actor("rowan", DuelStyles.SWORD, true)
	for stuck: bool in [true, false]:
		var arrow: DuelArrow = DuelArrow.of("lyra")
		arrow.transform = Transform3D(Basis(DuelPose.aim(Vector3(1.0, 0.1, 0.0).normalized(), Vector3.UP)), host.bone("chest") - Vector3(0.45, 0.0, 0.0))
		if stuck:
			arrow.stick(host, "chest", 0.3)
		else:
			arrow.let_loose(Vector3(-1.6, 1.3, 0.7), Vector3(0.0, 2.0, 17.0), 1.5)
		var tip: Vector3 = Vector3.INF
		var moved: float = 0.0
		var turned: float = 0.0
		var way: Vector3 = arrow.transform.basis.y.normalized()
		var low: float = INF
		while not arrow.advance(FRAME):
			if arrow._left < DuelArrow.VANISH:
				moved = maxf(moved, arrow.point().distance_to(tip) if tip != Vector3.INF else 0.0)
				tip = arrow.point()
			turned = maxf(turned, rad_to_deg(way.angle_to(arrow.transform.basis.y)))
			way = arrow.transform.basis.y.normalized()
			low = minf(low, minf(arrow.point().y, arrow.transform.origin.y))
		t.assert_true(moved < 0.003, "The point stays where it is while the arrow vanishes (%.3f m)" % moved)
		t.assert_true(turned < 25.0, "An arrow that falls does not snap to the ground (%.0f degrees in a frame)" % turned)
		t.assert_true(low > -0.03, "and does not sink into it (%.3f m)" % low)
		if not stuck:
			t.assert_true(absf(way.x) > 0.9, "It lies with its long side to the camera")
		arrow.free()
	# From any height, at any speed.
	for high: float in [0.6, 0.9, 1.3, 2.0, 3.0]:
		var falling: DuelArrow = DuelArrow.of("lyra")
		falling.transform = Transform3D(Basis(DuelPose.aim(Vector3(1.0, 0.1, 0.0).normalized(), Vector3.UP)), Vector3(0.0, high, 0.0))
		falling.let_loose(Vector3(-1.6, 1.3, 0.7), Vector3(0.0, 2.0, 17.0), 2.0)
		var deepest: float = INF
		while not falling.advance(FRAME):
			deepest = minf(deepest, minf(falling.point().y, falling.transform.origin.y))
		t.assert_true(deepest > 0.0, "An arrow that falls from %.1f m stops at the ground (%.3f m)" % [high, deepest])
		falling.free()
	host.free()


## The bow is really drawn, the arrow leaves the way it lay on the string, is in the picture all the way, and arrives on
## the body or on what is held against it, or goes past.
func _test_shots(t: TestContext) -> void:
	check_shots(t, _duels(), _plays())


static func check_shots(t: TestContext, duels: Array, plays: Array) -> void:
	for d: int in range(duels.size()):
		var blows: Array = duels[d][2]
		for b: int in range(blows.size()):
			var from: int = 0 if blows[b][0] else 1
			if not DuelStyles.is_far(plays[d].styles[from]):
				continue
			var name: String = "Duel %d shot %d (%s)" % [d, b, blows[b][1]]
			var drawn: float = 0.0
			var off_string: float = 0.0
			var frames: int = 0
			var bare: int = 0
			var edge: float = INF
			var early: float = INF
			var body: float = INF
			var held: float = INF
			var passes: float = INF
			var last: Transform3D = Transform3D.IDENTITY
			var turned: float = -1.0
			var beside: float = 0.0
			for shot: _Shot in plays[d].shots:
				if shot.beat != b:
					continue
				off_string = maxf(off_string, shot.off_string)
				bare += 1 if shot.empty_handed else 0
				if shot.drawn > 0.0:
					drawn = maxf(drawn, shot.drawn)
					last = shot.nocked
				if shot.arrow.is_empty():
					continue
				if turned < 0.0:
					var way: Vector3 = shot.flies.basis.y
					var moved: Vector3 = shot.flies.origin - last.origin
					turned = rad_to_deg(way.angle_to(last.basis.y))
					beside = (moved - way * moved.dot(way)).length()
				passes = minf(passes, shot.passes)
				if shot.in_the_air:
					frames += 1
					early = minf(early, minf(shot.to_body, shot.to_guard) if shot.since < -0.03 else INF)
					for q: Vector2 in shot.arrow:
						edge = minf(edge, minf(minf(q.x, PICTURE.x - q.x), q.y))
				else:
					body = minf(body, shot.to_body)
					held = minf(held, shot.to_guard)
			t.assert_true(drawn > 0.27, "%s: the bow is drawn (%.2f m)" % [name, drawn])
			t.assert_true(off_string < 0.012, "%s: the hand stays on the string (%.3f m off)" % [name, off_string])
			t.assert_eq(bare, 0, "%s: the arrow is in the hand from the take to the release" % name)
			t.assert_true(turned >= 0.0 and turned < 5.0 and beside < 0.03, "%s: the arrow leaves the way it lay on the bow (%.1f degrees, %.3f m beside)" % [name, turned, beside])
			t.assert_true(frames >= (6 if duels[d].size() > 3 and int(duels[d][3]) > 1 else 2), "%s: the flight can be seen (%d frames)" % [name, frames])
			t.assert_true(edge > 0.0, "%s: the arrow is in the picture all the way (%.0f px)" % [name, edge])
			t.assert_true(early > 0.0, "%s: nothing is in the way before it arrives (%.3f m)" % [name, early])
			match blows[b][1]:
				"hit":
					t.assert_true(body < 0.0, "%s: the point is in the body (%.3f m off)" % [name, body])
				"block":
					t.assert_true(held < 0.03 and body > 0.0, "%s: the arrow is stopped by the guard (%.3f m off, body %.3f m)" % [name, held, body])
				_:
					t.assert_true(passes > 0.02, "%s: the arrow goes past (%.3f m)" % [name, passes])


func _test_daylight(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var blows: Array = _duels()[d][2]
		for b: int in range(blows.size()):
			if blows[b][1] != "miss":
				continue
			var from: int = 0 if blows[b][0] else 1
			if DuelStyles.is_far(_plays()[d].styles[from]):
				continue
			var parts: Array[String] = _Play.BODY if DuelStyles.is_pole(_plays()[d].styles[1 - from]) else _Play.PARTS
			var dark: int = 0
			for shot: _Shot in _plays()[d].shots:
				if shot.beat != b or shot.since > 0.3:
					continue
				var blade: PackedVector2Array = shot.flat[from]["weapon"]
				if _touches(blade, shot.flat[1 - from], parts, 24.0):
					dark += 1
			t.assert_eq(dark, 0, "Duel %d blow %d: light shows between the blade and the one who dodges" % [d, b])


func _test_ground(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var low: float = 0.0
		var part: String = ""
		for shot: _Shot in _plays()[d].shots:
			for i: int in range(2):
				if shot.lowest[i] < low:
					low = shot.lowest[i]
					part = shot.lowest_part[i]
		t.assert_true(low > -0.004, "Duel %d: no body part and no weapon is under the ground (%s, %.3f m)" % [d, part, low])


func _test_bite(t: TestContext) -> void:
	var bites: int = 0
	for d: int in range(_duels().size()):
		for i: int in range(2):
			var before: bool = false
			var moved: float = 0.0
			var grip: float = 0.0
			for shot: _Shot in _plays()[d].shots:
				if shot.bitten[i]:
					bites += 0 if before else 1
					moved = maxf(moved, shot.stuck[i].distance_to(shot.hole[i]))
					grip = maxf(grip, shot.grip[i])
				before = shot.bitten[i]
			t.assert_true(moved < 0.02, "Duel %d: a blade in the ground stays where it went in (moved %.3f m)" % [d, moved])
			t.assert_true(grip < 0.03, "Duel %d: the hand stays on the shaft (%.3f m off)" % [d, grip])
	t.assert_true(bites >= 5, "Axes that swing through end in the ground (%d)" % bites)


## Area a weapon covers of its own fighter's head and chest in the picture, as a share of those.
static func _covered(shot: _Shot, who: int) -> float:
	var over: float = 0.0
	var all: float = 0.0
	for part: String in ["head", "chest"]:
		for piece: PackedVector2Array in Geometry2D.intersect_polygons(shot.flat[who]["weapon"], shot.flat[who][part]):
			over += _area(piece)
		all += _area(shot.flat[who][part])
	return over / maxf(all, 1.0)


static func _area(shape: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i: int in range(shape.size()):
		sum += shape[i].cross(shape[(i + 1) % shape.size()])
	return absf(sum) * 0.5


func _test_fall(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var last: Array = (_duels()[d][2] as Array).back()
		if not last[3]:
			continue
		var who: int = 1 if last[0] else 0
		var lowest: float = INF
		var rise: float = 0.0
		var blade_over: int = 0
		var least: float = INF
		var back: float = 0.0
		var down_at: int = -1
		var still_at: int = 0
		var shots: Array[_Shot] = _plays()[d].shots
		var end: _Shot = shots.back()
		for n: int in range(shots.size()):
			var shot: _Shot = shots[n]
			if not shot.falling:
				continue
			# A killing blow lifts them first; from the top on it only goes down.
			if shot.since > 0.14:
				rise = maxf(rise, shot.shoulder[who] - lowest)
				lowest = minf(lowest, shot.shoulder[who])
			if shot.since > 0.10:
				# The shaft may lie in front of the near side all along, but the weapon only ever moves away. Behind the
				# body it hides nothing.
				var covered: float = least if shot.beyond[who] and least < INF else _covered(shot, who)
				least = minf(least, covered)
				back = maxf(back, covered - least)
				for part: String in ["head", "chest", "hips"]:
					# Thrown through the air they may turn past it for a moment.
					if shot.since > 0.16 and not shot.beyond[who] and Geometry2D.is_point_in_polygon(shot.blade[who], shot.flat[who][part]):
						blade_over += 1
			if down_at < 0 and shot.shoulder[who] < end.shoulder[who] + 0.03:
				down_at = n
			if shot.weapon_tip[who].distance_to(end.weapon_tip[who]) > 0.02:
				still_at = n + 1
		t.assert_true(rise < 0.05, "Duel %d: the struck one never comes up again (%.3f m)" % [d, rise])
		t.assert_eq(blade_over, 0, "Duel %d: the blade is never in front of the fallen body" % d)
		t.assert_true(back < 0.10, "Duel %d: the weapon does not come back across the body (%.0f %% more covered)" % [d, back * 100.0])
		t.assert_true(end.shoulder[who] < 0.40, "Duel %d: the body ends on the ground (shoulder at %.2f m)" % [d, end.shoulder[who]])
		# A book may lie there a moment before a tall fighter does.
		t.assert_true(still_at - down_at >= -4 and still_at - down_at <= 12, "Duel %d: the weapon settles together with the shoulders (%d frames)" % [d, still_at - down_at])


func _test_numbers(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var seen: int = 0
		var covered: int = 0
		for shot: _Shot in _plays()[d].shots:
			for label: Rect2 in shot.numbers:
				var box: Rect2 = DuelTheatre.ink(label, PICTURE.y)
				seen += 1
				var frame: PackedVector2Array = PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
				for i: int in range(2):
					if _overlap(frame, shot.flat[i]["weapon"]) or _overlap(frame, shot.flat[i]["head"]):
						covered += 1
		t.assert_true(seen > 30, "Duel %d shows its numbers" % d)
		t.assert_true(covered <= seen / 20, "Duel %d: numbers hang clear of weapons and heads (%d of %d frames)" % [d, covered, seen])


## Looking for the place of a number needs many poses. All of them are known when the blow lands, or the picture would
## hang in that very moment.
func _test_ready_numbers(t: TestContext) -> void:
	for duel: Array in [["vargan:dragoon", "knight_boss:pike", [[true, "hit", true, false]]], ["rowan", "brigand_1", [[true, "hit", false, false]]], ["rowan", "brigand_1", [[true, "block", false, false]]], ["rowan", "brigand_1", [[true, "miss", false, false]]], ["rowan", "brigand_1", [[true, "hit", true, true]]], ["lyra:bow", "brigand_1", [[true, "hit", false, false]], 2]]:
		if not DuelRig.has_model(_Play.model_of(duel[0])) or not DuelRig.has_model(_Play.model_of(duel[1])):
			continue
		var play: _Play = _Play.new()
		play.start(duel)
		play._perform(duel[2])
		var known: int = 0
		while play.theatre._shown.is_empty() and play.shots.size() < 600:
			known = play.theatre._exchange._foreseen.size() if play.theatre._exchange != null else 0
			play.step()
		var late: int = play.theatre._exchange._foreseen.size() - known
		t.assert_true(known > 20, "%s against %s: the coming poses are worked out during the wind-up (%d)" % [duel[0], duel[1], known])
		t.assert_true(late <= 2, "%s against %s: hardly any is left for the moment of the blow (%d)" % [duel[0], duel[1], late])
		while not play._done and play.shots.size() < 1500:
			play.step()
		play.theatre.close()
		play.theatre.free()


## A long shaft goes past the chest of the one who swings it.
func _test_own_shaft(t: TestContext) -> void:
	for pair: Array in [["rhaska:halberd", "highland_scaleblade:sword"], ["rhaska:halberd", "boneguard:pike"], ["knight_boss:pike", "rowan"], ["vargan:dragoon", "rowan"]]:
		if not DuelRig.has_model(_Play.model_of(pair[0])) or not DuelRig.has_model(_Play.model_of(pair[1])):
			continue
		for other: bool in [false, true]:
			for what: String in ["hit", "block"]:
				var a: DuelActor = _actor(_Play.model_of(pair[0]), _Play.style_of(pair[0]), true)
				var b: DuelActor = _actor(_Play.model_of(pair[1]), _Play.style_of(pair[1]), false)
				a.other_way = other
				var plan: DuelExchange = DuelExchange.new(a, b, what, false, false)
				var deep: float = 0.0
				for f: int in range(int(plan.contact * 60.0)):
					plan.solve(float(f) / 60.0)
					var fist: Vector3 = a.rig.bone_position("hand_" + a.rig.weapon_side)
					var tip: Vector3 = a.rig.bone_position("weapon_tip")
					for k: int in range(25):
						for part: String in ["head", "chest", "hips"]:
							deep = maxf(deep, -a.rig.distance_to(part, (fist + (tip - fist).normalized() * 0.14).lerp(tip, float(k) / 24.0)))
				t.assert_true(deep < 0.04, "%s against %s, %s%s: the shaft stays out of the own body (%.3f m)" % [pair[0], pair[1], "second " if other else "", what, deep])
				a.free()
				b.free()


func _test_curtain(t: TestContext) -> void:
	var play: _Play = _Play.new()
	play.start(DUELS[0])
	play.theatre.intro()
	var hidden: int = 0
	t.assert_true(not play.theatre._furnished, "The set waits until the unit cards have found their place")
	while not play.theatre._picture.visible and hidden < 60:
		play.step()
		hidden += 1
	t.assert_true(hidden >= 3 and hidden < 60, "The first pictures of a new scene stay hidden (%d)" % hidden)
	t.assert_true(play.theatre._curtain.color.a > 0.9, "The curtain is still closed when the picture appears")
	for i: int in range(2):
		var actor: DuelActor = play.theatre._actors[i]
		var ring: Vector3 = play.theatre._stage._rings[i].position
		t.assert_true(ring.distance_to(actor.bone("hips") * Vector3(1, 0, 1)) < 0.25, "A fighter stands on its ring from the first picture on")
	t.assert_true(play.theatre._furnished and not play.theatre._stage._wide.is_empty(), "The set stands when the picture appears")
	play.theatre.close()
	play.theatre.free()
	var view: SubViewport = SubViewport.new()
	var board: BoardView = BoardView.new()
	view.add_child(board)
	t.assert_true(not DuelCasting.mood_of(view).has("biome"), "Without a map no land is named")
	board._weather_biome = "frost"
	t.assert_eq(DuelCasting.mood_of(view).get("biome", ""), "frost", "The land of the map goes to the duel")
	view.free()


func _test_capes(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		for i: int in range(2):
			if not _plays()[d].caped[i]:
				continue
			var worst: float = 0.0
			var part: String = ""
			var inside: int = 0
			var hem: float = -INF
			for shot: _Shot in _plays()[d].shots:
				# On the ground the body lies on its cape.
				if shot.falling:
					continue
				hem = maxf(hem, shot.hem_rise[i])
				inside += 1 if shot.cape_depth[i] > 0.02 else 0
				if shot.cape_depth[i] > worst:
					worst = shot.cape_depth[i]
					part = shot.cape_part[i]
			t.assert_true(worst < 0.07, "Duel %d: the cape never cuts deep into the body (%s, %.3f m)" % [d, part, worst])
			t.assert_true(inside <= 8, "Duel %d: the cape touches the body for a moment at most (%d frames)" % [d, inside])
			t.assert_true(hem < -0.12, "Duel %d: the hem never flies up to the shoulder blades (%.2f m)" % [d, hem])
	# Whatever the cape did, it hangs again soon after the body comes to rest.
	var rig: DuelRig = DuelRig.new()
	rig.setup("rowan", "player")
	var pose: DuelPose = DuelPose.new()
	DuelClips.guard(DuelClips.SWORD, 0.0, pose)
	rig.settle(pose)
	var stand: DuelPose = pose.duplicate_pose()
	var hangs: Vector3 = rig.bone_position("cape_l_5")
	for i: int in range(24):
		var on: float = 0.6 * smoothstep(0.0, 9.0, float(i))
		pose.hips.z = stand.hips.z + on
		pose.foot_l.z = stand.foot_l.z + on
		pose.foot_r.z = stand.foot_r.z + on
		rig.apply(pose, FRAME)
		if i == 8:
			t.assert_true(rig.bone_position("cape_l_5").z < hangs.z + 0.6 - 0.12, "The cape lags behind a quick step")
	for _i: int in range(9):
		rig.apply(pose, FRAME)
	t.assert_true(rig.bone_position("cape_l_5").distance_to(hangs + Vector3(0.0, 0.0, 0.6)) < 0.05, "The cape hangs again 0.4 s after the step (%.3f m off)" % rig.bone_position("cape_l_5").distance_to(hangs + Vector3(0.0, 0.0, 0.6)))
	rig.free()


func _test_block_spot(t: TestContext) -> void:
	for keys: Array in [["rowan", "brigand_1"], ["brigand_1", "brigand_1"]]:
		var a: DuelActor = _actor(keys[0], DuelClips.SWORD if keys[0] == "rowan" else DuelClips.AXE, true)
		var b: DuelActor = _actor(keys[1], DuelClips.AXE, false)
		var plan: DuelExchange = DuelExchange.new(a, b, "block", false, false)
		plan.solve(plan.contact)
		var fist: Vector3 = b.bone("hand_" + b.rig.weapon_side)
		var spots: PackedVector3Array = Geometry3D.get_closest_points_between_segments(a.bone("weapon_base"), a.bone("weapon_tip"), fist, fist + (b.bone("weapon_tip") - b.bone("weapon_base")).normalized() * b.rig.reach * 1.5)
		var above: float = (spots[1] - fist).dot((b.bone("weapon_tip") - b.bone("weapon_base")).normalized())
		t.assert_true(above > 0.15, "%s against %s: the blow is stopped clear of the fist (%.2f m above it)" % [keys[0], keys[1], above])
		t.assert_true(spots[0].distance_to(spots[1]) < 0.14, "%s against %s: weapon meets weapon (%.2f m apart)" % [keys[0], keys[1], spots[0].distance_to(spots[1])])
		a.free()
		b.free()


## On a shield the weapon really arrives: high or low, on the near side or the far one, on tall and on short fighters.
func _test_shields(t: TestContext) -> void:
	for pair: Array in [["orc_warlord", "rowan"], ["trial_reaver", "rowan"], ["armory_reaver", "rowan"], ["brug_chieftain", "rowan"], ["brigand_1", "rowan"], ["cedric", "rowan"], ["thrain", "rowan"], ["brigand_1", "thrain"], ["rowan", "thrain"], ["cedric", "thrain"], ["knight_boss:pike", "rowan"], ["rhaska:halberd", "thrain"], ["crag", "rowan"], ["dune_duelist:sword", "rowan"], ["bram", "dune_duelist:sword"], ["trial_sentinel:sword", "dune_duelist:sword"], ["crag", "trial_sentinel:sword"], ["dune_duelist:sword", "trial_sentinel:sword"]]:
		if not DuelRig.has_model(_Play.model_of(pair[0])):
			continue
		for left: bool in [true, false]:
			for crit: bool in [false, true]:
				var a: DuelActor = _actor(_Play.model_of(pair[0]), _Play.style_of(pair[0]), left)
				var b: DuelActor = _actor(_Play.model_of(pair[1]), _Play.style_of(pair[1]), not left)
				var plan: DuelExchange = DuelExchange.new(a, b, "block", crit, false)
				plan.solve(plan.contact)
				var gap: float = INF
				for q: Vector3 in a.outline(["weapon"]):
					gap = minf(gap, b.rig.distance_to("shield", b.transform.affine_inverse() * q))
				t.assert_true(absf(gap) < 0.07, "%s against the shield of %s, crit=%s: the weapon touches it (%.3f m off)" % [pair[0], pair[1], crit, gap])
				a.free()
				b.free()


func _test_number_edges(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		var least: float = INF
		var left_over: int = 0
		var under: int = 0
		var corner: Rect2 = Rect2(PICTURE.x * 0.905, 0.0, PICTURE.x * 0.095, PICTURE.y * 0.07)
		for shot: _Shot in _plays()[d].shots:
			for box: Rect2 in shot.numbers:
				under += 1 if corner.intersects(DuelTheatre.ink(box, PICTURE.y)) else 0
				least = minf(least, minf(minf(box.position.x, PICTURE.x - box.end.x) / PICTURE.x, minf(box.position.y, PICTURE.y - box.end.y) / PICTURE.y))
			left_over += 1 if shot.cut and shot.left_over else 0
		t.assert_true(least > 0.03, "Duel %d: numbers keep off the edge of the picture (%.1f %%)" % [d, least * 100.0])
		t.assert_eq(under, 0, "Duel %d: no number hangs under the key for skipping" % d)
		t.assert_eq(left_over, 0, "Duel %d: no number outlives a cut" % d)


func _test_soles(t: TestContext) -> void:
	for d: int in range(_duels().size()):
		for foot: int in range(4):
			var run: float = 0.0
			var worst: float = 0.0
			var before: PackedVector3Array = PackedVector3Array()
			for shot: _Shot in _plays()[d].shots:
				var now: PackedVector3Array = shot.feet[foot]
				var moved: float = INF
				for i: int in range(mini(before.size(), now.size())):
					# A boot may roll, but something of it that touches the ground has to stay where it is.
					if now[i].y < 0.012 and before[i].y < 0.012:
						moved = minf(moved, Vector2(now[i].x - before[i].x, now[i].z - before[i].z).length())
				# Less than a millimetre in a frame is the rounding of the sole.
				run = run + (moved if moved > 0.0008 else 0.0) if moved < INF else 0.0
				worst = maxf(worst, run)
				before = now
			t.assert_true(worst < 0.01, "Duel %d: foot %d does not slide on the ground (%.1f cm)" % [d, foot, worst * 100.0])
			# And one in the air has to be clearly off it before it travels.
			var skim: float = 0.0
			var skimmed: float = 0.0
			before = PackedVector3Array()
			for shot: _Shot in _plays()[d].shots:
				var now: PackedVector3Array = shot.feet[foot]
				var moved: float = INF
				for i: int in range(mini(before.size(), now.size())):
					moved = minf(moved, Vector2(now[i].x - before[i].x, now[i].z - before[i].z).length())
				var low: bool = _lowest(now) < 0.02 and _lowest(before) < 0.02
				skim = skim + (moved if moved > 0.0008 else 0.0) if low and moved < INF else 0.0
				skimmed = maxf(skimmed, skim)
				before = now
			t.assert_true(skimmed < 0.045, "Duel %d: foot %d does not skim the ground (%.1f cm)" % [d, foot, skimmed * 100.0])


## A pole critical steps back one boot at a time. Other attacks return in a leap.
func _test_way_back(t: TestContext) -> void:
	var actor: DuelActor = DuelActor.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(actor)
	actor.setup("rowan", "player", DuelClips.SWORD, true, 0.8)
	for style: String in [DuelClips.SWORD, DuelClips.AXE, DuelClips.GREATAXE, DuelStyles.PIKE, DuelStyles.SPEAR, DuelStyles.HALBERD, DuelStyles.LANTERN, DuelStyles.DRAGOON]:
		for crit: bool in [false, true]:
			var clip: DuelClip = DuelClips.attack(style, crit, 0.35)
			var pose: DuelPose = DuelPose.new()
			var highest: float = 0.0
			var rear: float = 0.0
			var lead: float = 0.0
			var ordered: bool = true
			var time: float = clip.time_of(&"contact") + 0.10
			while time < clip.length:
				clip.sample(time, DuelPose.new(), DuelPose.new(), pose)
				highest = maxf(highest, minf(pose.foot_l.y, pose.foot_r.y))
				if pose.foot_r.y > 0.0 and lead > 0.0:
					ordered = false
				rear = maxf(rear, pose.foot_r.y)
				lead = maxf(lead, pose.foot_l.y)
				time += 1.0 / 60.0
			if crit and DuelStyles.is_pole(style):
				t.assert_true(ordered and highest == 0.0 and minf(rear, lead) > 0.06, style + " critical: rear boot then lead, always supported")
				continue
			t.assert_true(highest > 0.06, "%s%s: both feet leave the ground on the way back (%.2f m)" % [style, " critical" if crit else "", highest])
	actor.free()


static func _lowest(points: PackedVector3Array) -> float:
	var y: float = INF
	for q: Vector3 in points:
		y = minf(y, q.y)
	return y


func _test_faces(t: TestContext) -> void:
	var rig: DuelRig = DuelRig.new()
	rig.setup("rowan", "player")
	rig.set_face(&"hurt")
	rig.set_face(&"no_such_face")
	var skin: StandardMaterial3D = StandardMaterial3D.new()
	rig._face_count[skin] = 3
	var seen: Array[float] = []
	for face: StringName in [&"effort", &"hurt", &"closed", &"blink", &"normal"]:
		rig.set_face(face)
		seen.append(snappedf(skin.uv1_offset.x * 3.0, 0.01))
	t.assert_eq(seen, [1.0, 2.0, 2.0, 0.0, 0.0] as Array[float], "Three faces: normal, effort, hurt; closed eyes borrow hurt, blinking is left out")
	rig.free()
	for style: String in DuelStyles.TABLE:
		for crit: bool in [false, true]:
			var clip: DuelClip = DuelClips.attack(style, crit, 0.5)
			t.assert_eq(clip.face_at(0.0), &"effort", "The effort shows from the wind-up on")
			t.assert_eq(clip.face_at(clip.time_of(&"contact")), &"effort", "and lasts until the blow has landed")
			t.assert_eq(clip.face_at(clip.length), &"normal", "but not into the guard")
	t.assert_eq(DuelClips.flinch(DuelClips.SWORD).face_at(0.0), &"hurt", "A hit hurts at once")
	t.assert_eq(DuelClips.death(false).face_at(1.0), &"closed", "The fallen close their eyes")


func _test_styles(t: TestContext) -> void:
	t.assert_eq(DuelStyles.named("sword"), DuelStyles.SWORD, "A sword is used like a sword")
	t.assert_eq(DuelStyles.named("lance"), DuelStyles.PIKE, "A lance has its usual style")
	t.assert_eq(DuelStyles.named("lance", "dragoon"), DuelStyles.DRAGOON, "unless a style is asked for")
	t.assert_eq(DuelStyles.named("sword", "dragoon"), DuelStyles.SWORD, "A style for another weapon does not count")
	t.assert_eq(DuelStyles.named("lance", "no_such_style"), DuelStyles.PIKE, "nor does an unknown one")
	t.assert_eq(DuelStyles.named("bow"), DuelStyles.BOW, "A bow has its usual style")
	t.assert_eq(DuelStyles.named("bow", "shortbow"), DuelStyles.SHORTBOW, "and another one for skirmishers")
	var spare: DuelArrow = DuelArrow.of("nobody")
	t.assert_true(spare != null, "An archer whose model has no arrow of its own gets another one's")
	spare.free()
	t.assert_eq(DuelStyles.fitting(DuelStyles.BOW, 0.7, false, false), DuelStyles.SWORD, "Without a string nobody shoots")
	t.assert_eq(DuelStyles.fitting(DuelStyles.SWORD, 0.7, false, true), DuelStyles.BOW, "and with one nobody hacks")
	t.assert_eq(DuelStyles.named("no_such_weapon"), "", "Weapons without moves are left to the 2D duel")
	t.assert_eq(DuelStyles.fitting(DuelStyles.PIKE, 1.2, true), DuelStyles.SPEAR, "With a shield the lance is used in one hand")
	t.assert_eq(DuelStyles.fitting(DuelStyles.LANTERN, 1.2, false), DuelStyles.PIKE, "Without a lantern in both")
	t.assert_eq(DuelStyles.fitting(DuelStyles.PIKE, 0.5, true), DuelStyles.SWORD, "A model with a short weapon does not thrust with a shaft it has not got")
	t.assert_eq(DuelStyles.fitting(DuelStyles.SWORD, 1.2, false), DuelStyles.PIKE, "nor does a lance cut like a sword")
	for style: String in DuelStyles.TABLE:
		for key: String in ["alone", "paired"]:
			t.assert_true(DuelStyles.TABLE.has(DuelStyles.TABLE[style].get(key, style)), "%s %s is a style" % [style, key])


## Every style against every other from both sides: the blow arrives on the body or is stopped by the guard, a weapon
## held in both hands stays in both, and nothing goes through a body that it should not touch.
func _test_pairings(t: TestContext) -> void:
	var cast: Array[String] = ["rowan", "cedric", "thrain", "brigand_1:greataxe", "orc_warlord:greataxe", "trial_reaver:greataxe", "armory_reaver:greataxe", "brug_chieftain:greataxe", "brigand:axe", "vargan:dragoon", "knight_boss:pike", "rhaska:halberd", "boneguard:spear", "trial_commander:spear", "draven:lantern", "archer_1:bow", "talia:shortbow", "bram:greataxe", "crag:greataxe", "dune_duelist:sword", "trial_sentinel:sword", "rattlebones:sword"]
	for one: String in cast:
		for other: String in cast:
			# Shots are looked at in _test_shots.
			if one == other or DuelStyles.is_bow(_Play.style_of(one)) or not DuelRig.has_model(_Play.model_of(one)) or not DuelRig.has_model(_Play.model_of(other)):
				continue
			# Planning only poses the bones. Put them back between blows and load each pair just once.
			var a: DuelActor = _actor(_Play.model_of(one), _Play.style_of(one), true)
			var b: DuelActor = _actor(_Play.model_of(other), _Play.style_of(other), false)
			for blow: Array in [["hit", false, false], ["hit", true, false], ["block", false, false], ["miss", false, false], ["miss", true, false], ["hit", false, true], ["block", false, true], ["miss", false, true]]:
				a.other_way = blow[2]
				_check_pairing(t, a, b, blow[0], blow[1])
				a.restore()
				b.restore()
			a.free()
			b.free()


func _check_pairing(t: TestContext, a: DuelActor, b: DuelActor, what: String, crit: bool) -> void:
	var name: String = "%s against %s, %s%s" % [a.style, b.style, "critical " if crit else ("second " if a.other_way else ""), what]
	var plan: DuelExchange = DuelExchange.new(a, b, what, crit, false)
	plan.solve(plan.contact)
	if what == "hit":
		var gap: float = INF
		var tip: Vector3 = a.bone("weapon_tip")
		for i: int in range(9):
			var q: Vector3 = tip.lerp(a.bone("weapon_base"), float(i) / 8.0)
			for part: String in ["head", "chest", "hips"]:
				gap = minf(gap, _depth_line(b, part, q))
		# 0.12: an axe swung past the neck may end between chin and chest, a hand's breadth from both.
		t.assert_true(gap < 0.12, "%s: the blade is at the body (%.2f m off)" % [name, gap])
	var off: float = 0.0
	var through: float = 0.0
	var part_hit: String = ""
	for f: int in range(int(plan.length() * 30.0)):
		var time: float = float(f) / 30.0
		plan.solve(time)
		for i: int in range(2):
			var who: DuelActor = a if i == 0 else b
			var line: DuelExchange._Line = plan._attacker_line if i == 0 else plan._target_line
			if DuelStyles.is_pole(who.style) and DuelStyles.two_hands(who.style) and line.pose_at(time).two_hand > 0.98:
				var fist: Vector3 = who.bone("hand_r")
				var way: Vector3 = (who.bone("weapon_tip") - fist).normalized()
				var from: Vector3 = who.bone("hand_l") - fist
				off = maxf(off, (from - way * from.dot(way)).length())
			if i == 0 and time > plan.contact - 0.05 and what != "miss":
				continue
			var foe: DuelActor = b if i == 0 else a
			var tip_at: Vector3 = who.bone("weapon_tip")
			var fist_at: Vector3 = who.bone("hand_" + who.rig.weapon_side)
			for part: String in ["head", "chest", "hips"]:
				var bone: int = foe.rig._id[part]
				var back: Transform3D = (foe.transform * foe.rig._xf[bone]).affine_inverse()
				for solid: DuelRig._Solid in foe.rig._solids:
					if solid.bone != bone:
						continue
					# All six faces of the box are among the hull directions. A point outside
					# this padded box cannot add to the depth of penetration.
					for k: int in range(9):
						var local: Vector3 = back * tip_at.lerp(fist_at, float(k) / 9.0)
						if not solid.box.has_point(local):
							continue
						var deep: float = -foe.rig._distance(solid, local)
						if deep > through:
							through = deep
							part_hit = "%s at %.2f of %.2f" % [part, time, plan.contact]
	t.assert_true(off < 0.05, "%s: both hands stay on the shaft (%.2f m off)" % [name, off])
	t.assert_true(through < 0.02, "%s: no weapon goes through the other (%s, %.2f m)" % [name, part_hit, through])


## How far a point is outside the hull of a body part; negative inside.
static func _depth_line(who: DuelActor, part: String, at: Vector3) -> float:
	var b: int = who.rig._id[part]
	for solid: DuelRig._Solid in who.rig._solids:
		if solid.bone == b:
			return who.rig._distance(solid, (who.transform * who.rig._xf[b]).affine_inverse() * at)
	return INF


## Follow the whole arc, including the first part of the fall from the braced pose.
func _test_weapon_arc(t: TestContext) -> void:
	for key: String in ["leona", "archer_1", "goblin_raider"]:
		var sword: bool = key == "leona"
		var a: DuelActor = _actor(key, "sword" if sword else "bow", true)
		var brace: DuelClip = DuelClips.caught(a.style)
		var clips: Array[DuelClip] = []
		if sword:
			clips.append(brace)
			clips.append(DuelClips.attack(a.style, false, 0.55))
		else:
			clips.append(DuelClips.death(false, a.style))
			a.play(brace)
			a.advance(0.17)
		for clip: DuelClip in clips:
			var gap: float = INF
			for i: int in range(ceili(minf(clip.length, 1.0) / FRAME)):
				a.solve_clip(clip, i * FRAME)
				for q: Vector3 in a.rig.outline(["weapon"]):
					for part: String in ["head", "chest", "hips", "thigh_l", "thigh_r"]:
						gap = minf(gap, a.rig.distance_to(part, q))
			t.assert_gt(gap, 0.0, "%s keeps the weapon clear of the body" % key)
		a.free()


## A hilt can clear the hood while the cuff below it goes through the face.
func _test_salute(t: TestContext) -> void:
	for key: String in ["leona", "corvin", "ishiro", "cedric", "rowan", "ice_king", "torgal", "armory_reaver"]:
		if not DuelRig.has_model(key):
			continue
		var who: DuelActor = _actor(key, "axe" if key in ["torgal", "armory_reaver"] else "sword", true)
		who.advance(0.0)
		var clip: DuelClip = DuelClips.victory(who.style)
		var gap: float = INF
		for i: int in range(34):
			who.solve_clip(clip, i * FRAME)
			for q: Vector3 in who.rig.outline(["weapon", "hand_r", "farm_r"]):
				gap = minf(gap, who.rig.distance_to("head", q))
		t.assert_gt(gap, 0.0, "%s: the salute clears the face" % key)
		who.free()


## The far end of the haft, below both hands, must pass outside the belt as the blade comes up.
func _test_withdrawal(t: TestContext) -> void:
	for key: String in ["oswin", "torgal", "brug_chieftain", "armory_reaver", "brigand_1", "crag", "trial_reaver", "corvin", "ishiro", "thrain", "orc_warlord", "samira"]:
		if not DuelRig.has_model(key):
			continue
		var sword: bool = key in ["corvin", "ishiro", "samira"]
		var who: DuelActor = _actor(key, "sword" if sword else "axe", true)
		var other: DuelActor = _actor("rowan", "sword", false)
		var across: Transform3D = other.transform.affine_inverse() * who.transform
		who.advance(0.0)
		other.advance(0.0)
		var plan: DuelExchange = DuelExchange.new(who, other, "hit", false, false)
		var gap: float = INF
		for i: int in range(ceili(plan.attack.length / FRAME)):
			var time: float = i * FRAME
			plan.solve(time)
			for q: Vector3 in who.rig.outline(["weapon_l"]):
				for part: String in ["head", "chest", "hips", "thigh_l"]:
					gap = minf(gap, who.rig.distance_to(part, q))
			for q: Vector3 in who.rig.outline(["weapon"]):
				for part: String in ["head", "chest", "hips"]:
					gap = minf(gap, who.rig.distance_to(part, q))
				if not sword:
					gap = minf(gap, who.rig.distance_to("thigh_r", q))
				if not sword and time >= 0.54 and time <= 0.90:
					for part: String in ["shin_r", "thigh_r", "foot_r", "shin_l", "thigh_l", "foot_l"]:
						gap = minf(gap, other.rig.distance_to(part, across * q))
				if time > 0.65:
					gap = minf(gap, who.rig.distance_to("shin_r", q))
		if not sword:
			var duck: DuelClip = DuelClips.dodge(0.0, who.style)
			for i: int in range(ceili(duck.length / FRAME)):
				who.solve_clip(duck, i * FRAME)
				for q: Vector3 in who.rig.outline(["weapon"]):
					gap = minf(gap, who.rig.distance_to("thigh_r", q))
		t.assert_gt(gap, -0.005, "%s: weapon clears the body (%.3f m)" % [key, gap])
		who.free()
		other.free()


## Both ends matter. The butt can pass through the chest even when the point is well clear.
func _test_whole_shaft(t: TestContext) -> void:
	for key: String in ["trial_commander", "boneguard", "draven", "krex", "highland_scaleblade", "knight_boss", "eira", "sigrun", "gauntlet_champion", "glacier_castellan", "citadel_warden"]:
		if not DuelRig.has_model(key):
			continue
		var who: DuelActor = _actor(key, "lantern" if key == "draven" else "pike", false)
		var other: DuelActor = _actor("rowan", "sword", true)
		for action: String in ["thrust", "second", "dodge", "victory", "block"]:
			who.other_way = action == "second"
			var clip: DuelClip
			if action == "victory":
				clip = DuelClips.victory(who.style)
			elif action == "block":
				clip = DuelClips.block(who.rig.has_shield, who.style)
			elif action == "dodge":
				clip = DuelClips.dodge(0.0, who.style)
			else:
				clip = DuelExchange.new(who, other, "hit", false, false).attack
			var gap: float = INF
			for i: int in range(int(minf(clip.length, 1.0) * 60.0) + 1):
				who.solve_clip(clip, i / 60.0)
				var held: Transform3D = who.rig.bone_transform("weapon")
				var butt: Vector3 = held.origin - held.basis.y * who.rig.butt
				var tip: Vector3 = who.rig.bone_position("weapon_tip")
				for part: String in ["head", "chest", "hips"]:
					var body: Vector3 = who.rig.bone_position(part)
					for j: int in range(33):
						var at: Vector3 = butt.lerp(tip, j / 32.0)
						if at.distance_squared_to(body) < 0.25:
							gap = minf(gap, who.rig.distance_to(part, at))
			t.assert_true(gap > -0.005, "%s: %s keeps the whole shaft clear of the body (%.3f m)" % [key, action, gap])
		who.free()
		other.free()


## When the leading foot comes back after a shot, its toe waits for the foot to lift.
## The bow comes around the knee as the archer settles back into the guard.
func _test_bow_reset(t: TestContext) -> void:
	for key: String in ["lyra", "archer_1"]:
		var actor: DuelActor = DuelActor.new()
		actor.setup(key, "player", DuelStyles.BOW, true, 1.3)
		var shot: DuelClip = DuelClips.shot(actor.style, false, 0.2, Vector2.ZERO, false, false)
		var gap: float = INF
		var slip: float = 0.0
		actor.solve_clip(shot, 0.36)
		var plant: Vector3 = actor.bone("foot_l")
		var shaft: float = INF
		for frame: int in range(ceili(shot.time_of(&"take") / FRAME), ceili(shot.time_of(&"release") / FRAME)):
			actor.solve_clip(shot, frame * FRAME)
			var arrow: Transform3D = actor.transform.affine_inverse() * actor.arrow_at(actor.probed_pose())
			for j: int in range(25):
				var point: Vector3 = arrow * Vector3(0, actor.arrow_long * j / 24.0, 0)
				shaft = minf(shaft, actor.rig.distance_to("chest", point))
		t.assert_gt(shaft, 0.0, key + " draws the arrow outside the chest")
		for frame: int in range(22, ceili(shot.length * 60)):
			var time: float = frame / 60.0
			actor.solve_clip(shot, time)
			if time < 0.96:
				slip = maxf(slip, actor.bone("foot_l").distance_to(plant))
			for point: Vector3 in actor.rig.outline(["weapon"]):
				gap = minf(gap, actor.rig.distance_to("thigh_l", point))
		t.assert_lt(slip, 0.002, key + " keeps the leading boot still through release")
		t.assert_gt(gap, 0.0, key + " lowers the bow outside the leading knee")
		for c: DuelClip in [DuelClips.duck(actor.style), DuelClips.flinch(actor.style)]:
			var room: float = INF
			for frame: int in range(ceili(c.length * 60)):
				actor.solve_clip(c, frame / 60.0)
				for point: Vector3 in actor.rig.outline(["weapon"]):
					room = minf(room, actor.rig.distance_to("thigh_l", point))
			t.assert_gt(room, 0.0, key + " keeps the bow off the thigh on defence")
		actor.free()


## Mirroring the actor changes which glove the audience sees. Measure in stage space on both sides.
func _test_draw(t: TestContext) -> void:
	for key: String in ["archer_1", "goblin_raider", "faye", "lyra", "seren", "silvan", "talia", "wall_archer"]:
		for left: bool in [true, false]:
			var a: DuelActor = _actor(key, DuelStyles.SHORTBOW if key == "talia" else DuelStyles.BOW, left)
			var r: DuelRig = a.rig
			for other: bool in [true, false]:
				var clip: DuelClip = DuelClips.shot(a.style, false, 0.2, Vector2.ZERO, other, false)
				a.solve_clip(clip, clip.time_of(&"release"))
				var string: Vector3 = a.bone("weapon_string")
				var nock: Vector3 = a.arrow_at(a.probed_pose()).origin
				var ends: Vector3 = a.bone("weapon_tip").lerp(a.bone("weapon_base"), 0.5)
				t.assert_lt(nock.distance_to(string), 0.002, key + " nock follows the string")
				t.assert_lt(nock.distance_to(a.bone("hand_r")), 0.002, key + " nock stays between the fingers")
				t.assert_gt((ends - string).dot(a.facing()), 0.16 * r.size, key + " string forms a V")
				t.assert_lt(r.bone_transform("weapon").basis.y.length(), 0.95, key + " limbs give under load")
			for clip: DuelClip in [DuelClips.duck(a.style), DuelClips.flinch(a.style), DuelClips.victory(a.style), DuelClips.caught(a.style)]:
				var gap: float = INF
				for i: int in range(ceili(minf(clip.length, 0.85) / FRAME)):
					a.solve_clip(clip, i * FRAME)
					var pts: PackedVector3Array = r.outline(["weapon"])
					if a.has_arrow:
						var arrow: Transform3D = r.arrow(a.probed_pose().two_hand, a.arrow_long)
						for j: int in range(25):
							pts.append(arrow * Vector3(0, a.arrow_long * j / 24.0, 0))
					for q: Vector3 in pts:
						for part: String in ["chest", "head", "hips", "thigh_l", "thigh_r"]:
							gap = minf(gap, r.distance_to(part, q))
				t.assert_true(gap > -0.003, "%s keeps bow and arrow clear (%.3f m)" % [key, gap])
			if key != "talia":
				var draw: DuelClip = DuelClips.shot(a.style, false, 0.2, Vector2.ZERO, false, false)
				a.play(draw)
				a.advance(draw.time_of(&"take"))
				t.assert_lt(a.arrow_at(a._pose).basis.y.length(), 0.10, key + " takes the shaft out gradually")
				a.advance(0.12)
				t.assert_gt(a.arrow_at(a._pose).basis.y.length(), 0.99, key + " draws it clear")
			if key == "talia":
				var foe: DuelActor = _actor("goblin_raider", DuelStyles.BOW, not left)
				var plan: DuelExchange = DuelExchange.new(a, foe, "hit", false, true)
				a.play(plan.attack)
				a.advance(plan.release)
				var empty: bool = not a.has_arrow
				while not a.is_idle():
					a.advance(FRAME)
					empty = empty and not a.has_arrow
				a.play(DuelClips.victory(a.style))
				t.assert_true(empty and not a.has_arrow, "No new arrow after a winning shot")
				foe.free()
			a.free()


func _test_brace(t: TestContext) -> void:
	# Two long points can cross as the attacker steps away and the defender reclaims the shaft.
	for foe: String in ["glacier_castellan", "vargan"]:
		var one: DuelActor = _actor("eira", "pike", true)
		var two: DuelActor = _actor(foe, "dragoon" if foe == "vargan" else "pike", false)
		var plan: DuelExchange = DuelExchange.new(two, one, "hit", false, false)
		var room: float = INF
		for i: int in range(22, 73):
			plan.solve(plan.contact + i * FRAME)
			var closest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
				one.bone("weapon_base"), one.bone("weapon_tip"), two.bone("weapon_base"), two.bone("weapon_tip"))
			room = minf(room, closest[0].distance_to(closest[1]))
		t.assert_gt(room, 0.05, "Eira and " + foe + " return to guard without crossing points")
		one.free()
		two.free()
	for key: String in ["vargan", "eira", "glacier_castellan"]:
		var a: DuelActor = _actor(key, "dragoon" if key == "vargan" else "pike", true)
		a.solve_clip(DuelClips.victory(a.style), 0.5)
		t.assert_lt(absf(a.rig.weapon_low_point()[0].y), 0.002, key + " sets the butt on the floor")
		a.restore()
		var brace: DuelClip = DuelClips.caught(a.style)
		var before: Vector3 = a.bone("weapon_tip")
		var peak: float = 0.0
		for i: int in range(1, 11):
			a.solve_clip(brace, i * FRAME)
			var step: float = a.bone("weapon_tip").distance_to(before)
			if i == 1:
				t.assert_lt(step, 0.09, key + " starts to brace gently")
			peak = maxf(peak, step)
			before = a.bone("weapon_tip")
		t.assert_lt(peak, 0.25, key + " turns the shaft over several pictures")
		a.play(brace)
		a.advance(DuelClips.caught_lead(a.style))
		var hit: DuelClip = DuelClips.flinch(a.style)
		var gap: float = INF
		for i: int in range(30):
			a.solve_clip(hit, i * FRAME)
			var w: Transform3D = a.rig.bone_transform("weapon")
			for j: int in range(33):
				var q: Vector3 = w * Vector3(0, lerpf(-a.rig.butt, a.rig.reach, j / 32.0), 0)
				for part: String in ["chest", "hips", "thigh_r"]:
					gap = minf(gap, a.rig.distance_to(part, q))
		t.assert_gt(gap, -0.005, key + " recoils outside the belt")
		a.free()


## Use the actual bind weights, independently of the simplified outlines used to solve the pose.
func _test_floor(t: TestContext) -> void:
	for key: String in ["goblin_raider", "glacier_castellan", "brigand_1", "vargan", "ishiro", "leona", "silvan", "eira", "maren", "ice_king", "lyra", "zogzog"]:
		var style: String = {"glacier_castellan": "pike", "eira": "pike", "vargan": "dragoon", "brigand_1": "axe"}.get(key, "sword")
		var a: DuelActor = _actor(key, style, false)
		var r: DuelRig = a.rig
		a.play(DuelClips.death(false, a.style))
		for i: int in range(60):
			a.advance(FRAME)
		var posed: Array[Transform3D] = []
		for i: int in range(r._skel.get_bone_count()):
			var parent: int = r._skel.get_bone_parent(i)
			posed.append((Transform3D.IDENTITY if parent < 0 else posed[parent]) * r._skel.get_bone_pose(i))
		var skin: Skin = r._mesh.skin
		var xf: Array[Transform3D] = []
		for b: int in range(skin.get_bind_count()):
			xf.append(posed[r._skel.find_bone(skin.get_bind_name(b))] * skin.get_bind_pose(b))
		var low: float = INF
		for s: int in range(r._mesh.mesh.get_surface_count()):
			var data: Array = r._mesh.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
			var per: int = bones.size() / verts.size()
			for k: int in range(verts.size()):
				var height: float = 0.0
				for j: int in range(k * per, k * per + per):
					height += weights[j] * (xf[bones[j]] * verts[k]).y
				low = minf(low, height)
		t.assert_true(low >= -0.0001 and low < 0.01, "%s rests on the floor (%.4f m)" % [key, low])
		a.free()
