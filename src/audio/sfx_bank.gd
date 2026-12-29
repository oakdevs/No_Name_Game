class_name SfxBank
extends Node
## Procedural tactical RPG SFX synthesizer and pooled playback bank.
##
## Synthesizes warm, punchy 16-bit mono AudioStreamWAV clips lazily on first use
## and caches them in memory (22050 Hz, zero external audio files) with tactile
## wooden/parchment UI cues, weighty combat & terrain impacts, per-SFX gain
## balancing, retrigger cooldowns, and safe headless/dummy-audio behavior.
##
## Milestone 3 compatibility: `SFX_IDS` / `list_sfx()` intentionally keep the
## original 21 clip IDs (asserted by test_milestone3_ui_and_features.gd).
## Expansion clips live in `EXTRA_SFX_IDS` and are fully usable through
## `has_sfx()`, `get_stream()`, and `play()`. Use `list_all_sfx()` to enumerate
## both banks together.

const MIX_RATE: int = 22050
const PLAYER_POOL_SIZE: int = 6
const BASE_SYNTH_SEED: int = 0x54414353 # Deterministic procedural clips ("TACS")

const VOICE_SINE: int = 0
const VOICE_TRIANGLE: int = 1
const VOICE_BRASS: int = 2
const VOICE_HARP: int = 3
const VOICE_FLUTE: int = 4
const VOICE_SOFT_SAW: int = 5
const VOICE_BELL: int = 6

const SFX_IDS: PackedStringArray = [
	"cursor",
	"confirm",
	"cancel",
	"move_step",
	"attack_melee",
	"attack_ranged",
	"attack_magic",
	"hit",
	"crit",
	"miss",
	"heal",
	"break_weapon",
	"terrain_hit",
	"terrain_break",
	"terrain_ignite",
	"phase_player",
	"phase_enemy",
	"level_up",
	"xp_tick",
	"victory",
	"defeat",
]

## Expansion-only clip IDs (kept separate so the legacy 21-clip list contract
## remains intact for existing tests and callers).
const EXTRA_SFX_IDS: PackedStringArray = [
	"crit_impact",
	"spell_cast",
	"spell_impact",
	"dodge_whoosh",
	"unit_spawn",
	"reinforcements",
	"objective_complete",
	"cutscene_page",
	"cutscene_impact",
	"victory_stinger",
	"defeat_stinger",
	"ui_hover",
	"ui_open",
	"ui_close",
	"weather_thunder",
	"swing_light",
	"swing_heavy",
	"thrust_lance",
	"bow_release",
	"guard_block",
	"armor_clang",
	"magic_charge",
	"unit_fall",
]

var muted: bool = false:
	set(value):
		muted = value
		if muted:
			stop_all()

var volume_db: float = -6.0:
	set(value):
		volume_db = value
		for i: int in range(_players.size()):
			var player: AudioStreamPlayer = _players[i]
			if is_instance_valid(player):
				var active_id: String = _player_sfx_ids[i] if i < _player_sfx_ids.size() else ""
				player.volume_db = volume_db + _get_sfx_gain_db(active_id)

var _streams: Dictionary = {}
var _known_sfx_index: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _player_sfx_ids: PackedStringArray = PackedStringArray()
var _next_player_idx: int = 0
var _jitter_rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _last_play_msec: Dictionary = {}

var _sfx_cooldown_msec: Dictionary = {
	"cursor": 55,
	"xp_tick": 45,
	"move_step": 40,
	"confirm": 35,
	"cancel": 35,
	"ui_hover": 45,
	"ui_open": 55,
	"ui_close": 55,
	"cutscene_page": 70,
	"cutscene_impact": 120,
	"crit_impact": 110,
	"spell_cast": 80,
	"spell_impact": 90,
	"dodge_whoosh": 65,
	"unit_spawn": 100,
	"reinforcements": 180,
	"objective_complete": 160,
	"victory_stinger": 250,
	"defeat_stinger": 250,
	"weather_thunder": 300,
	"swing_light": 55,
	"swing_heavy": 75,
	"thrust_lance": 65,
	"bow_release": 70,
	"guard_block": 70,
	"armor_clang": 85,
	"magic_charge": 100,
	"unit_fall": 110,
}

var _sfx_gain_db: Dictionary = {
	"cursor": -7.5,
	"xp_tick": -8.0,
	"confirm": -5.5,
	"cancel": -6.0,
	"move_step": -6.5,
	"miss": -2.5,
	"attack_melee": -1.5,
	"attack_ranged": -1.5,
	"attack_magic": -1.0,
	"heal": -2.5,
	"break_weapon": 0.0,
	"hit": 0.5,
	"crit": 1.5,
	"terrain_hit": 0.5,
	"terrain_break": 1.5,
	"terrain_ignite": 0.0,
	"phase_player": -2.0,
	"phase_enemy": -2.0,
	"level_up": -1.5,
	"victory": -1.5,
	"defeat": -2.0,
	"ui_hover": -9.0,
	"ui_open": -6.0,
	"ui_close": -6.5,
	"cutscene_page": -7.0,
	"cutscene_impact": 0.0,
	"crit_impact": 1.5,
	"spell_cast": -1.5,
	"spell_impact": 0.5,
	"dodge_whoosh": -2.5,
	"unit_spawn": -3.0,
	"reinforcements": -1.0,
	"objective_complete": -1.5,
	"victory_stinger": -1.5,
	"defeat_stinger": -2.0,
	"weather_thunder": -3.5,
	"swing_light": -3.0,
	"swing_heavy": -1.5,
	"thrust_lance": -2.0,
	"bow_release": -2.0,
	"guard_block": 0.0,
	"armor_clang": 0.5,
	"magic_charge": -2.0,
	"unit_fall": 0.5,
}


func _init() -> void:
	_jitter_rng.randomize()
	_register_sfx_ids()


func _ready() -> void:
	_ensure_pool()


func play(sfx_id: String, pitch_jitter: float = 0.04) -> void:
	if muted or _is_audio_unavailable() or not is_inside_tree():
		return
	var stream: AudioStreamWAV = _get_or_build_stream(sfx_id)
	if stream == null:
		return

	var cooldown_msec: int = int(_sfx_cooldown_msec.get(sfx_id, 0))
	if cooldown_msec > 0:
		var now_msec: int = Time.get_ticks_msec()
		var last_msec: int = int(_last_play_msec.get(sfx_id, -1000000))
		if now_msec - last_msec < cooldown_msec:
			return
		_last_play_msec[sfx_id] = now_msec

	_ensure_pool()
	if _players.is_empty():
		return

	var chosen_idx: int = _acquire_player_index()
	var player: AudioStreamPlayer = _players[chosen_idx]
	_player_sfx_ids[chosen_idx] = sfx_id
	player.stream = stream
	player.volume_db = volume_db + _get_sfx_gain_db(sfx_id)
	var safe_jitter: float = maxf(0.0, pitch_jitter)
	var pitch: float = 1.0
	if safe_jitter > 0.0:
		pitch = clampf(1.0 + _jitter_rng.randf_range(-safe_jitter, safe_jitter), 0.25, 4.0)
	player.pitch_scale = pitch
	player.play()


func stop_all() -> void:
	for player: AudioStreamPlayer in _players:
		if is_instance_valid(player) and player.playing:
			player.stop()


func has_sfx(sfx_id: String) -> bool:
	return _known_sfx_index.has(sfx_id)


func list_sfx() -> PackedStringArray:
	return SFX_IDS.duplicate()


## Returns every playable clip ID (legacy 21 IDs followed by expansion IDs).
func list_all_sfx() -> PackedStringArray:
	var all_ids: PackedStringArray = SFX_IDS.duplicate()
	all_ids.append_array(EXTRA_SFX_IDS)
	return all_ids


func get_stream(sfx_id: String) -> AudioStreamWAV:
	return _get_or_build_stream(sfx_id)


func _get_sfx_gain_db(sfx_id: String) -> float:
	if sfx_id.is_empty():
		return 0.0
	return float(_sfx_gain_db.get(sfx_id, 0.0))


func _is_audio_unavailable() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	if AudioServer.get_bus_count() <= 0:
		return true
	if AudioServer.get_driver_name() == "Dummy":
		return true
	return false


func _ensure_pool() -> void:
	if not _players.is_empty() or not is_inside_tree():
		return
	_player_sfx_ids.resize(PLAYER_POOL_SIZE)
	for i: int in range(PLAYER_POOL_SIZE):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "SfxPlayer_%d" % i
		player.volume_db = volume_db
		add_child(player)
		_players.append(player)
		_player_sfx_ids[i] = ""


func _acquire_player_index() -> int:
	var pool_size: int = _players.size()
	for offset: int in range(pool_size):
		var idx: int = (_next_player_idx + offset) % pool_size
		if not _players[idx].playing:
			_next_player_idx = (idx + 1) % pool_size
			return idx
	var fallback_idx: int = _next_player_idx
	_next_player_idx = (_next_player_idx + 1) % pool_size
	return fallback_idx


func _register_sfx_ids() -> void:
	_known_sfx_index.clear()
	var idx: int = 0
	for sfx_id: String in SFX_IDS:
		_known_sfx_index[sfx_id] = idx
		idx += 1
	for sfx_id: String in EXTRA_SFX_IDS:
		_known_sfx_index[sfx_id] = idx
		idx += 1


func _get_or_build_stream(sfx_id: String) -> AudioStreamWAV:
	if _streams.has(sfx_id):
		return _streams[sfx_id] as AudioStreamWAV
	if not _known_sfx_index.has(sfx_id):
		return null
	var clip_idx: int = int(_known_sfx_index[sfx_id])
	var synth_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	synth_rng.seed = BASE_SYNTH_SEED + clip_idx * 0x9E3779
	var wav: AudioStreamWAV = _synth_sfx(sfx_id, synth_rng)
	if wav != null:
		_streams[sfx_id] = wav
	return wav


func _build_bank() -> void:
	for sfx_id: String in list_all_sfx():
		_get_or_build_stream(sfx_id)


func _synth_sfx(sfx_id: String, synth_rng: RandomNumberGenerator) -> AudioStreamWAV:
	match sfx_id:
		"cursor":
			return _synth_cursor(synth_rng)
		"confirm":
			return _synth_confirm(synth_rng)
		"cancel":
			return _synth_cancel(synth_rng)
		"move_step":
			return _synth_move_step(synth_rng)
		"attack_melee":
			return _synth_attack_melee(synth_rng)
		"attack_ranged":
			return _synth_attack_ranged(synth_rng)
		"attack_magic":
			return _synth_attack_magic(synth_rng)
		"hit":
			return _synth_hit(synth_rng)
		"crit":
			return _synth_crit(synth_rng)
		"miss":
			return _synth_miss(synth_rng)
		"heal":
			return _synth_heal()
		"break_weapon":
			return _synth_break_weapon(synth_rng)
		"terrain_hit":
			return _synth_terrain_hit(synth_rng)
		"terrain_break":
			return _synth_terrain_break(synth_rng)
		"terrain_ignite":
			return _synth_terrain_ignite(synth_rng)
		"phase_player":
			return _synth_phase_player()
		"phase_enemy":
			return _synth_phase_enemy()
		"level_up":
			return _synth_level_up()
		"xp_tick":
			return _synth_xp_tick(synth_rng)
		"victory":
			return _synth_victory()
		"defeat":
			return _synth_defeat()
		# Expansion clips.
		"crit_impact":
			return _synth_crit_impact(synth_rng)
		"spell_cast":
			return _synth_spell_cast(synth_rng)
		"spell_impact":
			return _synth_spell_impact(synth_rng)
		"dodge_whoosh":
			return _synth_dodge_whoosh(synth_rng)
		"unit_spawn":
			return _synth_unit_spawn()
		"reinforcements":
			return _synth_reinforcements(synth_rng)
		"objective_complete":
			return _synth_objective_complete()
		"cutscene_page":
			return _synth_cutscene_page(synth_rng)
		"cutscene_impact":
			return _synth_cutscene_impact(synth_rng)
		"victory_stinger":
			return _synth_victory_stinger()
		"defeat_stinger":
			return _synth_defeat_stinger()
		"ui_hover":
			return _synth_ui_hover(synth_rng)
		"ui_open":
			return _synth_ui_open(synth_rng)
		"ui_close":
			return _synth_ui_close(synth_rng)
		"weather_thunder":
			return _synth_weather_thunder(synth_rng)
		# Combat-feel expansion clips.
		"swing_light":
			return _synth_swing_light(synth_rng)
		"swing_heavy":
			return _synth_swing_heavy(synth_rng)
		"thrust_lance":
			return _synth_thrust_lance(synth_rng)
		"bow_release":
			return _synth_bow_release(synth_rng)
		"guard_block":
			return _synth_guard_block(synth_rng)
		"armor_clang":
			return _synth_armor_clang(synth_rng)
		"magic_charge":
			return _synth_magic_charge(synth_rng)
		"unit_fall":
			return _synth_unit_fall(synth_rng)
		_:
			return null


# ---------------------------------------------------------------------------
# UI & subtle tactile cues (warm wood/parchment — zero shrill bells!)
# ---------------------------------------------------------------------------

func _synth_cursor(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# 24ms warm muted wooden/parchment tick: bandpass noise + 320->180 Hz wood tap
	var duration: float = 0.024
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var dt: float = 1.0 / float(MIX_RATE)
	var phase: float = 0.0
	var lp_hi: float = 0.0
	var lp_lo: float = 0.0
	var a_hi: float = _lp_alpha(1250.0)
	var a_lo: float = _lp_alpha(380.0)
	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var norm: float = t / duration
		var freq: float = lerpf(320.0, 180.0, norm)
		phase += freq * dt
		var raw: float = rng.randf_range(-1.0, 1.0)
		lp_hi = lerpf(lp_hi, raw, a_hi)
		lp_lo = lerpf(lp_lo, raw, a_lo)
		var bp_tick: float = (lp_hi - lp_lo) * exp(-t * 290.0) * 0.72
		var wood_tap: float = _osc_sine(phase) * exp(-t * 195.0) * 0.85
		var attack: float = minf(1.0, t / 0.0012)
		samples[i] = (wood_tap + bp_tick) * attack * 0.42
	_apply_lowpass_inplace(samples, 1350.0)
	return _samples_to_wav(samples)


func _synth_confirm(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~65ms tactile double-layer wooden latch / leather book tap (zero >1kHz ringing)
	var duration: float = 0.065
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var dt: float = 1.0 / float(MIX_RATE)
	var p_body: float = 0.0
	var p_latch: float = 0.0
	var lp_hi: float = 0.0
	var lp_lo: float = 0.0
	var a_hi: float = _lp_alpha(860.0)
	var a_lo: float = _lp_alpha(230.0)
	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var raw: float = rng.randf_range(-1.0, 1.0)
		lp_hi = lerpf(lp_hi, raw, a_hi)
		lp_lo = lerpf(lp_lo, raw, a_lo)
		var snap_noise: float = lp_hi - lp_lo

		# Layer 1: warm low-mid woody body tap (~285 -> 205 Hz)
		var f_body: float = lerpf(285.0, 205.0, minf(1.0, t / 0.032))
		p_body += f_body * dt
		var env1: float = minf(1.0, t / 0.0018) * exp(-t * 82.0)
		var wood1: float = (_osc_sine(p_body) * 0.82 + _osc_sine(p_body * 2.0) * 0.14) * env1
		var leather1: float = snap_noise * exp(-t * 175.0) * 0.52

		# Layer 2: crisp muted latch settle at t = 18ms (~335 -> 245 Hz)
		var wood2: float = 0.0
		var snap2: float = 0.0
		var t2: float = t - 0.018
		if t2 > 0.0:
			var f_latch: float = lerpf(335.0, 245.0, minf(1.0, t2 / 0.035))
			p_latch += f_latch * dt
			var env2: float = minf(1.0, t2 / 0.0015) * exp(-t2 * 96.0)
			wood2 = _osc_sine(p_latch) * env2 * 0.68
			snap2 = snap_noise * exp(-t2 * 190.0) * 0.42

		samples[i] = tanh((wood1 + leather1 + wood2 + snap2) * 1.05) * 0.56
	_apply_lowpass_inplace(samples, 920.0)
	return _samples_to_wav(samples)


func _synth_cancel(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~75ms soft muted low wooden knock (~190 -> 115 Hz damped thud + subtle brush)
	var duration: float = 0.075
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var dt: float = 1.0 / float(MIX_RATE)
	var phase: float = 0.0
	var lp_hi: float = 0.0
	var lp_lo: float = 0.0
	var a_hi: float = _lp_alpha(760.0)
	var a_lo: float = _lp_alpha(190.0)
	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var norm: float = t / duration
		var freq: float = lerpf(190.0, 115.0, minf(1.0, norm * 1.15))
		phase += freq * dt

		var raw: float = rng.randf_range(-1.0, 1.0)
		lp_hi = lerpf(lp_hi, raw, a_hi)
		lp_lo = lerpf(lp_lo, raw, a_lo)
		var brush: float = (lp_hi - lp_lo) * exp(-t * 88.0) * 0.36

		var attack: float = minf(1.0, t / 0.0022)
		var thud_env: float = attack * exp(-t * 58.0)
		var thud: float = (_osc_sine(phase) * 0.82 + _osc_triangle(phase) * 0.18) * thud_env
		samples[i] = (thud + brush) * 0.58
	_apply_lowpass_inplace(samples, 820.0)
	return _samples_to_wav(samples)


func _synth_move_step(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~50ms subtle soft leather boot / grass thud
	var duration: float = 0.050
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var dt: float = 1.0 / float(MIX_RATE)
	var phase: float = 0.0
	var lp_hi: float = 0.0
	var lp_lo: float = 0.0
	var a_hi: float = _lp_alpha(740.0)
	var a_lo: float = _lp_alpha(160.0)
	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var freq: float = lerpf(148.0, 64.0, minf(1.0, t / 0.036))
		phase += freq * dt
		var raw: float = rng.randf_range(-1.0, 1.0)
		lp_hi = lerpf(lp_hi, raw, a_hi)
		lp_lo = lerpf(lp_lo, raw, a_lo)
		var attack: float = minf(1.0, t / 0.0025)
		var thud: float = _osc_sine(phase) * attack * exp(-t * 86.0) * 0.78
		var scuff: float = (lp_hi - lp_lo) * _env_ad(t, 0.006, 0.044, 2.2) * 0.56
		samples[i] = (thud + scuff) * 0.54
	_apply_lowpass_inplace(samples, 950.0)
	return _samples_to_wav(samples)


func _synth_xp_tick(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~22ms ultra-soft parchment/counter tick
	var duration: float = 0.022
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var dt: float = 1.0 / float(MIX_RATE)
	var phase: float = 0.0
	var lp_hi: float = 0.0
	var lp_lo: float = 0.0
	var a_hi: float = _lp_alpha(1350.0)
	var a_lo: float = _lp_alpha(480.0)
	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var freq: float = lerpf(410.0, 265.0, t / duration)
		phase += freq * dt
		var raw: float = rng.randf_range(-1.0, 1.0)
		lp_hi = lerpf(lp_hi, raw, a_hi)
		lp_lo = lerpf(lp_lo, raw, a_lo)
		var attack: float = minf(1.0, t / 0.0012)
		var tap: float = _osc_sine(phase) * attack * exp(-t * 245.0) * 0.72
		var paper: float = (lp_hi - lp_lo) * exp(-t * 340.0) * 0.58
		samples[i] = (tap + paper) * 0.38
	_apply_lowpass_inplace(samples, 1450.0)
	return _samples_to_wav(samples)


# ---------------------------------------------------------------------------
# Combat attacks, dodges & heavy visceral impacts
# ---------------------------------------------------------------------------

func _synth_attack_melee(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~210ms sharp steel slash whoosh: swept BP air rush + low-mid body + subtle steel edge
	var duration: float = 0.210
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var dt: float = 1.0 / float(MIX_RATE)
	var lp1: float = 0.0
	var lp2: float = 0.0
	var hp_state: float = 0.0
	var body_p: float = 0.0
	var m1: float = 0.0
	var m2: float = 0.0
	var m3: float = 0.0
	var hp_a: float = _lp_alpha(320.0)
	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var norm: float = t / duration
		# Skewed slash arc so acceleration peaks quickly near 38% of swing
		var arc: float = pow(sin(clampf(pow(norm, 0.78), 0.0, 1.0) * PI), 1.25)
		var raw: float = rng.randf_range(-1.0, 1.0)
		var cutoff_hz: float = lerpf(420.0, 2900.0, arc)
		var a: float = _lp_alpha(cutoff_hz)
		lp1 = lerpf(lp1, raw, a)
		lp2 = lerpf(lp2, lp1, a)
		hp_state = lerpf(hp_state, lp2, hp_a)
		var air_rush: float = (lp2 - hp_state) * arc * 1.45

		# Low-mid blade body whoosh
		var body_freq: float = lerpf(320.0, 118.0, norm)
		body_p += body_freq * dt
		var body: float = (_osc_sine(body_p) * 0.7 + _osc_triangle(body_p) * 0.3) * arc * 0.34

		# Subtle metallic edge scrape (restrained, honed steel — never shrill)
		var edge_env: float = _env_ad(maxf(0.0, t - 0.022), 0.012, 0.135, 2.3)
		var drop: float = lerpf(1.06, 0.84, norm)
		m1 += 1640.0 * drop * dt
		m2 += 2380.0 * drop * dt
		m3 += 3260.0 * drop * dt
		var steel: float = (_osc_sine(m1) * 0.48 + _osc_sine(m2) * 0.34 + _osc_sine(m3) * 0.18) * edge_env * 0.20

		samples[i] = tanh((air_rush + body + steel) * 1.2) * 0.78
	return _samples_to_wav(samples)


func _synth_attack_ranged(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~190ms tight bowstring release twang + fast whistling arrow zip
	var duration: float = 0.190
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var dt: float = 1.0 / float(MIX_RATE)
	var riser_p: float = 0.0
	var twang_p: float = 0.0
	var zip_p: float = 0.0
	var lp_hi: float = 0.0
	var lp_lo: float = 0.0
	var a_lo: float = _lp_alpha(520.0)
	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var norm: float = t / duration
		var raw: float = rng.randf_range(-1.0, 1.0)

		# Bow riser wood thump at release
		riser_p += lerpf(185.0, 92.0, minf(1.0, t / 0.045)) * dt
		var riser: float = _osc_sine(riser_p) * exp(-t * 78.0) * 0.52

		# Tight bowstring release twang
		var twang_freq: float = 178.0 + 185.0 * exp(-t * 48.0)
		twang_p += twang_freq * dt
		var twang_env: float = exp(-t * 32.0)
		var twang: float = (_osc_triangle(twang_p) * 0.68 + _osc_square(twang_p, 0.22) * 0.22) * twang_env * 0.62

		# Fast arrow zip (swept bandpass air + subtle aerodynamic whistle)
		var zip_env: float = _env_ad(maxf(0.0, t - 0.014), 0.010, 0.174, 1.75)
		var air_cut: float = lerpf(2700.0, 950.0, norm)
		lp_hi = lerpf(lp_hi, raw, _lp_alpha(air_cut))
		lp_lo = lerpf(lp_lo, raw, a_lo)
		var zip_noise: float = (lp_hi - lp_lo) * zip_env * 0.95
		var snap: float = (lp_hi - lp_lo) * exp(-t * 190.0) * 0.65

		zip_p += lerpf(1620.0, 740.0, norm) * dt
		var whistle: float = _osc_sine(zip_p) * zip_env * 0.20

		samples[i] = tanh((riser + twang + zip_noise + snap + whistle) * 1.18) * 0.78
	return _samples_to_wav(samples)


func _synth_attack_magic(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~320ms swirling arcane surge + fiery crackle whoosh
	var duration: float = 0.320
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var dt: float = 1.0 / float(MIX_RATE)
	var sub_p: float = 0.0
	var a1: float = 0.0
	var a2: float = 0.0
	var a3: float = 0.0
	var lp_fire: float = 0.0
	var hp_fire: float = 0.0
	var hp_a: float = _lp_alpha(260.0)
	var crackle_times: PackedFloat32Array = PackedFloat32Array([0.045, 0.088, 0.132, 0.178, 0.225, 0.268])
	var prev_raw: float = 0.0
	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var norm: float = t / duration
		var raw: float = rng.randf_range(-1.0, 1.0)

		# Deep arcane bloom sub-swell
		sub_p += lerpf(118.0, 56.0, norm) * dt
		var sub_env: float = _env_ad(t, 0.025, 0.295, 1.65)
		var sub: float = _osc_sine(sub_p) * sub_env * 0.45

		# Swirling dual-harmonic arcane surge with chorus swirl
		var surge_arc: float = sin(clampf(norm, 0.0, 1.0) * PI)
		var swirl_lfo: float = 1.0 + 0.045 * sin(t * TAU * 15.0)
		var base_freq: float = lerpf(220.0, 480.0, surge_arc) * swirl_lfo
		a1 += base_freq * dt
		a2 += base_freq * 1.498 * dt
		a3 += base_freq * 2.01 * dt
		var swirl_amp: float = 0.76 + 0.24 * sin(t * TAU * 13.0)
		var arcane_env: float = _env_ad(t, 0.032, 0.288, 1.55)
		var arcane: float = (_osc_sine(a1) * 0.52 + _osc_triangle(a2) * 0.30 + _osc_sine(a3) * 0.18) * arcane_env * swirl_amp * 0.56

		# Fiery whoosh (swept bandpass noise)
		var fire_cut: float = lerpf(360.0, 2150.0, pow(surge_arc, 0.85))
		lp_fire = lerpf(lp_fire, raw, _lp_alpha(fire_cut))
		hp_fire = lerpf(hp_fire, lp_fire, hp_a)
		var fire_whoosh: float = (lp_fire - hp_fire) * _env_ad(t, 0.028, 0.292, 1.45) * 1.05

		# Fiery crackle pops
		var hp_spark: float = raw - prev_raw * 0.72
		prev_raw = raw
		var crackle: float = 0.0
		for c_idx: int in range(crackle_times.size()):
			var lt: float = t - crackle_times[c_idx]
			if lt >= 0.0 and lt < 0.016:
				crackle += hp_spark * exp(-lt * 240.0) * 0.46

		samples[i] = tanh((sub + arcane + fire_whoosh + crackle) * 1.25) * 0.80
	_apply_lowpass_inplace(samples, 4400.0)
	return _samples_to_wav(samples)


func _synth_hit(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~240ms meaty, weighty combat impact:
	# - Deep sub-bass body slam (155 -> 34 Hz exponential pitch drop)
	# - Mid-frequency crunch/armor thud (saturated triangle + filtered burst)
	# - Crisp sharp transient crack at t = 0..18ms (white/pink noise slap)
	# - Brief metallic blade bite resonance
	# - Soft-clipping (tanh) punch
	var duration: float = 0.240
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var dt: float = 1.0 / float(MIX_RATE)
	var sub_p: float = 0.0
	var mid_p: float = 0.0
	var bite1_p: float = 0.0
	var bite2_p: float = 0.0
	var pink_b0: float = 0.0
	var pink_b1: float = 0.0
	var lp_mid: float = 0.0
	var hp_mid: float = 0.0
	var a_mid_hi: float = _lp_alpha(1550.0)
	var a_mid_lo: float = _lp_alpha(240.0)
	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var raw: float = rng.randf_range(-1.0, 1.0)
		pink_b0 = 0.96 * pink_b0 + raw * 0.16
		pink_b1 = 0.82 * pink_b1 + raw * 0.34
		var pink: float = pink_b0 + pink_b1

		# 1. Deep sub-bass body slam: fast exponential drop 155 -> 34 Hz
		var sub_freq: float = 34.0 + 121.0 * exp(-t * 36.0)
		sub_p += sub_freq * dt
		var sub_slam: float = _osc_sine(sub_p) * exp(-t * 14.2) * 1.08

		# 2. Mid-frequency crunch / armor thud
		var mid_freq: float = 82.0 + 215.0 * exp(-t * 32.0)
		mid_p += mid_freq * dt
		var armor_body: float = tanh(_osc_triangle(mid_p) * 1.85) * exp(-t * 27.0) * 0.56
		lp_mid = lerpf(lp_mid, raw, a_mid_hi)
		hp_mid = lerpf(hp_mid, lp_mid, a_mid_lo)
		var crunch_burst: float = (lp_mid - hp_mid) * exp(-t * 38.0) * 0.88

		# 3. Crisp sharp transient crack at t = 0..18ms
		var crack: float = 0.0
		if t < 0.022:
			var crack_env: float = exp(-t * 155.0)
			crack = (raw * 0.58 + pink * 0.72) * crack_env * 0.92

		# 4. Brief metallic blade bite resonance
		var bite_drop: float = lerpf(1.05, 0.86, minf(1.0, t / 0.09))
		bite1_p += 1260.0 * bite_drop * dt
		bite2_p += 1910.0 * bite_drop * dt
		var blade_bite: float = (_osc_sine(bite1_p) * 0.58 + _osc_sine(bite2_p) * 0.42) * exp(-t * 62.0) * 0.24

		samples[i] = tanh((sub_slam + armor_body + crunch_burst + crack + blade_bite) * 1.55) * 0.90
	return _samples_to_wav(samples)


func _synth_crit(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~420ms devastating critical hit:
	# - Crisp pre-impact steel glint flash (0..35ms)
	# - Massive sub-bass shockwave boom (180 -> 28 Hz)
	# - Heavy armor-shatter crackle
	# - Resonant heroic brass/steel power chord ring
	var duration: float = 0.420
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var dt: float = 1.0 / float(MIX_RATE)
	var impact_time: float = 0.034

	var g1: float = 0.0
	var g2: float = 0.0
	var g3: float = 0.0
	var sub_p: float = 0.0
	var mid_p: float = 0.0
	var ch1: float = 0.0
	var ch2: float = 0.0
	var ch3: float = 0.0
	var ch4: float = 0.0

	var shatter_times: PackedFloat32Array = PackedFloat32Array([0.0, 0.024, 0.056, 0.094, 0.142])
	var shatter_freqs: PackedFloat32Array = PackedFloat32Array([1420.0, 1960.0, 1180.0, 2340.0, 1620.0])
	var shatter_phases: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])

	var lp_mid: float = 0.0
	var hp_mid: float = 0.0
	var prev_raw: float = 0.0
	var a_hi: float = _lp_alpha(2200.0)
	var a_lo: float = _lp_alpha(280.0)

	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var raw: float = rng.randf_range(-1.0, 1.0)
		var hp_noise: float = raw - prev_raw * 0.70
		prev_raw = raw
		lp_mid = lerpf(lp_mid, raw, a_hi)
		hp_mid = lerpf(hp_mid, lp_mid, a_lo)
		var bp_noise: float = lp_mid - hp_mid

		# 1. Pre-impact steel glint flash (0..35ms)
		var glint: float = 0.0
		if t < 0.052:
			var glint_rise: float = lerpf(0.92, 1.14, minf(1.0, t / impact_time))
			g1 += 1320.0 * glint_rise * dt
			g2 += 1980.0 * glint_rise * dt
			g3 += 2640.0 * glint_rise * dt
			var glint_env: float = _env_ad(t, 0.024, 0.052, 2.0)
			glint = (_osc_sine(g1) * 0.45 + _osc_sine(g2) * 0.35 + _osc_sine(g3) * 0.20) * glint_env * 0.42
			glint += bp_noise * glint_env * 0.25

		var impact_mix: float = 0.0
		var t_imp: float = t - impact_time
		if t_imp >= 0.0:
			# 2. Massive sub-bass shockwave boom (180 -> 28 Hz)
			var sub_freq: float = 28.0 + 152.0 * exp(-t_imp * 25.0)
			sub_p += sub_freq * dt
			var shockwave: float = _osc_sine(sub_p) * exp(-t_imp * 8.2) * 1.18

			# Heavy punch body + slap transient
			var mid_freq: float = 72.0 + 240.0 * exp(-t_imp * 26.0)
			mid_p += mid_freq * dt
			var punch_body: float = tanh(_osc_triangle(mid_p) * 2.0) * exp(-t_imp * 18.0) * 0.58
			var slap: float = (raw * 0.55 + bp_noise * 0.85) * exp(-t_imp * 115.0) * 0.98

			# 3. Heavy armor-shatter crackle
			var shatter: float = 0.0
			for s: int in range(shatter_times.size()):
				var lt: float = t_imp - shatter_times[s]
				if lt >= 0.0 and lt < 0.095:
					var sf: float = shatter_freqs[s] * lerpf(1.04, 0.84, lt / 0.095)
					shatter_phases[s] += sf * dt
					var shard_tone: float = (_osc_sine(shatter_phases[s]) * 0.62 + _osc_sine(shatter_phases[s] * 1.41) * 0.38) * exp(-lt * 52.0)
					var shard_crack: float = (hp_noise * 0.52 + bp_noise * 0.48) * exp(-lt * 95.0)
					var w: float = 0.52 / (1.0 + float(s) * 0.38)
					shatter += (shard_tone * 0.45 + shard_crack * 0.75) * w

			# 4. Resonant heroic brass/steel power chord ring (D4 + A4 + D5 + warm steel A5)
			ch1 += 293.66 * dt
			ch2 += 440.00 * dt
			ch3 += 587.33 * dt
			ch4 += 880.00 * dt
			var chord_env: float = _env_ad(maxf(0.0, t_imp - 0.010), 0.018, 0.376, 1.75)
			var brass_chord: float = (
				_osc_brass(ch1) * 0.36
				+ _osc_brass(ch2) * 0.32
				+ _osc_brass(ch3) * 0.24
				+ _osc_sine(ch4) * 0.12
			) * chord_env * 0.52

			impact_mix = shockwave + punch_body + slap + shatter + brass_chord

		samples[i] = tanh((glint + impact_mix) * 1.50) * 0.92
	_apply_lowpass_inplace(samples, 5200.0)
	return _samples_to_wav(samples)


func _synth_miss(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~160ms clean air whoosh dodge swoosh (no high beep)
	var duration: float = 0.160
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var dt: float = 1.0 / float(MIX_RATE)
	var lp1: float = 0.0
	var lp2: float = 0.0
	var hp_state: float = 0.0
	var breath_p: float = 0.0
	var hp_a: float = _lp_alpha(230.0)
	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var norm: float = t / duration
		var raw: float = rng.randf_range(-1.0, 1.0)
		var cut_hz: float = lerpf(1850.0, 420.0, norm)
		var a: float = _lp_alpha(cut_hz)
		lp1 = lerpf(lp1, raw, a)
		lp2 = lerpf(lp2, lp1, a)
		hp_state = lerpf(hp_state, lp2, hp_a)
		var swoosh_env: float = pow(sin(clampf(norm, 0.0, 1.0) * PI), 1.35)
		var air: float = (lp2 - hp_state) * swoosh_env * 1.35

		breath_p += lerpf(240.0, 115.0, norm) * dt
		var breath: float = _osc_sine(breath_p) * swoosh_env * 0.14
		samples[i] = (air + breath) * 0.64
	return _samples_to_wav(samples)


func _synth_heal() -> AudioStreamWAV:
	# ~390ms warm mid-register harp/celesta restorative arpeggio (non-shrill)
	var duration: float = 0.390
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var notes: PackedFloat32Array = PackedFloat32Array([329.63, 392.00, 493.88, 587.33, 783.99])
	var starts: PackedFloat32Array = PackedFloat32Array([0.0, 0.052, 0.104, 0.156, 0.208])
	var durs: PackedFloat32Array = PackedFloat32Array([0.15, 0.15, 0.16, 0.17, 0.18])
	var phases: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
	var dt: float = 1.0 / float(MIX_RATE)
	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var vibrato: float = 1.0 + 0.004 * sin(t * TAU * 7.5)
		var mix: float = 0.0
		for n: int in range(notes.size()):
			var env: float = _env_note(t, starts[n], durs[n], 0.010, 0.105)
			if env <= 0.0:
				continue
			phases[n] += notes[n] * vibrato * dt
			mix += _osc_warm_harp(phases[n]) * env * 0.38
		samples[i] = mix * 0.76
	_apply_lowpass_inplace(samples, 3200.0)
	return _samples_to_wav(samples)


func _synth_break_weapon(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~310ms weapon snap + metallic shard clatter (tactile, not ear-piercing)
	var duration: float = 0.310
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var dt: float = 1.0 / float(MIX_RATE)
	var snap_p: float = 0.0
	var shard_times: PackedFloat32Array = PackedFloat32Array([0.0, 0.048, 0.098, 0.154, 0.215])
	var shard_freqs: PackedFloat32Array = PackedFloat32Array([1720.0, 2240.0, 1490.0, 2580.0, 1920.0])
	var shard_amps: PackedFloat32Array = PackedFloat32Array([0.85, 0.58, 0.48, 0.36, 0.26])
	var phases: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
	var prev_noise: float = 0.0
	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var raw: float = rng.randf_range(-1.0, 1.0)
		var hp_noise: float = raw - prev_noise * 0.68
		prev_noise = raw

		# Initial fracture thud
		snap_p += lerpf(195.0, 68.0, minf(1.0, t / 0.07)) * dt
		var thud: float = _osc_sine(snap_p) * exp(-t * 36.0) * 0.62

		var mix: float = thud
		for s: int in range(shard_times.size()):
			var local_t: float = t - shard_times[s]
			if local_t < 0.0 or local_t > 0.090:
				continue
			var freq: float = shard_freqs[s] * lerpf(1.05, 0.82, local_t / 0.090)
			phases[s] += freq * dt
			var ping: float = (_osc_sine(phases[s]) * 0.64 + _osc_sine(phases[s] * 1.45) * 0.36) * exp(-local_t * 58.0)
			var crack: float = hp_noise * exp(-local_t * 115.0) * 0.60
			mix += (ping * 0.55 + crack) * shard_amps[s]
		samples[i] = tanh(mix * 1.25) * 0.78
	_apply_lowpass_inplace(samples, 4200.0)
	return _samples_to_wav(samples)


# ---------------------------------------------------------------------------
# Destructible & interactive terrain impacts
# ---------------------------------------------------------------------------

func _synth_terrain_hit(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~220ms heavy stone/wood crunch & splinter impact
	var duration: float = 0.220
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var dt: float = 1.0 / float(MIX_RATE)
	var sub_p: float = 0.0
	var lp_grit: float = 0.0
	var hp_grit: float = 0.0
	var lp_snap: float = 0.0
	var hp_snap: float = 0.0
	var a_grit_hi: float = _lp_alpha(1200.0)
	var a_grit_lo: float = _lp_alpha(170.0)
	var a_snap_hi: float = _lp_alpha(2600.0)
	var a_snap_lo: float = _lp_alpha(850.0)
	var spl_times: PackedFloat32Array = PackedFloat32Array([0.0, 0.022, 0.056])
	var spl_freqs: PackedFloat32Array = PackedFloat32Array([430.0, 590.0, 345.0])
	var spl_phases: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var raw: float = rng.randf_range(-1.0, 1.0)

		# Heavy stone/timber impact thud
		var sub_freq: float = 42.0 + 125.0 * exp(-t * 32.0)
		sub_p += sub_freq * dt
		var thud: float = (_osc_sine(sub_p) * 0.80 + _osc_triangle(sub_p) * 0.25) * exp(-t * 17.5) * 0.96

		# Gritty stone/wood crunch body
		lp_grit = lerpf(lp_grit, raw, a_grit_hi)
		hp_grit = lerpf(hp_grit, lp_grit, a_grit_lo)
		var grit_mod: float = 0.72 + 0.28 * sin(t * TAU * 74.0)
		var crunch: float = (lp_grit - hp_grit) * exp(-t * 24.0) * grit_mod * 1.15

		# Staggered wood/stone splinter cracks
		lp_snap = lerpf(lp_snap, raw, a_snap_hi)
		hp_snap = lerpf(hp_snap, lp_snap, a_snap_lo)
		var bp_snap: float = lp_snap - hp_snap
		var splinters: float = 0.0
		for s: int in range(spl_times.size()):
			var lt: float = t - spl_times[s]
			if lt >= 0.0 and lt < 0.065:
				spl_phases[s] += spl_freqs[s] * lerpf(1.08, 0.78, lt / 0.065) * dt
				var knock: float = _osc_sine(spl_phases[s]) * exp(-lt * 95.0) * 0.45
				var crack: float = bp_snap * exp(-lt * 135.0) * 0.85
				splinters += (knock + crack) * (1.0 - float(s) * 0.24)

		samples[i] = tanh((thud + crunch + splinters) * 1.45) * 0.88
	return _samples_to_wav(samples)


func _synth_terrain_break(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~520ms deep collapsing stone/timber rumble + tumbling rubble scatter
	var duration: float = 0.520
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var dt: float = 1.0 / float(MIX_RATE)
	var sub_p: float = 0.0
	var lp_rumble: float = 0.0
	var lp_rubble: float = 0.0
	var hp_rubble: float = 0.0
	var a_rumble: float = _lp_alpha(230.0)
	var a_rub_hi: float = _lp_alpha(1900.0)
	var a_rub_lo: float = _lp_alpha(320.0)

	var deb_times: PackedFloat32Array = PackedFloat32Array([0.055, 0.105, 0.158, 0.218, 0.272, 0.334, 0.392, 0.445])
	var deb_freqs: PackedFloat32Array = PackedFloat32Array([320.0, 225.0, 445.0, 185.0, 365.0, 260.0, 410.0, 210.0])
	var deb_gains: PackedFloat32Array = PackedFloat32Array([0.82, 0.74, 0.64, 0.56, 0.48, 0.40, 0.32, 0.24])
	var deb_phases: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])

	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var raw: float = rng.randf_range(-1.0, 1.0)

		# Deep collapse boom (135 -> 28 Hz)
		var sub_freq: float = 28.0 + 108.0 * exp(-t * 19.0)
		sub_p += sub_freq * dt
		var collapse_boom: float = _osc_sine(sub_p) * exp(-t * 7.2) * 1.05

		# Rolling low-frequency rubble rumble
		lp_rumble = lerpf(lp_rumble, raw, a_rumble)
		var rumble_env: float = _env_ad(t, 0.018, 0.495, 1.65)
		var rumble: float = lp_rumble * rumble_env * 2.15

		# Initial heavy fracture smash
		lp_rubble = lerpf(lp_rubble, raw, a_rub_hi)
		hp_rubble = lerpf(hp_rubble, lp_rubble, a_rub_lo)
		var bp_rubble: float = lp_rubble - hp_rubble
		var initial_smash: float = (raw * 0.35 + bp_rubble * 0.95) * exp(-t * 36.0) * 0.95

		# Tumbling rubble scatter (staggered stone/timber impacts)
		var scatter: float = 0.0
		for d: int in range(deb_times.size()):
			var lt: float = t - deb_times[d]
			if lt >= 0.0 and lt < 0.072:
				deb_phases[d] += deb_freqs[d] * lerpf(1.06, 0.74, lt / 0.072) * dt
				var stone_thud: float = _osc_sine(deb_phases[d]) * exp(-lt * 72.0) * 0.42
				var gravel: float = bp_rubble * exp(-lt * 88.0) * 0.78
				scatter += (stone_thud + gravel) * deb_gains[d]

		samples[i] = tanh((collapse_boom + rumble + initial_smash + scatter) * 1.42) * 0.90
	return _samples_to_wav(samples)


func _synth_terrain_ignite(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~380ms whooshing flame ignition + fire crackle burst
	var duration: float = 0.380
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var dt: float = 1.0 / float(MIX_RATE)
	var boom_p: float = 0.0
	var lp_roar: float = 0.0
	var hp_roar: float = 0.0
	var lp_low: float = 0.0
	var prev_raw: float = 0.0
	var a_low: float = _lp_alpha(260.0)
	var a_hp: float = _lp_alpha(210.0)
	var ember_times: PackedFloat32Array = PackedFloat32Array([0.032, 0.068, 0.108, 0.145, 0.188, 0.226, 0.268, 0.305, 0.338])
	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var norm: float = t / duration
		var raw: float = rng.randf_range(-1.0, 1.0)

		# Ignition air-expansion "FOOM"
		boom_p += (44.0 + 78.0 * exp(-t * 24.0)) * dt
		lp_low = lerpf(lp_low, raw, a_low)
		var foom: float = (_osc_sine(boom_p) * 0.65 + lp_low * 1.55) * _env_ad(t, 0.012, 0.16, 1.85) * 0.85

		# Swept roaring flame whoosh with flickering flame flutter
		var flame_arc: float = pow(sin(clampf(norm, 0.0, 1.0) * PI), 0.95)
		var cut_hz: float = lerpf(320.0, 1650.0, flame_arc)
		lp_roar = lerpf(lp_roar, raw, _lp_alpha(cut_hz))
		hp_roar = lerpf(hp_roar, lp_roar, a_hp)
		var flutter: float = 0.78 + 0.14 * sin(t * TAU * 19.0) + 0.08 * sin(t * TAU * 31.0)
		var roar_env: float = _env_ad(t, 0.024, 0.356, 1.40)
		var roar: float = (lp_roar - hp_roar) * roar_env * flutter * 1.35

		# Fire crackle ember burst
		var hp_spark: float = raw - prev_raw * 0.75
		prev_raw = raw
		var crackle: float = 0.0
		for e: int in range(ember_times.size()):
			var lt: float = t - ember_times[e]
			if lt >= 0.0 and lt < 0.014:
				var gain: float = 0.52 * (1.0 - float(e) * 0.06)
				crackle += hp_spark * exp(-lt * 260.0) * gain

		samples[i] = tanh((foom + roar + crackle) * 1.28) * 0.84
	_apply_lowpass_inplace(samples, 4000.0)
	return _samples_to_wav(samples)


# ---------------------------------------------------------------------------
# Phase stingers, progression & battle fanfares (warm orchestral register)
# ---------------------------------------------------------------------------

func _synth_phase_player() -> AudioStreamWAV:
	# ~480ms warm heroic brass horn triad (C4 -> E4 -> G4 + C3/G3/C5 chord + timpani)
	var duration: float = 0.480
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var notes: PackedFloat32Array = PackedFloat32Array([261.63, 329.63, 392.00, 130.81, 196.00, 523.25])
	var starts: PackedFloat32Array = PackedFloat32Array([0.0, 0.105, 0.21, 0.21, 0.21, 0.21])
	var durs: PackedFloat32Array = PackedFloat32Array([0.125, 0.125, 0.27, 0.27, 0.27, 0.27])
	var gains: PackedFloat32Array = PackedFloat32Array([0.46, 0.48, 0.50, 0.32, 0.26, 0.28])
	var phases: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	var timp_p: float = 0.0
	var dt: float = 1.0 / float(MIX_RATE)
	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var mix: float = 0.0
		for n: int in range(notes.size()):
			var rel: float = 0.105 if n >= 2 else 0.045
			var env: float = _env_note(t, starts[n], durs[n], 0.014, rel)
			if env <= 0.0:
				continue
			phases[n] += notes[n] * dt
			mix += _osc_brass(phases[n]) * env * gains[n]
		# Warm timpani accent on final chord landing
		var t_drum: float = t - 0.21
		if t_drum >= 0.0:
			timp_p += lerpf(104.0, 65.41, minf(1.0, t_drum / 0.14)) * dt
			mix += _osc_sine(timp_p) * exp(-t_drum * 11.0) * 0.32
		samples[i] = tanh(mix * 1.08) * 0.74
	_apply_lowpass_inplace(samples, 2500.0)
	return _samples_to_wav(samples)


func _synth_phase_enemy() -> AudioStreamWAV:
	# ~480ms warm ominous low war-horn stinger (E3 -> Eb3 -> C3 + deep C2 drone + war drum)
	var duration: float = 0.480
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var notes: PackedFloat32Array = PackedFloat32Array([164.81, 155.56, 130.81, 329.63, 311.13, 261.63, 65.41])
	var starts: PackedFloat32Array = PackedFloat32Array([0.0, 0.105, 0.21, 0.0, 0.105, 0.21, 0.21])
	var durs: PackedFloat32Array = PackedFloat32Array([0.125, 0.125, 0.27, 0.125, 0.125, 0.27, 0.27])
	var gains: PackedFloat32Array = PackedFloat32Array([0.44, 0.46, 0.50, 0.22, 0.22, 0.24, 0.38])
	var phases: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	var drum_p: float = 0.0
	var dt: float = 1.0 / float(MIX_RATE)
	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var mix: float = 0.0
		for n: int in range(notes.size()):
			var rel: float = 0.11 if (n == 2 or n == 5 or n == 6) else 0.045
			var env: float = _env_note(t, starts[n], durs[n], 0.014, rel)
			if env <= 0.0:
				continue
			phases[n] += notes[n] * dt
			var horn: float = _osc_brass(phases[n]) * 0.86 + _osc_triangle(phases[n]) * 0.14
			mix += horn * env * gains[n]
		var t_drum: float = t - 0.21
		if t_drum >= 0.0:
			drum_p += lerpf(92.0, 48.0, minf(1.0, t_drum / 0.16)) * dt
			mix += _osc_sine(drum_p) * exp(-t_drum * 10.5) * 0.36
		samples[i] = tanh(mix * 1.12) * 0.74
	_apply_lowpass_inplace(samples, 2000.0)
	return _samples_to_wav(samples)


func _synth_level_up() -> AudioStreamWAV:
	# ~720ms warm uplifting RPG level-up brass & harp chord fanfare (rich mid-register, NOT shrill)
	# F major pickup arpeggio: C4 -> F4 -> A4 -> C5 -> blooming F3/C4/F4/A4/C5/G5 chord
	var duration: float = 0.720
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var notes: PackedFloat32Array = PackedFloat32Array([
		261.63, 349.23, 440.00, 523.25, # Ascending harp+horn pickup (C4, F4, A4, C5)
		174.61, 261.63, 349.23, 440.00, 523.25, 783.99, # Warm blooming Fmaj9 chord
	])
	var starts: PackedFloat32Array = PackedFloat32Array([
		0.0, 0.072, 0.144, 0.216,
		0.290, 0.290, 0.290, 0.290, 0.305, 0.335,
	])
	var durs: PackedFloat32Array = PackedFloat32Array([
		0.115, 0.115, 0.115, 0.120,
		0.430, 0.430, 0.430, 0.430, 0.415, 0.385,
	])
	var gains: PackedFloat32Array = PackedFloat32Array([
		0.36, 0.38, 0.40, 0.42,
		0.28, 0.26, 0.32, 0.30, 0.28, 0.15,
	])
	var phases: PackedFloat32Array = PackedFloat32Array([
		0.0, 0.0, 0.0, 0.0,
		0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
	])
	var dt: float = 1.0 / float(MIX_RATE)
	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var vibrato: float = 1.0 + 0.003 * sin(t * TAU * 6.0)
		var mix: float = 0.0
		for n: int in range(notes.size()):
			var is_chord: bool = n >= 4
			var att: float = 0.016 if is_chord else 0.008
			var rel: float = 0.19 if is_chord else 0.05
			var env: float = _env_note(t, starts[n], durs[n], att, rel)
			if env <= 0.0:
				continue
			phases[n] += notes[n] * vibrato * dt
			var voice: float = 0.0
			if n == 9:
				voice = _osc_warm_harp(phases[n])
			elif is_chord:
				voice = _osc_brass(phases[n]) * 0.64 + _osc_warm_harp(phases[n]) * 0.36
			else:
				voice = _osc_warm_harp(phases[n]) * 0.62 + _osc_brass(phases[n]) * 0.38
			mix += voice * env * gains[n]
		samples[i] = tanh(mix * 1.05) * 0.78
	_apply_lowpass_inplace(samples, 2900.0)
	return _samples_to_wav(samples)


func _synth_victory() -> AudioStreamWAV:
	# ~680ms rich heroic C-major horn & harp fanfare (warm mid-register)
	var duration: float = 0.680
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var notes: PackedFloat32Array = PackedFloat32Array([261.63, 329.63, 392.00, 523.25, 196.00, 329.63, 392.00, 659.25])
	var starts: PackedFloat32Array = PackedFloat32Array([0.0, 0.105, 0.21, 0.315, 0.315, 0.315, 0.315, 0.335])
	var durs: PackedFloat32Array = PackedFloat32Array([0.125, 0.125, 0.125, 0.365, 0.365, 0.365, 0.365, 0.345])
	var gains: PackedFloat32Array = PackedFloat32Array([0.40, 0.42, 0.44, 0.46, 0.26, 0.24, 0.24, 0.18])
	var phases: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	var dt: float = 1.0 / float(MIX_RATE)
	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var mix: float = 0.0
		for n: int in range(notes.size()):
			var rel: float = 0.16 if n >= 3 else 0.045
			var env: float = _env_note(t, starts[n], durs[n], 0.012, rel)
			if env <= 0.0:
				continue
			phases[n] += notes[n] * dt
			var voice: float = _osc_brass(phases[n]) * 0.72 + _osc_warm_harp(phases[n]) * 0.28
			mix += voice * env * gains[n]
		samples[i] = tanh(mix * 1.06) * 0.76
	_apply_lowpass_inplace(samples, 3000.0)
	return _samples_to_wav(samples)


func _synth_defeat() -> AudioStreamWAV:
	# ~680ms somber warm descending cadence: A4 -> G4 -> F4 -> E4 over A3 -> E3 bass
	var duration: float = 0.680
	var samples: PackedFloat32Array = _alloc_samples(duration)
	var notes: PackedFloat32Array = PackedFloat32Array([440.00, 392.00, 349.23, 329.63, 220.00, 164.81])
	var starts: PackedFloat32Array = PackedFloat32Array([0.0, 0.16, 0.32, 0.47, 0.0, 0.32])
	var durs: PackedFloat32Array = PackedFloat32Array([0.175, 0.175, 0.175, 0.21, 0.34, 0.36])
	var gains: PackedFloat32Array = PackedFloat32Array([0.40, 0.38, 0.36, 0.38, 0.28, 0.30])
	var phases: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	var dt: float = 1.0 / float(MIX_RATE)
	for i: int in range(samples.size()):
		var t: float = float(i) * dt
		var mix: float = 0.0
		for n: int in range(notes.size()):
			var rel: float = 0.12 if n >= 3 else 0.06
			var env: float = _env_note(t, starts[n], durs[n], 0.018, rel)
			if env <= 0.0:
				continue
			phases[n] += notes[n] * dt
			var mellow: float = _osc_sine(phases[n]) * 0.62 + _osc_triangle(phases[n]) * 0.24 + _osc_brass(phases[n]) * 0.14
			mix += mellow * env * gains[n]
		samples[i] = tanh(mix * 1.25) * 0.92
	_apply_lowpass_inplace(samples, 2200.0)
	return _samples_to_wav(samples)


# ---------------------------------------------------------------------------
# Expansion clips: weighty combat, arcane spells, deployment, cutscene beats,
# battle stingers and soft wooden UI cues. Built with buffer-mixing helpers so
# layered synthesis stays compact, deterministic and clipped safely.
# ---------------------------------------------------------------------------

func _synth_crit_impact(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~620ms layered critical blow: sub thump + crunch + metallic ring + shard ping
	var duration: float = 0.620
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_tone(samples, 155.0, 0.0, 0.58, 1.15, VOICE_SINE, 0.002, 0.28, 6.5, 0.0, 0.0, 42.0, 0.38)
	_mix_tone(samples, 92.0, 0.0, 0.34, 0.62, VOICE_TRIANGLE, 0.002, 0.12, 13.0, 0.0, 0.0, 58.0, 0.40)
	_mix_noise(samples, rng, 0.0, 0.24, 0.95, "bandpass", 1800.0, 420.0, 0.0015, 0.08, 17.0)
	# Restrained inharmonic metallic ring
	_mix_tone(samples, 1176.0, 0.006, 0.55, 0.20, VOICE_SINE, 0.002, 0.30, 6.8)
	_mix_tone(samples, 1764.0, 0.008, 0.48, 0.13, VOICE_SINE, 0.002, 0.25, 8.2)
	_mix_tone(samples, 2637.0, 0.010, 0.34, 0.07, VOICE_SINE, 0.002, 0.18, 11.0)
	# Sharp blade shard transient
	_mix_noise(samples, rng, 0.012, 0.09, 0.38, "highpass", 1900.0, -1.0, 0.001, 0.05, 42.0)
	_apply_soft_clip_inplace(samples, 1.25, 0.90)
	_normalize_peak_inplace(samples, 0.90)
	_apply_lowpass_inplace(samples, 5200.0)
	return _samples_to_wav(samples)


func _synth_spell_cast(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~720ms shimmering rising arcane swell with soft chime crest
	var duration: float = 0.720
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_tone(samples, 196.0, 0.0, 0.68, 0.50, VOICE_SOFT_SAW, 0.09, 0.18, 0.6, 5.2, 0.008, 392.0, 1.45)
	_mix_tone(samples, 294.0, 0.0, 0.66, 0.34, VOICE_TRIANGLE, 0.11, 0.18, 0.5, 4.6, 0.010, 587.0, 1.55)
	_mix_tone(samples, 98.0, 0.0, 0.70, 0.34, VOICE_SINE, 0.10, 0.20, 0.0)
	_mix_noise(samples, rng, 0.0, 0.68, 0.42, "bandpass", 520.0, 2600.0, 0.18, 0.16, 0.0, 1.15)
	_mix_tone(samples, 783.99, 0.36, 0.30, 0.18, VOICE_BELL, 0.004, 0.18, 5.5)
	_mix_tone(samples, 1046.50, 0.44, 0.26, 0.15, VOICE_BELL, 0.004, 0.16, 7.0)
	_mix_tone(samples, 1318.51, 0.52, 0.19, 0.11, VOICE_BELL, 0.004, 0.12, 9.0)
	_apply_soft_clip_inplace(samples, 1.15, 0.85)
	_normalize_peak_inplace(samples, 0.74)
	_apply_lowpass_inplace(samples, 4200.0)
	return _samples_to_wav(samples)


func _synth_spell_impact(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~620ms elemental burst: low bloom + filtered blast + crackle + chime residue
	var duration: float = 0.620
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_tone(samples, 132.0, 0.0, 0.52, 0.86, VOICE_SINE, 0.002, 0.26, 7.5, 0.0, 0.0, 44.0, 0.40)
	_mix_tone(samples, 86.0, 0.0, 0.28, 0.36, VOICE_TRIANGLE, 0.002, 0.10, 15.0, 0.0, 0.0, 52.0, 0.40)
	_mix_noise(samples, rng, 0.008, 0.42, 0.72, "bandpass", 2400.0, 520.0, 0.002, 0.18, 8.5)
	_mix_noise(samples, rng, 0.0, 0.10, 0.46, "highpass", 1600.0, -1.0, 0.001, 0.06, 32.0)
	var pop_starts: PackedFloat32Array = PackedFloat32Array([0.045, 0.085, 0.132, 0.180, 0.232, 0.290])
	for i: int in range(pop_starts.size()):
		_mix_noise(samples, rng, pop_starts[i], 0.035, 0.26 * (1.0 - float(i) * 0.10), "bandpass", 3200.0, 1400.0, 0.001, 0.02, 50.0)
	_mix_tone(samples, 587.33, 0.02, 0.34, 0.12, VOICE_FLUTE, 0.006, 0.22, 6.0)
	_mix_tone(samples, 880.0, 0.03, 0.28, 0.09, VOICE_BELL, 0.006, 0.18, 8.0)
	_apply_soft_clip_inplace(samples, 1.30, 0.88)
	_normalize_peak_inplace(samples, 0.86)
	_apply_lowpass_inplace(samples, 4800.0)
	return _samples_to_wav(samples)


func _synth_dodge_whoosh(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~230ms nimble air swish with soft breath body
	var duration: float = 0.230
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_noise(samples, rng, 0.0, 0.225, 0.95, "bandpass", 650.0, 2300.0, 0.0, 0.0, 0.0, 1.5)
	_mix_noise(samples, rng, 0.0, 0.20, 0.35, "lowpass", 900.0, 380.0, 0.0, 0.0, 0.0, 1.6)
	_mix_tone(samples, 210.0, 0.0, 0.20, 0.16, VOICE_FLUTE, 0.03, 0.09, 0.0, 0.0, 0.0, 128.0, 1.2)
	_normalize_peak_inplace(samples, 0.66)
	_apply_lowpass_inplace(samples, 3600.0)
	return _samples_to_wav(samples)


func _synth_unit_spawn() -> AudioStreamWAV:
	# ~560ms magical deployment pulse: warm rising chime arpeggio + soft sub bloom
	var duration: float = 0.560
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_tone(samples, 523.25, 0.0, 0.42, 0.34, VOICE_HARP, 0.006, 0.25, 3.0)
	_mix_tone(samples, 659.25, 0.075, 0.40, 0.32, VOICE_HARP, 0.006, 0.24, 3.2)
	_mix_tone(samples, 783.99, 0.150, 0.39, 0.34, VOICE_HARP, 0.006, 0.24, 3.2)
	_mix_tone(samples, 1046.50, 0.225, 0.32, 0.22, VOICE_BELL, 0.005, 0.20, 5.5)
	_mix_chord(samples, PackedFloat32Array([261.63, 392.00, 523.25]), 0.22, 0.32, 0.50, VOICE_FLUTE, 0.03, 0.20)
	_mix_tone(samples, 130.81, 0.0, 0.34, 0.28, VOICE_SINE, 0.012, 0.20, 5.0)
	_normalize_peak_inplace(samples, 0.72)
	_apply_lowpass_inplace(samples, 3400.0)
	return _samples_to_wav(samples)


func _synth_reinforcements(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~1.15s war-horn call + alert war drums
	var duration: float = 1.150
	var samples: PackedFloat32Array = _alloc_samples(duration)
	# First horn phrase (low fifth)
	_mix_tone(samples, 164.81, 0.02, 0.46, 0.46, VOICE_BRASS, 0.07, 0.16, 0.4, 4.4, 0.004)
	_mix_tone(samples, 246.94, 0.02, 0.46, 0.34, VOICE_BRASS, 0.08, 0.16, 0.4, 4.4, 0.004)
	# Answering horn phrase (fifth + octave)
	_mix_tone(samples, 164.81, 0.42, 0.62, 0.46, VOICE_BRASS, 0.05, 0.26, 0.3, 4.6, 0.004)
	_mix_tone(samples, 246.94, 0.42, 0.62, 0.34, VOICE_BRASS, 0.05, 0.26, 0.3, 4.6, 0.004)
	_mix_tone(samples, 329.63, 0.42, 0.62, 0.32, VOICE_BRASS, 0.05, 0.26, 0.3, 4.6, 0.004)
	_mix_tone(samples, 82.41, 0.02, 1.02, 0.30, VOICE_TRIANGLE, 0.04, 0.30, 0.0)
	# Alert war drums
	var drum_hits: PackedFloat32Array = PackedFloat32Array([0.0, 0.24, 0.46, 0.68])
	for i: int in range(drum_hits.size()):
		var hit: float = drum_hits[i]
		var accent: float = 1.0 if (i == 0 or i == 2) else 0.72
		_mix_tone(samples, 96.0, hit, 0.26, 0.72 * accent, VOICE_SINE, 0.0015, 0.12, 12.0, 0.0, 0.0, 46.0, 0.45)
		_mix_noise(samples, rng, hit, 0.075, 0.30 * accent, "bandpass", 1100.0, 420.0, 0.001, 0.04, 28.0)
	_apply_soft_clip_inplace(samples, 1.18, 0.86)
	_normalize_peak_inplace(samples, 0.84)
	_apply_lowpass_inplace(samples, 3000.0)
	return _samples_to_wav(samples)


func _synth_objective_complete() -> AudioStreamWAV:
	# ~980ms bright resolved G-major fanfare
	var duration: float = 0.980
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_tone(samples, 392.00, 0.0, 0.14, 0.44, VOICE_HARP, 0.006, 0.04, 0.5)
	_mix_tone(samples, 493.88, 0.085, 0.14, 0.44, VOICE_HARP, 0.006, 0.04, 0.5)
	_mix_tone(samples, 587.33, 0.170, 0.15, 0.46, VOICE_HARP, 0.006, 0.04, 0.5)
	_mix_tone(samples, 783.99, 0.255, 0.15, 0.46, VOICE_BRASS, 0.008, 0.04, 0.4)
	var chord_t: float = 0.345
	_mix_chord(samples, PackedFloat32Array([196.00, 293.66, 392.00, 493.88, 587.33, 783.99]), chord_t, 0.61, 0.98, VOICE_BRASS, 0.03, 0.30, 0.35)
	_mix_tone(samples, 783.99, chord_t + 0.02, 0.56, 0.24, VOICE_HARP, 0.006, 0.28, 0.5)
	_mix_tone(samples, 1567.98, chord_t + 0.04, 0.44, 0.08, VOICE_BELL, 0.01, 0.24, 2.0)
	_mix_tone(samples, 98.0, chord_t, 0.30, 0.28, VOICE_SINE, 0.002, 0.16, 9.0, 0.0, 0.0, 65.41, 0.5)
	_apply_soft_clip_inplace(samples, 1.06, 0.82)
	_normalize_peak_inplace(samples, 0.82)
	_apply_lowpass_inplace(samples, 3600.0)
	return _samples_to_wav(samples)


func _synth_cutscene_page(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~180ms soft parchment rustle + gentle wooden page turn
	var duration: float = 0.180
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_noise(samples, rng, 0.0, 0.17, 0.62, "bandpass", 1450.0, 720.0, 0.015, 0.09, 9.0, 1.0, 26.0, 0.26)
	_mix_tone(samples, 255.0, 0.095, 0.075, 0.55, VOICE_SINE, 0.002, 0.05, 34.0, 0.0, 0.0, 176.0, 0.6)
	_normalize_peak_inplace(samples, 0.52)
	_apply_lowpass_inplace(samples, 2400.0)
	return _samples_to_wav(samples)


func _synth_cutscene_impact(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~1.25s deep dramatic cinematic boom with rolling low tail
	var duration: float = 1.250
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_tone(samples, 122.0, 0.0, 1.12, 1.10, VOICE_SINE, 0.004, 0.55, 3.6, 0.0, 0.0, 30.0, 0.34)
	_mix_tone(samples, 66.0, 0.0, 0.72, 0.56, VOICE_TRIANGLE, 0.004, 0.32, 4.5, 0.0, 0.0, 42.0, 0.40)
	_mix_noise(samples, rng, 0.0, 0.26, 0.50, "lowpass", 1500.0, 320.0, 0.002, 0.16, 16.0)
	_mix_noise(samples, rng, 0.02, 1.12, 0.60, "lowpass", 240.0, 70.0, 0.08, 0.55, 2.2)
	_mix_tone(samples, 65.41, 0.04, 0.96, 0.20, VOICE_BRASS, 0.04, 0.50, 2.4)
	_mix_tone(samples, 98.00, 0.06, 0.82, 0.12, VOICE_BRASS, 0.05, 0.40, 3.0)
	_apply_soft_clip_inplace(samples, 1.30, 0.88)
	_normalize_peak_inplace(samples, 0.88)
	_apply_lowpass_inplace(samples, 2600.0)
	return _samples_to_wav(samples)


func _synth_victory_stinger() -> AudioStreamWAV:
	# ~1.55s heroic C-major phrase with harp flourish and timpani accents
	var duration: float = 1.550
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_tone(samples, 392.00, 0.0, 0.16, 0.42, VOICE_BRASS, 0.012, 0.05, 0.4)
	_mix_tone(samples, 523.25, 0.13, 0.16, 0.44, VOICE_BRASS, 0.012, 0.05, 0.4)
	_mix_tone(samples, 659.25, 0.26, 0.18, 0.46, VOICE_BRASS, 0.012, 0.06, 0.4)
	var bloom_t: float = 0.41
	_mix_chord(samples, PackedFloat32Array([130.81, 196.00, 261.63, 329.63, 392.00, 523.25]), bloom_t, 1.10, 1.05, VOICE_BRASS, 0.035, 0.42, 0.2, 4.8, 0.0025)
	var arp_t: PackedFloat32Array = PackedFloat32Array([0.43, 0.50, 0.57, 0.64, 0.71])
	var arp_f: PackedFloat32Array = PackedFloat32Array([523.25, 659.25, 783.99, 1046.50, 1318.51])
	for i: int in range(arp_t.size()):
		_mix_tone(samples, arp_f[i], arp_t[i], 0.46, 0.18 - float(i) * 0.015, VOICE_HARP, 0.005, 0.30, 3.2)
	_mix_tone(samples, 104.0, 0.0, 0.24, 0.30, VOICE_SINE, 0.002, 0.14, 11.0, 0.0, 0.0, 65.41, 0.5)
	_mix_tone(samples, 98.0, bloom_t, 0.38, 0.36, VOICE_SINE, 0.002, 0.20, 7.5, 0.0, 0.0, 65.41, 0.5)
	_apply_soft_clip_inplace(samples, 1.10, 0.84)
	_normalize_peak_inplace(samples, 0.84)
	_apply_lowpass_inplace(samples, 3400.0)
	return _samples_to_wav(samples)


func _synth_defeat_stinger() -> AudioStreamWAV:
	# ~1.80s somber D-minor descending phrase with low drone and muffled drum
	var duration: float = 1.800
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_tone(samples, 293.66, 0.0, 0.34, 0.44, VOICE_FLUTE, 0.025, 0.08, 0.3)
	_mix_tone(samples, 261.63, 0.30, 0.34, 0.42, VOICE_FLUTE, 0.025, 0.08, 0.3)
	_mix_tone(samples, 233.08, 0.60, 0.38, 0.42, VOICE_FLUTE, 0.025, 0.09, 0.3)
	_mix_tone(samples, 220.00, 0.92, 0.74, 0.42, VOICE_FLUTE, 0.03, 0.34, 0.4)
	_mix_chord(samples, PackedFloat32Array([73.42, 146.83, 174.61, 220.00]), 0.94, 0.78, 0.72, VOICE_BRASS, 0.09, 0.40, 0.25)
	_mix_tone(samples, 73.42, 0.0, 1.70, 0.30, VOICE_TRIANGLE, 0.15, 0.55, 0.1)
	_mix_tone(samples, 82.0, 0.94, 0.42, 0.34, VOICE_SINE, 0.004, 0.26, 7.0, 0.0, 0.0, 48.0, 0.5)
	_apply_soft_clip_inplace(samples, 1.12, 0.86)
	_normalize_peak_inplace(samples, 0.80)
	_apply_lowpass_inplace(samples, 2400.0)
	return _samples_to_wav(samples)


func _synth_ui_hover(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~80ms ultra-soft warm wooden hover tick
	var duration: float = 0.080
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_tone(samples, 330.0, 0.0, 0.07, 0.70, VOICE_SINE, 0.0015, 0.05, 46.0, 0.0, 0.0, 236.0, 0.6)
	_mix_noise(samples, rng, 0.0, 0.045, 0.20, "bandpass", 1050.0, 600.0, 0.001, 0.03, 55.0)
	_normalize_peak_inplace(samples, 0.36)
	_apply_lowpass_inplace(samples, 1700.0)
	return _samples_to_wav(samples)


func _synth_ui_open(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~150ms soft wooden latch opening (gentle rising tap + paper breath)
	var duration: float = 0.150
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_tone(samples, 235.0, 0.0, 0.13, 0.72, VOICE_SINE, 0.002, 0.07, 24.0, 0.0, 0.0, 342.0, 0.8)
	_mix_tone(samples, 470.0, 0.0, 0.09, 0.18, VOICE_TRIANGLE, 0.002, 0.05, 40.0, 0.0, 0.0, 610.0, 0.9)
	_mix_noise(samples, rng, 0.0, 0.13, 0.30, "bandpass", 900.0, 1500.0, 0.012, 0.07, 16.0)
	_normalize_peak_inplace(samples, 0.56)
	_apply_lowpass_inplace(samples, 2200.0)
	return _samples_to_wav(samples)


func _synth_ui_close(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~150ms soft wooden closing knock (lower and rounder than ui_open)
	var duration: float = 0.150
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_tone(samples, 270.0, 0.0, 0.14, 0.74, VOICE_SINE, 0.002, 0.08, 21.0, 0.0, 0.0, 148.0, 0.7)
	_mix_tone(samples, 140.0, 0.0, 0.12, 0.36, VOICE_TRIANGLE, 0.003, 0.07, 28.0)
	_mix_noise(samples, rng, 0.0, 0.07, 0.24, "bandpass", 720.0, 380.0, 0.0015, 0.045, 38.0)
	_normalize_peak_inplace(samples, 0.56)
	_apply_lowpass_inplace(samples, 1900.0)
	return _samples_to_wav(samples)


func _synth_weather_thunder(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~2.30s distant rolling thunder with soft crack and layered low rumbles
	var duration: float = 2.300
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_noise(samples, rng, 0.0, 0.18, 0.34, "lowpass", 1900.0, 380.0, 0.004, 0.12, 16.0)
	_mix_noise(samples, rng, 0.02, 2.15, 0.82, "lowpass", 190.0, 68.0, 0.10, 1.25, 1.1, 1.25)
	_mix_noise(samples, rng, 0.32, 1.45, 0.48, "lowpass", 130.0, 60.0, 0.22, 0.85, 1.4, 1.1)
	_mix_tone(samples, 48.0, 0.0, 1.9, 0.52, VOICE_SINE, 0.08, 1.0, 1.5, 0.0, 0.0, 34.0, 0.6)
	_apply_soft_clip_inplace(samples, 1.15, 0.84)
	_normalize_peak_inplace(samples, 0.80)
	_apply_lowpass_inplace(samples, 1800.0)
	return _samples_to_wav(samples)


# ---------------------------------------------------------------------------
# Combat-feel expansion clips (weapon swings, blocks, armor, charge, falls)
# ---------------------------------------------------------------------------

func _synth_swing_light(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~150ms fast bright sword swish with restrained steel edge
	var duration: float = 0.150
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_noise(samples, rng, 0.0, 0.148, 0.70, "bandpass", 1200.0, 3600.0, 0.0, 0.0, 0.0, 1.4)
	_mix_noise(samples, rng, 0.015, 0.125, 0.42, "highpass", 2200.0, 3200.0, 0.001, 0.06, 18.0)
	_mix_tone(samples, 268.0, 0.0, 0.13, 0.18, VOICE_TRIANGLE, 0.01, 0.06, 0.0, 0.0, 0.0, 142.0, 1.1)
	_mix_tone(samples, 1920.0, 0.02, 0.095, 0.10, VOICE_SINE, 0.004, 0.06, 16.0)
	_mix_tone(samples, 2880.0, 0.03, 0.07, 0.06, VOICE_SINE, 0.004, 0.045, 22.0)
	_apply_soft_clip_inplace(samples, 1.10, 0.90)
	_normalize_peak_inplace(samples, 0.68)
	_apply_lowpass_inplace(samples, 5200.0)
	return _samples_to_wav(samples)


func _synth_swing_heavy(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~280ms weighty low axe whoosh with deep air body
	var duration: float = 0.280
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_noise(samples, rng, 0.0, 0.272, 0.95, "bandpass", 260.0, 1150.0, 0.0, 0.0, 0.0, 1.45)
	_mix_noise(samples, rng, 0.0, 0.265, 0.55, "lowpass", 330.0, 140.0, 0.0, 0.0, 0.0, 1.5)
	_mix_tone(samples, 124.0, 0.0, 0.26, 0.52, VOICE_TRIANGLE, 0.02, 0.09, 0.0, 0.0, 0.0, 56.0, 1.15)
	_mix_tone(samples, 196.0, 0.01, 0.16, 0.20, VOICE_SINE, 0.012, 0.07, 0.0, 0.0, 0.0, 108.0, 1.2)
	_mix_noise(samples, rng, 0.03, 0.18, 0.25, "bandpass", 1400.0, 600.0, 0.02, 0.08, 8.0)
	_apply_soft_clip_inplace(samples, 1.20, 0.90)
	_normalize_peak_inplace(samples, 0.76)
	_apply_lowpass_inplace(samples, 2800.0)
	return _samples_to_wav(samples)


func _synth_thrust_lance(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~190ms sharp air-cut and quick piercing accent
	var duration: float = 0.190
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_noise(samples, rng, 0.0, 0.125, 0.78, "bandpass", 900.0, 3400.0, 0.0, 0.0, 0.0, 1.6)
	_mix_noise(samples, rng, 0.082, 0.10, 0.40, "highpass", 2400.0, -1.0, 0.001, 0.04, 42.0)
	_mix_tone(samples, 178.0, 0.078, 0.10, 0.38, VOICE_TRIANGLE, 0.002, 0.05, 18.0, 0.0, 0.0, 95.0, 0.6)
	_mix_tone(samples, 2140.0, 0.088, 0.085, 0.11, VOICE_SINE, 0.002, 0.04, 30.0)
	_mix_tone(samples, 3180.0, 0.090, 0.060, 0.07, VOICE_SINE, 0.002, 0.03, 34.0)
	_apply_soft_clip_inplace(samples, 1.15, 0.90)
	_normalize_peak_inplace(samples, 0.72)
	_apply_lowpass_inplace(samples, 5200.0)
	return _samples_to_wav(samples)


func _synth_bow_release(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~205ms taut bowstring twang followed by fast arrow zip
	var duration: float = 0.205
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_tone(samples, 182.0, 0.0, 0.05, 0.30, VOICE_SINE, 0.0015, 0.03, 70.0, 0.0, 0.0, 92.0, 0.5)
	_mix_tone(samples, 312.0, 0.0, 0.18, 0.50, VOICE_TRIANGLE, 0.002, 0.06, 5.0, 32.0, 0.03, 148.0, 0.55)
	_mix_tone(samples, 620.0, 0.0, 0.125, 0.16, VOICE_SINE, 0.002, 0.05, 8.0, 0.0, 0.0, 300.0, 0.6)
	_mix_noise(samples, rng, 0.012, 0.185, 0.62, "bandpass", 3000.0, 900.0, 0.005, 0.08, 4.0, 1.3)
	_mix_tone(samples, 1580.0, 0.03, 0.14, 0.09, VOICE_FLUTE, 0.008, 0.07, 3.0, 0.0, 0.0, 720.0, 1.1)
	_apply_soft_clip_inplace(samples, 1.15, 0.90)
	_normalize_peak_inplace(samples, 0.76)
	_apply_lowpass_inplace(samples, 4500.0)
	return _samples_to_wav(samples)


func _synth_guard_block(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~170ms sturdy shield/weapon brace thud with brief metal brace ring
	var duration: float = 0.170
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_tone(samples, 152.0, 0.0, 0.155, 0.95, VOICE_SINE, 0.002, 0.07, 18.0, 0.0, 0.0, 62.0, 0.4)
	_mix_tone(samples, 98.0, 0.0, 0.11, 0.38, VOICE_TRIANGLE, 0.002, 0.05, 22.0, 0.0, 0.0, 55.0, 0.45)
	_mix_noise(samples, rng, 0.0, 0.115, 0.55, "bandpass", 940.0, 320.0, 0.0012, 0.05, 35.0)
	_mix_tone(samples, 742.0, 0.006, 0.10, 0.10, VOICE_SINE, 0.002, 0.05, 28.0)
	_mix_tone(samples, 1118.0, 0.008, 0.075, 0.07, VOICE_SINE, 0.002, 0.04, 32.0)
	_apply_soft_clip_inplace(samples, 1.20, 0.90)
	_normalize_peak_inplace(samples, 0.84)
	_apply_lowpass_inplace(samples, 2800.0)
	return _samples_to_wav(samples)


func _synth_armor_clang(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~320ms metallic plate impact with inharmonic ringing tail
	var duration: float = 0.320
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_tone(samples, 188.0, 0.0, 0.13, 0.55, VOICE_TRIANGLE, 0.0015, 0.06, 26.0, 0.0, 0.0, 66.0, 0.42)
	_mix_noise(samples, rng, 0.0, 0.092, 0.42, "bandpass", 2300.0, 900.0, 0.001, 0.04, 42.0)
	var plate_freqs: PackedFloat32Array = PackedFloat32Array([540.0, 812.0, 1217.0, 1685.0, 2390.0])
	var plate_amps: PackedFloat32Array = PackedFloat32Array([0.30, 0.24, 0.18, 0.12, 0.07])
	var plate_decays: PackedFloat32Array = PackedFloat32Array([9.0, 11.0, 13.0, 16.0, 21.0])
	var plate_durs: PackedFloat32Array = PackedFloat32Array([0.305, 0.285, 0.25, 0.22, 0.18])
	for i: int in range(plate_freqs.size()):
		_mix_tone(samples, plate_freqs[i], 0.002 + float(i) * 0.0015, plate_durs[i], plate_amps[i], VOICE_SINE, 0.002, plate_durs[i] * 0.45, plate_decays[i])
	# Slight detuned partner for a lively plate shimmer
	_mix_tone(samples, 557.0, 0.004, 0.24, 0.12, VOICE_SINE, 0.003, 0.12, 11.0)
	_apply_soft_clip_inplace(samples, 1.15, 0.90)
	_normalize_peak_inplace(samples, 0.82)
	_apply_lowpass_inplace(samples, 4200.0)
	return _samples_to_wav(samples)


func _synth_magic_charge(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~450ms rising shimmering arcane charge swell with crest chimes
	var duration: float = 0.450
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_tone(samples, 196.0, 0.0, 0.44, 0.38, VOICE_SOFT_SAW, 0.08, 0.12, 0.4, 6.5, 0.014, 440.0, 1.5)
	_mix_tone(samples, 294.0, 0.0, 0.42, 0.25, VOICE_TRIANGLE, 0.09, 0.12, 0.3, 5.2, 0.012, 660.0, 1.55)
	_mix_tone(samples, 92.0, 0.0, 0.44, 0.26, VOICE_SINE, 0.08, 0.14, 0.0)
	_mix_noise(samples, rng, 0.0, 0.44, 0.34, "bandpass", 480.0, 2600.0, 0.10, 0.12, 0.0, 1.1)
	_mix_tone(samples, 659.25, 0.18, 0.22, 0.12, VOICE_BELL, 0.004, 0.12, 8.0)
	_mix_tone(samples, 880.00, 0.26, 0.18, 0.10, VOICE_BELL, 0.004, 0.10, 9.0)
	_mix_tone(samples, 1174.66, 0.34, 0.12, 0.08, VOICE_BELL, 0.003, 0.08, 11.0)
	_mix_tone(samples, 1318.51, 0.385, 0.075, 0.06, VOICE_BELL, 0.003, 0.05, 13.0)
	_apply_soft_clip_inplace(samples, 1.10, 0.88)
	_normalize_peak_inplace(samples, 0.74)
	_apply_lowpass_inplace(samples, 4200.0)
	return _samples_to_wav(samples)


func _synth_unit_fall(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~380ms body/armor collapse thump with low tail and clatter
	var duration: float = 0.380
	var samples: PackedFloat32Array = _alloc_samples(duration)
	_mix_tone(samples, 138.0, 0.0, 0.35, 1.0, VOICE_SINE, 0.003, 0.16, 9.5, 0.0, 0.0, 42.0, 0.38)
	_mix_tone(samples, 88.0, 0.055, 0.21, 0.42, VOICE_TRIANGLE, 0.004, 0.08, 16.0, 0.0, 0.0, 48.0, 0.45)
	_mix_noise(samples, rng, 0.0, 0.185, 0.45, "bandpass", 1200.0, 380.0, 0.002, 0.10, 22.0)
	_mix_noise(samples, rng, 0.04, 0.32, 0.42, "lowpass", 220.0, 90.0, 0.03, 0.18, 6.0)
	# Armor pieces clattering on collapse
	var clatter_t: PackedFloat32Array = PackedFloat32Array([0.10, 0.155, 0.215, 0.27])
	var clatter_f: PackedFloat32Array = PackedFloat32Array([392.0, 532.0, 318.0, 462.0])
	for i: int in range(clatter_t.size()):
		var amp: float = 0.13 - float(i) * 0.02
		_mix_tone(samples, clatter_f[i], clatter_t[i], 0.085, amp, VOICE_SINE, 0.002, 0.04, 30.0)
		_mix_noise(samples, rng, clatter_t[i], 0.035, amp * 0.55, "bandpass", 1900.0, 1100.0, 0.001, 0.02, 50.0)
	_apply_soft_clip_inplace(samples, 1.25, 0.90)
	_normalize_peak_inplace(samples, 0.86)
	_apply_lowpass_inplace(samples, 3000.0)
	return _samples_to_wav(samples)


# ---------------------------------------------------------------------------
# Lean DSP & WAV encoding helpers
# ---------------------------------------------------------------------------

func _alloc_samples(duration: float) -> PackedFloat32Array:
	var count: int = maxi(1, int(roundf(duration * float(MIX_RATE))))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	return buf


func _lp_alpha(cutoff_hz: float) -> float:
	var safe_hz: float = clampf(cutoff_hz, 15.0, float(MIX_RATE) * 0.45)
	var rc: float = 1.0 / (TAU * safe_hz)
	var dt: float = 1.0 / float(MIX_RATE)
	return clampf(dt / (rc + dt), 0.001, 0.999)


func _apply_lowpass_inplace(samples: PackedFloat32Array, cutoff_hz: float) -> void:
	var a: float = _lp_alpha(cutoff_hz)
	var y: float = 0.0
	for i: int in range(samples.size()):
		y = lerpf(y, samples[i], a)
		samples[i] = y


func _osc_sine(phase: float) -> float:
	return sin(phase * TAU)


func _osc_triangle(phase: float) -> float:
	return 4.0 * absf(fposmod(phase + 0.25, 1.0) - 0.5) - 1.0


func _osc_square(phase: float, duty: float = 0.5) -> float:
	return 1.0 if fposmod(phase, 1.0) < duty else -1.0


func _osc_brass(phase: float) -> float:
	var p: float = phase * TAU
	return 0.60 * sin(p) + 0.26 * sin(2.0 * p) + 0.10 * sin(3.0 * p) + 0.04 * sin(4.0 * p)


func _osc_warm_harp(phase: float) -> float:
	var p: float = phase * TAU
	return 0.72 * sin(p) + 0.20 * sin(2.0 * p) + 0.06 * sin(3.0 * p) + 0.02 * sin(4.0 * p)


func _env_ad(t: float, attack: float, duration: float, curve: float = 2.0) -> float:
	if t <= 0.0 or t >= duration:
		return 0.0
	if attack > 0.0 and t < attack:
		return t / attack
	var decay_len: float = maxf(0.0001, duration - attack)
	var u: float = clampf(1.0 - (t - attack) / decay_len, 0.0, 1.0)
	return pow(u, curve)


func _env_note(t: float, start: float, duration: float, attack: float = 0.008, release: float = 0.04) -> float:
	var local_t: float = t - start
	if local_t <= 0.0 or local_t >= duration:
		return 0.0
	var env: float = 1.0
	if attack > 0.0 and local_t < attack:
		env = local_t / attack
	var remain: float = duration - local_t
	if release > 0.0 and remain < release:
		env = minf(env, remain / release)
	return clampf(env, 0.0, 1.0)


## Mixes a single enveloped oscillator note into `dst` at `start_sec`.
## `freq_end > 0` glides from `freq` toward `freq_end` over `glide_power`.
## Harmonic voices use one sin/cos pair + trig identities (fast, lean CPU).
func _mix_tone(
	dst: PackedFloat32Array,
	freq: float,
	start_sec: float,
	dur: float,
	amp: float,
	voice: int = VOICE_SINE,
	attack_sec: float = 0.006,
	release_sec: float = 0.04,
	decay_rate: float = 0.0,
	vibrato_hz: float = 0.0,
	vibrato_depth: float = 0.0,
	freq_end: float = -1.0,
	glide_power: float = 0.42
) -> void:
	if dst.is_empty() or dur <= 0.0 or amp == 0.0:
		return
	var dt: float = 1.0 / float(MIX_RATE)
	var start_idx: int = maxi(0, int(roundf(start_sec * float(MIX_RATE))))
	var end_idx: int = mini(dst.size(), start_idx + maxi(1, int(roundf(dur * float(MIX_RATE)))))
	if end_idx <= start_idx:
		return
	var count: int = end_idx - start_idx
	var inv_count: float = 1.0 / float(count)
	var phase: float = 0.0
	for j: int in range(count):
		var lt: float = float(j) * dt
		var f: float = freq
		if freq_end > 0.0:
			f = lerpf(freq, freq_end, pow(float(j) * inv_count, glide_power))
		if vibrato_depth > 0.0 and vibrato_hz > 0.0:
			f *= 1.0 + vibrato_depth * sin(lt * TAU * vibrato_hz)
		phase += f * dt
		var wave: float = 0.0
		if voice == VOICE_TRIANGLE:
			wave = 4.0 * absf(fposmod(phase + 0.25, 1.0) - 0.5) - 1.0
		else:
			var p: float = phase * TAU
			var s1: float = sin(p)
			if voice == VOICE_SINE:
				wave = s1
			else:
				var c1: float = cos(p)
				var s2: float = 2.0 * s1 * c1
				if voice == VOICE_FLUTE:
					var s3f: float = s1 * (3.0 - 4.0 * s1 * s1)
					wave = 0.80 * s1 + 0.16 * s2 + 0.04 * s3f
				elif voice == VOICE_BELL:
					var s3b: float = s1 * (3.0 - 4.0 * s1 * s1)
					wave = 0.74 * s1 + 0.18 * s2 + 0.08 * s3b
				else:
					var s3: float = s1 * (3.0 - 4.0 * s1 * s1)
					var s4: float = 2.0 * s2 * (2.0 * c1 * c1 - 1.0)
					if voice == VOICE_BRASS:
						wave = 0.60 * s1 + 0.26 * s2 + 0.10 * s3 + 0.04 * s4
					elif voice == VOICE_HARP:
						wave = 0.72 * s1 + 0.20 * s2 + 0.06 * s3 + 0.02 * s4
					else:
						wave = 0.56 * s1 + 0.26 * s2 + 0.12 * s3 + 0.06 * s4
		var env: float = 1.0
		if attack_sec > 0.0 and lt < attack_sec:
			env = lt / attack_sec
		var remain: float = dur - lt
		if release_sec > 0.0 and remain < release_sec:
			env = minf(env, remain / release_sec)
		if decay_rate > 0.0:
			env *= exp(-lt * decay_rate)
		dst[start_idx + j] += wave * env * amp


## Mixes a filtered noise layer with sweep, envelope, swell and optional flutter.
## `filter_mode`: "lowpass", "bandpass", or "highpass".
func _mix_noise(
	dst: PackedFloat32Array,
	rng: RandomNumberGenerator,
	start_sec: float,
	dur: float,
	amp: float,
	filter_mode: String,
	cutoff_hz: float,
	cutoff_end_hz: float = -1.0,
	attack_sec: float = 0.01,
	release_sec: float = 0.06,
	decay_rate: float = 0.0,
	swell_power: float = 1.0,
	flutter_hz: float = 0.0,
	flutter_depth: float = 0.0
) -> void:
	if dst.is_empty() or dur <= 0.0 or amp == 0.0:
		return
	var dt: float = 1.0 / float(MIX_RATE)
	var start_idx: int = maxi(0, int(roundf(start_sec * float(MIX_RATE))))
	var end_idx: int = mini(dst.size(), start_idx + maxi(1, int(roundf(dur * float(MIX_RATE)))))
	if end_idx <= start_idx:
		return
	var count: int = end_idx - start_idx
	var lp_hi: float = 0.0
	var lp_lo: float = 0.0
	var has_swell: bool = swell_power > 0.0 and not is_equal_approx(swell_power, 1.0)
	for j: int in range(count):
		var lt: float = float(j) * dt
		var norm: float = float(j) / float(count)
		var raw: float = rng.randf_range(-1.0, 1.0)
		var cut: float = cutoff_hz
		if cutoff_end_hz > 0.0:
			cut = lerpf(cutoff_hz, cutoff_end_hz, norm)
		var a: float = _lp_alpha(cut)
		var filtered: float = 0.0
		if filter_mode == "highpass":
			lp_hi = lerpf(lp_hi, raw, a)
			filtered = raw - lp_hi
		elif filter_mode == "bandpass":
			lp_hi = lerpf(lp_hi, raw, a)
			var a_lo: float = _lp_alpha(maxf(35.0, cut * 0.24))
			lp_lo = lerpf(lp_lo, raw, a_lo)
			var hi_norm: float = lp_hi * sqrt((2.0 - a) / maxf(a, 0.0005))
			var lo_norm: float = lp_lo * sqrt((2.0 - a_lo) / maxf(a_lo, 0.0005))
			filtered = (hi_norm - lo_norm) * 0.70
		else:
			lp_hi = lerpf(lp_hi, raw, a)
			filtered = lp_hi * sqrt((2.0 - a) / maxf(a, 0.0005))
		var env: float = 1.0
		if attack_sec > 0.0 and lt < attack_sec:
			env = lt / attack_sec
		var remain: float = dur - lt
		if release_sec > 0.0 and remain < release_sec:
			env = minf(env, remain / release_sec)
		if decay_rate > 0.0:
			env *= exp(-lt * decay_rate)
		if has_swell:
			env *= pow(sin(clampf(norm, 0.0, 1.0) * PI), swell_power)
		if flutter_depth > 0.0 and flutter_hz > 0.0:
			env *= 1.0 + flutter_depth * sin(lt * TAU * flutter_hz)
		dst[start_idx + j] += filtered * env * amp


## Mixes a chord of equally voiced notes (normalized per-voice gain).
func _mix_chord(
	dst: PackedFloat32Array,
	freqs: PackedFloat32Array,
	start_sec: float,
	dur: float,
	amp: float,
	voice: int,
	attack_sec: float = 0.012,
	release_sec: float = 0.10,
	decay_rate: float = 0.0,
	vibrato_hz: float = 0.0,
	vibrato_depth: float = 0.0
) -> void:
	var n: int = freqs.size()
	if n <= 0 or dur <= 0.0 or amp == 0.0:
		return
	var per_amp: float = amp / sqrt(float(n))
	for i: int in range(n):
		_mix_tone(dst, freqs[i], start_sec, dur, per_amp, voice, attack_sec, release_sec, decay_rate, vibrato_hz, vibrato_depth)


func _apply_soft_clip_inplace(samples: PackedFloat32Array, drive: float = 1.0, scale: float = 1.0) -> void:
	for i: int in range(samples.size()):
		samples[i] = tanh(samples[i] * drive) * scale


func _normalize_peak_inplace(samples: PackedFloat32Array, target_peak: float) -> void:
	if samples.is_empty():
		return
	var peak: float = 0.0
	for i: int in range(samples.size()):
		var v: float = absf(samples[i])
		if v > peak:
			peak = v
	if peak <= 0.000001:
		return
	var gain: float = target_peak / peak
	for i: int in range(samples.size()):
		samples[i] *= gain


func _samples_to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var count: int = samples.size()
	var fade_in: int = mini(count, int(roundf(0.0008 * float(MIX_RATE))))
	var fade_out: int = mini(count, int(roundf(0.003 * float(MIX_RATE))))

	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(count * 2)
	for i: int in range(count):
		var s: float = samples[i]
		if i < fade_in and fade_in > 0:
			s *= float(i) / float(fade_in)
		var from_end: int = count - 1 - i
		if from_end < fade_out and fade_out > 0:
			s *= float(from_end) / float(fade_out)
		var pcm: int = clampi(int(roundf(clampf(s, -1.0, 1.0) * 32767.0)), -32768, 32767)
		bytes.encode_s16(i * 2, pcm)

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = bytes
	return wav
