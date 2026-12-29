class_name MusicLayer
extends Node
## Procedural looping soundtrack player.
##
## Owns a single internal AudioStreamPlayer and lazily synthesizes memorable
## 22050 Hz 16-bit mono looping tracks in memory (zero external audio files):
##   - "title":   noble heroic mid-tempo fanfare (8.0s loop)
##   - "battle":  driving tactical percussion/bass pulse with melody (7.5s loop)
##   - "boss":    darker/faster minor-key tension, heavier drums (6.4s loop)
##   - "victory": bright triumphant C-major fanfare (3.2s loop)
##   - "defeat":  somber descending D-minor phrase (3.6s loop)
##
## All loops use circularly-wrapped note/drum events and periodic pads, so tails
## wrap cleanly across the loop seam. Streams are cached per track after first
## use. Completely headless/dummy-audio safe: never calls play() when audio is
## unavailable.
##
## Public API:
##   - set_track(track_id: String, restart: bool = false) -> bool
##   - get_current_track() -> String
##   - list_tracks() -> PackedStringArray
##   - start() -> void
##   - stop() -> void
##   - set_music_enabled(enabled: bool) / is_music_enabled() -> bool
##   - music_enabled: bool (property alias)
##   - volume_db: float (default -14.0 dB, propagates to player)
##   - is_started() -> bool
##   - is_playing() -> bool
##   - get_track_stream(track_id: String = "") -> AudioStreamWAV
##   - signal track_changed(track_id: String)

signal track_changed(track_id: String)

const MIX_RATE: int = 22050
const DEFAULT_MUSIC_DB: float = -14.0
const MIN_VOLUME_DB: float = -80.0
const MAX_VOLUME_DB: float = 6.0
const SWITCH_FADE_IN_SEC: float = 0.22
const SWITCH_FADE_FLOOR_DB: float = -42.0

const TRACK_IDS: PackedStringArray = [
	"title",
	"battle",
	"boss",
	"victory",
	"defeat",
]

const VOICE_SINE: int = 0
const VOICE_TRIANGLE: int = 1
const VOICE_BRASS: int = 2
const VOICE_HARP: int = 3
const VOICE_FLUTE: int = 4
const VOICE_SOFT_SAW: int = 5
const VOICE_BELL: int = 6
const VOICE_PAD: int = 7
const VOICE_LEAD: int = 8

var volume_db: float = DEFAULT_MUSIC_DB:
	set(value):
		var safe_db: float = DEFAULT_MUSIC_DB if is_nan(value) else clampf(value, MIN_VOLUME_DB, MAX_VOLUME_DB)
		volume_db = safe_db
		_cancel_fade()
		if is_instance_valid(_player):
			_player.volume_db = safe_db

var music_enabled: bool = true:
	set(value):
		if music_enabled == value:
			return
		music_enabled = value
		_refresh_playback(false)

var _player: AudioStreamPlayer = null
var _current_track: String = "title"
var _started: bool = false
var _streams: Dictionary = {}
var _fade_tween: Tween = null


func _init() -> void:
	_player = AudioStreamPlayer.new()
	_player.name = "MusicPlayer"
	_player.volume_db = volume_db
	add_child(_player)


func _ready() -> void:
	_refresh_playback(false)


func _exit_tree() -> void:
	_cancel_fade()


func list_tracks() -> PackedStringArray:
	return TRACK_IDS.duplicate()


func get_current_track() -> String:
	return _current_track


## Selects the active track. Unknown IDs are rejected (false) and keep the
## current track. Signal `track_changed` emits only on an actual track change
## or an explicit `restart = true`.
func set_track(track_id: String, restart: bool = false) -> bool:
	if not TRACK_IDS.has(track_id):
		return false
	var changed: bool = _current_track != track_id
	if not changed and not restart:
		_refresh_playback(false)
		return true
	_current_track = track_id
	track_changed.emit(track_id)
	_refresh_playback(restart)
	return true


## Begins looped music playback for the current track (idempotent).
func start() -> void:
	_started = true
	_refresh_playback(false)


## Stops music playback (idempotent).
func stop() -> void:
	_started = false
	_cancel_fade()
	if is_instance_valid(_player):
		if _player.playing:
			_player.stop()
		_player.volume_db = volume_db


func is_started() -> bool:
	return _started


func is_playing() -> bool:
	return is_instance_valid(_player) and _player.playing


func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled


func is_music_enabled() -> bool:
	return music_enabled


## Returns the cached/generated looping stream for `track_id` (or current track).
func get_track_stream(track_id: String = "") -> AudioStreamWAV:
	var target: String = track_id if not track_id.is_empty() else _current_track
	if not TRACK_IDS.has(target):
		return null
	return _get_or_build_stream(target)


func _refresh_playback(force_restart: bool = false) -> void:
	if not _started or not music_enabled:
		_cancel_fade()
		if is_instance_valid(_player):
			if _player.playing:
				_player.stop()
			_player.volume_db = volume_db
		return
	var track_stream: AudioStreamWAV = _get_or_build_stream(_current_track)
	if track_stream == null or not is_instance_valid(_player):
		return
	var stream_changed: bool = _player.stream != track_stream
	if stream_changed or force_restart:
		_cancel_fade()
		if _player.playing:
			_player.stop()
		if stream_changed:
			_player.stream = track_stream
	if _is_audio_unavailable() or not is_inside_tree():
		_player.volume_db = volume_db
		return
	if not _player.playing:
		_start_player_with_fade()


func _start_player_with_fade() -> void:
	_cancel_fade()
	if not is_instance_valid(_player) or not is_inside_tree() or _is_audio_unavailable():
		return
	var target_db: float = volume_db
	var start_db: float = minf(target_db, SWITCH_FADE_FLOOR_DB)
	if SWITCH_FADE_IN_SEC > 0.0 and start_db < target_db - 0.5:
		_player.volume_db = start_db
		_player.play()
		_fade_tween = create_tween()
		_fade_tween.set_trans(Tween.TRANS_QUAD)
		_fade_tween.set_ease(Tween.EASE_OUT)
		_fade_tween.tween_property(_player, "volume_db", target_db, SWITCH_FADE_IN_SEC)
	else:
		_player.volume_db = target_db
		_player.play()


func _cancel_fade() -> void:
	if _fade_tween != null and is_instance_valid(_fade_tween):
		_fade_tween.kill()
	_fade_tween = null


func _is_audio_unavailable() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	if AudioServer.get_bus_count() <= 0:
		return true
	if AudioServer.get_driver_name() == "Dummy":
		return true
	return false


func _get_or_build_stream(track_id: String) -> AudioStreamWAV:
	if _streams.has(track_id):
		return _streams[track_id] as AudioStreamWAV
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0x4D555349 + TRACK_IDS.find(track_id) * 0x9E3779
	var wav: AudioStreamWAV = _synth_track(track_id, rng)
	_streams[track_id] = wav
	return wav


# ---------------------------------------------------------------------------
# Track composition
# ---------------------------------------------------------------------------

func _synth_track(track_id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match track_id:
		"battle":
			return _synth_battle(rng)
		"boss":
			return _synth_boss(rng)
		"victory":
			return _synth_victory(rng)
		"defeat":
			return _synth_defeat()
		_:
			return _synth_title(rng)


func _synth_title(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~8.0s noble heroic mid-tempo fanfare in C major (120 BPM, 4 bars).
	var beat: float = 0.5
	var dst: PackedFloat32Array = _alloc_loop(8.0)
	# Warm brass/strings-like pad chords: C - Am - F - G
	_play_chord(dst, 0.0, 1.95, PackedFloat32Array([130.81, 196.00, 329.63]), 0.085, VOICE_PAD, 0.16, 0.34)
	_play_chord(dst, 2.0, 1.95, PackedFloat32Array([110.00, 164.81, 261.63]), 0.085, VOICE_PAD, 0.16, 0.34)
	_play_chord(dst, 4.0, 1.95, PackedFloat32Array([87.31, 130.81, 220.00]), 0.085, VOICE_PAD, 0.16, 0.34)
	_play_chord(dst, 6.0, 1.95, PackedFloat32Array([98.00, 146.83, 246.94]), 0.085, VOICE_PAD, 0.16, 0.34)
	# Bass roots (beats)
	_play_line(dst, beat, PackedFloat32Array([
		0.0, 3.7, 65.41,
		4.0, 3.7, 55.00,
		8.0, 3.7, 87.31,
		12.0, 3.7, 98.00,
	]), VOICE_TRIANGLE, 0.20, 0.03, 0.28)
	# Heroic brass/flute melody (beats)
	_play_line(dst, beat, PackedFloat32Array([
		0.0, 0.9, 329.63, # E4
		1.0, 0.9, 392.00, # G4
		2.0, 1.7, 523.25, # C5
		4.0, 1.6, 659.25, # E5
		6.0, 0.9, 523.25, # C5
		7.0, 0.9, 587.33, # D5
		8.0, 0.9, 523.25, # C5
		9.0, 0.9, 440.00, # A4
		10.0, 1.7, 349.23, # F4
		12.0, 0.9, 493.88, # B4
		13.0, 0.9, 587.33, # D5
		14.0, 0.9, 783.99, # G5
		15.0, 0.9, 493.88, # B4
	]), VOICE_LEAD, 0.26, 0.025, 0.08)
	# Gentle harp arpeggios on each bar
	var arp_notes: PackedFloat32Array = PackedFloat32Array([
		261.63, 329.63, 392.00, 523.25,
		261.63, 329.63, 440.00, 523.25,
		174.61, 261.63, 349.23, 440.00,
		196.00, 246.94, 293.66, 392.00,
	])
	for bar: int in range(4):
		for step: int in range(4):
			var start_beat: float = float(bar * 4) + float(step) * 0.5
			var freq: float = arp_notes[bar * 4 + step]
			_add_tone(dst, freq, start_beat * beat, 0.85 * beat, 0.085, VOICE_HARP, 0.005, 0.25, 1.1)
	# Soft timpani accents
	var timp_beats: PackedFloat32Array = PackedFloat32Array([0.0, 4.0, 8.0, 12.0, 14.0])
	for i: int in range(timp_beats.size()):
		var amp: float = 0.11 if i == 4 else 0.16
		_add_kick(dst, timp_beats[i] * beat, amp, 98.00, 65.41, 8.0, 0.50)
	# Soft offbeat shaker brush
	for bar: int in range(4):
		for step: int in range(4):
			var t: float = (float(bar * 4) + float(step) + 0.5) * beat
			_add_noise_hit(dst, rng, t, 0.075, 0.032, 3200.0, 2400.0, 55.0, 0.005, 0.03)
	return _finalize_track(dst, 0.76)


func _synth_battle(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~7.5s driving tactical battle loop in A minor (128 BPM, 4 bars: Am-F-G-E).
	var beat: float = 60.0 / 128.0
	var dst: PackedFloat32Array = _alloc_loop(7.5)
	# Subtle sustaining pad to glue the harmony
	_play_chord(dst, 0.0, 4.0 * beat - 0.05, PackedFloat32Array([110.00, 164.81, 220.00]), 0.060, VOICE_PAD, 0.08, 0.25)
	_play_chord(dst, 4.0 * beat, 4.0 * beat - 0.05, PackedFloat32Array([87.31, 130.81, 174.61]), 0.060, VOICE_PAD, 0.08, 0.25)
	_play_chord(dst, 8.0 * beat, 4.0 * beat - 0.05, PackedFloat32Array([98.00, 146.83, 196.00]), 0.060, VOICE_PAD, 0.08, 0.25)
	_play_chord(dst, 12.0 * beat, 4.0 * beat - 0.05, PackedFloat32Array([82.41, 123.47, 164.81, 207.65]), 0.055, VOICE_PAD, 0.08, 0.25)
	# Driving eighth-note bass ostinato (root/root/fifth/root pattern)
	var bass_roots: PackedFloat32Array = PackedFloat32Array([110.00, 87.31, 98.00, 82.41])
	var bass_fifths: PackedFloat32Array = PackedFloat32Array([164.81, 130.81, 146.83, 123.47])
	var bass_pattern: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0])
	for bar: int in range(4):
		for e: int in range(8):
			var bfreq: float = bass_fifths[bar] if bass_pattern[e] > 0.5 else bass_roots[bar]
			var bt: float = (float(bar * 4) + float(e) * 0.5) * beat
			_add_tone(dst, bfreq, bt, 0.42 * beat, 0.28, VOICE_TRIANGLE, 0.004, 0.045, 3.2)
	# Tactical percussion: kick, backbeat snare, soft eighth shaker
	var kick_offsets: PackedFloat32Array = PackedFloat32Array([0.0, 1.5, 2.0, 3.5])
	for bar: int in range(4):
		var b0: float = float(bar * 4)
		for ko: int in range(kick_offsets.size()):
			_add_kick(dst, (b0 + kick_offsets[ko]) * beat, 0.30, 118.0, 46.0, 14.0, 0.28)
		_add_snare(dst, rng, (b0 + 1.0) * beat, 0.24, 178.0, 22.0, 0.18)
		_add_snare(dst, rng, (b0 + 3.0) * beat, 0.26, 178.0, 22.0, 0.18)
		if bar == 3:
			_add_snare(dst, rng, (b0 + 3.5) * beat, 0.16, 200.0, 28.0, 0.12)
		for e: int in range(8):
			var shake_t: float = (b0 + float(e) * 0.5) * beat
			var shake_amp: float = 0.060 if e % 2 == 1 else 0.034
			_add_noise_hit(dst, rng, shake_t, 0.055, shake_amp, 3400.0, 2400.0, 58.0, 0.004, 0.025)
	# Heroic minor-key melody (beats)
	_play_line(dst, beat, PackedFloat32Array([
		0.0, 0.45, 440.00, # A4
		0.5, 0.45, 523.25, # C5
		1.0, 1.30, 659.25, # E5
		2.5, 0.45, 587.33, # D5
		3.0, 0.45, 523.25, # C5
		3.5, 0.45, 493.88, # B4
		4.0, 0.45, 440.00, # A4
		4.5, 0.45, 523.25, # C5
		5.0, 1.30, 698.46, # F5
		6.5, 0.45, 659.25, # E5
		7.0, 0.45, 587.33, # D5
		7.5, 0.45, 523.25, # C5
		8.0, 0.45, 493.88, # B4
		8.5, 0.45, 587.33, # D5
		9.0, 1.30, 783.99, # G5
		10.5, 0.45, 698.46, # F5
		11.0, 0.45, 659.25, # E5
		11.5, 0.45, 587.33, # D5
		12.0, 0.45, 659.25, # E5
		12.5, 0.45, 415.30, # G#4
		13.0, 1.30, 493.88, # B4
		14.5, 0.45, 659.25, # E5
		15.0, 0.45, 587.33, # D5
		15.5, 0.45, 493.88, # B4
	]), VOICE_LEAD, 0.27, 0.015, 0.07)
	return _finalize_track(dst, 0.78)


func _synth_boss(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~6.4s dark/fast boss loop in D minor (150 BPM, 4 bars: Dm-Bb-Gm-A).
	var beat: float = 0.4
	var dst: PackedFloat32Array = _alloc_loop(6.4)
	# Dark low pad chords
	_play_chord(dst, 0.0, 4.0 * beat - 0.05, PackedFloat32Array([73.42, 110.00, 146.83]), 0.075, VOICE_PAD, 0.06, 0.22)
	_play_chord(dst, 4.0 * beat, 4.0 * beat - 0.05, PackedFloat32Array([58.27, 116.54, 146.83]), 0.075, VOICE_PAD, 0.06, 0.22)
	_play_chord(dst, 8.0 * beat, 4.0 * beat - 0.05, PackedFloat32Array([98.00, 146.83, 196.00]), 0.075, VOICE_PAD, 0.06, 0.22)
	_play_chord(dst, 12.0 * beat, 4.0 * beat - 0.05, PackedFloat32Array([55.00, 110.00, 164.81]), 0.075, VOICE_PAD, 0.06, 0.22)
	# Low brass motif (beats)
	_play_line(dst, beat, PackedFloat32Array([
		0.0, 0.45, 146.83, 0.5, 0.45, 174.61, 1.0, 0.45, 220.00, 1.5, 1.20, 293.66,
		3.0, 0.45, 261.63, 3.5, 0.45, 220.00,
		4.0, 0.45, 233.08, 4.5, 0.45, 293.66, 5.0, 1.20, 349.23,
		6.5, 0.45, 293.66, 7.0, 0.45, 261.63, 7.5, 0.45, 233.08,
		8.0, 0.45, 196.00, 8.5, 0.45, 233.08, 9.0, 1.20, 293.66,
		10.5, 0.45, 392.00, 11.0, 0.45, 349.23, 11.5, 0.45, 293.66,
		12.0, 0.45, 220.00, 12.5, 0.45, 277.18, 13.0, 1.20, 329.63,
		14.5, 0.45, 392.00, 15.0, 0.45, 329.63, 15.5, 0.42, 277.18,
	]), VOICE_BRASS, 0.25, 0.015, 0.06)
	# Driving low eighth-note bass pulse
	var bass_roots: PackedFloat32Array = PackedFloat32Array([73.42, 58.27, 49.00, 55.00])
	var bass_fifths: PackedFloat32Array = PackedFloat32Array([110.00, 87.31, 73.42, 82.41])
	var bass_pattern: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 0.0, 1.0])
	for bar: int in range(4):
		for e: int in range(8):
			var bfreq: float = bass_fifths[bar] if bass_pattern[e] > 0.5 else bass_roots[bar]
			var bt: float = (float(bar * 4) + float(e) * 0.5) * beat
			_add_tone(dst, bfreq, bt, 0.42 * beat, 0.30, VOICE_TRIANGLE, 0.004, 0.045, 2.8)
	# Heavy drums with tom fill in the final bar
	var kick_offsets: PackedFloat32Array = PackedFloat32Array([0.0, 0.5, 1.5, 2.0, 2.5, 3.5])
	var fill_kicks: PackedFloat32Array = PackedFloat32Array([0.0, 0.5, 1.5])
	for bar: int in range(4):
		var b0: float = float(bar * 4)
		if bar < 3:
			for ko: int in range(kick_offsets.size()):
				_add_kick(dst, (b0 + kick_offsets[ko]) * beat, 0.33, 122.0, 45.0, 13.0, 0.27)
			_add_snare(dst, rng, (b0 + 1.0) * beat, 0.29, 150.0, 24.0, 0.18)
			_add_snare(dst, rng, (b0 + 3.0) * beat, 0.31, 150.0, 24.0, 0.18)
		else:
			for ko: int in range(fill_kicks.size()):
				_add_kick(dst, (b0 + fill_kicks[ko]) * beat, 0.33, 122.0, 45.0, 13.0, 0.27)
			_add_snare(dst, rng, (b0 + 1.0) * beat, 0.29, 150.0, 24.0, 0.18)
			for step: int in range(8):
				var tom_freq: float = 168.0 - float(step) * 9.5
				var tom_amp: float = 0.20 + float(step) * 0.012
				_add_kick(dst, (b0 + 2.0 + float(step) * 0.25) * beat, tom_amp, tom_freq + 30.0, tom_freq * 0.62, 14.0, 0.18)
		# Dark metallic cymbal wash at bar starts
		_add_noise_hit(dst, rng, b0 * beat, 0.45, 0.045, 1400.0, 2400.0, 4.5, 0.04, 0.20)
	return _finalize_track(dst, 0.80)


func _synth_victory(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# ~3.2s bright triumphant C-major fanfare loop (150 BPM, 8 beats).
	var beat: float = 0.4
	var dst: PackedFloat32Array = _alloc_loop(3.2)
	# Harmony pads / brass bloom: C - C - F - G - C
	_play_chord(dst, 0.0, 1.45 * beat, PackedFloat32Array([130.81, 196.00, 261.63, 329.63]), 0.080, VOICE_PAD, 0.06, 0.12)
	_play_chord(dst, 1.5 * beat, 2.45 * beat, PackedFloat32Array([130.81, 196.00, 261.63, 329.63, 392.00]), 0.055, VOICE_BRASS, 0.02, 0.18)
	_play_chord(dst, 4.0 * beat, 1.45 * beat, PackedFloat32Array([174.61, 220.00, 261.63, 349.23]), 0.080, VOICE_PAD, 0.05, 0.12)
	_play_chord(dst, 5.5 * beat, 1.45 * beat, PackedFloat32Array([196.00, 246.94, 293.66, 392.00]), 0.080, VOICE_PAD, 0.05, 0.12)
	_play_chord(dst, 7.0 * beat, 0.95 * beat, PackedFloat32Array([130.81, 196.00, 261.63, 329.63]), 0.080, VOICE_PAD, 0.04, 0.10)
	# Bass roots
	_play_line(dst, beat, PackedFloat32Array([
		0.0, 1.40, 65.41,
		1.5, 2.40, 65.41,
		4.0, 1.40, 87.31,
		5.5, 1.40, 98.00,
		7.0, 0.90, 65.41,
	]), VOICE_TRIANGLE, 0.22, 0.01, 0.10)
	# Bright brass/flute fanfare melody
	_play_line(dst, beat, PackedFloat32Array([
		0.0, 0.45, 392.00, # G4
		0.5, 0.45, 523.25, # C5
		1.0, 0.45, 659.25, # E5
		1.5, 1.35, 783.99, # G5
		3.0, 0.45, 659.25, # E5
		3.5, 0.45, 783.99, # G5
		4.0, 1.60, 1046.50, # C6
		6.0, 0.45, 987.77, # B5
		6.5, 0.45, 880.00, # A5
		7.0, 0.85, 783.99, # G5
	]), VOICE_LEAD, 0.29, 0.012, 0.07)
	# Harp flourish
	var arp: PackedFloat32Array = PackedFloat32Array([523.25, 659.25, 783.99, 1046.50, 1318.51, 1046.50])
	for i: int in range(arp.size()):
		_add_tone(dst, arp[i], (1.5 + float(i) * 0.35) * beat, 0.75 * beat, 0.10 - float(i) * 0.008, VOICE_HARP, 0.004, 0.20, 1.5)
	# Timpani accents
	var timp: PackedFloat32Array = PackedFloat32Array([0.0, 1.5, 4.0, 5.5, 7.0])
	for i: int in range(timp.size()):
		var tamp: float = 0.28 if i == 1 else 0.20
		_add_kick(dst, timp[i] * beat, tamp, 106.0, 65.41, 8.5, 0.45)
	# Subtle bright cymbal wash
	_add_noise_hit(dst, rng, 1.5 * beat, 0.65, 0.055, 2200.0, 3400.0, 4.0, 0.02, 0.30)
	return _finalize_track(dst, 0.78)


func _synth_defeat() -> AudioStreamWAV:
	# ~3.6s somber descending D-minor phrase loop (8 beats at 0.45s each).
	var beat: float = 0.45
	var dst: PackedFloat32Array = _alloc_loop(3.6)
	# Dark warm pads: Dm -> Bb -> Dm
	_play_chord(dst, 0.0, 3.85 * beat, PackedFloat32Array([73.42, 146.83, 174.61, 220.00]), 0.075, VOICE_PAD, 0.25, 0.45)
	_play_chord(dst, 4.0 * beat, 1.85 * beat, PackedFloat32Array([58.27, 116.54, 146.83, 174.61]), 0.080, VOICE_PAD, 0.20, 0.35)
	_play_chord(dst, 6.0 * beat, 1.85 * beat, PackedFloat32Array([73.42, 146.83, 174.61, 220.00]), 0.075, VOICE_PAD, 0.20, 0.35)
	# Low drone
	_add_tone(dst, 73.42, 0.0, 7.85 * beat, 0.15, VOICE_TRIANGLE, 0.20, 0.50)
	# Somber descending flute melody: D4 -> C4 -> Bb3 -> A3
	_play_line(dst, beat, PackedFloat32Array([
		0.0, 1.35, 293.66,
		1.4, 1.35, 261.63,
		2.8, 1.50, 233.08,
		4.4, 3.20, 220.00,
	]), VOICE_FLUTE, 0.27, 0.05, 0.18)
	# Muffled low drums
	_add_kick(dst, 0.0, 0.16, 88.00, 55.00, 7.0, 0.55)
	_add_kick(dst, 4.4 * beat, 0.20, 82.00, 46.00, 6.5, 0.60)
	_add_kick(dst, 6.0 * beat, 0.14, 74.00, 43.00, 7.0, 0.55)
	return _finalize_track(dst, 0.72)


# ---------------------------------------------------------------------------
# Buffer synthesis helpers (all events wrap circularly for seamless loops)
# ---------------------------------------------------------------------------

func _alloc_loop(duration_sec: float) -> PackedFloat32Array:
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(maxi(1, int(roundf(duration_sec * float(MIX_RATE)))))
	return buf


func _wrap_start(start_sec: float, n: int) -> int:
	var idx: int = int(roundf(start_sec * float(MIX_RATE))) % n
	if idx < 0:
		idx += n
	return idx


## Mixes a circularly-wrapped chord of pad/tone voices.
func _play_chord(
	dst: PackedFloat32Array,
	start_sec: float,
	dur: float,
	freqs: PackedFloat32Array,
	amp: float,
	voice: int,
	attack_sec: float = 0.012,
	release_sec: float = 0.10,
	decay_rate: float = 0.0
) -> void:
	for i: int in range(freqs.size()):
		_add_tone(dst, freqs[i], start_sec, dur, amp, voice, attack_sec, release_sec, decay_rate)


## Plays a line of events encoded as flat triples: [start_beat, dur_beat, freq].
func _play_line(
	dst: PackedFloat32Array,
	beat_sec: float,
	events: PackedFloat32Array,
	voice: int,
	amp: float,
	attack_sec: float = 0.012,
	release_sec: float = 0.07,
	decay_rate: float = 0.0
) -> void:
	var i: int = 0
	var total: int = events.size()
	while i + 2 < total:
		_add_tone(
			dst,
			events[i + 2],
			events[i] * beat_sec,
			events[i + 1] * beat_sec,
			amp,
			voice,
			attack_sec,
			release_sec,
			decay_rate
		)
		i += 3


## Mixes a constant-frequency enveloped tone. Uses phase-rotation recurrence so
## only two trig calls happen per note regardless of duration/harmonics.
func _add_tone(
	dst: PackedFloat32Array,
	freq: float,
	start_sec: float,
	dur: float,
	amp: float,
	voice: int,
	attack_sec: float = 0.01,
	release_sec: float = 0.06,
	decay_rate: float = 0.0
) -> void:
	var n: int = dst.size()
	if n <= 0 or dur <= 0.0 or amp == 0.0:
		return
	var count: int = maxi(1, int(roundf(dur * float(MIX_RATE))))
	var idx: int = _wrap_start(start_sec, n)
	var dt: float = 1.0 / float(MIX_RATE)
	var phase_step: float = freq * dt
	if voice == VOICE_TRIANGLE:
		var tri_phase: float = 0.0
		for j: int in range(count):
			var lt: float = float(j) * dt
			tri_phase += phase_step
			var tri_wave: float = 4.0 * absf(fposmod(tri_phase + 0.25, 1.0) - 0.5) - 1.0
			var env: float = 1.0
			if attack_sec > 0.0 and lt < attack_sec:
				env = lt / attack_sec
			var remain: float = dur - lt
			if release_sec > 0.0 and remain < release_sec:
				env = minf(env, remain / release_sec)
			if decay_rate > 0.0:
				env *= exp(-lt * decay_rate)
			dst[idx] += tri_wave * env * amp
			idx += 1
			if idx >= n:
				idx = 0
		return

	var w1: float = 1.0
	var w2: float = 0.0
	var w3: float = 0.0
	var w4: float = 0.0
	match voice:
		VOICE_BRASS:
			w1 = 0.60
			w2 = 0.26
			w3 = 0.10
			w4 = 0.04
		VOICE_HARP:
			w1 = 0.72
			w2 = 0.20
			w3 = 0.06
			w4 = 0.02
		VOICE_FLUTE:
			w1 = 0.80
			w2 = 0.16
			w3 = 0.04
		VOICE_SOFT_SAW:
			w1 = 0.56
			w2 = 0.26
			w3 = 0.12
			w4 = 0.06
		VOICE_BELL:
			w1 = 0.74
			w2 = 0.18
			w3 = 0.08
		VOICE_PAD:
			w1 = 0.80
			w2 = 0.20
		VOICE_LEAD:
			w1 = 0.67
			w2 = 0.225
			w3 = 0.079
			w4 = 0.026
		_:
			w1 = 1.0
	var step: float = TAU * freq * dt
	var ds: float = sin(step)
	var dc: float = cos(step)
	var s1: float = 0.0
	var c1: float = 1.0
	var use3: bool = w3 != 0.0
	var use4: bool = w4 != 0.0
	for j: int in range(count):
		var lt: float = float(j) * dt
		var wave: float = s1 * w1
		if w2 != 0.0:
			var s2: float = 2.0 * s1 * c1
			wave += s2 * w2
			if use3:
				var s3: float = s1 * (3.0 - 4.0 * s1 * s1)
				wave += s3 * w3
				if use4:
					var s4: float = 2.0 * s2 * (2.0 * c1 * c1 - 1.0)
					wave += s4 * w4
		var env: float = 1.0
		if attack_sec > 0.0 and lt < attack_sec:
			env = lt / attack_sec
		var remain: float = dur - lt
		if release_sec > 0.0 and remain < release_sec:
			env = minf(env, remain / release_sec)
		if decay_rate > 0.0:
			env *= exp(-lt * decay_rate)
		dst[idx] += wave * env * amp
		var ns1: float = s1 * dc + c1 * ds
		c1 = c1 * dc - s1 * ds
		s1 = ns1
		idx += 1
		if idx >= n:
			idx = 0


## Mixes a circularly-wrapped pitched drum (kick, timpani, tom).
func _add_kick(
	dst: PackedFloat32Array,
	start_sec: float,
	amp: float,
	pitch_start: float,
	pitch_end: float,
	decay: float,
	dur: float
) -> void:
	var n: int = dst.size()
	if n <= 0 or dur <= 0.0 or amp == 0.0:
		return
	var count: int = maxi(1, int(roundf(dur * float(MIX_RATE))))
	var idx: int = _wrap_start(start_sec, n)
	var dt: float = 1.0 / float(MIX_RATE)
	var phase: float = 0.0
	for j: int in range(count):
		var lt: float = float(j) * dt
		var f: float = pitch_end + (pitch_start - pitch_end) * exp(-lt * 30.0)
		phase += f * dt
		var env: float = minf(1.0, lt / 0.0015) * exp(-lt * decay)
		var remain: float = dur - lt
		if remain < 0.04:
			env *= maxf(0.0, remain / 0.04)
		dst[idx] += _osc_sine(phase) * env * amp
		idx += 1
		if idx >= n:
			idx = 0


## Mixes a circularly-wrapped filtered-noise burst (snare noise, shaker, wash).
func _add_noise_hit(
	dst: PackedFloat32Array,
	rng: RandomNumberGenerator,
	start_sec: float,
	dur: float,
	amp: float,
	cutoff_a: float,
	cutoff_b: float,
	decay: float,
	attack_sec: float = 0.001,
	release_sec: float = 0.02
) -> void:
	var n: int = dst.size()
	if n <= 0 or dur <= 0.0 or amp == 0.0:
		return
	var count: int = maxi(1, int(roundf(dur * float(MIX_RATE))))
	var idx: int = _wrap_start(start_sec, n)
	var inv_count: float = 1.0 / float(count)
	var dt: float = 1.0 / float(MIX_RATE)
	var lp_hi: float = 0.0
	var lp_lo: float = 0.0
	for j: int in range(count):
		var lt: float = float(j) * dt
		var norm: float = float(j) * inv_count
		var cut: float = lerpf(cutoff_a, cutoff_b, norm)
		var a_hi: float = _lp_alpha(cut)
		var a_lo: float = _lp_alpha(maxf(35.0, cut * 0.25))
		var raw: float = rng.randf_range(-1.0, 1.0)
		lp_hi = lerpf(lp_hi, raw, a_hi)
		lp_lo = lerpf(lp_lo, raw, a_lo)
		var hi_n: float = lp_hi * sqrt((2.0 - a_hi) / maxf(a_hi, 0.0005))
		var lo_n: float = lp_lo * sqrt((2.0 - a_lo) / maxf(a_lo, 0.0005))
		var band: float = (hi_n - lo_n) * 0.70
		var env: float = 1.0
		if attack_sec > 0.0 and lt < attack_sec:
			env = lt / attack_sec
		if decay > 0.0:
			env *= exp(-lt * decay)
		var remain: float = dur - lt
		if release_sec > 0.0 and remain < release_sec:
			env = minf(env, remain / release_sec)
		dst[idx] += band * env * amp
		idx += 1
		if idx >= n:
			idx = 0


func _add_snare(
	dst: PackedFloat32Array,
	rng: RandomNumberGenerator,
	start_sec: float,
	amp: float,
	body_freq: float,
	decay: float,
	dur: float
) -> void:
	_add_noise_hit(dst, rng, start_sec, dur, amp, 1800.0, 650.0, decay, 0.001, 0.02)
	_add_kick(dst, start_sec, amp * 0.72, body_freq * 1.35, body_freq * 0.82, decay * 0.85, dur * 0.85)


func _lp_alpha(cutoff_hz: float) -> float:
	var safe_hz: float = clampf(cutoff_hz, 15.0, float(MIX_RATE) * 0.45)
	var rc: float = 1.0 / (TAU * safe_hz)
	var dt: float = 1.0 / float(MIX_RATE)
	return clampf(dt / (rc + dt), 0.001, 0.999)


func _osc_sine(phase: float) -> float:
	return sin(phase * TAU)


func _finalize_track(samples: PackedFloat32Array, target_peak: float) -> AudioStreamWAV:
	var count: int = samples.size()
	# Remove any DC offset so repeated loops stay centered.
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
