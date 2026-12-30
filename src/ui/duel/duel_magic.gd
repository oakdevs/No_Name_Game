class_name DuelMagic
extends DuelMagicSprites
## The magic of one fighter, played after DuelSpells: light gathers where he casts from, the spell travels as its form,
## and its blow is what happens where it arrives. It also draws the ward of someone who defends with magic, and the
## circle under a critical, whose draught lifts hair and cloth. Runs on the duel's own clock; chance is seeded.

const Ice = preload("duel_magic_ice.gd")
const Shadow = preload("duel_magic_shadow.gd")
const Wind = preload("duel_magic_wind.gd")
const Light = preload("duel_magic_light.gd")
const Fire = preload("res://src/ui/duel/duel_magic_fire.gd")
const STAR: int = Shape.STAR
const RING: int = Shape.RING
const SPARK: int = Shape.SPARK
## How long something that has missed is still seen.
const GONE: float = 0.45
## Radius of the light on both fighters.
const REACH: float = 1.9
const WARD: float = 0.46

enum { IDLE, GATHERING, FLYING, PASSING }

var _stage_clock: DuelTheatre = null
var _last_time: float = 0.0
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
var volume: DuelMagicVolume
var _lamp: OmniLight3D
## Only the pearl crossing the palm and the light in the sky follow the unpaused clock.
var hold: Callable
var sky: ShaderMaterial
var _pool: float = 0.0
var _foot: Vector3 = Vector3.ZERO


## Let the renderer read the shader programs when the script loads. Each fighter
## still gets his own colours, clocks and transforms when the theatre dresses him.
static func _static_init() -> void:
	for shader: Shader in [SPRITE_SHADER, GLOW_SHADER, CIRCLE_SHADER, preload("duel_magic_glass.gdshader"),
			preload("duel_magic_flame.gdshader"), preload("duel_magic_basalt.gdshader"),
			Ice.PRISM, Ice.HOOP, Ice.PEARL, Wind.AIR, Light.LIGHT, Shadow.SKIN]:
		shader.get_rid()


func begin(who: DuelActor, spell_name: String) -> void:
	if is_inside_tree():
		_stage_clock = get_viewport().get_parent() as DuelTheatre
		if _stage_clock != null:
			_last_time = _stage_clock._clock
	actor = who
	spell = DuelSpells.named(spell_name)
	setup(spell)
	match spell["form"]:
		"shards", "rings":
			Ice.setup(self)
		"blades", "whirl":
			Wind.setup(self)
		"thundercloud", "stars", "ray":
			Light.setup(self)
		"orb", "wisps", "creeping", "fog":
			Shadow.setup(self)
		_:
			volume = DuelMagicVolume.new()
			volume.setup(self)
	_lamp = OmniLight3D.new()
	_lamp.light_color = tint
	_lamp.light_specular = 0.2
	_lamp.light_cull_mask = DuelStage.FIGURE_LAYER
	_lamp.visible = false
	_lamp.omni_range = REACH
	add_child(_lamp)


## Leave only the empty batches built with the fighter. A cut may interrupt a stop.
func clear() -> void:
	if sky != null:
		sky.set_shader_parameter("held", 0.0)
	hold = Callable()
	_state = IDLE
	_warded = null
	_plan = null
	_lifted = 0.0
	_pool = 0.0
	_due = 0.0
	_acts.clear()
	_flashes.clear()
	_puffs.clear()
	_shown.clear()
	_glows.clear()
	_solids.clear()
	_plumes = 0
	draw(0.0)
	_circle.hide()
	_ward.hide()
	_lamp.hide()
	if volume != null:
		volume.clear()
	if is_instance_valid(actor):
		actor.rig.updraft = 0.0


## Where it is now, for the pictures and for tests.
func place() -> Vector3:
	return _at


# ---------------------------------------------------------------------------
# What the theatre tells it
# ---------------------------------------------------------------------------

func gather(plan: DuelExchange) -> void:
	_plan = plan
	if volume != null:
		Fire.prepare(plan)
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
	var mat: ShaderMaterial = _ward.material_override
	var low: bool = plan.spell.get("kiln", false) and plan.spell.get("path") == DuelSpells.GROUND
	mat.set_shader_parameter("origin_y", -0.82 if low else 0.0)


## The moment it arrives. `at`: on the surface it strikes, towards the camera.
func land(plan: DuelExchange, at: Vector3) -> void:
	# The theatre lands before the next advance. Finish the last fraction of flight here.
	_at = plan.arrow_at(plan.contact).origin
	var way: Vector3 = _way() if String(spell["path"]) == DuelSpells.BOLT else actor.facing()
	var power: float = (1.5 if plan.crit else 1.0) + (0.4 if plan.lethal else 0.0)
	if plan.outcome == "miss" and String(spell["path"]) == DuelSpells.BOLT:
		_state = PASSING
		_speed = way * plan.speed()
		if volume != null:
			_at.y += 0.18
		_since = 0.0
		return
	_state = IDLE
	var ground: Vector3 = Vector3(plan.target.bone("hips").x, 0.0, 0.0)
	if volume != null and spell["path"] != DuelSpells.BOLT:
		ground = Fire.landing(self)
		at = ground + Vector3.UP * 0.08 if spell["path"] == DuelSpells.GROUND else Fire.destination(self)
	match plan.outcome:
		"miss":
			at = _at if volume == null else ground
			_flash(at, 0.40, 0.10)
			call("_blow_" + String(spell["blow"]), {"who": null, "at": Vector3(at.x, 0.0, at.z), "hit": at + Vector3.UP * 0.10, "way": way, "power": 0.8})
		"block":
			# On the ward, a little towards the camera.
			at = plan.struck + Vector3(0.0, 0.0, 0.14) if volume == null else Fire.destination(self)
			_flash(at, 0.54 * power, 0.14)
			if volume != null:
				_act("deflected", {"at": at, "hit": at, "who": null, "way": way, "spin": clock * 4.1}, 0.79 if spell["path"] == DuelSpells.SKY else 0.54)
			for i: int in range(16):
				var out: Vector3 = (anywhere() - way * 0.7).normalized()
				puff(SPARK, at, out * rng.randf_range(1.4, 3.6), rng.randf_range(0.008, 0.015), rng.randf_range(0.16, 0.34), {"long": 4.5, "drag": 3.0, "rise": -3.0})
			if volume == null:
				puff(RING, at, Vector3.ZERO, 0.10, 0.20, {"grow": 2.2, "up": Vector3.UP})
		_:
			_flash(at, 0.62 * power, 0.12)
			if volume == null or spell["path"] == DuelSpells.BOLT:
				puff(STAR, at, Vector3.ZERO, (0.14 if volume != null else 0.40) * power, 0.07, {"up": Vector3.UP})
			call("_blow_" + String(spell["blow"]), {"who": plan.target, "at": ground, "hit": at, "way": way, "power": power})


# ---------------------------------------------------------------------------
# Every picture
# ---------------------------------------------------------------------------

func advance(delta: float) -> void:
	# The theatre gives cloth a little time even in a freeze. Take only the part the duel used.
	if _stage_clock != null:
		delta = _stage_clock._clock - _last_time
		_last_time = _stage_clock._clock
	if hold.is_valid():
		hold.call()
		if _stage_clock._freeze <= 0.0:
			hold = Callable()
	if delta <= 0.0:
		return
	var glowing: float = 0.0
	match _state:
		GATHERING:
			_since += delta
			_at = actor.focus()
			glowing = smoothstep(0.0, 1.0, _since / _gathers)
			_draw_in(delta, glowing)
			var ray: float = _size * glowing * (1.4 + 0.27 * sin(clock * 24.0))
			if volume != null:
				ray *= 0.42
			paint(STAR, _at + Vector3.BACK * 0.065, Vector3.UP * ray, ray * 1.4)
		FLYING:
			_since += delta
			_at = _plan.arrow_at(clampf(_plan.time(), _plan.release, _plan.contact)).origin
			if volume != null:
				_at = Fire.flight(self, _at)
			glowing = 1.0
		PASSING:
			_since += delta
			_at += _speed * delta
			glowing = 1.0 - clampf(_since / GONE, 0.0, 1.0)
			if _since >= GONE:
				_state = IDLE
	if volume != null:
		volume.begin(clock, _at if _acts.is_empty() else _acts[0]["hit"])
	if glowing > 0.0:
		call("_form_" + String(spell["form"]), delta, glowing)
	for i: int in range(_acts.size() - 1, -1, -1):
		var act: Dictionary = _acts[i]
		act["age"] = float(act["age"]) + delta
		if float(act["age"]) >= float(act["life"]):
			_acts.remove_at(i)
		else:
			call("_act_" + String(act["name"]), act, float(act["age"]) / float(act["life"]), delta)
	if volume != null:
		volume.drift(delta)
		volume.finish()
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
	circle(Vector3(actor.position.x, 0.0, 0.0), 1.88 * (0.6 + 0.4 * smoothstep(0.0, 1.0, _lifted)), _lifted * 0.95)
	actor.rig.updraft = _lifted
	# The air from a staff pushes the long hem back as well as lifting it.
	if actor.style == DuelStyles.STAFF:
		for chain: DuelRig._Chain in actor.rig._chains:
			if chain.is_cape:
				for i: int in range(1, chain.points.size()):
					var down: float = float(i) / float(chain.points.size() - 1)
					chain.last[i] += Vector3.BACK * 26.0 * down * delta * DuelRig.SUBSTEP


func _draw_ward() -> void:
	if _warded == null:
		return
	var time: float = _warded.time() - _warded.contact
	if time < 0.0:
		_ward_at = actor.guard_mark()
	var there: float = smoothstep(-0.17, -0.05, time) * (1.0 - smoothstep(0.14, 0.36, time))
	var recoil: float = Fire.yield_distance(time) if _warded.spell.get("kiln", false) else 0.0
	ward(_ward_at - actor.facing() * recoil, actor.facing(), WARD * (0.75 + 0.25 * smoothstep(-0.17, 0.0, time)) * (1.0 + 0.10 * smoothstep(0.0, 0.3, time)), there, clampf(time / 0.24, 0.0, 1.0))
	if _warded.spell.get("form") in ["thundercloud", "ray"]:
		var tilt: float = smoothstep(-0.18, -0.055, time) * (1.0 - smoothstep(0.12, 0.34, time))
		_ward.rotate_object_local(Vector3.RIGHT, -1.05 * tilt)
		if _warded.spell["form"] == "ray":
			_ward.position.y -= Light.dip(time)
	if time > 0.4:
		_warded = null
		ward(_ward_at, actor.facing(), WARD, 0.0, 0.0)


## The light on both fighters comes from the spell itself and from every flash.
func _draw_light(delta: float, glowing: float) -> void:
	var energy: float = 1.75 * glowing
	var from: Vector3 = _at
	if glowing > 0.0:
		glow(_at, _size * 4.1 * (0.4 + 0.6 * glowing), 0.75 * glowing)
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
	_lamp.visible = energy > 0.01
	_lamp.light_energy = energy
	_lamp.position = from + Vector3(0.0, 0.05, 0.16)

	# Keep the colour of the spell on the painted path. Let the last light
	# die where the head went out, even when the flash lasts only one picture.
	var source: Vector3 = _at if glowing > 0.0 else from
	if energy > 0.01:
		_foot = Vector3(source.x, 0.021, source.z)
	var falloff: float = 1.0 / (1.0 + 0.32 * source.y * source.y)
	_pool = maxf(_pool * exp(-delta * 10.0), minf(0.47, energy * 0.21 * falloff))
	if _pool > 0.003:
		_glows.push_front({"ground": true, "at": _foot, "size": 1.14 + _pool * 0.93, "strength": _pool})


# ---------------------------------------------------------------------------
# Forms: what is seen while it gathers and on its way. `grown`: 0 to 1.
# ---------------------------------------------------------------------------

func _act_scar(b: Dictionary, u: float, _delta: float) -> void:
	Fire.scar(self, b, u)


func _act_deflected(b: Dictionary, u: float, _delta: float) -> void:
	Fire.deflected(self, b, u)


func _form_ball(delta: float, grown: float) -> void:
	Fire.comet(self, delta, grown, false)


func _form_eruptions(delta: float, grown: float) -> void:
	Fire.march(self, delta, grown)


func _form_rock(delta: float, grown: float) -> void:
	Fire.comet(self, delta, grown, true)


## A direction for things that burst off a body: back to where the spell came from and down more than up, so that the
## face stays free.
func _off_the_body(way: Vector3) -> Vector3:
	return (Vector3(0.0, rng.randf_range(-1.0, 0.45), rng.randf_range(-0.5, 0.9)) - way * rng.randf_range(0.0, 1.1)).normalized()


func _sparks(b: Dictionary, count: int, fast: float = 1.0) -> void:
	for i: int in range(count):
		var out: Vector3 = (_off_the_body(b["way"]) + anywhere() * 0.7).normalized()
		puff(SPARK, b["hit"], out * rng.randf_range(1.4, 3.8) * fast, rng.randf_range(0.008, 0.015), rng.randf_range(0.20, 0.46), {"long": 4.0, "drag": 1.8, "rise": -4.5})


func _blow_blaze(b: Dictionary) -> void:
	Fire.burst(self, b, "blaze")


func _blow_pillar(b: Dictionary) -> void:
	Fire.burst(self, b, "pillar")


func _act_embers(b: Dictionary, u: float, delta: float) -> void:
	Fire.embers(self, b, u, delta)


func _blow_crash(b: Dictionary) -> void:
	Fire.burst(self, b, "crash")


func _act_rime(b: Dictionary, u: float, _delta: float) -> void:
	mark(Shape.RIME, b["at"], 0.76, u)


func _form_shards(delta: float, grown: float) -> void:
	Ice.form_shards(self, delta, grown)


func _form_rings(delta: float, grown: float) -> void:
	Ice.form_rings(self, delta, grown)


func _blow_crystals(b: Dictionary) -> void:
	Ice.blow_crystals(self, b)


func _act_crystals(act: Dictionary, u: float, _delta: float) -> void:
	Ice.act_crystals(self, act, u, _delta)


func _blow_wave(b: Dictionary) -> void:
	Ice.blow_wave(self, b)


func _act_wave(act: Dictionary, _u: float, _delta: float) -> void:
	Ice.act_wave(self, act, _u, _delta)


func _act_rebound(b: Dictionary, u: float, delta: float) -> void:
	Ice.rebound(self, b, u, delta)


func _form_creeping(delta: float, grown: float) -> void:
	Shadow.creeping(self, delta, grown)


func _form_fog(delta: float, grown: float) -> void:
	Shadow.fog(self, delta, grown)


func _form_wisps(delta: float, grown: float) -> void:
	Shadow.wisps(self, delta, grown)


func _form_orb(delta: float, grown: float) -> void:
	Shadow.orb(self, delta, grown)


func _blow_tendrils(b: Dictionary) -> void:
	Shadow.strike(self, b)


func _act_tendrils(act: Dictionary, u: float, _delta: float) -> void:
	Shadow.tendrils(self, act, u, _delta)


func _blow_swamp(b: Dictionary) -> void:
	Shadow.strike(self, b)


func _act_swamp(act: Dictionary, u: float, delta: float) -> void:
	Shadow.swamp(self, act, u, delta)


func _blow_haunting(b: Dictionary) -> void:
	Shadow.strike(self, b)


func _act_haunting(act: Dictionary, u: float, delta: float) -> void:
	Shadow.haunting(self, act, u, delta)


func _blow_collapse(b: Dictionary) -> void:
	Shadow.strike(self, b)


func _act_collapse(act: Dictionary, _u: float, _delta: float) -> void:
	Shadow.collapse(self, act, _u, _delta)


func _act_disperse(b: Dictionary, u: float, _delta: float) -> void:
	Shadow.disperse(self, b, u)


func _form_blades(delta: float, grown: float) -> void:
	Wind.blades(self, delta, grown)


func _form_whirl(_delta: float, grown: float) -> void:
	Wind.whirl(self, _delta, grown)


func _blow_cuts(b: Dictionary) -> void:
	Wind.strike(self, b, "cuts")


func _act_cuts(act: Dictionary, _u: float, _delta: float) -> void:
	Wind.cuts(self, act, _u)


func _blow_twister(b: Dictionary) -> void:
	Wind.strike(self, b, "twister")


func _act_twister(act: Dictionary, u: float, delta: float) -> void:
	Wind.twister(self, act, u)


func _act_wind_return(b: Dictionary, _u: float, delta: float) -> void:
	Wind.rebound(self, b, delta)


func _form_thundercloud(delta: float, grown: float) -> void:
	Light.storm(self, delta, grown)


func _form_ray(delta: float, grown: float) -> void:
	Light.sun(self, delta, grown)


func _form_stars(delta: float, grown: float) -> void:
	Light.stars(self, delta, grown)


func _blow_stroke(b: Dictionary) -> void:
	Light.strike(self, b)


func _act_stroke(act: Dictionary, u: float, _delta: float) -> void:
	Light.stroke(self, act, u, _delta)


func _act_arcs(act: Dictionary, u: float, _delta: float) -> void:
	Light.arcs(self, act, u, _delta)


func _blow_starburst(b: Dictionary) -> void:
	Light.strike(self, b)


func _act_glitter(act: Dictionary, u: float, delta: float) -> void:
	Light.glitter(self, act, u, delta)


func _blow_column(b: Dictionary) -> void:
	Light.strike(self, b)


func _act_column(act: Dictionary, u: float, delta: float) -> void:
	Light.column(self, act, u, delta)


func _act_light_guard(b: Dictionary, u: float, delta: float) -> void:
	Light.guard(self, b, u, delta)
