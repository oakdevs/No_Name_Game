class_name DuelMagic
extends DuelMagicSprites
## The magic of one fighter, played after DuelSpells: light gathers where he casts from, the spell travels as its form,
## and its blow is what happens where it arrives. It also draws the ward of someone who defends with magic, and the
## circle under a critical, whose draught lifts hair and cloth. Runs on the duel's own clock; chance is seeded.

const FLAME: int = Shape.FLAME
const SMOKE: int = Shape.SMOKE
const BALL: int = Shape.BALL
const STAR: int = Shape.STAR
const CRESCENT: int = Shape.CRESCENT
const RING: int = Shape.RING
const CLOUD: int = Shape.CLOUD
const SPARK: int = Shape.SPARK
const BEAM: int = Shape.BEAM
const TENDRIL: int = Shape.TENDRIL
const ORB: int = Shape.ORB
const BUBBLE: int = Shape.BUBBLE
const SOLID: int = Shape.SOLID
## How long something that has missed is still seen.
const GONE: float = 0.45
## Radius of the light on both fighters.
const REACH: float = 1.9
const WARD: float = 0.46

enum { IDLE, GATHERING, FLYING, PASSING }

var actor: DuelActor = null
var spell: Dictionary = {}

var _state: int = IDLE
var _plan: DuelExchange = null
## Seconds since the light began to gather, and how long that takes.
var _since: float = 0.0
var _gathers: float = 0.5
var _at: Vector3 = Vector3.ZERO
var _speed: Vector3 = Vector3.ZERO
var _size: float = 0.1
## Short flashes: place, size, life, age.
var _flashes: Array[Dictionary] = []
## What goes on for a moment after a blow: its name, the one struck (or null) and the place on the ground, its age.
var _acts: Array[Dictionary] = []
var _due: float = 0.0
## How much the circle under a critical is there.
var _lifted: float = 0.0
## The blow this one wards off, and where.
var _warded: DuelExchange = null
var _ward_at: Vector3 = Vector3.ZERO
## One for the figures and a weaker one for everything, because the ground is bright enough by itself.
var _lights: Array[OmniLight3D] = []


func begin(who: DuelActor, spell_name: String) -> void:
	actor = who
	spell = DuelSpells.named(spell_name)
	setup(spell)
	for mask: int in [DuelStage.FIGURE_LAYER, ~DuelStage.FIGURE_LAYER]:
		var lamp: OmniLight3D = OmniLight3D.new()
		lamp.light_color = tint
		lamp.light_specular = 0.2
		lamp.light_cull_mask = mask
		lamp.shadow_enabled = false
		lamp.visible = false
		lamp.omni_range = REACH
		add_child(lamp)
		_lights.append(lamp)


## Where it is now, for the pictures and for tests.
func place() -> Vector3:
	return _at


# ---------------------------------------------------------------------------
# What the theatre tells it
# ---------------------------------------------------------------------------

func gather(plan: DuelExchange) -> void:
	_plan = plan
	_state = GATHERING
	_since = 0.0
	_gathers = maxf(plan.release - plan.attack.time_of(&"charge"), 0.1)
	_size = float(spell["size"]) * (1.35 if plan.crit else 1.0)
	_at = actor.focus()


func release() -> void:
	if _state != GATHERING:
		return
	_state = FLYING
	_flash(_at, _size * 3.4, 0.10)
	var way: Vector3 = _way()
	if String(spell["path"]) == DuelSpells.SKY:
		way = Vector3.UP + actor.facing() * 0.5
	for i: int in range(9):
		puff(SPARK, _at, (way + anywhere() * 0.8) * rng.randf_range(1.2, 2.6), rng.randf_range(0.008, 0.014), rng.randf_range(0.14, 0.26), {"long": 4.0, "drag": 4.0})


func defend(plan: DuelExchange) -> void:
	_warded = plan


## The moment it arrives. `at`: on the surface it strikes, towards the camera.
func land(plan: DuelExchange, at: Vector3) -> void:
	# Landing can interrupt the flight between two drawings of the bolt.
	_at = plan.arrow_at(plan.contact).origin
	var way: Vector3 = _way() if String(spell["path"]) == DuelSpells.BOLT else actor.facing()
	var power: float = (1.5 if plan.crit else 1.0) + (0.4 if plan.lethal else 0.0)
	if plan.outcome == "miss" and String(spell["path"]) == DuelSpells.BOLT:
		_state = PASSING
		_speed = way * plan.speed()
		_since = 0.0
		return
	_state = IDLE
	match plan.outcome:
		"miss":
			at = plan.flight[1].origin
			_flash(at, 0.40, 0.10)
			call("_blow_" + String(spell["blow"]), {"who": null, "at": Vector3(at.x, 0.0, at.z), "hit": at + Vector3.UP * 0.10, "way": way, "power": 0.8})
		"block":
			# On the ward, a little towards the camera.
			at = plan.struck + Vector3(0.0, 0.0, 0.14)
			_flash(at, 0.45 * power, 0.10)
			for i: int in range(16):
				var out: Vector3 = (anywhere() - way * 0.7).normalized()
				puff(SPARK, at, out * rng.randf_range(1.4, 3.6), rng.randf_range(0.008, 0.015), rng.randf_range(0.16, 0.34), {"long": 4.5, "drag": 3.0, "rise": -3.0})
			puff(RING, at, Vector3.ZERO, 0.10, 0.20, {"grow": 2.2, "up": Vector3.UP})
		_:
			_flash(at, 0.62 * power, 0.12)
			puff(STAR, at, Vector3.ZERO, 0.40 * power, 0.07, {"up": Vector3.UP})
			call("_blow_" + String(spell["blow"]), {"who": plan.target, "at": Vector3(plan.target.bone("hips").x, 0.0, 0.0), "hit": at, "way": way, "power": power})


# ---------------------------------------------------------------------------
# Every picture
# ---------------------------------------------------------------------------

func advance(delta: float) -> void:
	var glowing: float = 0.0
	match _state:
		GATHERING:
			_since += delta
			_at = actor.focus()
			glowing = smoothstep(0.0, 1.0, _since / _gathers)
			_draw_in(delta, glowing)
		FLYING:
			_since += delta
			_at = _plan.arrow_at(clampf(_plan.time(), _plan.release, _plan.contact)).origin
			glowing = 1.0
		PASSING:
			_since += delta
			_at += _speed * delta
			glowing = 1.0 - clampf(_since / GONE, 0.0, 1.0)
			if _since >= GONE:
				_state = IDLE
	if glowing > 0.0:
		call("_form_" + String(spell["form"]), delta, glowing)
	for i: int in range(_acts.size() - 1, -1, -1):
		var act: Dictionary = _acts[i]
		act["age"] = float(act["age"]) + delta
		if float(act["age"]) >= float(act["life"]):
			_acts.remove_at(i)
		else:
			call("_act_" + String(act["name"]), act, float(act["age"]) / float(act["life"]), delta)
	_draw_circle(delta)
	_draw_ward()
	_draw_light(delta, glowing)
	draw(delta)


func _way() -> Vector3:
	return _plan.flight[0].basis.y if _plan != null and not _plan.flight.is_empty() else actor.facing()


## How much of the way is done.
func _progress() -> float:
	return clampf((_plan.time() - _plan.release) / maxf(_plan.contact - _plan.release, 0.001), 0.0, 1.0) if _state == FLYING else (1.0 if _state == PASSING else 0.0)


## How many are due since the last picture at this rate.
func _count(rate: float, delta: float) -> int:
	_due += rate * delta
	var out: int = int(_due)
	_due -= float(out)
	return out


func _flash(at: Vector3, size: float, life: float) -> void:
	_flashes.append({"at": at, "size": size, "life": life, "age": 0.0})


func _act(name: String, blow: Dictionary, life: float) -> void:
	var act: Dictionary = blow.duplicate()
	act.merge({"name": name, "life": life, "age": 0.0, "seed": rng.randi() % 1000})
	_acts.append(act)


## The one struck may be thrown away from the place: what clings to him goes along.
static func _ground_of(act: Dictionary) -> Vector3:
	var who: DuelActor = act["who"]
	return act["at"] if who == null else Vector3(who.bone("hips").x, 0.0, who.bone("hips").z)


# ---------------------------------------------------------------------------
# Gathering
# ---------------------------------------------------------------------------

## Sparks are drawn in from all sides. For a critical they also rise from the circle.
func _draw_in(delta: float, grown: float) -> void:
	for i: int in range(_count(46.0, delta)):
		var from: Vector3 = anywhere().normalized() * rng.randf_range(0.16, 0.32)
		puff(SPARK, _at + from, -from / 0.20, rng.randf_range(0.007, 0.012) * (0.8 + grown), 0.19, {"long": 3.5})
		if _plan.crit:
			var round: float = rng.randf() * TAU
			var on: Vector3 = Vector3(cos(round), 0.0, sin(round)) * rng.randf_range(0.25, 0.62)
			puff(SPARK, Vector3(actor.position.x, 0.02, 0.0) + on, Vector3.UP * rng.randf_range(0.9, 1.9), rng.randf_range(0.007, 0.012), rng.randf_range(0.35, 0.6), {"long": 6.0})


func _draw_circle(delta: float) -> void:
	var there: float = 1.0 if _state == GATHERING and _plan.crit else 0.0
	_lifted = move_toward(_lifted, there, delta * (2.6 if there > 0.0 else 4.0))
	circle(Vector3(actor.position.x, 0.0, 0.0), 1.55 * (0.6 + 0.4 * smoothstep(0.0, 1.0, _lifted)), _lifted * 0.95)
	actor.rig.updraft = _lifted


func _draw_ward() -> void:
	if _warded == null:
		return
	var time: float = _warded.time() - _warded.contact
	if time < 0.0:
		_ward_at = actor.guard_mark()
	var there: float = smoothstep(-0.17, -0.05, time) * (1.0 - smoothstep(0.14, 0.36, time))
	ward(_ward_at, actor.facing(), WARD * (0.75 + 0.25 * smoothstep(-0.17, 0.0, time)) * (1.0 + 0.10 * smoothstep(0.0, 0.3, time)), there, clampf(time / 0.24, 0.0, 1.0))
	if time > 0.4:
		_warded = null
		ward(_ward_at, actor.facing(), WARD, 0.0, 0.0)


## The light on both fighters comes from the spell itself and from every flash.
func _draw_light(delta: float, glowing: float) -> void:
	var energy: float = 1.0 * glowing
	var from: Vector3 = _at
	if glowing > 0.0:
		glow(_at, _size * 3.4 * (0.4 + 0.6 * glowing), 0.75 * glowing)
	for i: int in range(_flashes.size() - 1, -1, -1):
		var f: Dictionary = _flashes[i]
		f["age"] = float(f["age"]) + delta
		var left: float = 1.0 - float(f["age"]) / float(f["life"])
		if left <= 0.0:
			_flashes.remove_at(i)
			continue
		glow(f["at"], float(f["size"]) * (1.2 - 0.2 * left), left * 1.15)
		if left * float(f["size"]) * 4.5 > energy:
			energy = left * float(f["size"]) * 4.5
			from = f["at"]
	if energy < 0.6 and not _acts.is_empty():
		var act: Dictionary = _acts[0]
		energy = maxf(energy, 0.7 * (1.0 - float(act["age"]) / float(act["life"])))
		from = _ground_of(act) + Vector3(0.0, 0.6, 0.2)
	for i: int in range(_lights.size()):
		_lights[i].visible = energy > 0.01
		_lights[i].light_energy = energy * (1.0 if i == 0 else 0.20)
		_lights[i].position = from + Vector3(0.0, 0.05, 0.16)


# ---------------------------------------------------------------------------
# Forms: what is seen while it gathers and on its way. `grown`: 0 to 1.
# ---------------------------------------------------------------------------

func _form_ball(delta: float, grown: float) -> void:
	var way: Vector3 = _way()
	var wide: float = _size * grown * (1.0 + 0.06 * sin(clock * 41.0))
	var gathering: bool = _state == GATHERING
	if gathering:
		for i: int in range(4):
			var lean: Vector3 = Vector3(sin(float(i) * 2.4 + clock * 7.0) * 0.5, 1.0, 0.0).normalized()
			paint(FLAME, _at + lean * wide * 0.75 + Vector3.RIGHT * lean.x * wide * 0.4, lean * wide * 0.95, wide * 0.62, 0.15, 0.2 + 0.2 * float(i))
	else:
		for i: int in range(_count(150.0, delta)):
			var off: Vector3 = anywhere() * _size * 0.45
			puff(FLAME, _at + off - way * _size * (0.6 + rng.randf()), way * 1.6 + off * 2.0, _size * rng.randf_range(0.45, 0.75), rng.randf_range(0.12, 0.22), {"up": (-way + off * 2.0).normalized(), "long": 1.9, "rise": 0.8})
		if rng.randf() < 0.4:
			puff(SMOKE, _at - way * _size * 2.0, way * 0.6 + Vector3.UP * 0.2, _size * 0.6, 0.4, {"grow": 0.8})
	for i: int in range(2):
		paint(BALL, _at, (Vector3.UP if gathering else way * 1.2) * wide * (1.0 - 0.2 * float(i)), wide * (1.0 - 0.2 * float(i)), 0.0, 0.13 + 0.4 * float(i))


func _form_eruptions(delta: float, grown: float) -> void:
	if _state == GATHERING:
		_form_ball(delta, grown)
		return
	for i: int in range(_count(150.0, delta)):
		var from: Vector3 = _at + Vector3(rng.randf_range(-0.09, 0.09), 0.02, rng.randf_range(-0.12, 0.12))
		var size: float = _size * (0.45 + 0.85 * pow(rng.randf(), 2.0))
		puff(FLAME, from + Vector3.UP * size * 1.0, Vector3.UP * rng.randf_range(0.5, 1.6), size, rng.randf_range(0.14, 0.32), {"up": (Vector3.UP + Vector3.RIGHT * rng.randf_range(-0.45, 0.45)).normalized(), "long": 1.55})
	for i: int in range(2):
		puff(SOLID, _at + Vector3.UP * 0.03, Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(1.0, 2.2), rng.randf_range(-0.5, 0.8)), rng.randf_range(0.008, 0.018), 0.4, {"rise": -8.0, "color": spell["solid"]})


func _form_rock(delta: float, grown: float) -> void:
	if _state == GATHERING:
		for i: int in range(4):
			var round: float = clock * 5.0 + float(i) * TAU / 4.0
			var small: float = _size * 0.26 * grown
			solid(Transform3D(Basis(Vector3(0.6, 0.8, 0.0), round * 1.7).scaled(Vector3.ONE * small), _at + Vector3(cos(round), 0.35 * sin(round * 1.3), sin(round)) * _size * 0.95), spell["solid"])
		paint(BALL, _at, Vector3.UP * _size * 0.5 * grown, _size * 0.5 * grown, 0.0, 0.4)
		return
	var way: Vector3 = _way()
	solid(Transform3D(Basis(Vector3(0.3, 0.5, 0.8).normalized(), clock * 7.0).scaled(Vector3(1.0, 0.86, 1.12) * _size), _at), spell["solid"])
	solid(Transform3D(Basis(Vector3(0.8, 0.1, 0.5).normalized(), 1.0 + clock * 7.0).scaled(Vector3(0.90, 1.0, 0.84) * _size), _at), (spell["solid"] as Color).darkened(0.2))
	paint(BALL, _at + way * _size * 0.3 - Vector3.BACK * 0.1, way * _size * 1.35, _size * 1.35, 0.1, 0.3)
	for i: int in range(_count(170.0, delta)):
		var off: Vector3 = anywhere() * _size * 0.8
		puff(FLAME, _at + off - way * _size * rng.randf_range(0.6, 1.6), way * 1.2 + off, _size * rng.randf_range(0.45, 0.9), rng.randf_range(0.14, 0.28), {"up": -way, "long": 2.0})
	if rng.randf() < 0.6:
		puff(SMOKE, _at - way * _size * 2.4, Vector3.UP * 0.1, _size * 0.8, 0.55, {"grow": 0.9})


func _form_shards(delta: float, grown: float) -> void:
	var gathering: bool = _state == GATHERING
	var way: Vector3 = _way()
	var across: Vector3 = way.cross(Vector3.BACK).normalized()
	var points: Vector3 = Vector3.UP.slerp(way, smoothstep(0.55, 1.0, grown)) if gathering else way
	for i: int in range(3 if not _plan.crit else 5):
		var round: float = clock * (4.0 if gathering else 9.0) + float(i) * TAU / (3.0 if not _plan.crit else 5.0)
		var off: Vector3 = (across * cos(round) + Vector3.BACK * sin(round)) * _size * (0.95 if gathering else 0.62)
		var along: Basis = Basis(DuelPose.aim(points, Vector3.BACK)) * Basis(Vector3.UP, round * 0.6)
		var long: float = _size * 1.6 * grown
		solid(Transform3D(along.scaled_local(Vector3(long * 0.30, long, long * 0.30)), _at + off - (way * 0.05 * float(i) if not gathering else Vector3.ZERO)), (spell["solid"] as Color).lerp(spell["core"], 0.25 * float(i % 3)))
	if not gathering:
		for i: int in range(_count(60.0, delta)):
			puff(SMOKE, _at - way * 0.08 + anywhere() * 0.05, way * 0.7, 0.055, rng.randf_range(0.25, 0.4), {"grow": 1.0, "strength": 1.7})
			puff(SPARK, _at + anywhere() * 0.07, way * 1.2 + anywhere() * 0.6, 0.008, 0.26, {"long": 3.0, "rise": -1.5})


func _form_blades(delta: float, grown: float) -> void:
	var count: int = int(spell.get("count", 1)) + (1 if _plan.crit else 0)
	var way: Vector3 = _way()
	if _state == GATHERING:
		for i: int in range(3):
			var round: float = -clock * 11.0 + float(i) * TAU / 3.0
			var out: Vector3 = Vector3(cos(round), sin(round), 0.0)
			paint(CRESCENT, _at + out * _size * 0.25, out * _size * 0.85 * grown, _size * 0.85 * grown, 0.1, 0.3 * float(i), 0.9)
		return
	for i: int in range(count):
		var tilt: float = (0.0 if count == 1 else lerpf(-0.55, 0.55, float(i) / float(count - 1))) + 0.12 * sin(clock * 20.0 + float(i))
		var points: Vector3 = way.rotated(Vector3.BACK, tilt)
		var at: Vector3 = _at - way * (_size * 0.55 + 0.11 * float((i * 2) % maxi(count, 1))) + Vector3.UP * sin(tilt) * 0.14
		paint(CRESCENT, at, points * _size * 1.15, _size * 1.35, 0.0, 0.3 * float(i))
		paint(CRESCENT, at - way * 0.05, points * _size, _size * 1.15, 0.45, 0.3 * float(i), 0.6)
	for i: int in range(_count(70.0, delta)):
		puff(SPARK, _at + Vector3(0.0, rng.randf_range(-1.0, 1.0), rng.randf_range(-0.5, 0.5)) * _size - way * 0.1, way * 2.4, 0.006, rng.randf_range(0.14, 0.26), {"long": 12.0, "strength": 0.7})
	if rng.randf() < 0.30:
		_leaf(_at - way * 0.12, way * 1.6 + anywhere())


## Something light that the wind carries: green and thin.
func _leaf(at: Vector3, speed: Vector3) -> void:
	puff(SOLID, at, speed, 0.010, rng.randf_range(0.5, 0.8), {"long": 2.2, "drag": 1.5, "rise": -0.9, "color": (spell["solid"] as Color).lightened(rng.randf() * 0.3)})


func _form_whirl(_delta: float, grown: float) -> void:
	for i: int in range(6):
		var round: float = -clock * 15.0 + float(i) * TAU / 6.0
		var wide: float = _size * grown * (0.75 + 0.12 * float(i))
		var out: Vector3 = Vector3(cos(round), sin(round) * 0.8, 0.0)
		paint(CRESCENT, _at + out * wide * 0.12, out * wide, wide, 0.1, 0.17 * float(i), 0.92)
	paint(CLOUD, _at, Vector3.UP * _size * 0.55 * grown, _size * 0.55 * grown, 0.0, 0.5)
	if grown > 0.4:
		var now: int = int(clock * 22.0)
		var turn: float = float(now * 37 % 360) * PI / 180.0
		var end: Vector3 = Vector3(cos(turn), sin(turn), 0.3) * _size * 1.35
		lightning(_at, _at + end, 0.010, 0.030, now)
		lightning(_at, _at - end.rotated(Vector3.BACK, 0.8), 0.008, 0.030, now + 9)


func _form_thundercloud(delta: float, grown: float) -> void:
	if _state == GATHERING:
		var now: int = int(clock * 20.0)
		for i: int in range(3):
			var turn: float = float((now + i * 7) * 47 % 360) * PI / 180.0
			lightning(_at, _at + Vector3(cos(turn), sin(turn), 0.2) * _size * 1.9 * grown, 0.009, 0.030, now + i)
		paint(BALL, _at, Vector3.UP * _size * 0.55 * grown, _size * 0.55 * grown, 0.0, 0.4)
		return
	# It gathers over the target, high enough to leave the face free.
	var over: Vector3 = _plan.flight[0].origin + Vector3.UP * 0.05
	_thundercloud(over, smoothstep(0.0, 0.7, _progress()), 0)
	for i: int in range(_count(30.0, delta)):
		puff(SPARK, over + anywhere() * 0.2, Vector3.DOWN * 1.2, 0.006, 0.18, {"long": 5.0})


func _thundercloud(over: Vector3, grown: float, seed: int) -> void:
	for i: int in range(6):
		var wide: float = (0.17 - 0.018 * absf(float(i) - 2.5)) * grown
		paint(CLOUD, over + Vector3((float(i) - 2.5) * 0.115 * grown, 0.03 * sin(float(i * 5 + seed)), 0.02 * float(i % 2)), Vector3.UP * wide * 0.8, wide, 0.0, 0.17 * float(i))


func _form_ray(delta: float, grown: float) -> void:
	if _state == GATHERING:
		paint(BALL, _at, Vector3.UP * _size * 0.7 * grown, _size * 0.7 * grown, 0.0, 0.4)
		var spin: Vector3 = Vector3.UP.rotated(Vector3.BACK, clock * 1.6)
		paint(STAR, _at, spin * _size * 1.9 * grown, _size * 1.9 * grown, 0.0, 0.0)
		return
	var u: float = _progress()
	var foot: Vector3 = Vector3(_plan.flight[1].origin.x + actor.facing().x * 0.12, 0.0, -0.12)
	paint(BEAM, foot + Vector3.UP * 1.1, Vector3.UP * 1.1, lerpf(0.02, 0.09, u), 0.0, 0.3, 0.9)
	paint(RING, foot + Vector3.UP * 0.02, Vector3.UP * 0.10, lerpf(0.65, 0.34, u), 0.2, 0.0)
	for i: int in range(_count(40.0, delta)):
		puff(SPARK, foot + Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(0.0, 0.9), rng.randf_range(-0.1, 0.25)), Vector3.UP * 0.7, 0.007, 0.3, {"long": 3.0})


func _form_stars(delta: float, grown: float) -> void:
	var count: int = 5 if not _plan.crit else 8
	var u: float = _progress()
	var gathering: bool = _state == GATHERING
	for i: int in range(count):
		var round: float = float(i) * TAU / float(count)
		var off: Vector3 = Vector3.ZERO
		if gathering:
			off = Vector3(cos(round + clock * 4.0), 0.45 * sin(round + clock * 4.0), sin(round + clock * 4.0)) * _size * 1.35 * grown
		else:
			# They part and find together again in the target.
			off = Vector3(0.35 * cos(round), sin(round), 0.5 * cos(round)) * (0.32 * sin(PI * pow(u, 0.8)) + _size * 0.5 * (1.0 - u))
		var twinkle: float = 0.80 + 0.20 * sin(clock * 23.0 + float(i) * 2.0)
		var wide: float = _size * (0.62 if gathering else 0.92) * grown * twinkle
		paint(STAR, _at + off, Vector3.UP.rotated(Vector3.BACK, 0.25 * sin(clock * 5.0 + float(i))) * wide * 1.15, wide, 0.0, 0.0)
		if not gathering and rng.randf() < delta * 60.0:
			puff(SPARK, _at + off, _way() * 0.6 + anywhere() * 0.3, 0.009, rng.randf_range(0.2, 0.34), {"long": 2.5})


func _form_rings(delta: float, grown: float) -> void:
	paint(BALL, _at, Vector3.UP * _size * grown, _size * grown, 0.0, 0.4)
	for i: int in range(3):
		var turn: float = clock * (5.0 + float(i)) + float(i) * 2.1
		var lies: Vector3 = Vector3.UP.rotated(Vector3.BACK, 0.7 + float(i) * TAU / 3.0 + clock * 1.5)
		paint(RING, _at, lies * _size * 1.9 * grown, _size * 1.9 * grown * maxf(absf(cos(turn)), 0.16), 0.1, 0.2 * float(i))
	if _state != GATHERING:
		for i: int in range(_count(34.0, delta)):
			puff(RING, _at, _way() * 0.6, _size * 0.55, 0.24, {"grow": 0.7, "strength": 0.6, "up": _way()})


func _form_creeping(delta: float, grown: float) -> void:
	if _state == GATHERING:
		paint(ORB, _at, Vector3.UP * _size * 0.75 * grown, _size * 0.75 * grown, 0.0, 0.3)
		for i: int in range(5):
			var out: Vector3 = Vector3.UP.rotated(Vector3.BACK, float(i) * TAU / 5.0 + clock * 2.2)
			paint(TENDRIL, _at + out * _size * 1.25 * grown, out * _size * 1.0 * grown, _size * 0.75 * grown, 0.0, 0.21 * float(i))
		return
	for i: int in range(_count(95.0, delta)):
		var high: float = _size * rng.randf_range(0.7, 1.5)
		puff(TENDRIL, _at + Vector3(rng.randf_range(-0.10, 0.10), high * 0.8, rng.randf_range(-0.16, 0.14)), Vector3.ZERO, high * 0.55, rng.randf_range(0.22, 0.42), {"up": (Vector3.UP + _way() * 0.35).normalized(), "long": 1.7})
	for i: int in range(2):
		puff(SMOKE, _at + anywhere() * 0.10 + Vector3.UP * 0.02, _way() * 0.5, 0.10, 0.45, {"grow": 0.6, "strength": 1.8})


func _form_fog(delta: float, grown: float) -> void:
	var gathering: bool = _state == GATHERING
	for i: int in range(3 if gathering else 4):
		var round: float = clock * 3.0 + float(i) * TAU / 3.0
		var wide: float = _size * (0.62 if gathering else 1.15) * grown
		paint(CLOUD, _at + Vector3(cos(round) * 0.7, 0.35 * sin(round) + (0.0 if gathering else 0.7), 0.4 * sin(round)) * wide, Vector3.UP * wide * 0.85, wide, 0.0, 0.23 * float(i))
	if gathering:
		if rng.randf() < delta * 14.0:
			_bubble(_at + anywhere() * _size)
		return
	for i: int in range(_count(46.0, delta)):
		puff(CLOUD, _at + Vector3(rng.randf_range(-0.06, 0.06), 0.06, rng.randf_range(-0.16, 0.12)), _way() * 0.5 + Vector3.UP * 0.12, _size * rng.randf_range(0.6, 1.0), rng.randf_range(0.30, 0.55), {"grow": 0.5, "drag": 1.0, "up": Vector3.UP})
	if rng.randf() < delta * 26.0:
		_bubble(_at + Vector3(0.0, 0.10, 0.10) + anywhere() * 0.10)


func _bubble(at: Vector3) -> void:
	puff(BUBBLE, at, Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(0.25, 0.60), 0.0), rng.randf_range(0.016, 0.040), rng.randf_range(0.35, 0.65), {"up": Vector3.UP})


func _form_wisps(delta: float, grown: float) -> void:
	var gathering: bool = _state == GATHERING
	var way: Vector3 = _way()
	var across: Vector3 = way.cross(Vector3.BACK).normalized()
	for i: int in range(3 if not _plan.crit else 5):
		var round: float = clock * 7.0 + float(i) * TAU / (3.0 if not _plan.crit else 5.0)
		var off: Vector3 = (across * cos(round) + Vector3.BACK * sin(round)) * _size * (0.9 if gathering else 1.25) - (Vector3.ZERO if gathering else way * 0.08 * float(i))
		var wide: float = _size * 0.52 * grown
		var points: Vector3 = Vector3.UP if gathering else (Vector3.UP * 0.6 - way).normalized()
		paint(FLAME, _at + off + points * wide * 0.8, points * wide * 1.7, wide * 0.95, 0.10, 0.3 * float(i))
		paint(BALL, _at + off, Vector3.UP * wide * 0.50, wide * 0.50, 0.0, 0.3 * float(i))
		if not gathering and rng.randf() < delta * 50.0:
			puff(FLAME, _at + off + points * wide, way * 0.8 + Vector3.UP * 0.2, wide * 0.6, rng.randf_range(0.18, 0.32), {"up": points, "long": 1.8})


func _form_orb(delta: float, grown: float) -> void:
	var gathering: bool = _state == GATHERING
	var way: Vector3 = _way()
	var wide: float = _size * grown * (1.0 + 0.05 * sin(clock * 17.0))
	for i: int in range(4):
		var out: Vector3 = Vector3.UP.rotated(Vector3.BACK, float(i) * TAU / 4.0 - clock * 3.0) if gathering else (-way).rotated(Vector3.BACK, lerpf(-0.5, 0.5, float(i) / 3.0))
		paint(TENDRIL, _at + out * wide * 1.5, out * wide * (0.9 if gathering else 1.5), wide * 0.8, 0.0, 0.23 * float(i))
	paint(ORB, _at, Vector3.UP * wide, wide, 0.0, 0.4)
	for i: int in range(_count(40.0, delta) if not gathering else 0):
		var from: Vector3 = anywhere().normalized() * 0.20
		puff(SPARK, _at + from + way * 0.1, way * 3.2 - from * 6.0, 0.008, 0.15, {"long": 4.0})


# ---------------------------------------------------------------------------
# Blows: what happens where it arrives. who: the one struck, or null; at: on the ground under him; hit: on his body.
# ---------------------------------------------------------------------------

## A direction for things that burst off a body: back to where the spell came from and down more than up, so that the
## face stays free.
func _off_the_body(way: Vector3) -> Vector3:
	return (Vector3(0.0, rng.randf_range(-1.0, 0.45), rng.randf_range(-0.5, 0.9)) - way * rng.randf_range(0.0, 1.1)).normalized()


func _sparks(b: Dictionary, count: int, fast: float = 1.0) -> void:
	for i: int in range(count):
		var out: Vector3 = (_off_the_body(b["way"]) + anywhere() * 0.7).normalized()
		puff(SPARK, b["hit"], out * rng.randf_range(1.4, 3.8) * fast, rng.randf_range(0.008, 0.015), rng.randf_range(0.20, 0.46), {"long": 4.0, "drag": 1.8, "rise": -4.5})


func _smoke(at: Vector3, count: int, size: float) -> void:
	for i: int in range(count):
		puff(SMOKE, at + anywhere() * 0.10, anywhere() * 0.35 + Vector3.UP * 0.35, size * rng.randf_range(0.7, 1.2), rng.randf_range(0.45, 0.8), {"grow": 1.0, "drag": 2.0, "rise": 0.4})


## A burst of fire: round balls that eat themselves up from the edge, with short tongues of flame between them.
func _flames(b: Dictionary, count: int) -> void:
	var power: float = b["power"]
	for i: int in range(maxi(count / 3, 2)):
		var out: Vector3 = _off_the_body(b["way"])
		puff(BALL, (b["hit"] as Vector3) + out * 0.05 * power, out * rng.randf_range(0.5, 1.1) * power, rng.randf_range(0.055, 0.095) * power, rng.randf_range(0.16, 0.28), {"up": Vector3.UP, "drag": 5.0, "grow": 0.7})
	for i: int in range(count):
		var out: Vector3 = _off_the_body(b["way"])
		var size: float = rng.randf_range(0.032, 0.075) * power
		puff(FLAME, (b["hit"] as Vector3) + out * size * 1.4, out * rng.randf_range(1.0, 2.6) * power, size, rng.randf_range(0.12, 0.26), {"up": (out + Vector3.UP * 0.6 + anywhere() * 0.4).normalized(), "long": 1.35, "drag": 6.0, "grow": 0.35})


func _chips(b: Dictionary, count: int, size: float) -> void:
	for i: int in range(count):
		puff(SOLID, b["hit"], (_off_the_body(b["way"]) + Vector3.UP * 0.5) * rng.randf_range(0.9, 2.4), size * rng.randf_range(0.6, 1.3), rng.randf_range(0.35, 0.65), {"long": 1.6, "rise": -8.0, "color": (spell["solid"] as Color).lightened(rng.randf() * 0.25)})


func _blow_blaze(b: Dictionary) -> void:
	puff(BALL, b["hit"], Vector3.ZERO, 0.13 * float(b["power"]), 0.10, {"grow": 0.7, "up": Vector3.UP})
	_flames(b, int(13.0 * float(b["power"])))
	_sparks(b, 14)
	_smoke(b["hit"], 4, 0.08)
	_act("burning", b, 0.42 + 0.2 * (float(b["power"]) - 1.0))


## Small flames lick up the one who was struck.
func _act_burning(act: Dictionary, u: float, delta: float) -> void:
	var who: DuelActor = act["who"]
	if who == null:
		return
	for i: int in range(_count(34.0 * (1.0 - u), delta)):
		var from: Vector3 = who.bone("chest").lerp(who.bone("hips"), rng.randf_range(-0.1, 0.9))
		var side: Vector3 = Vector3(rng.randf_range(-0.4, 1.0) * who.facing().x, 0.0, rng.randf_range(0.2, 1.0)).normalized() * who.rig.body_radius
		puff(FLAME, from + side, Vector3.UP * rng.randf_range(0.2, 0.5), rng.randf_range(0.020, 0.036), rng.randf_range(0.16, 0.28), {"up": Vector3.UP, "long": 1.9})


func _blow_pillar(b: Dictionary) -> void:
	_flames(b, 7)
	_sparks(b, 12)
	_act("pillar", b, 0.42 + 0.18 * (float(b["power"]) - 1.0))
	_act("shock", b, 0.24)


## Flames stand up all round the target, most of them behind him.
func _act_pillar(act: Dictionary, u: float, delta: float) -> void:
	var on: Vector3 = _ground_of(act)
	var power: float = act["power"]
	for i: int in range(_count(130.0 * (1.0 - u * 0.8), delta)):
		var round: float = rng.randf() * TAU
		var behind: bool = sin(round) < 0.25
		var size: float = rng.randf_range(0.07, 0.13) * power * (1.0 if behind else 0.55)
		var from: Vector3 = on + Vector3(cos(round) * 0.30, 0.0, sin(round) * 0.24)
		puff(FLAME, from + Vector3.UP * size * 1.5, Vector3.UP * rng.randf_range(1.0, 2.6) * (1.0 if behind else 0.4), size, rng.randf_range(0.18, 0.34), {"up": (Vector3.UP + Vector3.RIGHT * rng.randf_range(-0.3, 0.3)).normalized(), "long": 1.7, "drag": 1.5})
	if rng.randf() < delta * 30.0:
		puff(SMOKE, on + Vector3(rng.randf_range(-0.3, 0.3), 0.8, -0.2), Vector3.UP * 0.5, 0.09, 0.5, {"grow": 0.8, "strength": 0.7})


## A wave runs over the ground.
func _act_shock(act: Dictionary, u: float, _delta: float) -> void:
	var wide: float = lerpf(0.15, 0.85, 1.0 - (1.0 - u) * (1.0 - u)) * float(act["power"])
	paint(RING, (act["at"] as Vector3) + Vector3.UP * 0.03, Vector3.UP * wide * 0.17, wide, u, 0.3)


func _blow_crash(b: Dictionary) -> void:
	puff(BALL, b["hit"], Vector3.ZERO, 0.20 * float(b["power"]), 0.12, {"grow": 0.6, "up": Vector3.UP})
	_flames(b, int(15.0 * float(b["power"])))
	_chips(b, 14, 0.034)
	_sparks(b, 14, 1.2)
	_act("shock", b, 0.30)
	for i: int in range(10):
		var round: float = TAU * float(i) / 10.0
		puff(SMOKE, (b["at"] as Vector3) + Vector3(cos(round) * 0.2, 0.06, sin(round) * 0.15), Vector3(cos(round) * 1.5, 0.25, sin(round) * 0.8), 0.11, rng.randf_range(0.5, 0.8), {"grow": 1.0, "drag": 3.0, "strength": 1.6})
	_act("burning", b, 0.45)


func _blow_crystals(b: Dictionary) -> void:
	_chips(b, 12, 0.022)
	_sparks(b, 12)
	for i: int in range(7):
		puff(SMOKE, (b["hit"] as Vector3) + anywhere() * 0.08, _off_the_body(b["way"]) * 0.9, 0.08, rng.randf_range(0.3, 0.5), {"grow": 1.1, "drag": 4.0, "strength": 1.8})
	_act("crystals", b, 0.62 + 0.25 * (float(b["power"]) - 1.0))


## Ice springs up round the feet and breaks again.
func _act_crystals(act: Dictionary, u: float, _delta: float) -> void:
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = int(act["seed"])
	var up: float = minf(1.0, u * 9.0)
	up = up * (1.0 + 0.25 * sin(up * PI)) * (1.0 - smoothstep(0.78, 1.0, u))
	for i: int in range(9):
		var round: float = TAU * (float(i) + 0.4 * chance.randf()) / 9.0
		var out: Vector3 = Vector3(cos(round), 0.0, sin(round) * 0.8)
		var high: float = chance.randf_range(0.16, 0.34) * (0.6 if out.z > 0.3 else 1.0) * float(act["power"]) * maxf(up, 0.001)
		var lean: Vector3 = (Vector3.UP + out * chance.randf_range(0.25, 0.6)).normalized()
		var stands: Basis = Basis(DuelPose.aim(lean, Vector3.BACK)) * Basis(Vector3.UP, round)
		solid(Transform3D(stands.scaled_local(Vector3(high * 0.24, high, high * 0.24)), (act["at"] as Vector3) + out * 0.25 + lean * high * 0.55), (spell["solid"] as Color).lerp(spell["core"], chance.randf() * 0.22))


func _blow_cuts(b: Dictionary) -> void:
	_act("cuts", b, 0.24)
	_sparks(b, 8)
	for i: int in range(8):
		_leaf(b["hit"], _off_the_body(b["way"]) * rng.randf_range(0.8, 2.0) + Vector3.UP * 0.8)
	for i: int in range(4):
		puff(SMOKE, (b["at"] as Vector3) + Vector3(rng.randf_range(-0.2, 0.2), 0.08, 0.1), Vector3((b["way"] as Vector3).x * 1.4, 0.2, 0.0), 0.10, 0.45, {"grow": 1.0, "drag": 2.5, "strength": 1.4})


## Bright lines across the body, one after the other.
func _act_cuts(act: Dictionary, _u: float, _delta: float) -> void:
	var count: int = maxi(int(spell.get("count", 1)), 2) + (1 if float(act["power"]) > 1.2 else 0)
	for i: int in range(count):
		var age: float = (float(act["age"]) - 0.045 * float(i)) / 0.14
		if age < 0.0 or age > 1.0:
			continue
		var lies: Vector3 = Vector3.RIGHT.rotated(Vector3.BACK, 0.75 if i % 2 == 0 else -0.65)
		var long: float = 0.42 * float(act["power"]) * smoothstep(0.0, 0.25, age)
		paint(SPARK, (act["hit"] as Vector3) + Vector3.UP * (0.10 - 0.09 * float(i)), lies * long, 0.034 * (1.0 - age * 0.8), age * 0.35, 0.0)


func _blow_twister(b: Dictionary) -> void:
	_sparks(b, 12)
	_act("twister", b, 0.56 + 0.2 * (float(b["power"]) - 1.0))
	_act("shock", b, 0.24)


## A whirl stands round the target, with short strokes of lightning from above.
func _act_twister(act: Dictionary, u: float, delta: float) -> void:
	var on: Vector3 = _ground_of(act)
	var there: float = smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.65, 1.0, u))
	for i: int in range(8):
		var round: float = -clock * 13.0 + float(i) * 1.3
		var deep: float = sin(round)
		var wide: float = 0.14 + 0.030 * float(i)
		var at: Vector3 = on + Vector3(cos(round) * wide * 0.5, 0.08 + 0.145 * float(i), deep * 0.28)
		paint(CRESCENT, at, Vector3(cos(round), 0.18, 0.0).normalized() * wide * 0.8, wide * 1.1, 0.1, 0.12 * float(i), there * (0.55 if deep > 0.2 else 0.95))
	for i: int in range(3):
		var age: float = float(act["age"]) - 0.02 - 0.14 * float(i)
		if age >= 0.0 and age < 0.06:
			var from: Vector3 = on + Vector3(-0.3 + 0.3 * float(i), DuelExchange.SKY_HEIGHT + 0.1, -0.1)
			lightning(from, (act["hit"] as Vector3) + Vector3.UP * (0.1 - 0.12 * float(i)), 0.018, 0.06, int(act["seed"]) + i + int(age * 40.0) * 7)
			glow(act["hit"], 0.35, 0.7)
	if rng.randf() < delta * 30.0:
		puff(SMOKE, on + Vector3(rng.randf_range(-0.25, 0.25), 0.08, 0.1), Vector3(rng.randf_range(-1.0, 1.0), 0.5, 0.0), 0.10, 0.4, {"grow": 0.8, "strength": 1.4})


func _blow_stroke(b: Dictionary) -> void:
	_sparks(b, 20, 1.2)
	_act("stroke", b, 0.34 + 0.10 * (float(b["power"]) - 1.0))
	_act("arcs", b, 0.55)
	_act("shock", b, 0.22)
	_smoke(b["hit"], 3, 0.07)


## The lightning flickers: there, gone, there again on another way.
func _act_stroke(act: Dictionary, u: float, _delta: float) -> void:
	var age: float = act["age"]
	var over: Vector3 = (act["at"] as Vector3) + Vector3(-(act["way"] as Vector3).x * 0.05, DuelExchange.SKY_HEIGHT + 0.05, -0.05)
	_thundercloud(over, 1.0 - smoothstep(0.45, 1.0, u), 0)
	var flicker: int = 0 if age < 0.075 else (1 if age > 0.11 and age < 0.155 else (2 if age > 0.20 and age < 0.235 else -1))
	if flicker < 0:
		return
	var seed: int = int(act["seed"]) + flicker
	var wide: float = (0.036 if flicker == 0 else 0.022) * float(act["power"])
	lightning(over, act["hit"], wide, 0.085, seed)
	lightning(act["hit"], (act["at"] as Vector3) + Vector3(0.10, 0.02, 0.12), wide * 0.6, 0.05, seed + 20)
	glow(act["hit"], 0.50 if flicker == 0 else 0.34, 0.8)


## Small arcs jump about on the body.
func _act_arcs(act: Dictionary, u: float, _delta: float) -> void:
	var who: DuelActor = act["who"]
	var now: int = int(clock * 18.0)
	if who == null or now % 3 == 0:
		return
	for i: int in range(2):
		var from: Vector3 = who.bone("chest").lerp(who.bone("hips"), float((now * 7 + i * 5) % 10) / 10.0) + Vector3(0.0, 0.0, who.rig.body_radius)
		var turn: float = float((now * 53 + i * 131) % 360) * PI / 180.0
		lightning(from, from + Vector3(cos(turn), sin(turn), 0.0) * 0.17, 0.008, 0.03, now + i * 11, 1.0 - u)


func _blow_starburst(b: Dictionary) -> void:
	var power: float = b["power"]
	for i: int in range(int(8.0 * power)):
		var round: float = TAU * float(i) / (8.0 * power)
		puff(STAR, b["hit"], Vector3(cos(round), sin(round), 0.3) * rng.randf_range(1.6, 2.4) * power, rng.randf_range(0.05, 0.085), rng.randf_range(0.26, 0.42), {"up": Vector3.UP, "drag": 5.0})
	puff(RING, b["hit"], Vector3.ZERO, 0.12 * power, 0.22, {"grow": 2.4, "up": Vector3.UP})
	_sparks(b, 12)
	_act("glitter", b, 0.55)


## Little stars sink round the one who was struck.
func _act_glitter(act: Dictionary, u: float, delta: float) -> void:
	for i: int in range(_count(24.0 * (1.0 - u), delta)):
		puff(STAR, _ground_of(act) + Vector3(rng.randf_range(-0.32, 0.32), rng.randf_range(0.45, 1.15), rng.randf_range(-0.2, 0.3)), Vector3.DOWN * 0.35, rng.randf_range(0.016, 0.032), 0.32, {"up": Vector3.UP})


func _blow_column(b: Dictionary) -> void:
	_sparks(b, 12)
	_act("column", b, 0.46 + 0.16 * (float(b["power"]) - 1.0))
	_act("shock", b, 0.30)


## A shaft of light stands behind the target, only a breath of it is in front of him.
func _act_column(act: Dictionary, u: float, delta: float) -> void:
	var on: Vector3 = act["at"]
	var wide: float = 0.34 * float(act["power"]) * smoothstep(0.0, 0.10, u + 0.04) * (1.0 - smoothstep(0.55, 1.0, u))
	paint(BEAM, on + Vector3(0.0, 1.1, -0.22), Vector3.UP * 1.1, wide, 0.0, 0.3)
	paint(BEAM, on + Vector3(0.0, 1.1, -0.21), Vector3.UP * 1.1, wide * 0.5, 0.0, 0.7)
	paint(BEAM, on + Vector3(0.0, 1.1, 0.26), Vector3.UP * 1.1, wide * 0.8, 0.0, 0.5, 0.28)
	for i: int in range(_count(60.0 * (1.0 - u), delta)):
		puff(SPARK, on + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, 0.5), rng.randf_range(-0.2, 0.3)), Vector3.UP * rng.randf_range(0.8, 1.8), 0.009, rng.randf_range(0.25, 0.45), {"long": 4.0})


func _blow_wave(b: Dictionary) -> void:
	puff(BALL, b["hit"], Vector3.ZERO, 0.14 * float(b["power"]), 0.12, {"grow": -0.4, "up": Vector3.UP})
	_sparks(b, 16)
	_act("wave", b, 0.40)


## Three rings run outwards from the place that was hit.
func _act_wave(act: Dictionary, _u: float, _delta: float) -> void:
	for i: int in range(3):
		var age: float = (float(act["age"]) - 0.07 * float(i)) / 0.25
		if age > 0.0 and age < 1.0:
			var wide: float = lerpf(0.06, 0.46 - 0.07 * float(i), 1.0 - (1.0 - age) * (1.0 - age)) * float(act["power"])
			paint(RING, act["hit"], Vector3.UP.rotated(Vector3.BACK, 0.3) * wide, wide * 0.72, age, 0.3 * float(i))


func _blow_tendrils(b: Dictionary) -> void:
	_sparks(b, 8)
	for i: int in range(6):
		puff(SMOKE, (b["at"] as Vector3) + Vector3(rng.randf_range(-0.3, 0.3), 0.08, rng.randf_range(-0.2, 0.2)), Vector3.UP * 0.4, 0.13, rng.randf_range(0.5, 0.8), {"grow": 0.8, "strength": 1.8})
	_act("tendrils", b, 0.62 + 0.2 * (float(b["power"]) - 1.0))


## Shadows reach up out of the ground, close round the target and sink back.
func _act_tendrils(act: Dictionary, u: float, _delta: float) -> void:
	var up: float = smoothstep(0.0, 0.16, u + 0.05) * (1.0 - smoothstep(0.66, 1.0, u))
	var on: Vector3 = _ground_of(act)
	for i: int in range(9):
		var round: float = TAU * float(i) / 9.0 + 0.3
		var out: Vector3 = Vector3(cos(round) * 0.30, 0.0, sin(round) * 0.24)
		var high: float = (0.46 if out.z < 0.05 else 0.22) * (0.8 + 0.2 * sin(float(i) * 2.7)) * float(act["power"]) * up
		var lean: Vector3 = (Vector3.UP - out * 0.9).normalized()
		paint(TENDRIL, on + out + lean * high, lean * high, 0.13 * float(act["power"]), 0.0, 0.11 * float(i))


func _blow_swamp(b: Dictionary) -> void:
	_sparks(b, 6)
	_act("swamp", b, 0.70 + 0.2 * (float(b["power"]) - 1.0))
	for i: int in range(9):
		var round: float = TAU * float(i) / 9.0
		puff(CLOUD, (b["at"] as Vector3) + Vector3(cos(round) * 0.16, 0.14, sin(round) * 0.14), Vector3(cos(round) * 0.9, 1.5 if sin(round) < 0.2 else 0.15, sin(round) * 0.4), rng.randf_range(0.12, 0.19) * float(b["power"]), rng.randf_range(0.40, 0.65), {"grow": 0.7, "drag": 3.0, "up": Vector3.UP})


## The mist hangs round the legs, bubbles rise out of it.
func _act_swamp(act: Dictionary, u: float, delta: float) -> void:
	var on: Vector3 = _ground_of(act)
	for i: int in range(_count(26.0 * (1.0 - u), delta)):
		_bubble(on + Vector3(rng.randf_range(-0.28, 0.28), rng.randf_range(0.10, 0.7), rng.randf_range(0.0, 0.25)))
		puff(CLOUD, on + Vector3(rng.randf_range(-0.30, 0.30), 0.09, rng.randf_range(-0.22, 0.16)), Vector3.UP * 0.12, rng.randf_range(0.07, 0.12), rng.randf_range(0.3, 0.5), {"grow": 0.5, "up": Vector3.UP})


func _blow_haunting(b: Dictionary) -> void:
	_flames(b, 7)
	_sparks(b, 10)
	_act("haunting", b, 0.60 + 0.2 * (float(b["power"]) - 1.0))


## The lights go round the target and up, before they go out.
func _act_haunting(act: Dictionary, u: float, delta: float) -> void:
	var on: Vector3 = _ground_of(act)
	var count: int = 3 if float(act["power"]) < 1.4 else 5
	for i: int in range(count):
		var round: float = clock * 9.0 + TAU * float(i) / float(count)
		var at: Vector3 = on + Vector3(cos(round) * 0.32, 0.30 + 0.75 * u + 0.10 * sin(round * 0.7), sin(round) * 0.28)
		var wide: float = 0.050 * (1.0 - smoothstep(0.6, 1.0, u))
		paint(FLAME, at + Vector3.UP * wide, Vector3.UP * wide * 1.9, wide, 0.1, 0.3 * float(i))
		paint(BALL, at, Vector3.UP * wide * 0.5, wide * 0.5, 0.0, 0.3 * float(i))
		if rng.randf() < delta * 40.0:
			puff(SPARK, at, Vector3.UP * 0.2, 0.008, 0.25, {"long": 2.0})


func _blow_collapse(b: Dictionary) -> void:
	for i: int in range(18):
		var from: Vector3 = anywhere().normalized() * rng.randf_range(0.28, 0.46)
		puff(SPARK, (b["hit"] as Vector3) + from, -from / 0.13, 0.012, 0.12, {"long": 5.0})
	_act("collapse", b, 0.46)


## It falls in on itself, and only then bursts.
func _act_collapse(act: Dictionary, _u: float, _delta: float) -> void:
	var age: float = act["age"]
	var power: float = act["power"]
	var hit: Vector3 = act["hit"]
	if age < 0.13:
		var wide: float = lerpf(0.24, 0.03, pow(age / 0.13, 1.6)) * power
		paint(ORB, hit, Vector3.UP * wide, wide, 0.0, 0.4)
	elif not act.has("burst"):
		act["burst"] = true
		_flash(hit, 0.40 * power, 0.10)
		_sparks(act, 16, 1.1)
		_smoke(hit, 5, 0.10)
		for i: int in range(7):
			var out: Vector3 = _off_the_body(act["way"])
			puff(TENDRIL, hit + out * 0.12, out * 0.8, rng.randf_range(0.07, 0.11) * power, rng.randf_range(0.18, 0.30), {"up": out, "long": 1.9, "drag": 3.0})
	else:
		var u: float = clampf((age - 0.13) / 0.22, 0.0, 1.0)
		if u < 1.0:
			var wide: float = lerpf(0.08, 0.42, 1.0 - (1.0 - u) * (1.0 - u)) * power
			paint(RING, hit, Vector3.UP * wide, wide, u, 0.4)
