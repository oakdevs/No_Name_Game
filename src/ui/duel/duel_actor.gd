class_name DuelActor
extends Node3D
## One fighter on the duel stage: plays clips on a DuelRig and reports where the blade is.
## Its own origin never moves; steps, leaps and falls are part of the clips. The right-hand fighter is mirrored
## so that both weapon arms face the camera.

## Where on the shaft a blow is stopped: clearly above the fist, below the head of the axe.
const GUARD_ABOVE_FIST: float = 0.20

## How far a blow is tipped at most to reach the height it is meant for, in degrees.
const MAX_TILT: float = 30.0
## Someone whose feet are closer to their places than this may already strike.
const NEARLY_HOME: float = 0.15
## How far a thrust is turned sideways at most, in degrees.
const MAX_SWERVE: float = 16.0
## Slope of a long weapon that is aimed higher or lower, and up to a rider.
const MAX_RISE: float = 0.45
const STEEP: float = 0.95
## The same for a blade that comes past a horse.
const MAX_ASIDE: float = 45.0
## A blade that meets a rider points up by so many degrees at least, and is tipped by so many at most for that.
const LEVEL: float = 5.0
## The same for a thrust.
const UPWARD: float = 25.0
const MAX_LEVEL: float = 60.0
## How high somebody on foot jumps at most to reach a rider, and how long that lasts after the blow; see DuelClip.leap.
const MAX_LEAP: float = 0.40
const STAY_UP: float = 0.06
## From the wrist to the light in front of an open hand.
const PALM: float = 0.13
## Seconds between two blinks.
const BLINK_EVERY: float = 2.9

## The animal that fights beside this one, or null.
var beast: DuelBeast = null
var rig: DuelRig = null
var style: String = DuelClips.SWORD
var speed: float = 1.0
var dying: bool = false
## The highest point of the head in the guard.
var crown: float = 0.0
var fallen: bool = false

## Ordinary blows struck so far, and whether the coming one is the other ordinary attack of the style.
var blows: int = 0
var other_way: bool = false
## How far beside the straight line this one runs in to strike; see DuelExchange.PAST_THE_HORSE.
var beside: float = 0.0
## Strikes from the ground at somebody on a horse.
var upward: bool = false
## An arrow is in the hand that draws or on the string.
var has_arrow: bool = false
## How long the arrows of this fighter are: a bolt is only half as long as an arrow.
var arrow_long: float = DuelExchange.ARROW
## Stands too far away for a blow and throws the weapon instead, which is then an arrow as long as all of it.
var throws: bool = false
## The weapon has been thrown and the next one is not in the hand yet.
var empty_handed: bool = false
## What this one casts, a name in DuelSpells.
var spell: String = DuelSpells.USUAL

var _time: float = 0.0
var _approach: float = 0.0
var _clip: DuelClip = null
var _clip_time: float = 0.0
var _fired: Dictionary = {}
var _start: DuelPose = DuelPose.new()
var _guard: DuelPose = DuelPose.new()
var _pose: DuelPose = DuelPose.new()
var _probe: DuelPose = DuelPose.new()

signal moment(actor: DuelActor, name: StringName)


func setup(key: String, faction: String, weapon_style: String, on_left: bool, x: float) -> bool:
	rig = DuelCrossbowClips.StockRig.new() if weapon_style == DuelStyles.CROSSBOW else DuelRig.new()
	add_child(rig)
	if not rig.setup(key, faction):
		return false
	style = DuelStyles.fitting(weapon_style, (rig.reach + rig.butt) / rig.height, rig.other_hand_full, rig.has_string, rig.blade_width)
	if weapon_style == DuelStyles.CROSSBOW:
		style = weapon_style
	if DuelMount.beast_of(key) != "":
		rig.mount = DuelMount.create(key)
		rig.add_child(rig.mount)
		if not rig.mount.setup(key, rig):
			return false
		style = rig.mount.style_for(rig.reach)
		_start = rig.mount.new_pose()
		_guard = rig.mount.new_pose()
		_pose = rig.mount.new_pose()
		_probe = rig.mount.new_pose()
	elif DuelStyles.is_pole(style):
		rig.long_shaft = true
		rig.hold_aside = true
		rig.grip = DuelPoleClips.BUTT * rig.size - rig.butt
	elif DuelStyles.is_magic(style):
		rig.long_shaft = style == DuelStyles.STAFF
		# A book is no shield.
		rig.has_shield = false
	# Both face each other along the stage's X axis; mirroring swaps left and right hands.
	if on_left:
		transform = Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0)), Vector3(-x, 0, 0))
		_time = 0.0
	else:
		transform = Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(-1, 0, 0)), Vector3(x, 0, 0))
		_time = 1.3
	if rig.has_string:
		var sample: DuelArrow = DuelArrow.of(key)
		if sample != null:
			arrow_long = sample.long
			sample.free()
	has_arrow = (style == DuelStyles.CROSSBOW or DuelBowClips.carries_arrow(style))
	DuelClips.guard(style, _time, _guard)
	_pose.copy_from(_guard)
	rig.settle(_pose)
	for q: Vector3 in outline(["head"]):
		crown = maxf(crown, q.y)
	return true


## From now on this one throws. False if there is nothing in the hand that could be thrown.
func take_aim() -> bool:
	if DuelStyles.is_far(style) or not rig.has_bone("weapon") or not rig.has_bone("weapon_tip"):
		return false
	throws = true
	arrow_long = rig.reach + rig.butt
	return true


## Strikes across the stage with something that flies.
func shoots() -> bool:
	return throws or DuelStyles.is_far(style)


func play(clip: DuelClip) -> void:
	_start.copy_from(_pose)
	# A full turn is the same as none.
	for turned: StringName in [&"hips_rot", &"foot_l_rot", &"foot_r_rot"]:
		var r: Vector3 = _start.get(turned)
		_start.set(turned, Vector3(r.x, wrapf(r.y, -180.0, 180.0), r.z))
	_clip = clip
	_clip_time = 0.0
	dying = dying or clip.moments.has(&"fall")
	# A change of pose cannot put a fresh arrow in an empty hand.
	if dying or style != DuelStyles.SHORTBOW:
		has_arrow = style == DuelStyles.CROSSBOW and not dying
	_fired.clear()
	empty_handed = false


func is_idle() -> bool:
	return _clip == null or (_clip.keep_ground and _clip_time >= _clip.length)


func is_playing(clip: DuelClip) -> bool:
	return _clip == clip and clip != null


func clip_time() -> float:
	return _clip_time if _clip != null else INF


## `cloth` is the time that passes for capes and hair. They go on sinking while a blow holds everything else still.
func advance(delta: float, cloth: float = -1.0) -> void:
	_time += delta * (0.0 if fallen else 1.0)
	DuelClips.guard(style, _time, _guard)
	if _clip != null:
		_clip_time += delta
		_clip.sample(_clip_time, _start, _guard, _pose)
		for m: StringName in _clip.moments:
			if not _fired.has(m) and _clip_time >= float(_clip.moments[m]):
				_fired[m] = true
				if m == &"take" or m == &"release":
					has_arrow = m == &"take" and not throws
					empty_handed = m == &"release" and throws
				moment.emit(self, m)
		if _clip != null and _clip_time >= _clip.length and not _clip.keep_ground:
			_clip = null
	elif not _fired.has(&"salute"):
		# A pole victory lasts through the result banner, until play() starts another clip.
		_pose.copy_from(_guard)
	rig.set_face(_face())
	rig.weapon_gone = empty_handed
	rig.apply(_pose, delta if cloth < 0.0 else cloth)


## The clip decides; in guard the eyes close for a moment now and then.
func _face() -> StringName:
	if fallen:
		return &"closed"
	if _clip != null:
		return _clip.face_at(_clip_time)
	return &"blink" if fmod(_time, BLINK_EVERY) > BLINK_EVERY - 0.11 else &"normal"


## Blade marks in stage space at a moment slightly before now, for smooth trails.
func blade_at(back: float) -> PackedVector3Array:
	if _clip != null:
		_clip.sample(maxf(0.0, _clip_time - back), _start, _guard, _probe)
	else:
		_probe.copy_from(_pose)
	rig.solve(_probe)
	return PackedVector3Array([transform * rig.bone_position("weapon_base"), transform * rig.bone_position("weapon_tip")])


## The attack clip for this fighter, with the approach fitted so that the blade arrives at `stop` on the stage's
## X axis: with its point when `point_first` (against a shield), otherwise with the part that cuts.
## A weapon that swings `through` into the ground bites there and is pulled out of the same spot again.
## Long weapons are also aimed at the height of `stop`, others only if they would be further off than `leeway`.
func fitted_attack(crit: bool, stop: Vector3, point_first: bool = false, through: bool = true, leeway: float = INF) -> DuelClip:
	_approach = 0.0
	var clip: DuelClip = _attack(crit, 0.0)
	var side: float = facing().x
	var rise: float = 0.0
	var tilt: float = 0.0
	var swerve: float = 0.0
	var leap: float = 0.0
	for _pass: int in range(4 if beside == 0.0 else 6):
		solve_clip(clip, clip.time_of(&"contact"))
		var tip: Vector3 = bone("weapon_tip")
		var edge: Vector3 = strike_mark(clip)
		var mark: float = edge.x * side
		if point_first or clip.thrust:
			for q: Vector3 in outline(["weapon"]):
				mark = maxf(mark, q.x * side)
		var short: float = stop.x * side - mark
		_approach += short / rig.size
		# A halberd coming down like an axe lands on its edge. Raising or lowering
		# the point of a thrust cannot bring that edge down to a smaller opponent.
		var chop: bool = clip.moments.has(&"lift") and not clip.thrust and not upward and stop.y < rig.height * 0.5
		if DuelStyles.is_pole(style) and not chop:
			var fist: Vector3 = bone("hand_" + rig.weapon_side)
			rise = clampf(rise + (stop.y - tip.y) / maxf(absf(tip.x - fist.x), 0.3), -MAX_RISE, STEEP if upward else MAX_RISE)
			if beside != 0.0:
				leap = clampf(leap + (stop.y - tip.y) * 0.5 / rig.size, 0.0, MAX_LEAP)
			if (clip.thrust or beside != 0.0) and not DuelStyles.is_mounted(style):
				var most: float = MAX_SWERVE if beside == 0.0 else MAX_ASIDE
				swerve = clampf(swerve + rad_to_deg((transform.basis.inverse() * (stop - tip)).x / maxf(absf(tip.x - fist.x), 0.3)), -most, most)
		else:
			var reach: float = maxf(edge.distance_to(bone("uarm_" + rig.weapon_side)), 0.3)
			if beside == 0.0:
				var off: float = edge.y - stop.y
				off -= clampf(off, -leeway, leeway)
				# A long haft is held in both fists and can only tip a little.
				var limit: float = 8.0 if DuelStyles.is_pole(style) else MAX_TILT
				tilt = clampf(tilt + rad_to_deg(off / reach), -limit, limit)
				# A broad shield can leave the axe outside a narrow opponent. Turn the shoulder
				# towards the mark as well, before working out where the blade will bite.
				var blunt: bool = clip.moments.has(&"blunt")
				if crit and (style == DuelStyles.AXE or blunt) and through and is_finite(leeway):
					var across: float = (transform.basis.inverse() * (stop - edge)).x
					var margin: float = 0.035 if blunt else 0.105
					var excess: float = across - clampf(across, -margin, margin)
					swerve = clampf(swerve + rad_to_deg(excess / reach), -MAX_SWERVE, MAX_SWERVE)
			else:
				# Up to the rider, across to him, and level: else the point would be in the horse's back.
				leap = clampf(leap + (stop.y - edge.y) / rig.size, 0.0, MAX_LEAP)
				var blade: Vector3 = tip - bone("weapon_base")
				tilt = clampf(tilt - maxf(0.0, (UPWARD if clip.thrust else LEVEL) - rad_to_deg(asin(blade.y / maxf(blade.length(), 0.01)))), -MAX_LEVEL, 0.0)
				var wide: Vector3 = transform.basis.inverse() * (stop - edge)
				swerve = clampf(swerve + rad_to_deg(wide.x / maxf((transform.basis.inverse() * (edge - bone("chest"))).z, 0.3)), -MAX_ASIDE, MAX_ASIDE)
		clip = _attack(crit, rise)
		clip.tilt = tilt
		clip.swerve = swerve
		clip.leap = leap
		clip.stay_up = STAY_UP
		# A longer ride also changes the line of the blade, so that needs another look.
		if rise == 0.0 and tilt == 0.0 and swerve == 0.0 and (rig.mount == null or absf(short) < 0.005):
			break
	if through and clip.moments.has(&"lift"):
		_plant_blade(clip)
	return clip


## The attack as it stands so far. Against a rider it leads past the horse.
func _attack(crit: bool, rise: float) -> DuelClip:
	var clip: DuelClip = DuelClips.attack(style, crit, _approach, rise, other_way, rig.key, beside != 0.0)
	clip.approach = _approach
	if beside == 0.0:
		return clip
	clip.beside(beside / rig.size, _approach)
	if not DuelStyles.is_pole(style) or not clip.thrust:
		clip.sample(clip.time_of(&"contact"), _pose, _guard, _probe)
		clip.glance_off(_probe)
	return clip


## The part of the weapon that is meant to land, in the last solved pose.
func strike_mark(clip: DuelClip) -> Vector3:
	var back: float = 0.0 if clip.thrust else 0.22
	if clip.impact == &"chop" and style == DuelClips.SWORD:
		back = 0.14
	elif clip.moments.has(&"blunt"):
		back = 0.10
	return bone("weapon_tip").lerp(bone("weapon_base"), back)


## Finds the moment the swing reaches the ground and pins the lowest point of the blade there until "lift".
func _plant_blade(clip: DuelClip) -> void:
	var lift: float = clip.time_of(&"lift")
	var time: float = clip.time_of(&"contact")
	while time < lift:
		solve_clip(clip, time)
		if rig.weapon_grounded:
			break
		time += 1.0 / 240.0
	if time >= lift:
		return
	var low: Array[Vector3] = rig.weapon_low_point()
	clip.key(time, {&"plant": 1.0, &"plant_at": low[0] * Vector3(1, 0, 1) / rig.size, &"plant_on": low[1] / rig.size}, DuelClip.HOLD)
	clip.key(lift, {&"plant": 1.0}, DuelClip.LINEAR)
	clip.key(lift + 0.09, {&"plant": 0.0}, DuelClip.SMOOTH)
	clip.at(&"bite", time)


## Poses the rig as `clip` would have it at `time`, starting from the pose of this moment. For planning only:
## the next advance() puts everything back.
func solve_clip(clip: DuelClip, time: float) -> void:
	clip.sample(maxf(time, 0.0), _pose, _guard, _probe)
	rig.solve(_probe)


func solve_pose(pose: DuelPose) -> void:
	rig.solve(pose)


## Puts the rig back into the pose of this moment after planning.
func restore() -> void:
	rig.solve(_pose)


## The pose of the last solve_clip().
func probed_pose() -> DuelPose:
	return _probe


func current_pose() -> DuelPose:
	return _pose.duplicate_pose()


func guard_pose() -> DuelPose:
	return _guard


## Where the arrow in the hand is, on the stage, in the last solved pose of `pose`; the weapon itself for one who throws it.
func arrow_at(pose: DuelPose) -> Transform3D:
	if throws:
		var held: Transform3D = transform * rig.bone_transform("weapon")
		var lies: Basis = held.basis.orthonormalized()
		# The fighter on the right is mirrored; what has left his hand turns like everything else.
		if lies.determinant() < 0.0:
			lies.x = -lies.x
		return Transform3D(lies, held.origin - lies.y * rig.butt)
	var held: Transform3D = transform * rig.arrow(pose.two_hand, arrow_long)
	if pose == _pose and _clip != null and _fired.has(&"take") and style != DuelStyles.CROSSBOW:
		# Show only the length pulled clear of the quiver. The nock stays in the fingers.
		var since: float = _clip_time - _clip.time_of(&"take")
		held.basis.y *= lerpf(0.06, 1.0, smoothstep(0.0, 0.11, since))
	return held


## Where magic gathers and leaves from, on the stage, in the last solved pose: the head of a staff, above an open palm.
func focus() -> Vector3:
	if style != DuelStyles.GRIMOIRE:
		return bone("weapon_tip")
	var other: String = "l" if rig.weapon_side == "r" else "r"
	var hand: Vector3 = bone("hand_" + other)
	return hand + (hand - bone("farm_" + other)).normalized() * PALM * rig.size


## What the attacker does when this blow is stopped.
func rebound(from: DuelClip) -> DuelClip:
	return DuelClips.rebound(style, from.approach).beside(beside / rig.size, from.approach)


## Outermost points of the named parts (all solid parts if none are named), in stage space.
func outline(parts: Array[String] = []) -> PackedVector3Array:
	var points: PackedVector3Array = transform * rig.outline(parts)
	if beast != null:
		# With the jaws, if they are what strikes.
		points.append_array(beast.bounds(self, parts))
	return points


## The spot that stops a blow in the last solved pose: the face of the shield, or the shaft held across.
func guard_mark() -> Vector3:
	if rig.has_shield:
		return bone("shield_face")
	if DuelStyles.is_magic(style):
		# Before the hand that holds the ward up, and in front of the whole body.
		var ahead: float = maxf((focus().x - bone("chest").x) * facing().x + 0.06, rig.body_radius + 0.16)
		return Vector3(bone("chest").x + facing().x * ahead, bone("chest").y, 0.0)
	var fist: Vector3 = bone("hand_" + rig.weapon_side)
	return fist + (bone("weapon_tip") - bone("weapon_base")).normalized() * GUARD_ABOVE_FIST * rig.size


func bone(bone_name: String) -> Vector3:
	return transform * rig.bone_position(bone_name)


## Unit vector towards the opponent in stage space.
## Whether both feet stand near enough to the place of the guard to start a blow from here.
func nearly_home() -> bool:
	if rig.mount != null:
		return DuelMount.all_hooves_home(_pose, _guard)
	return maxf(absf(_pose.foot_l.z - _guard.foot_l.z), absf(_pose.foot_r.z - _guard.foot_r.z)) < NEARLY_HOME


func facing() -> Vector3:
	return transform.basis.z
