class_name AmbienceLayer
extends Node
## Lightweight optional procedural biome ambience layer.
##
## Owns a single internal AudioStreamPlayer and synthesizes short, seamlessly
## looping 16-bit mono AudioStreamWAV pads/wind/fire/crackle textures in memory
## per biome (22050 Hz, zero external audio files). Designed to be added
## anywhere under the scene tree; it is completely headless/dummy-audio safe
## (never calls play() when audio is unavailable).
##
## Public API:
##   - set_biome(biome_id: String) -> bool   (false for unknown biome, no-op)
##   - get_current_biome() -> String
##   - start() -> void                      (starts loop if enabled + audio ready)
##   - stop() -> void
##   - is_started() -> bool
##   - is_playing() -> bool
##   - set_ambience_enabled(enabled: bool) / is_ambience_enabled()
##   - ambience_enabled: bool               (property alias, stops/restarts safely)
##   - has_biome(biome_id: String) -> bool
##   - list_biomes() -> PackedStringArray
##   - get_ambience_stream(biome_id: String = "") -> AudioStreamWAV
##   - volume_db: float                     (default -16.0 dB, propagates to player)
##   - signal biome_changed(biome_id: String)
##
## Streams are generated lazily on first use and cached per biome.

signal biome_changed(biome_id: String)

const MIX_RATE: int = 22050
const LOOP_DURATION_SEC: float = 2.4
const LOOP_XFADE_SEC: float = 0.30
const DEFAULT_AMBIENCE_DB: float = -16.0

const BIOMES: PackedStringArray = [
	"plains",
	"ember",
	"frost",
	"desert",
	"highland",
	"citadel",
	"dusk",
]

var volume_db: float = DEFAULT_AMBIENCE_DB:
	set(value):
		volume_db = value
		if is_instance_valid(_player):
			_player.volume_db = value

var ambience_enabled: bool = true:
	set(value):
		if ambience_enabled == value:
			return
		ambience_enabled = value
		_refresh_playback()

var _player: AudioStreamPlayer = null
var _biome: String = "plains"
var _started: bool = false
var _streams: Dictionary = {}


func _init() -> void:
	_player = AudioStreamPlayer.new()
	_player.name = "AmbiencePlayer"
	_player.volume_db = volume_db
	add_child(_player)


func _ready() -> void:
	_refresh_playback()


func has_biome(biome_id: String) -> bool:
	return BIOMES.has(biome_id)


func list_biomes() -> PackedStringArray:
	return BIOMES.duplicate()


func get_current_biome() -> String:
	return _biome


## Selects the active ambience biome. Unknown IDs are ignored and return false.
func set_biome(biome_id: String) -> bool:
	if not has_biome(biome_id):
		return false
	if _biome == biome_id:
		_refresh_playback()
		return true
	_biome = biome_id
	biome_changed.emit(biome_id)
	_refresh_playback()
	return true


## Begins looped ambience for the current biome (idempotent).
func start() -> void:
	_started = true
	_refresh_playback()


## Stops ambience playback (idempotent).
func stop() -> void:
	_started = false
	if is_instance_valid(_player) and _player.playing:
		_player.stop()


func is_started() -> bool:
	return _started


func is_playing() -> bool:
	return is_instance_valid(_player) and _player.playing


func set_ambience_enabled(enabled: bool) -> void:
	ambience_enabled = enabled


func is_ambience_enabled() -> bool:
	return ambience_enabled


## Returns the cached/generated looping stream for `biome_id` (or current biome).
func get_ambience_stream(biome_id: String = "") -> AudioStreamWAV:
	var target: String = biome_id if not biome_id.is_empty() else _biome
	if not has_biome(target):
		return null
	return _get_or_build_stream(target)


func _refresh_playback() -> void:
	if not _started or not ambience_enabled:
		if is_instance_valid(_player) and _player.playing:
			_player.stop()
		return
	var loop_stream: AudioStreamWAV = _get_or_build_stream(_biome)
	if loop_stream == null or not is_instance_valid(_player):
		return
	if _player.stream != loop_stream:
		_player.stream = loop_stream
	if _is_audio_unavailable() or not is_inside_tree():
		return
	if not _player.playing:
		_player.play()


func _is_audio_unavailable() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	if AudioServer.get_bus_count() <= 0:
		return true
	if AudioServer.get_driver_name() == "Dummy":
		return true
	return false


func _get_or_build_stream(biome_id: String) -> AudioStreamWAV:
	if _streams.has(biome_id):
		return _streams[biome_id] as AudioStreamWAV
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0x414D4249 + BIOMES.find(biome_id) * 0x9E3779
	var wav: AudioStreamWAV = _synth_biome(biome_id, rng)
	_streams[biome_id] = wav
	return wav


# ---------------------------------------------------------------------------
# Procedural biome loop synthesis
# ---------------------------------------------------------------------------

func _synth_biome(biome_id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match biome_id:
		"ember":
			return _synth_ember(rng)
		"frost":
			return _synth_frost(rng)
		"desert":
			return _synth_desert(rng)
		"highland":
			return _synth_highland(rng)
		"citadel":
			return _synth_citadel(rng)
		"dusk":
			return _synth_dusk(rng)
		_:
			return _synth_plains(rng)


func _synth_plains(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# Warm open-air fifths with a soft breeze
	var dst: PackedFloat32Array = _alloc_loop()
	_add_pad(dst, 110.00, 0.34, PackedFloat32Array([1.0, 0.25, 0.08]), 2, 0.18, 0.0)
	_add_pad(dst, 164.81, 0.24, PackedFloat32Array([1.0, 0.18]), 3, 0.15, 0.17)
	_add_pad(dst, 220.00, 0.14, PackedFloat32Array([1.0, 0.12]), 2, 0.22, 0.31)
	_add_loop_noise(dst, rng, 0.30, "lowpass", 440.0, 300.0, 1, 0.35)
	_add_loop_noise(dst, rng, 0.12, "bandpass", 780.0, 520.0, 4, 0.25)
	return _finalize_loop(dst, 0.50)


func _synth_ember(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# Low warm fire drone, ember hiss and crackling pops
	var dst: PackedFloat32Array = _alloc_loop()
	_add_pad(dst, 73.42, 0.32, PackedFloat32Array([1.0, 0.30, 0.12]), 1, 0.14, 0.0)
	_add_pad(dst, 110.00, 0.22, PackedFloat32Array([1.0, 0.22, 0.08]), 2, 0.16, 0.23)
	_add_pad(dst, 146.83, 0.12, PackedFloat32Array([1.0, 0.15]), 3, 0.20, 0.41)
	_add_loop_noise(dst, rng, 0.16, "bandpass", 900.0, 1300.0, 7, 0.35)
	_add_crackle_events(dst, rng, 26, 0.52, 900.0, 110.0, 0.010, 0.040)
	return _finalize_loop(dst, 0.52)


func _synth_frost(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# Cool airy pad with restrained high shimmer and cold wind
	var dst: PackedFloat32Array = _alloc_loop()
	_add_pad(dst, 164.81, 0.28, PackedFloat32Array([1.0, 0.15, 0.05]), 1, 0.15, 0.0)
	_add_pad(dst, 246.94, 0.20, PackedFloat32Array([1.0, 0.12]), 2, 0.18, 0.29)
	_add_pad(dst, 329.63, 0.14, PackedFloat32Array([1.0, 0.10]), 3, 0.20, 0.11)
	_add_pad(dst, 659.25, 0.055, PackedFloat32Array([1.0]), 5, 0.35, 0.43)
	_add_loop_noise(dst, rng, 0.22, "bandpass", 650.0, 1100.0, 5, 0.30)
	_add_loop_noise(dst, rng, 0.14, "lowpass", 320.0, 240.0, 2, 0.25)
	return _finalize_loop(dst, 0.48)


func _synth_desert(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# Dry wind over a low, warm desert drone with sparse sand ticks
	var dst: PackedFloat32Array = _alloc_loop()
	_add_pad(dst, 73.42, 0.26, PackedFloat32Array([1.0, 0.28, 0.10]), 1, 0.12, 0.0)
	_add_pad(dst, 110.00, 0.18, PackedFloat32Array([1.0, 0.20]), 2, 0.16, 0.19)
	_add_pad(dst, 174.61, 0.10, PackedFloat32Array([1.0, 0.12]), 3, 0.18, 0.37)
	_add_loop_noise(dst, rng, 0.28, "bandpass", 380.0, 780.0, 3, 0.45)
	_add_loop_noise(dst, rng, 0.22, "lowpass", 280.0, 200.0, 2, 0.40)
	_add_crackle_events(dst, rng, 8, 0.10, 1600.0, 260.0, 0.006, 0.018)
	return _finalize_loop(dst, 0.50)


func _synth_highland(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# Broad stone drone with gusty mountain wind
	var dst: PackedFloat32Array = _alloc_loop()
	_add_pad(dst, 98.00, 0.32, PackedFloat32Array([1.0, 0.26, 0.08]), 1, 0.16, 0.0)
	_add_pad(dst, 146.83, 0.22, PackedFloat32Array([1.0, 0.18]), 2, 0.16, 0.27)
	_add_pad(dst, 196.00, 0.12, PackedFloat32Array([1.0, 0.12]), 3, 0.20, 0.13)
	_add_loop_noise(dst, rng, 0.34, "bandpass", 450.0, 1050.0, 2, 0.50)
	_add_loop_noise(dst, rng, 0.18, "lowpass", 340.0, 250.0, 4, 0.35)
	return _finalize_loop(dst, 0.52)


func _synth_citadel(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# Warm stone-hall chord with hushed banner/hall air
	var dst: PackedFloat32Array = _alloc_loop()
	_add_pad(dst, 130.81, 0.28, PackedFloat32Array([1.0, 0.22, 0.08]), 1, 0.10, 0.0)
	_add_pad(dst, 196.00, 0.20, PackedFloat32Array([1.0, 0.16]), 2, 0.12, 0.21)
	_add_pad(dst, 261.63, 0.14, PackedFloat32Array([1.0, 0.12]), 1, 0.14, 0.33)
	_add_pad(dst, 329.63, 0.08, PackedFloat32Array([1.0, 0.08]), 3, 0.18, 0.47)
	_add_pad(dst, 392.00, 0.04, PackedFloat32Array([1.0]), 2, 0.30, 0.09)
	_add_loop_noise(dst, rng, 0.18, "lowpass", 300.0, 220.0, 3, 0.25)
	return _finalize_loop(dst, 0.46)


func _synth_dusk(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# Low nocturnal breeze with soft marsh water lapping and sparse cricket pulses
	var dst: PackedFloat32Array = _alloc_loop()
	_add_pad(dst, 82.41, 0.26, PackedFloat32Array([1.0, 0.24, 0.07]), 1, 0.14, 0.0)
	_add_pad(dst, 123.47, 0.17, PackedFloat32Array([1.0, 0.16]), 2, 0.18, 0.19)
	_add_pad(dst, 164.81, 0.09, PackedFloat32Array([1.0, 0.10]), 3, 0.22, 0.37)
	_add_loop_noise(dst, rng, 0.22, "lowpass", 360.0, 250.0, 2, 0.32)
	_add_loop_noise(dst, rng, 0.10, "bandpass", 880.0, 1320.0, 5, 0.30)
	_add_crackle_events(dst, rng, 22, 0.17, 2300.0, 190.0, 0.004, 0.012)
	return _finalize_loop(dst, 0.48)


func _loop_sample_count() -> int:
	return maxi(1, int(roundf(LOOP_DURATION_SEC * float(MIX_RATE))))


func _alloc_loop() -> PackedFloat32Array:
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(_loop_sample_count())
	return buf


## Adds a continuous periodic pad voice. Frequencies are quantized to an exact
## integer number of cycles over the loop so the buffer wraps seamlessly.
func _add_pad(
	dst: PackedFloat32Array,
	freq_hz: float,
	amp: float,
	harmonics: PackedFloat32Array,
	lfo_cycles: int = 0,
	lfo_depth: float = 0.0,
	phase_offset: float = 0.0
) -> void:
	var n: int = dst.size()
	if n <= 0 or amp == 0.0:
		return
	var loop_dur: float = float(n) / float(MIX_RATE)
	var cycles: float = roundf(freq_hz * loop_dur)
	var inv_n: float = 1.0 / float(n)
	var hc: int = harmonics.size()
	var w0: float = harmonics[0] if hc > 0 else 0.0
	var w1: float = harmonics[1] if hc > 1 else 0.0
	var w2: float = harmonics[2] if hc > 2 else 0.0
	# Constant-frequency rotation recurrences (up to 3 harmonics) avoid trig
	# calls inside the sample loop.
	var a1: float = TAU * phase_offset
	var a2: float = a1 * 2.0
	var a3: float = a1 * 3.0
	var d1: float = TAU * cycles * inv_n
	var d2: float = d1 * 2.0
	var d3: float = d1 * 3.0
	var s1: float = sin(a1)
	var c1: float = cos(a1)
	var s2: float = sin(a2)
	var c2: float = cos(a2)
	var s3: float = sin(a3)
	var c3: float = cos(a3)
	var ds1: float = sin(d1)
	var dc1: float = cos(d1)
	var ds2: float = sin(d2)
	var dc2: float = cos(d2)
	var ds3: float = sin(d3)
	var dc3: float = cos(d3)
	var has_lfo: bool = lfo_cycles > 0 and lfo_depth > 0.0
	var lfo_s: float = 0.0
	var lfo_c: float = 1.0
	var lfo_ds: float = 0.0
	var lfo_dc: float = 1.0
	if has_lfo:
		var lfo_step_angle: float = TAU * float(lfo_cycles) * inv_n
		lfo_ds = sin(lfo_step_angle)
		lfo_dc = cos(lfo_step_angle)
	for i: int in range(n):
		var s: float = s1 * w0 + s2 * w1 + s3 * w2
		var ns1: float = s1 * dc1 + c1 * ds1
		c1 = c1 * dc1 - s1 * ds1
		s1 = ns1
		var ns2: float = s2 * dc2 + c2 * ds2
		c2 = c2 * dc2 - s2 * ds2
		s2 = ns2
		var ns3: float = s3 * dc3 + c3 * ds3
		c3 = c3 * dc3 - s3 * ds3
		s3 = ns3
		if has_lfo:
			s *= 1.0 + lfo_depth * lfo_s
			var nlfo: float = lfo_s * lfo_dc + lfo_c * lfo_ds
			lfo_c = lfo_c * lfo_dc - lfo_s * lfo_ds
			lfo_s = nlfo
		dst[i] += s * amp


## Adds a seamless looping filtered-noise bed via wrap-around crossfade.
func _add_loop_noise(
	dst: PackedFloat32Array,
	rng: RandomNumberGenerator,
	amp: float,
	filter_mode: String,
	cutoff_a: float,
	cutoff_b: float,
	flutter_cycles: int,
	flutter_depth: float
) -> void:
	var n: int = dst.size()
	if n <= 0 or amp == 0.0:
		return
	var xf: int = mini(n, int(roundf(LOOP_XFADE_SEC * float(MIX_RATE))))
	var total: int = n + xf
	var raw: PackedFloat32Array = PackedFloat32Array()
	raw.resize(total)
	var lp_hi: float = 0.0
	var lp_lo: float = 0.0
	var dt: float = 1.0 / float(MIX_RATE)
	var max_hz: float = float(MIX_RATE) * 0.45
	var is_band: bool = filter_mode == "bandpass"
	for j: int in range(total):
		var norm: float = float(j) / float(total)
		var cut: float = cutoff_a if cutoff_b <= 0.0 else lerpf(cutoff_a, cutoff_b, norm)
		var r: float = rng.randf_range(-1.0, 1.0)
		var safe_cut: float = clampf(cut, 15.0, max_hz)
		var a: float = clampf(dt / (1.0 / (TAU * safe_cut) + dt), 0.001, 0.999)
		if is_band:
			lp_hi = lerpf(lp_hi, r, a)
			var lo_cut: float = clampf(maxf(35.0, cut * 0.24), 15.0, max_hz)
			var a_lo: float = clampf(dt / (1.0 / (TAU * lo_cut) + dt), 0.001, 0.999)
			lp_lo = lerpf(lp_lo, r, a_lo)
			var hi_norm: float = lp_hi * sqrt((2.0 - a) / maxf(a, 0.0005))
			var lo_norm: float = lp_lo * sqrt((2.0 - a_lo) / maxf(a_lo, 0.0005))
			raw[j] = (hi_norm - lo_norm) * 0.70
		else:
			lp_hi = lerpf(lp_hi, r, a)
			raw[j] = lp_hi * sqrt((2.0 - a) / maxf(a, 0.0005))
	var inv_n: float = 1.0 / float(n)
	var inv_xf: float = 1.0 / float(maxi(1, xf))
	for i: int in range(n):
		var v: float = raw[i]
		if i < xf and xf > 0:
			var w: float = float(i) * inv_xf
			v = raw[i] * w + raw[n + i] * (1.0 - w)
		var env: float = 1.0
		if flutter_depth > 0.0 and flutter_cycles > 0:
			env += flutter_depth * sin(TAU * float(flutter_cycles) * float(i) * inv_n)
		dst[i] += v * env * amp


## Adds deterministic wrapped crackle/tick bursts for fire embers or sand.
func _add_crackle_events(
	dst: PackedFloat32Array,
	rng: RandomNumberGenerator,
	event_count: int,
	amp: float,
	cutoff_hz: float,
	decay_rate: float,
	min_dur: float,
	max_dur: float
) -> void:
	var n: int = dst.size()
	if n <= 0 or event_count <= 0:
		return
	var dt: float = 1.0 / float(MIX_RATE)
	for _e: int in range(event_count):
		var start: int = rng.randi_range(0, n - 1)
		var dur: float = rng.randf_range(min_dur, max_dur)
		var count: int = maxi(1, int(roundf(dur * float(MIX_RATE))))
		var gain: float = rng.randf_range(0.35, 1.0) * amp
		var decay: float = decay_rate * rng.randf_range(0.7, 1.5)
		var cut: float = cutoff_hz * rng.randf_range(0.75, 1.35)
		var a: float = _lp_alpha(cut)
		var lp: float = 0.0
		for k: int in range(count):
			var lt: float = float(k) * dt
			var r: float = rng.randf_range(-1.0, 1.0)
			lp = lerpf(lp, r, a)
			var crisp: float = r - lp * 0.85
			var attack: float = minf(1.0, lt / 0.0007)
			var env: float = attack * exp(-lt * decay)
			dst[(start + k) % n] += crisp * env * gain


func _lp_alpha(cutoff_hz: float) -> float:
	var safe_hz: float = clampf(cutoff_hz, 15.0, float(MIX_RATE) * 0.45)
	var rc: float = 1.0 / (TAU * safe_hz)
	var dt: float = 1.0 / float(MIX_RATE)
	return clampf(dt / (rc + dt), 0.001, 0.999)


func _finalize_loop(samples: PackedFloat32Array, target_peak: float) -> AudioStreamWAV:
	var count: int = samples.size()
	# Remove DC offset so repeated loops stay centered.
	var mean: float = 0.0
	for i: int in range(count):
		mean += samples[i]
	mean /= float(maxi(1, count))
	var peak: float = 0.0
	for i: int in range(count):
		samples[i] -= mean
		var v: float = absf(samples[i])
		if v > peak:
			peak = v
	var scale: float = target_peak / peak if peak > 0.000001 else 0.0

	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(count * 2)
	for i: int in range(count):
		var pcm: int = clampi(int(roundf(clampf(samples[i] * scale, -1.0, 1.0) * 32767.0)), -32768, 32767)
		bytes.encode_s16(i * 2, pcm)

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = bytes
	return wav
