class_name DuelClip
extends RefCounted
## A short performance: keys per pose channel plus named moments (contact, footfalls, ...).
##
## A clip never states where it starts. It continues from whatever pose the fighter has when it begins,
## and channels without keys keep breathing in the guard stance. A key value of null means "back to guard".
## Channels are keyed separately, so hips can lead, the chest can follow and the blade can arrive last.

enum { LINEAR, IN, IN_HARD, OUT, OUT_HARD, SMOOTH, OVERSHOOT, HOLD }

## How long a weapon that glances off a rider takes until it is on its way back.
const OUT_AGAIN: float = 0.28

var length: float = 0.0
var tracks: Dictionary = {}
var moments: Dictionary = {}
## What the face shows and from when on: [time, name]. See DuelRig.set_face().
var faces: Array[Array] = []
## Feet leave the ground only between two different foot keys; this is the height of that step.
var step_height: Dictionary = {}
## The blow goes in with its point and not with its edge.
var thrust: bool = false
## Direction of the blow for the receiving pose and the spray at contact.
var impact: StringName = &""
## An attack that may start before the feet are back in the guard: the hips wait for them until the steps are done.
var catches_up: bool = false
## Degrees the arms and the blade are tipped forward (or back) around the contact, for low and for tall opponents.
var tilt: float = 0.0
## Degrees the point of a thrust is turned sideways around the contact, so that it goes in and not past.
var swerve: float = 0.0
## Metres the whole fighter jumps into the blow, to reach somebody on a horse.
var leap: float = 0.0
## Seconds this lasts after the contact.
var stay_up: float = 0.0
## How far this attack goes to meet its target.
var approach: float = 0.0
## A decisive hit holds the last grounded pose until the victory clip takes over.
var keep_ground: bool = false


func key(time: float, values: Dictionary, easing: int = SMOOTH) -> DuelClip:
	for channel: StringName in values:
		if not tracks.has(channel):
			tracks[channel] = []
		(tracks[channel] as Array).append([time, values[channel], easing])
	length = maxf(length, time)
	return self


## Moves one foot ("foot_l" or "foot_r") through the air between two moments; it stays planted otherwise.
func step(foot: StringName, from_time: float, to_time: float, target: Variant, height: float = 0.05, easing: int = SMOOTH) -> DuelClip:
	key(from_time, {foot: &"stay"}, HOLD)
	key(to_time, {foot: target}, easing)
	(tracks[foot] as Array).back().append(height)
	return self


## Forgets everything about these channels, so that another performance can fill them in.
func without(channels: Array[StringName]) -> DuelClip:
	for channel: StringName in channels:
		tracks.erase(channel)
	return self


## Everything after `from` happens `by` seconds later; until then all stays as it was.
func pause(from: float, by: float) -> DuelClip:
	if by <= 0.0:
		return self
	for channel: StringName in tracks:
		var keys: Array = tracks[channel]
		for i: int in range(keys.size() - 1, -1, -1):
			if float(keys[i][0]) > from:
				keys[i][0] = float(keys[i][0]) + by
				if i > 0 and float(keys[i - 1][0]) <= from:
					keys.insert(i, [float(keys[i - 1][0]) + by, &"stay", HOLD])
	for moment: StringName in moments:
		if float(moments[moment]) > from:
			moments[moment] = float(moments[moment]) + by
	for f: Array in faces:
		if float(f[0]) > from:
			f[0] = float(f[0]) + by
	length += by
	return self


## Leads the way to a place `by` metres beside the straight line at a distance of `a`: hips and feet go there and come back
## along the same slant, so that feet on the ground still hold their place.
func beside(by: float, a: float) -> DuelClip:
	if by == 0.0:
		return self
	for channel: StringName in [&"hips", &"foot_l", &"foot_r"]:
		for k: Array in tracks.get(channel, []):
			if k[1] is Vector3:
				var v: Vector3 = k[1]
				k[1] = v + Vector3(by * clampf(v.z / maxf(a, 0.2), 0.0, 1.1), 0.0, 0.0)
	return self


## A blow that lands on a rider does not go on down through the horse: `hit`, the pose at the contact, is where the weapon
## leaves its way, and it comes out level on the near side.
func glance_off(hit: DuelPose) -> DuelClip:
	var from: float = time_of(&"contact")
	for channel: StringName in [&"hand_r", &"weapon"]:
		var kept: Array = []
		var before: int = 0
		for k: Array in tracks.get(channel, []):
			if float(k[0]) < from or float(k[0]) > from + OUT_AGAIN:
				kept.append(k)
				before += int(float(k[0]) < from)
		kept.insert(before, [from, hit.get(channel), LINEAR])
		tracks[channel] = kept
	var hand: Vector3 = hit.hand_r
	var clear: Array[Dictionary] = [
		{&"hand_r": Vector3(-0.62, maxf(hand.y, 0.12), 0.78), &"weapon": DuelPose.aim(Vector3(-0.62, 0.30, 0.72), Vector3(-0.72, 0.0, -0.62))},
		{&"hand_r": Vector3(-0.90, 0.0, 0.30), &"weapon": DuelPose.aim(Vector3(-0.86, 0.42, 0.10), Vector3(-0.10, 0.0, -1.0))}]
	for i: int in range(2):
		for channel: StringName in clear[i]:
			var keys: Array = tracks[channel]
			var after: int = 0
			while after < keys.size() and float(keys[after][0]) <= from + 0.06 + 0.09 * i:
				after += 1
			keys.insert(after, [from + 0.06 + 0.09 * i, clear[i][channel], LINEAR if i == 0 else OUT])
	moments.erase(&"lift")
	return self


func at(moment: StringName, time: float) -> DuelClip:
	moments[moment] = time
	length = maxf(length, time)
	return self


func face(name: StringName, from_time: float = 0.0) -> DuelClip:
	faces.append([from_time, name])
	return self


func face_at(time: float) -> StringName:
	var now: StringName = &"normal"
	for f: Array in faces:
		if time >= float(f[0]):
			now = f[1]
	return now


func time_of(moment: StringName, fallback: float = 0.0) -> float:
	return float(moments.get(moment, fallback))


## Writes the pose at `time` into `out`. `start` is the pose the clip began from, `guard` the live idle pose.
func sample(time: float, start: DuelPose, guard: DuelPose, out: DuelPose) -> void:
	if keep_ground:
		time = minf(time, time_of(&"withdraw"))
	for channel: StringName in out.channels():
		var home: Variant = guard.get(channel)
		if not tracks.has(channel):
			# Untouched channels ease from the starting pose into the guard.
			out.set(channel, DuelPose.mix(start.get(channel), home, smoothstep(0.0, 0.18, time)))
			continue
		var prev_value: Variant = start.get(channel)
		var prev_time: float = 0.0
		var value: Variant = null
		var done: bool = false
		for k: Array in tracks[channel]:
			var target: Variant = k[1]
			if target is StringName:
				target = prev_value
			elif target == null:
				target = home
			if time <= float(k[0]):
				var span: float = maxf(float(k[0]) - prev_time, 0.0001)
				var raw: float = clampf((time - prev_time) / span, 0.0, 1.0)
				var way: float = ease_value(raw, int(k[2]))
				value = DuelPose.mix(prev_value, target, way)
				if k.size() > 3:
					# Up before it moves on and down only when it has arrived: a foot never skims the ground.
					value = DuelPose.mix(prev_value, target, ease_value(clampf((raw - 0.03) / 0.90, 0.0, 1.0), int(k[2])))
					value = (value as Vector3) + Vector3.UP * float(k[3]) * sqrt(maxf(0.0, 4.0 * way * (1.0 - way)))
				done = true
				break
			prev_value = target
			prev_time = float(k[0])
		out.set(channel, value if done else prev_value)
	if catches_up and time < time_of(&"contact"):
		var behind: float = (start.foot_l.z - guard.foot_l.z + start.foot_r.z - guard.foot_r.z) * 0.5
		out.hips.z += behind * smoothstep(0.0, 0.15, time) * (1.0 - smoothstep(time_of(&"push"), time_of(&"contact"), time))
	if leap != 0.0:
		var top: float = time_of(&"contact")
		var up: float = leap * smoothstep(top - 0.24, top - 0.03, time) * (1.0 - smoothstep(top + stay_up, top + stay_up + 0.20, time))
		out.hips.y += up
		out.foot_l.y += up
		out.foot_r.y += up
	if swerve != 0.0:
		var hit: float = time_of(&"contact")
		var on: float = swerve * smoothstep(hit - 0.12, hit, time) * (1.0 - smoothstep(hit + 0.08 - stay_up, hit + 0.25 - stay_up * 2.0, time))
		out.weapon = Quaternion(Vector3.UP, deg_to_rad(on)) * out.weapon
		# The shoulders turn with it, or the other hand would lose the shaft.
		out.chest.y += on
	if tilt != 0.0:
		var contact: float = time_of(&"contact")
		var on: float = tilt * smoothstep(contact - 0.10, contact, time) * (1.0 - smoothstep(contact + 0.03, contact + 0.15, time))
		out.chest.x += on * 0.35
		out.hand_r = out.hand_r.rotated(Vector3.RIGHT, deg_to_rad(on))
		out.weapon = Quaternion(Vector3.RIGHT, deg_to_rad(on)) * out.weapon


static func ease_value(t: float, easing: int) -> float:
	match easing:
		LINEAR:
			return t
		IN:
			return t * t
		IN_HARD:
			return t * t * t
		OUT:
			return 1.0 - (1.0 - t) * (1.0 - t)
		OUT_HARD:
			return 1.0 - pow(1.0 - t, 3.0)
		OVERSHOOT:
			var u: float = t - 1.0
			return 1.0 + 2.2 * u * u * u + 1.2 * u * u
		HOLD:
			return 0.0 if t < 1.0 else 1.0
		_:
			return t * t * (3.0 - 2.0 * t)
