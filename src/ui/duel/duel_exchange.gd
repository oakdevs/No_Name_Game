class_name DuelExchange
extends RefCounted
## One blow between two fighters, worked out before it starts: which clips both play and when, fitted to their
## real bodies and weapons. The theatre plays it; the camera asks it where everything is about to be.
##
## Both timelines count from the start of the attack. Until `contact` the target may already brace, dodge or
## be caught in the open; from `contact` on it reacts.

const SAMPLE: float = 1.0 / 30.0
## Smallest gap left between a blade and the fighter it misses, whatever the size of the weapon.
const DAYLIGHT: float = 0.10
## How deep a hit goes into the body it strikes.
const DEPTH: float = 0.08
const PAST_THE_SHAFT: float = 0.05
## The point of a sweeping lance goes at most so far past the middle of the chest.
const BEHIND_THE_BODY: float = 0.06
## So deep at most may a blow that was stopped by a weapon look to be in the body behind it.
const STOPPED_IN_FRONT: float = 0.02
## How far above or below its mark a blow may land before it is tipped, as a share of the target's height; on a shield
## as a share of the way from its middle to its rim, sideways and up.
const LEEWAY: float = 0.16
## The same for a blow at a rider: under him is the horse.
const LEEWAY_MOUNTED: float = 0.05
## So much further up its shaft a rider's weapon stops a sword that comes over the neck of the horse.
const OVER_THE_NECK: float = 0.18
## A rider falls back further than others in the moment of the blow.
const INTO_THE_SADDLE: float = 0.09
## A rider stops so much earlier in front of somebody with a long weapon.
const ROOM_TO_TURN: float = 0.04
## A cut from the saddle still moves on a little while the blades meet.
const INTO_THE_BLADE: float = 0.11
## Someone on foot runs in so far beside the straight line to strike at a rider: past the horse's neck, on its near side.
const PAST_THE_HORSE: float = -0.35
const SHIELD_FACE: Vector2 = Vector2(0.25, 0.5)
## Seconds after the blow until someone who dodged comes back, if the attacker is quick to withdraw.
const DODGED_LONG_ENOUGH: float = 0.40
## How deep a weapon goes in at least, so that the picture shows it meet the target.
const TOUCH: float = 0.03
## The struck one is shown already recoiling while time stands still at the blow, this many seconds after it.
const HELD: float = 0.022
const BEFORE_THE_SHAFT: float = 0.24
## Whoever is thrown back by a critical has both feet on the ground again.
const LANDED: float = 0.30
const WAIT_WITH_THE_SHAFT: float = 0.12
const GIVES_WAY: float = 0.06
## The broad blade of a giant that only grazes seems to stop short, seen from the side.
const INTO_THE_SMALL: float = 0.06
## When a rider with a sword is past the other horse's head, after the blow.
const GONE_BY: float = 0.60
## The same for a wyvern, which then flies over to the side where nobody lies.
const FLOWN_BY: float = 0.45
## Metres per second of an arrow: slow enough to be followed with the eyes.
const SPEED: float = 11.0
const SPEED_CRITICAL: float = 9.0
## The same for a weapon that is thrown.
const SPEED_THROWN: float = 7.5
const SPEED_THROWN_CRITICAL: float = 6.8
## How high up a weapon that turns over strikes, how high up its middle is, as shares of its length, and how deep it goes in.
const HEAD_OF_IT: float = 0.86
const MIDDLE_OF_IT: float = 0.62
const EDGE_DEEP: float = 0.04
## How far towards the camera, where all weapon arms are, a thrown weapon is aimed at a rider.
const BESIDE_THE_NECK: float = 0.10
const CLEAR_OF_THE_GROUND: float = 0.06
## Length of an arrow, and how deep it goes in.
const ARROW: float = 0.515
const DEEP: float = 0.07
## The target of a shot is in the picture this long before the arrow arrives.
const FIRST_LOOK: float = 0.05
## Somebody who ducks begins this long before the arrow is there, and is missed by this much.
const DUCK_LEAD: float = 0.18
const OVER_THE_HEAD: float = 0.07
## A spell from the sky begins this high; how much further than usual someone springs away from one, or from one that
## comes along the ground.
const SKY_HEIGHT: float = 1.42
## Seconds after the contact the sky is still in the picture.
const SKY_SEEN: float = 0.25
const ROOM_FOR_SPELLS: float = 0.10
## About how far away the camera stands during a blow.
const EYE: float = 4.6
## How much higher or lower than usual a shield is held at most, in arm lengths.
const MAX_RAISE: float = 0.7

var attacker: DuelActor = null
var target: DuelActor = null
var outcome: String = "hit"
var crit: bool = false
var lethal: bool = false
var contact: float = 0.0
var attack: DuelClip = null
## What the attacker does from the contact on when the blow is stopped; null when the attack swings through.
var rebound: DuelClip = null
## What the target does shortly before the contact, and when it starts.
var brace: DuelClip = null
var brace_at: float = 0.0
## What the target does from the contact on; null when it simply goes on with `brace`.
var reaction: DuelClip = null

## The attacker shoots: `release` is when the arrow leaves, `flight` how it lies at that moment and when it arrives.
var shot: bool = false
var release: float = 0.0
var flight: Array[Transform3D] = []
## The attacker throws a weapon that turns over once on its way.
var tumbles: bool = false
## What the attacker casts, see DuelSpells; empty for an arrow. `long`: from the origin of what flies to its point.
var spell: Dictionary = {}
var long: float = ARROW
## Where a spell meets the target; `flight` may end on the ground before it.
var struck: Vector3 = Vector3.ZERO
## The camera shows both fighters again after a shot.
var wide: bool = false

var _seen: float = 0.0
## How a thrown weapon lies in the hand that lets it go.
var _held: Basis = Basis.IDENTITY


class _Line:
	## One fighter's clips: [starting time, clip, pose at the start].
	var actor: DuelActor = null
	var parts: Array[Array] = []

	func add(time: float, clip: DuelClip) -> void:
		if clip != null:
			parts.append([time, clip, actor.current_pose() if parts.is_empty() else pose_at(time)])

	func pose_at(time: float) -> DuelPose:
		var out: DuelPose = actor.current_pose()
		for part: Array in parts:
			if time >= float(part[0]) or part == parts[0]:
				var clip: DuelClip = part[1]
				if time - float(part[0]) >= clip.length:
					out.copy_from(actor.guard_pose())
				elif time >= float(part[0]):
					clip.sample(time - float(part[0]), part[2], actor.guard_pose(), out)
		return out

var _attacker_line: _Line = _Line.new()
var _aimed_at: Vector3 = Vector3.ZERO
var _target_line: _Line = _Line.new()
var _foreseen: Dictionary = {}
var _expected: PackedFloat64Array = PackedFloat64Array()
var _posed: bool = false
## Awaited before each further fitting, see plan_gradually().
var _pace: Callable = Callable()


## `gradually`: leave the planning to plan_gradually().
func _init(from: DuelActor, to: DuelActor, what: String, critical: bool, kills: bool, gradually: bool = false) -> void:
	attacker = from
	target = to
	outcome = what
	crit = critical
	lethal = kills and what == "hit"
	_attacker_line.actor = attacker
	_target_line.actor = target
	if not gradually:
		_plan()


## Fitting a blow of a rider or a wyvern takes longer than a frame. `pace` is awaited between two fittings and may let
## a frame go by, in which the fighters go on standing in guard.
func plan_gradually(pace: Callable) -> void:
	_pace = pace
	await _plan()
	_pace = Callable()
	# They have moved a little since the planning began. The blow starts from where they are now.
	for line: _Line in [_attacker_line, _target_line]:
		if not line.parts.is_empty():
			line.parts[0][2] = line.actor.current_pose()


func _breathe() -> void:
	if _pace.is_valid():
		await _pace.call()


func _plan() -> void:
	if crit and attacker.beast != null:
		attacker.beast.plan(self)
		_attacker_line.add(0.0, attack)
		_target_line.add(brace_at, brace)
		_target_line.add(contact, reaction)
		return
	var climbs: bool = DuelStyles.is_mounted(target.style) and not DuelStyles.is_mounted(attacker.style) and outcome == "hit"
	attacker.beside = PAST_THE_HORSE if climbs else 0.0
	attacker.upward = DuelStyles.is_mounted(target.style) and not DuelStyles.is_mounted(attacker.style)
	shot = attacker.shoots()
	tumbles = attacker.throws and not DuelStyles.is_pole(attacker.style)
	if shot:
		_plan_shot()
		attacker.restore()
		target.restore()
		return
	# A pole critical breaks the guard at contact. Fit against that guard and the actual recoil.
	var pole_hit: bool = crit and outcome == "hit" and DuelStyles.is_pole(attacker.style) and not DuelStyles.is_mounted(attacker.style)
	# Horse critical: a parry or evasion needs the shorter stride and the old rebound phase.
	var horse: bool = crit and attacker.style in [DuelStyles.RIDER, DuelStyles.RIDER_SWORD]
	var other: bool = attacker.other_way
	if horse:
		attacker.other_way = outcome != "hit"
	if outcome == "block":
		await _fit_block()
	else:
		brace = _giving_way(DuelClips.caught(target.style, crit and attacker.style in [DuelClips.SWORD, DuelClips.AXE, DuelClips.GREATAXE], crit and attacker.rig.key == "oswin" and outcome == "hit"))
		if pole_hit and not climbs:
			DuelPoleClips.brace_for_point(brace, target.style)
		# Horse critical: close the guard before fitting to the rider.
		if horse and outcome == "hit" and target.style in [DuelStyles.RIDER, DuelStyles.RIDER_SWORD]:
			brace = DuelMountClips.braced(attacker.style == DuelStyles.RIDER_SWORD and target.style == DuelStyles.RIDER_SWORD)
		await _fit_attack(_body_front(), ["head", "chest", "hips"], _leeway())
	contact = attack.time_of(&"contact")
	_attacker_line.add(0.0, attack)
	match outcome:
		"block":
			if crit and attacker.style == DuelStyles.WYVERN:
				rebound = DuelWingClips.rebound(attacker.style, attack.approach, _attacker_line.pose_at(contact) as DuelWingPose)
			else:
				rebound = attacker.rebound(attack)
			_attacker_line.add(contact, rebound)
			brace_at = contact - DuelClips.BLOCK_LEAD
		"miss":
			brace_at = contact - DuelClips.DODGE_LEAD
			await _breathe()
			brace = _giving_way(DuelClips.dodge(_room_to_dodge(), target.style))
			if crit and (DuelStyles.is_pole(attacker.style) or DuelStyles.is_pole(target.style)):
				# A long weapon is slow to go: whoever got out of its way comes back when it does.
				brace.pause(DuelClips.DODGED, attack.time_of(&"free") - contact - DODGED_LONG_ENOUGH)
			elif attack.impact in [&"pierce", &"rise"] and not DuelStyles.is_mounted(target.style):
				# The sword stays out through the finish. Wait for the rear boot to catch before stepping back in.
				brace.pause(DuelClips.DODGED, 0.21)
			elif DuelStyles.is_pole(target.style) and not DuelStyles.is_pole(attacker.style) and not DuelStyles.is_mounted(target.style):
				brace.pause(DuelClips.DODGED, WAIT_WITH_THE_SHAFT)
		_:
			brace_at = contact - DuelClips.caught_lead(target.style)
			if lethal:
				reaction = DuelClips.death(crit, target.style, attack.impact)
				if attacker.style == DuelStyles.RIDER_SWORD and target.style == DuelStyles.WYVERN:
					if crit and outcome == "hit":
						DuelWingClips.clear_pass(reaction, target.rig.mount.size)
					else:
						DuelWingClips.other_side(reaction, FLOWN_BY)
				elif attacker.style == DuelStyles.RIDER_SWORD and DuelStyles.is_mounted(target.style):
					DuelMountClips.duck(reaction, GONE_BY)
				_bend_neck(reaction)
			else:
				reaction = _giving_way(DuelClips.heavy_hit(target.style, attack.impact) if crit else DuelClips.flinch(target.style))
	if DuelStyles.is_pole(target.style) and not DuelStyles.is_pole(attacker.style) and not lethal and not DuelStyles.is_mounted(target.style):
		# A long weapon would sweep whoever stands close: it comes back when the other one is away.
		if outcome == "block":
			brace.pause(DuelClips.BLOCK_LEAD + BEFORE_THE_SHAFT, WAIT_WITH_THE_SHAFT)
		elif reaction != null and attack.impact not in [&"pierce", &"chop"]:
			# On an uppercut the raised sword stays in the path of the returning shaft a little longer.
			reaction.pause(LANDED if crit else BEFORE_THE_SHAFT, WAIT_WITH_THE_SHAFT + (0.08 if attack.impact == &"rise" else 0.0))
	if target.beast != null and target.style in [DuelClips.AXE, DuelClips.GREATAXE] and outcome == "hit" and not crit:
		DuelBeastClips.clear_axe(reaction, lethal)
	if pole_hit and not climbs:
		DuelPoleClips.drive_back(reaction, lethal, attack.moments.has(&"pin"), target.style)
	# Horse critical: the force that clears the saddle comes from the attacking weapon.
	if horse and reaction != null and target.style in [DuelStyles.RIDER, DuelStyles.RIDER_SWORD]:
		reaction = DuelMountClips.struck(attacker.style == DuelStyles.RIDER_SWORD, lethal, attack.moments.has(&"plunge"))
	if crit and attacker.style == DuelStyles.WYVERN and reaction != null:
		DuelWingClips.struck(reaction, target.style, lethal, attacker.rig.key != "vexis") # Wyvern impact.
	_target_line.add(brace_at, brace)
	_target_line.add(contact, reaction)
	if outcome == "hit":
		await _follow_the_recoil()
		_turn_in()
		attack.keep_ground = lethal and attack.moments.has(&"withdraw") and attacker.beside == 0.0
		# Pole finish belongs to the last fit, after following the recoil.
		if pole_hit:
			if climbs:
				DuelPoleClips.clear_saddle(attack)
			if lethal:
				DuelPoleClips.finish(attack, attacker.style)
		# Horse critical: change the recovery only once the strike fits.
		if horse and lethal:
			DuelMountClips.finish(attack)
		if crit and lethal and attacker.style == DuelStyles.WYVERN:
			DuelWingClips.finish(attack)
	attacker.other_way = other
	attacker.restore()
	target.restore()


## A horse steps out of the way of another one: a rider with a sword comes by on the far side, all others on the near one.
func _giving_way(clip: DuelClip) -> DuelClip:
	if attacker.style == DuelStyles.RIDER_SWORD and target.style == DuelStyles.WYVERN:
		if crit and outcome == "hit":
			DuelWingClips.clear_pass(clip, target.rig.mount.size)
		else:
			DuelWingClips.other_side(clip)
	elif attacker.style == DuelStyles.RIDER_SWORD and DuelStyles.is_mounted(target.style):
		DuelMountClips.other_side(clip)
		DuelMountClips.duck(clip)
	_bend_neck(clip)
	return clip


func _bend_neck(clip: DuelClip) -> void:
	if target.style == DuelStyles.WYVERN and DuelStyles.is_mounted(attacker.style):
		if attacker.style == DuelStyles.RIDER_SWORD and not (crit and outcome == "hit"):
			DuelWingClips.bend_away(clip, target.rig.mount.size, -1.7, 40.0)
		else:
			DuelWingClips.bend_away(clip, target.rig.mount.size, 1.0, 60.0 if crit and attacker.style == DuelStyles.WYVERN else 0.0)


## A shot: nobody comes closer. The arrow is aimed at the body, the shield or the weapon that will be there when it
## arrives, or, if it is to miss, just over someone who ducks.
func _plan_shot() -> void:
	var stop: Vector3 = Vector3.ZERO
	var lead: float = 0.0
	long = attacker.arrow_long
	if DuelStyles.is_magic(attacker.style):
		spell = DuelSpells.named(attacker.spell)
		long = 0.0
	match outcome:
		"block":
			brace = DuelClips.block(target.rig.has_shield, target.style)
			lead = DuelClips.BLOCK_LEAD
			target.solve_clip(brace, lead)
			stop = target.guard_mark()
			if DuelStyles.is_bow(attacker.style) and not target.rig.has_shield:
				# The point stops on the near face of the shaft, before the chest behind it.
				stop -= attacker.facing() * 0.02
		"miss" when not _flies():
			brace = DuelClips.dodge(ROOM_FOR_SPELLS, target.style)
			lead = DuelClips.DODGE_LEAD
			stop = Vector3(target.position.x, 0.02, 0.0)
		"miss":
			brace = DuelClips.duck(target.style)
			lead = DUCK_LEAD
			stop = _over_the_head()
		_:
			brace = DuelClips.caught(target.style)
			lead = DuelClips.caught_lead(target.style)
			# Physical criticals meet the guard. Only a rider has to make room before contact.
			if crit and spell.is_empty():
				brace = DuelArrow.brace_for(target, lead)
			stop = _body_front()
			if attacker.throws and target.rig.mount != null and target.style != DuelStyles.WYVERN:
				# Past the neck of the horse, on the side of the arm that threw.
				stop = _on_the_surface(stop + Vector3(0.0, 0.07 * target.rig.height if crit else 0.0, BESIDE_THE_NECK))
			elif crit and spell.is_empty():
				var rim: bool = target.rig.has_shield and target.style == DuelStyles.SWORD
				stop = _on_the_surface(stop + (Vector3(0, 0.075, 0.115) * target.rig.size if rim else Vector3(0, 0.025, 0)))
	var near: bool = absf(attacker.position.x - target.position.x) < 2.0
	var time: float = maxf(absf(stop.x - attacker.position.x) - 0.6, 0.2) / speed()
	var deep: float = DEEP if outcome == "hit" else (DEEP * 0.4 if outcome == "block" and target.rig.has_shield else 0.0)
	if not spell.is_empty():
		deep = 0.0
	struck = stop
	var aim: Vector2 = Vector2.ZERO
	if not _flies():
		time = _plan_detour(stop)
	for _pass: int in range(5 if _flies() else 0):
		# Physical criticals need the same fighter and ending on every fitting pass.
		if crit and spell.is_empty():
			attack = DuelArrow.critical(attacker, time, aim, near, lethal)
		else:
			attack = DuelClips.throw(attacker.style, crit, time, aim) if attacker.throws else DuelClips.shot(attacker.style, crit, time, aim, attacker.other_way, near, lethal, attacker.spell, attacker.rig.key)
		release = attack.time_of(&"release")
		attacker.solve_clip(attack, release)
		var arrow: Transform3D = attacker.arrow_at(attacker.probed_pose()) if spell.is_empty() else Transform3D(Basis.IDENTITY, attacker.focus())
		if tumbles:
			_plan_tumble(arrow, stop)
			break
		var way: Vector3 = (stop - arrow.origin).normalized()
		flight = [Transform3D(Basis(DuelPose.aim(way, Vector3.UP)), arrow.origin)]
		flight.append(Transform3D(flight[0].basis, stop - way * (long - deep)))
		var off: Vector2 = _slope(way) - (_slope(arrow.basis.y) if spell.is_empty() else aim)
		_held = arrow.basis
		if off.length() < 0.004:
			break
		aim += off
	if not _flies():
		aim = Vector2(0.0, 0.42 if spell["path"] == DuelSpells.SKY else -0.30)
		attack = DuelClips.shot(attacker.style, crit, time, aim, attacker.other_way, near, lethal, attacker.spell, attacker.rig.key)
		release = attack.time_of(&"release")
	contact = attack.time_of(&"contact")
	_attacker_line.add(0.0, attack)
	brace_at = maxf(contact - lead, 0.0)
	if lethal and attacker.style == DuelStyles.SHORTBOW and attack.moments.has(&"take"):
		DuelBowClips.last_shot(attack)
	if outcome == "hit":
		reaction = DuelClips.death(crit, target.style) if lethal else (DuelClips.heavy_hit(target.style) if crit else DuelClips.flinch(target.style))
		if crit and not spell.is_empty(): # Caster recoil.
			DuelMagicClips.impact(reaction, attacker.spell, target.style, lethal)
		if DuelStyles.is_pole(target.style) and not DuelStyles.is_mounted(target.style) and not lethal:
			DuelPoleClips.from_afar(brace, reaction)
		# The shaft drives a light body back, a heavy one takes the load on a knee.
		if crit and spell.is_empty():
			DuelArrow.receive(self)
	_target_line.add(brace_at, brace)
	_target_line.add(contact, reaction)
	if outcome == "hit" and not spell.is_empty():
		# It bursts on the body as the held picture shows it, already giving way.
		solve(contact + HELD)
		if crit and attacker.spell == DuelSpells.MIASMA: # Catch the rising mist at the belt.
			struck = target.bone("hips") - attacker.facing() * target.rig.height * 0.18
		struck = _on_the_surface(struck)
		if spell["path"] != DuelSpells.GROUND:
			flight[1].origin = struck


## A weapon that turns over: it leaves the hand as it is held and arrives with its edge at `stop`, or, if it is to miss,
## passes above it with all of its length.
func _plan_tumble(from: Transform3D, stop: Vector3) -> void:
	var ahead: Vector3 = attacker.facing()
	var lies: Basis = Basis(DuelPose.aim((Vector3.UP + ahead * 0.55).normalized(), ahead))
	var edge: Vector3 = Vector3(0.0, long * HEAD_OF_IT, attacker.rig.blade_width * 0.5)
	if outcome == "miss":
		edge = Vector3(0.0, long * MIDDLE_OF_IT, 0.0)
		stop.y += long * MIDDLE_OF_IT
	elif outcome == "hit":
		stop += ahead * EDGE_DEEP
	# The lower the mark, the flatter it arrives: the handle stays above the ground.
	var slope: float = 0.55
	while (stop - lies * edge).y < CLEAR_OF_THE_GROUND and slope < 6.0:
		slope += 0.15
		lies = Basis(DuelPose.aim((Vector3.UP + ahead * slope).normalized(), ahead))
	flight = [from, Transform3D(lies, stop - lies * edge)]


## Whether what is sent goes straight from the hand to the target.
func _flies() -> bool:
	return spell.is_empty() or spell["path"] == DuelSpells.BOLT


## The way of a spell that comes from the sky or along the ground, and the time it takes.
func _plan_detour(stop: Vector3) -> float:
	var ahead: Vector3 = attacker.facing()
	var from: Vector3 = Vector3(attacker.position.x, 0.0, 0.0) + ahead * 0.45
	var to: Vector3 = Vector3(stop.x, 0.0, 0.0) - ahead * 0.06
	var time: float = 0.0
	if spell["path"] == DuelSpells.SKY:
		to = stop
		from = Vector3(stop.x, SKY_HEIGHT, 0.0) - ahead * (0.75 if spell["form"] == "rock" else 0.05)
		time = float(spell["takes"]) * (1.25 if crit else 1.0)
	else:
		time = maxf(absf(to.x - from.x), 0.5) / speed()
	var lies: Basis = Basis(DuelPose.aim((to - from).normalized(), Vector3.BACK))
	flight = [Transform3D(lies, from), Transform3D(lies, to)]
	return time


## The closest place to `stop`, along the stage, that is on the body of the target in the last solved pose.
func _on_the_surface(stop: Vector3) -> Vector3:
	for _pass: int in range(4):
		var gap: float = INF
		for part: String in ["head", "chest", "hips"]:
			gap = minf(gap, target.rig.distance_to(part, target.transform.affine_inverse() * stop))
		if gap == INF or absf(gap) < 0.005:
			break
		stop += attacker.facing() * clampf(gap, -DEPTH, DEPTH)
	return stop


## Metres per second of what flies.
func speed() -> float:
	if attacker.throws:
		return SPEED_THROWN_CRITICAL if crit else SPEED_THROWN
	if spell.is_empty():
		return SPEED_CRITICAL if crit else SPEED
	return float(spell.get("speed_critical" if crit else "speed", SPEED))


## How far a direction leads to the attacker's left and up for every metre ahead.
func _slope(way: Vector3) -> Vector2:
	var own: Vector3 = attacker.transform.basis.inverse() * way
	return Vector2(own.x, own.y) / maxf(own.z, 0.2)


## Where the arrow is `time` after the start of the attack; before the release and after the contact it keeps its line.
func arrow_at(time: float) -> Transform3D:
	var way: float = (time - release) / maxf(contact - release, 0.001)
	if tumbles:
		way = clampf(way, 0.0, 1.0)
		var middle: Vector3 = Vector3(0.0, long * MIDDLE_OF_IT, 0.0)
		var turned: Basis = Basis(Vector3.UP.cross(attacker.facing()), TAU * way) * Basis(flight[0].basis.get_rotation_quaternion().slerp(flight[1].basis.get_rotation_quaternion(), way))
		var lower: Vector3 = (flight[0] * middle).lerp(flight[1] * middle, way) - turned * middle
		# Neither end goes through the ground while it turns.
		lower.y += maxf(0.0, CLEAR_OF_THE_GROUND * 0.5 - minf(lower.y, lower.y + turned.y.y * long))
		return Transform3D(turned, lower)
	if attacker.throws:
		# Out of the hand it swings into the line of its flight.
		var lies: Quaternion = _held.get_rotation_quaternion().slerp(flight[0].basis.get_rotation_quaternion(), clampf(way * 4.0, 0.0, 1.0))
		return Transform3D(Basis(lies), flight[0].origin.lerp(flight[1].origin, way))
	if crit and not spell.is_empty(): # Caster timing, also sampled by the camera.
		return DuelMagicClips.travel(attacker.spell, flight[0], flight[1], way, struck, outcome == "hit")
	return Transform3D(flight[0].basis, flight[0].origin.lerp(flight[1].origin, way))


## Which way it flies.
func flies_to() -> Vector3:
	var middle: Vector3 = Vector3(0.0, long * MIDDLE_OF_IT, 0.0)
	return (flight[1] * middle - flight[0] * middle).normalized()


## Right above the highest point of someone who ducks.
func _over_the_head() -> Vector3:
	target.solve_clip(brace, DUCK_LEAD)
	var top: float = 0.0
	var front: float = -INF
	var ahead: float = target.facing().x
	for q: Vector3 in target.outline(["head", "chest"]):
		top = maxf(top, q.y)
		front = maxf(front, q.x * ahead)
	# A missed javelin starts falling as soon as the point passes. Allow for the drop
	# until the butt has gone over the rider as well.
	if not crit and attacker.throws and not tumbles and target.style == DuelStyles.WYVERN:
		var past: float = long / speed()
		top += 0.5 * DuelArrow.GRAVITY * past * past
	# At a rider it comes from below, and he leans far forward: it has to be high enough where it meets him first.
	return Vector3(front * ahead if target.rig.mount != null else target.position.x, top + OVER_THE_HEAD, 0.0)


## The arm lifts the shield and the chest turns it to where the blow comes in, as far as they can; the blow is tipped
## for the rest.
func _fit_block() -> void:
	if not target.rig.has_shield:
		brace = _giving_way(DuelClips.block(false, target.style))
		var on: Vector3 = _guard_front()
		attack = attacker.fitted_attack(crit, on, false, false, _leeway())
		if attack.thrust and not DuelStyles.is_pole(attacker.style) and not DuelStyles.is_mounted(attacker.style):
			on += attacker.facing() * PAST_THE_SHAFT
			attack = attacker.fitted_attack(crit, on, false, false, _leeway())
		# Whoever stands close behind the own shaft is not to have the stopped blade in the head all the same.
		for _pass: int in range(5):
			await _breathe()
			var deep: float = _depth_in_body()
			if deep <= STOPPED_IN_FRONT:
				break
			on -= attacker.facing() * (deep - STOPPED_IN_FRONT + 0.01)
			attack = attacker.fitted_attack(crit, on, false, false, _leeway())
		return
	# Between two riders the sword comes over the neck of the horse, so the shield goes up to it.
	var least: float = OVER_THE_NECK if attacker.style == DuelStyles.RIDER_SWORD and DuelStyles.is_mounted(target.style) else -MAX_RAISE
	var up: float = maxf(0.0, least)
	var across: float = 0.0
	for _pass: int in range(6):
		await _breathe()
		brace = _giving_way(DuelClips.block(true, target.style, up, across))
		var stop: Vector3 = _guard_front()
		attack = attacker.fitted_attack(crit, stop, true, false)
		attacker.solve_clip(attack, attack.time_of(&"contact"))
		var off: Vector3 = target.transform.basis.inverse() * (attacker.strike_mark(attack) - stop)
		var leeway: Vector2 = _shield_leeway()
		var missing: Vector2 = Vector2(off.x, off.y) - Vector2(off.x, off.y).clamp(-leeway, leeway)
		if missing.length() < 0.005:
			break
		up = clampf(up + missing.y / target.rig.arm_length(), least, MAX_RAISE)
		across = clampf(across - missing.x / (target.rig.arm_length() * 0.8), -0.5, 1.5)
	brace = _giving_way(DuelClips.block(true, target.style, up, across))
	var over_the_neck: bool = least > 0.0
	await _fit_attack(_guard_front() + (Vector3.UP * OVER_THE_NECK * 0.6 if over_the_neck else Vector3.ZERO), ["shield"], 0.02 if over_the_neck else _shield_leeway().y)
	if over_the_neck:
		attack = attacker.fitted_attack(crit, _aimed_at + attacker.facing() * INTO_THE_BLADE, true, false, 0.02)


## How much further the point of a sweeping lance may go. It passes a slim body on the side, and going on until it
## touches would leave half of it sticking out behind.
func _room_behind() -> float:
	if attack.thrust or not DuelStyles.is_pole(attacker.style) or DuelStyles.is_mounted(target.style) or DuelStyles.is_mounted(attacker.style):
		return INF
	return BEHIND_THE_BODY - (attacker.bone("weapon_tip") - target.bone("chest")).dot(attacker.facing())


## How deep the blade is in the target's body in the moment of the contact, both as planned so far.
func _depth_in_body() -> float:
	target.solve_clip(brace, DuelClips.BLOCK_LEAD)
	attacker.solve_clip(attack, attack.time_of(&"contact"))
	var back: Transform3D = target.transform.affine_inverse()
	var fist: Vector3 = attacker.bone("hand_" + attacker.rig.weapon_side)
	var tip: Vector3 = attacker.bone("weapon_tip")
	var deep: float = 0.0
	for i: int in range(17):
		for part: String in ["head", "chest", "hips"]:
			deep = maxf(deep, -target.rig.distance_to(part, back * fist.lerp(tip, i / 16.0)))
	return deep


## Aims the attack at `stop`, then goes on until the weapon really touches one of these parts, round as they are. If
## going on only leads past them, the closest one stays.
func _fit_attack(stop: Vector3, parts: Array[String], leeway: float) -> void:
	var on: Vector3 = stop
	var closest: float = INF
	for i: int in range(4):
		if i > 0 and _pace.is_valid():
			await _breathe()
			# Back into the pose the caller measured, in case a frame has gone by.
			target.solve_clip(brace, DuelClips.BLOCK_LEAD if outcome == "block" else DuelClips.caught_lead(target.style))
		var clip: DuelClip = attacker.fitted_attack(crit, on, outcome == "block", outcome != "block", leeway)
		attacker.solve_clip(clip, clip.time_of(&"contact"))
		var gap: float = INF
		for q: Vector3 in attacker.outline(["weapon"]):
			for part: String in parts:
				gap = minf(gap, target.rig.distance_to(part, target.transform.affine_inverse() * q))
		if i > 0 and gap >= closest:
			return
		attack = clip
		_aimed_at = on
		closest = gap
		if gap <= -0.6 * TOUCH or gap == INF:
			return
		var further: float = minf(gap + TOUCH, _room_behind())
		if further <= 0.0:
			return
		on += attacker.facing() * further


## The body gives way in the very moment of the blow, and that is the picture that is held: the weapon goes as much
## deeper as it takes to still touch it there.
func _follow_the_recoil() -> void:
	var before: Vector3 = _aimed_at
	var closest: float = INF
	for _pass: int in range(4):
		await _breathe()
		solve(contact + HELD)
		attacker.solve_clip(attack, contact)
		var gap: float = INF
		var back: Transform3D = target.transform.affine_inverse()
		for q: Vector3 in attacker.outline(["weapon"]):
			for part: String in ["head", "chest", "hips"]:
				gap = minf(gap, target.rig.distance_to(part, back * q))
		var along: float = _along_the_blade()
		# An edge only has to land, a point has to go in; from or up to the saddle all goes faster and lands deeper.
		var depth: float = TOUCH if attack.thrust or DuelStyles.is_mounted(attacker.style) else -0.005
		if attacker.style == DuelStyles.SWORD:
			depth = maxf(depth, 0.01)
		if attacker.rig.size > DuelMount.GIANT:
			depth = maxf(depth, INTO_THE_SMALL)
		# A tall swordsman cuts down over the brow. Let the edge follow the head as it rocks away.
		if not crit and attacker.style == DuelStyles.SWORD and attacker.rig.size > target.rig.size:
			depth = maxf(depth, DEPTH * (attacker.rig.size - target.rig.size) + TOUCH)
		if DuelStyles.is_mounted(target.style):
			depth = INTO_THE_SADDLE
		var over: float = minf(gap + depth, _room_behind())
		if over <= 0.0 or gap == INF:
			break
		if along >= closest:
			# It goes past the side of a slim body: further on it would only miss by more.
			_aim_again(before)
			break
		closest = along
		before = _aimed_at
		_aim_again(_aimed_at + attacker.facing() * minf(over + 0.01, GIVES_WAY))


## A wide swing can pass beside a narrow chest even after the full step. Turn the shoulders in with the cut.
func _turn_in() -> void:
	if attack.thrust or DuelStyles.is_mounted(attacker.style) or DuelStyles.is_mounted(target.style):
		return
	solve(contact)
	var gap: float = _along_the_blade()
	if gap <= DEPTH or gap == INF:
		return
	var edge: Vector3 = attacker.bone("weapon_tip").lerp(attacker.bone("weapon_base"), 0.5)
	var across: float = (attacker.transform.basis.inverse() * (target.bone("chest") - edge)).x
	var reach: float = maxf(absf(edge.x - attacker.bone("chest").x), 0.3)
	attack.swerve = clampf(rad_to_deg(clampf(across, -gap, gap) / reach), -8.0, 8.0)


## How far the attacker's blade is from the target's body, in the last solved poses; negative inside. The corners alone do
## not tell: once the point is through, only the middle of a long blade is in the body.
func _along_the_blade() -> float:
	var out: float = INF
	var back: Transform3D = target.transform.affine_inverse()
	var tip: Vector3 = back * attacker.bone("weapon_tip")
	var base: Vector3 = back * attacker.bone("weapon_base")
	for i: int in range(9):
		for part: String in ["head", "chest", "hips"]:
			out = minf(out, target.rig.distance_to(part, tip.lerp(base, float(i) / 8.0)))
	return out


func _aim_again(at: Vector3) -> void:
	_aimed_at = at
	attack = attacker.fitted_attack(crit, _aimed_at, false, true, _leeway())
	_attacker_line.parts[0][1] = attack
	# A charge that goes further also arrives later, and the target waits for it.
	var later: float = attack.time_of(&"contact") - contact
	contact += later
	brace_at += later
	for part: Array in _target_line.parts:
		part[0] = float(part[0]) + later


## How far beside and above the middle of the shield a blow may land, in the last solved pose of the target.
func _shield_leeway() -> Vector2:
	var box: AABB = AABB(target.guard_mark(), Vector3.ZERO)
	for q: Vector3 in target.outline(["shield"]):
		box = box.expand(q)
	return Vector2(box.size.z, box.size.y) * 0.5 * SHIELD_FACE


## Where the target's shield or weapon will be when it meets the blow. A point is not stopped by a shaft: it slides
## along and past it, and is beaten aside.
func _guard_front() -> Vector3:
	target.solve_clip(brace, DuelClips.BLOCK_LEAD)
	var mark: Vector3 = target.guard_mark()
	if DuelStyles.is_pole(attacker.style) and not target.rig.has_shield:
		mark += attacker.facing() * (PAST_THE_SHAFT + (INTO_THE_BLADE if DuelStyles.is_mounted(target.style) else 0.0))
		if DuelStyles.is_mounted(attacker.style):
			# The horse needs room to turn in front of a long weapon.
			mark -= attacker.facing() * ROOM_TO_TURN
	elif attacker.style == DuelStyles.RIDER_SWORD and not target.rig.has_shield:
		mark += attacker.facing() * INTO_THE_BLADE
		if DuelStyles.is_mounted(target.style):
			var shaft: Vector3 = (target.bone("weapon_tip") - target.bone("weapon_base")).normalized()
			mark += shaft * (OVER_THE_NECK / maxf(shaft.y, 0.4))
	return mark


func _leeway() -> float:
	if attacker.beast != null and outcome == "hit" and not DuelStyles.is_mounted(target.style):
		# The axe stays at shoulder height, clear of the animal.
		return 0.0
	if crit and outcome == "hit" and not DuelStyles.is_mounted(target.style) and (attacker.rig.key == "oswin" or DuelClips.greatsword(attacker.rig.key) or DuelClips.leads_with_point(attacker.rig.key)):
		return 0.035 * target.rig.height
	return (LEEWAY_MOUNTED if DuelStyles.is_mounted(target.style) and (outcome == "hit" or DuelStyles.is_mounted(attacker.style)) else LEEWAY) * target.rig.height


## Where an unprotected target's body is met by the blow.
func _body_front() -> Vector3:
	target.solve_clip(brace, DuelClips.caught_lead(target.style))
	var forward: float = attacker.facing().x
	var front: float = INF
	for q: Vector3 in target.outline(["chest"]):
		front = minf(front, q.x * forward)
	# From saddle to saddle the sword goes for the shoulder, or the neck of the horse would hide it.
	var up: float = 0.24 if attacker.style == DuelStyles.RIDER_SWORD and DuelStyles.is_mounted(target.style) else 0.10
	var depth: float = DEPTH
	var near_side: float = 0.0
	if crit and outcome == "hit" and not DuelStyles.is_mounted(target.style):
		if attacker.rig.key == "oswin":
			up = 0.065
			near_side = 0.065
			depth = 0.035
		elif DuelClips.leads_with_point(attacker.rig.key):
			up = -0.015
		elif DuelClips.greatsword(attacker.rig.key):
			depth = 0.065
	return Vector3((front + depth) * forward, target.bone("chest").y + up * target.rig.height, near_side)


## The compass direction a blow is watched from, in degrees: more from behind the one who strikes.
static func watched_from(attacker_side: float, critical: bool = false) -> float:
	return -26.0 * attacker_side if critical else 10.0 - 5.0 * attacker_side


## How much further than usual the target has to spring back so that light shows between it and the weapon,
## as seen by the camera.
func _room_to_dodge() -> float:
	var side: float = attacker.facing().x
	var angle: float = deg_to_rad(watched_from(side, crit))
	var forward: Vector3 = Vector3(cos(angle), 0.0, -sin(angle)) * side
	var near: Vector3 = Vector3(sin(angle), 0.0, cos(angle))
	var wanted: float = (0.05 if DuelStyles.is_mounted(target.style) else 0.0) + clampf(attacker.rig.blade_width, DAYLIGHT, 0.20) + (0.05 if crit else 0.02) + (0.05 if DuelStyles.is_pole(attacker.style) else 0.0)
	if attacker.style == DuelStyles.RIDER_SWORD and DuelStyles.is_mounted(target.style):
		# The level cut ends right before the nose of the other horse.
		wanted += 0.20
	var reaches: PackedFloat32Array = PackedFloat32Array()
	for i: int in range(-6, 13):
		attacker.solve_clip(attack, contact + float(i) / 60.0)
		var reach: float = -INF
		for q: Vector3 in attacker.outline(["weapon"]):
			reach = maxf(reach, _as_seen(q, forward, near))
		reaches.append(reach)
	var more: float = 0.0
	for _pass: int in range(3):
		var clip: DuelClip = _giving_way(DuelClips.dodge(more, target.style))
		var gap: float = INF
		for i: int in range(-6, 13):
			target.solve_clip(clip, contact + float(i) / 60.0 - brace_at)
			for q: Vector3 in target.outline():
				gap = minf(gap, _as_seen(q, forward, near) - reaches[i + 6])
		more = maxf(more + wanted - gap, -0.10)
		if absf(wanted - gap) < 0.01:
			break
	return more


## How far along `forward` a point appears: what is near the camera, like the end of a long weapon swung round on this
## side, looks further out than it is.
static func _as_seen(q: Vector3, forward: Vector3, near: Vector3) -> float:
	return q.dot(forward) * EYE / (EYE - q.dot(near))


## Poses both fighters as they will be `time` after the start of the attack (for looking ahead).
func solve(time: float) -> void:
	attacker.solve_pose(_attacker_line.pose_at(time))
	target.solve_pose(_target_line.pose_at(time))


## The camera travels with the last step. A projectile takes the picture with it at release instead.
func rush_at() -> float:
	return attack.time_of(&"push", maxf(0.0, contact - 0.26))


## During the return add one prepared outline at a time. Live fitting takes
## care of any gaps when animation speed skips over a sample.
func recovery() -> PackedVector3Array:
	if _seen > time() + 0.30:
		return PackedVector3Array()
	var known: Array = _foreseen.get(_key(_seen), [])
	_seen += SAMPLE
	if known.is_empty():
		return PackedVector3Array()
	return (known[0] as PackedVector3Array) + (known[1] as PackedVector3Array)


## Outlines of both fighters at every moment up to `until` that has not been asked for yet, but no more than `most`
## moments at once.
func coming(until: float, most: int = 1000) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	until = minf(until, length())
	if shot and not wide and time() < release:
		# The one who aims has the picture until the arrow takes it along.
		until = minf(until, release)
	while _seen <= until and most > 0:
		most -= 1
		if _seen >= contact:
			foresee(_seen)
			out.append_array(in_view(_seen, _foreseen[_key(_seen)]))
		else:
			solve(_seen)
			_posed = true
			out.append_array(in_view(_seen))
		# From the contact on always the same moments, so that each is worked out only once.
		_seen = contact if _seen < contact and _seen + SAMPLE > contact else _seen + SAMPLE
	stand_again()
	return out


## Outlines at a moment from the contact on: [attacker, target, attacker's weapon and head, target's weapon and head].
## Each is worked out only once. Leaves the fighters in that pose: stand_again() puts them back.
func foresee(time: float) -> Array:
	var key: int = _key(time)
	if not _foreseen.has(key):
		solve(time)
		_posed = true
		var out: Array = [attacker.outline(DuelRig.OUTLINE), target.outline(DuelRig.OUTLINE)]
		for actor: DuelActor in [attacker, target] as Array[DuelActor]:
			out.append(actor.outline(["weapon"]))
			out.append(actor.outline(["head"]))
		if crit and attacker.beast != null:
			# The number also keeps clear of the leaping animal.
			var animal: PackedVector3Array = attacker.beast.predict(time)
			out[0].append_array(animal)
			out[2].append_array(animal)
		_foreseen[key] = out
	return _foreseen[key]


## Moments that will be asked for when the blow lands. prepare() works them out during the wind-up, so that the picture
## does not hang at the impact.
func expect(times: PackedFloat64Array) -> void:
	_expected = times


func prepare() -> void:
	var frames: float = maxf((contact - time()) * 60.0 - 1.0, 1.0)
	# The critical stamp is fitted live. Do not catch up a whole batch of
	# optional camera samples in the last frame of a double-speed throw.
	var count: int = 1 if crit and outcome == "hit" else maxi(ceili(float(_expected.size()) / frames), 1)
	for _i: int in range(count):
		if _expected.is_empty():
			break
		foresee(_expected[-1])
		_expected.remove_at(_expected.size() - 1)
	stand_again()


func stand_again() -> void:
	if _posed:
		_posed = false
		attacker.restore()
		target.restore()


func _key(time: float) -> int:
	return roundi((time - contact) * 10000.0)


## What the camera has to show at a moment, in the last solved poses. A shot goes from the one to the other, until the
## wide picture shows both again.
## `known`: from foresee(), instead of the last solved poses.
func in_view(time: float, known: Array = []) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	# At staff range keep the casting pose in the fit through the collapse.
	var close_cast: bool = crit and attacker.spell == DuelSpells.DARK and absf(attacker.position.x - target.position.x) < 2.8
	if not shot or wide or time <= release or close_cast:
		out.append_array(attacker.outline(DuelRig.OUTLINE) if known.is_empty() else known[0])
	if not spell.is_empty() and time <= release:
		# The light above the hand too, however high it is held.
		out.append(attacker.focus() + Vector3.UP * 0.20)
	if not shot or wide or time >= first_look():
		out.append_array(target.outline(DuelRig.OUTLINE) if known.is_empty() else known[1])
	if shot and time > release and time < contact:
		var arrow: Transform3D = arrow_at(time)
		out.append_array(PackedVector3Array([arrow.origin, arrow * Vector3(0.0, long, 0.0)]))
	if shot and not _flies() and spell["path"] == DuelSpells.SKY and time > release and time < contact + SKY_SEEN:
		out.append(flight[0].origin + Vector3.UP * 0.14)
	return out


## From when on the target belongs into the picture: something that does not come from the hand is looked for there.
func first_look() -> float:
	return contact - FIRST_LOOK if _flies() else release + 0.6 * (contact - release)


## Asks for the moments from `time` on again, for a new camera shot.
func look_from(time: float) -> void:
	_seen = maxf(0.0, time) if time < contact else contact + floorf((time - contact) / SAMPLE + 0.001) * SAMPLE


func looked_to() -> float:
	return _seen


## Time since the start of the attack, on the attacker's own clock.
func time() -> float:
	if attacker.is_playing(attack):
		return attacker.clip_time()
	if rebound != null and attacker.is_playing(rebound):
		return contact + attacker.clip_time()
	return length()


func length() -> float:
	var end: float = attack.length if rebound == null else contact + rebound.length
	# A fallen body stays as it is; the last key of its clip is far away.
	end = maxf(end, brace_at + brace.length)
	return maxf(end, contact + (reaction.time_of(&"still", reaction.length) if reaction != null else 0.0))
