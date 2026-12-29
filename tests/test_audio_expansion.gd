extends RefCounted
## Headless tests for the procedural audio expansion:
## - Legacy 21-clip SfxBank contract stays intact
## - Expansion clips synthesize valid, non-silent, deterministic 16-bit mono WAVs
## - Retrigger/cooldown/mute/volume calls are safe headlessly
## - AmbienceLayer biome loops, API, metadata and headless/dummy safety
## - MusicLayer procedural track loops, API, signal semantics and headless safety

const EXPECTED_MUSIC_TRACKS: PackedStringArray = [
	"title",
	"battle",
	"boss",
	"victory",
	"defeat",
]

const EXPECTED_EXPANSION_IDS: PackedStringArray = [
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

const EXPECTED_COMBAT_FEEL_IDS: PackedStringArray = [
	"swing_light",
	"swing_heavy",
	"thrust_lance",
	"bow_release",
	"guard_block",
	"armor_clang",
	"magic_charge",
	"unit_fall",
]

const COMBAT_FEEL_DURATION_RANGES: Dictionary = {
	"swing_light": Vector2(0.12, 0.18),
	"swing_heavy": Vector2(0.22, 0.32),
	"thrust_lance": Vector2(0.15, 0.22),
	"bow_release": Vector2(0.16, 0.24),
	"guard_block": Vector2(0.14, 0.20),
	"armor_clang": Vector2(0.25, 0.38),
	"magic_charge": Vector2(0.35, 0.55),
	"unit_fall": Vector2(0.30, 0.45),
}

const EXPECTED_BIOMES: PackedStringArray = [
	"plains",
	"ember",
	"frost",
	"desert",
	"highland",
	"citadel",
	"dusk",
]


func run_tests(t: TestContext) -> void:
	t.run_case("legacy_21_clip_contract_preserved", func() -> void:
		_test_legacy_21_clip_contract_preserved(t)
	)
	t.run_case("expansion_clips_valid_wav_and_non_silent", func() -> void:
		_test_expansion_clips_valid_wav_and_non_silent(t)
	)
	t.run_case("expansion_clips_deterministic_across_instances", func() -> void:
		_test_expansion_clips_deterministic_across_instances(t)
	)
	t.run_case("expansion_retrigger_cooldown_and_mute_headless_safe", func() -> void:
		_test_expansion_retrigger_cooldown_and_mute_headless_safe(t)
	)
	t.run_case("combat_feel_sfx_durations_and_headless_play", func() -> void:
		_test_combat_feel_sfx_durations_and_headless_play(t)
	)
	t.run_case("ambience_layer_all_biomes_and_headless_safe", func() -> void:
		_test_ambience_layer_all_biomes_and_headless_safe(t)
	)
	t.run_case("ambience_deterministic_and_loop_metadata", func() -> void:
		_test_ambience_deterministic_and_loop_metadata(t)
	)
	t.run_case("music_layer_tracks_valid_wav_and_loop_metadata", func() -> void:
		_test_music_layer_tracks_valid_wav_and_loop_metadata(t)
	)
	t.run_case("music_layer_deterministic_and_stream_reuse", func() -> void:
		_test_music_layer_deterministic_and_stream_reuse(t)
	)
	t.run_case("music_layer_invalid_track_and_signal_semantics", func() -> void:
		_test_music_layer_invalid_track_and_signal_semantics(t)
	)
	t.run_case("music_layer_start_stop_enabled_volume_headless_safe", func() -> void:
		_test_music_layer_start_stop_enabled_volume_headless_safe(t)
	)


func _test_legacy_21_clip_contract_preserved(t: TestContext) -> void:
	var sfx: SfxBank = SfxBank.new()
	t.assert_eq(SfxBank.SFX_IDS.size(), 21, "Legacy SFX_IDS must remain exactly 21 entries")
	t.assert_eq(sfx.list_sfx().size(), 21, "Legacy list_sfx() must remain exactly 21 entries")
	t.assert_eq(
		sfx.list_all_sfx().size(),
		SfxBank.SFX_IDS.size() + SfxBank.EXTRA_SFX_IDS.size(),
		"list_all_sfx() should expose legacy + expansion clips"
	)
	for sfx_id: String in SfxBank.EXTRA_SFX_IDS:
		t.assert_false(
			SfxBank.SFX_IDS.has(sfx_id),
			"Expansion clip '%s' must not alter the legacy SFX_IDS list" % sfx_id
		)
		t.assert_true(
			sfx.has_sfx(sfx_id),
			"Expansion clip '%s' should be synthesized into the bank" % sfx_id
		)
		t.assert_true(
			sfx.list_all_sfx().has(sfx_id),
			"list_all_sfx() should include expansion clip '%s'" % sfx_id
		)
	for expected_id: String in EXPECTED_EXPANSION_IDS:
		t.assert_true(
			SfxBank.EXTRA_SFX_IDS.has(expected_id),
			"EXTRA_SFX_IDS should declare '%s'" % expected_id
		)
	t.assert_eq(
		sfx.volume_db,
		-6.0,
		"SfxBank default volume_db should remain -6.0 dB"
	)
	t.assert_false(sfx.muted, "SfxBank should start unmuted")
	sfx.free()


func _test_expansion_clips_valid_wav_and_non_silent(t: TestContext) -> void:
	var sfx: SfxBank = SfxBank.new()
	var seen_signatures: Dictionary = {}
	for sfx_id: String in EXPECTED_EXPANSION_IDS:
		t.assert_true(sfx.has_sfx(sfx_id), "has_sfx('%s') should be true" % sfx_id)
		var stream: AudioStreamWAV = sfx.get_stream(sfx_id)
		t.assert_not_null(stream, "get_stream('%s') should return an AudioStreamWAV" % sfx_id)
		if stream == null:
			continue
		t.assert_eq(
			stream.format,
			AudioStreamWAV.FORMAT_16_BITS,
			"Clip '%s' must be 16-bit PCM" % sfx_id
		)
		t.assert_false(stream.stereo, "Clip '%s' must be mono" % sfx_id)
		t.assert_eq(
			stream.mix_rate,
			SfxBank.MIX_RATE,
			"Clip '%s' must use SfxBank.MIX_RATE" % sfx_id
		)
		t.assert_eq(
			stream.loop_mode,
			AudioStreamWAV.LOOP_DISABLED,
			"One-shot clip '%s' must not loop" % sfx_id
		)
		var data: PackedByteArray = stream.data
		t.assert_gt(float(data.size()), 0.0, "Clip '%s' must have PCM data" % sfx_id)
		t.assert_eq(data.size() % 2, 0, "Clip '%s' 16-bit PCM byte size must be even" % sfx_id)
		var duration: float = _wav_duration(stream)
		t.assert_gte(duration, 0.079, "Clip '%s' duration should be >= ~0.08s" % sfx_id)
		t.assert_lte(duration, 2.5, "Clip '%s' duration should be <= 2.5s" % sfx_id)
		var peak: int = _wav_peak(stream)
		t.assert_gt(float(peak), 800.0, "Clip '%s' must be audibly non-silent (peak > 800)" % sfx_id)
		t.assert_lt(float(peak), 32767.0, "Clip '%s' should not hard-clip at full scale" % sfx_id)
		var signature: String = "%d:%d:%d" % [data.size(), peak, data.decode_s16(0)]
		seen_signatures[signature] = true
	t.assert_gte(
		float(seen_signatures.size()),
		float(EXPECTED_EXPANSION_IDS.size()) - 1.0,
		"Expansion clips should be distinct from one another"
	)
	sfx.free()


func _test_expansion_clips_deterministic_across_instances(t: TestContext) -> void:
	var bank_a: SfxBank = SfxBank.new()
	var bank_b: SfxBank = SfxBank.new()
	for sfx_id: String in EXPECTED_EXPANSION_IDS:
		var stream_a: AudioStreamWAV = bank_a.get_stream(sfx_id)
		var stream_b: AudioStreamWAV = bank_b.get_stream(sfx_id)
		t.assert_not_null(stream_a, "Instance A stream '%s' should exist" % sfx_id)
		t.assert_not_null(stream_b, "Instance B stream '%s' should exist" % sfx_id)
		if stream_a == null or stream_b == null:
			continue
		t.assert_eq(
			stream_a.data.size(),
			stream_b.data.size(),
			"Clip '%s' PCM size should match across SfxBank instances" % sfx_id
		)
		t.assert_true(
			stream_a.data == stream_b.data,
			"Clip '%s' PCM data should be deterministic across instances" % sfx_id
		)
	# Legacy clips stay deterministic too.
	t.assert_true(
		bank_a.get_stream("crit").data == bank_b.get_stream("crit").data,
		"Legacy clip 'crit' should remain deterministic across instances"
	)
	bank_a.free()
	bank_b.free()


func _test_expansion_retrigger_cooldown_and_mute_headless_safe(t: TestContext) -> void:
	var sfx: SfxBank = SfxBank.new()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.add_child(sfx)
		if not sfx.is_node_ready():
			sfx._ready()

	for sfx_id: String in sfx.list_all_sfx():
		sfx.play(sfx_id)
	# Rapid retriggers under cooldown windows, jitter extremes and invalid IDs
	for _i: int in range(8):
		sfx.play("ui_hover")
		sfx.play("crit_impact")
		sfx.play("spell_cast")
		sfx.play("weather_thunder", 0.5)
		sfx.play("cutscene_impact", 0.0)
	sfx.play("unknown_audio_clip_id")
	sfx.play("")
	sfx.volume_db = -11.5
	sfx.muted = true
	t.assert_true(sfx.muted, "SfxBank.muted should toggle true")
	sfx.play("victory_stinger")
	sfx.stop_all()
	sfx.muted = false
	t.assert_false(sfx.muted, "SfxBank.muted should toggle back to false")
	sfx.play("defeat_stinger")
	sfx.stop_all()
	t.assert_true(true, "Headless play/cooldown/mute/volume calls completed without errors")

	if sfx.get_parent() != null:
		sfx.get_parent().remove_child(sfx)
	sfx.free()


func _test_combat_feel_sfx_durations_and_headless_play(t: TestContext) -> void:
	var sfx: SfxBank = SfxBank.new()
	t.assert_eq(SfxBank.SFX_IDS.size(), 21, "Legacy SFX_IDS must stay 21 after combat-feel additions")
	t.assert_eq(sfx.list_sfx().size(), 21, "Legacy list_sfx() must stay 21 after combat-feel additions")
	t.assert_eq(
		sfx.list_all_sfx().size(),
		21 + SfxBank.EXTRA_SFX_IDS.size(),
		"list_all_sfx() should include all combat-feel IDs"
	)
	for sfx_id: String in EXPECTED_COMBAT_FEEL_IDS:
		t.assert_true(
			SfxBank.EXTRA_SFX_IDS.has(sfx_id),
			"EXTRA_SFX_IDS should declare combat-feel clip '%s'" % sfx_id
		)
		t.assert_false(
			SfxBank.SFX_IDS.has(sfx_id),
			"Combat-feel clip '%s' must not be added to legacy SFX_IDS" % sfx_id
		)
		t.assert_true(
			sfx.list_all_sfx().has(sfx_id),
			"list_all_sfx() should include combat-feel clip '%s'" % sfx_id
		)
		t.assert_true(sfx.has_sfx(sfx_id), "has_sfx('%s') should be true" % sfx_id)
		var stream: AudioStreamWAV = sfx.get_stream(sfx_id)
		t.assert_not_null(stream, "get_stream('%s') should return an AudioStreamWAV" % sfx_id)
		if stream == null:
			continue
		t.assert_eq(stream.format, AudioStreamWAV.FORMAT_16_BITS, "Clip '%s' must be 16-bit PCM" % sfx_id)
		t.assert_false(stream.stereo, "Clip '%s' must be mono" % sfx_id)
		t.assert_eq(stream.mix_rate, SfxBank.MIX_RATE, "Clip '%s' must use SfxBank.MIX_RATE" % sfx_id)
		t.assert_eq(stream.loop_mode, AudioStreamWAV.LOOP_DISABLED, "Clip '%s' must be one-shot" % sfx_id)
		t.assert_gt(float(stream.data.size()), 0.0, "Clip '%s' must have PCM data" % sfx_id)
		var duration: float = _wav_duration(stream)
		var dur_range: Vector2 = COMBAT_FEEL_DURATION_RANGES.get(sfx_id, Vector2.ZERO) as Vector2
		t.assert_gt(dur_range.y, 0.0, "Missing duration range test entry for '%s'" % sfx_id)
		t.assert_gte(duration, dur_range.x, "Clip '%s' duration %.3fs should be >= %.2fs" % [sfx_id, duration, dur_range.x])
		t.assert_lte(duration, dur_range.y, "Clip '%s' duration %.3fs should be <= %.2fs" % [sfx_id, duration, dur_range.y])
		var peak: int = _wav_peak(stream)
		t.assert_gt(float(peak), 800.0, "Clip '%s' must be non-silent" % sfx_id)
		t.assert_lt(float(peak), 32767.0, "Clip '%s' must not hard-clip" % sfx_id)

	# Headless play/retrigger/mute safety for the new combat-feel IDs.
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.add_child(sfx)
		if not sfx.is_node_ready():
			sfx._ready()
	for _r: int in range(4):
		for sfx_id: String in EXPECTED_COMBAT_FEEL_IDS:
			sfx.play(sfx_id)
	sfx.play("swing_heavy", 0.3)
	sfx.muted = true
	sfx.play("armor_clang")
	sfx.stop_all()
	sfx.muted = false
	t.assert_true(true, "Headless playback of combat-feel clips completed without errors")

	if sfx.get_parent() != null:
		sfx.get_parent().remove_child(sfx)
	sfx.free()


func _test_ambience_layer_all_biomes_and_headless_safe(t: TestContext) -> void:
	var ambience: AmbienceLayer = AmbienceLayer.new()
	t.assert_not_null(ambience, "AmbienceLayer should instantiate cleanly")
	t.assert_eq(AmbienceLayer.BIOMES.size(), 7, "AmbienceLayer should define 7 biomes including dusk")
	for biome_id: String in EXPECTED_BIOMES:
		t.assert_true(ambience.has_biome(biome_id), "has_biome('%s') should be true" % biome_id)
		t.assert_true(AmbienceLayer.BIOMES.has(biome_id), "BIOMES should include '%s'" % biome_id)
	t.assert_eq(ambience.list_biomes().size(), 7, "list_biomes() should return 7 biomes")
	t.assert_true(ambience.has_biome("dusk"), "Dusk night/marsh biome should be available")
	t.assert_true(ambience.set_biome("dusk"), "set_biome('dusk') should succeed")
	var dusk_stream: AudioStreamWAV = ambience.get_ambience_stream("dusk")
	t.assert_not_null(dusk_stream, "Dusk biome should synthesize a looping ambience stream")
	if dusk_stream != null:
		t.assert_eq(dusk_stream.loop_mode, AudioStreamWAV.LOOP_FORWARD, "Dusk ambience must forward-loop")
		t.assert_gt(float(_wav_peak(dusk_stream)), 400.0, "Dusk ambience must be non-silent")
	t.assert_true(ambience.set_biome("plains"), "Reset biome to plains after dusk check")
	t.assert_false(ambience.has_biome("lava_world"), "Unknown biome should not be reported")
	t.assert_eq(ambience.get_current_biome(), "plains", "Default biome should be plains")
	t.assert_false(
		ambience.set_biome("lava_world"),
		"set_biome() should reject unknown biomes cleanly"
	)
	t.assert_eq(ambience.get_current_biome(), "plains", "Rejected biome should not change current biome")
	t.assert_eq(ambience.volume_db, AmbienceLayer.DEFAULT_AMBIENCE_DB, "Default volume_db should match constant")

	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.add_child(ambience)
		if not ambience.is_node_ready():
			ambience._ready()

	var changed: Array[String] = []
	ambience.biome_changed.connect(func(biome_id: String) -> void: changed.append(biome_id))

	for biome_id: String in EXPECTED_BIOMES:
		t.assert_true(ambience.set_biome(biome_id), "set_biome('%s') should succeed" % biome_id)
		t.assert_eq(ambience.get_current_biome(), biome_id, "Current biome should be '%s'" % biome_id)
		ambience.start()
		t.assert_true(ambience.is_started(), "start() should mark ambience started for '%s'" % biome_id)
		t.assert_false(
			ambience.is_playing(),
			"Ambience must not play on headless/dummy audio for '%s'" % biome_id
		)
		ambience.set_ambience_enabled(false)
		t.assert_false(ambience.is_ambience_enabled(), "set_ambience_enabled(false) should disable")
		ambience.set_ambience_enabled(true)
		t.assert_true(ambience.is_ambience_enabled(), "set_ambience_enabled(true) should re-enable")
		ambience.volume_db = -22.0
		t.assert_eq(ambience.volume_db, -22.0, "volume_db should be controllable")
		var stream: AudioStreamWAV = ambience.get_ambience_stream(biome_id)
		t.assert_not_null(stream, "Biome '%s' should synthesize a looping stream" % biome_id)
		if stream != null:
			t.assert_eq(
				stream.format,
				AudioStreamWAV.FORMAT_16_BITS,
				"Biome '%s' stream must be 16-bit PCM" % biome_id
			)
			t.assert_false(stream.stereo, "Biome '%s' stream must be mono" % biome_id)
			t.assert_eq(
				stream.mix_rate,
				AmbienceLayer.MIX_RATE,
				"Biome '%s' stream must use AmbienceLayer.MIX_RATE" % biome_id
			)
			t.assert_eq(
				stream.loop_mode,
				AudioStreamWAV.LOOP_FORWARD,
				"Biome '%s' stream must forward-loop" % biome_id
			)
			var duration: float = _wav_duration(stream)
			t.assert_gte(duration, 0.5, "Biome '%s' loop should have usable duration" % biome_id)
			t.assert_lte(duration, 4.0, "Biome '%s' loop should stay tiny in memory" % biome_id)
			t.assert_gt(
				float(_wav_peak(stream)),
				400.0,
				"Biome '%s' loop must be non-silent" % biome_id
			)
		t.assert_false(
			ambience.is_playing(),
			"Ambience must remain silent on headless/dummy audio for '%s'" % biome_id
		)

	# Disabling via property alias and stopping must stay safe.
	ambience.ambience_enabled = false
	t.assert_false(ambience.ambience_enabled, "ambience_enabled property should update")
	ambience.ambience_enabled = true
	ambience.stop()
	t.assert_false(ambience.is_started(), "stop() should clear started state")
	t.assert_false(ambience.is_playing(), "stop() should leave ambience not playing")
	t.assert_gte(float(changed.size()), 5.0, "Changing biomes should emit biome_changed")

	if ambience.get_parent() != null:
		ambience.get_parent().remove_child(ambience)
	ambience.free()


func _test_ambience_deterministic_and_loop_metadata(t: TestContext) -> void:
	var layer_a: AmbienceLayer = AmbienceLayer.new()
	var layer_b: AmbienceLayer = AmbienceLayer.new()
	for biome_id: String in EXPECTED_BIOMES:
		var stream_a: AudioStreamWAV = layer_a.get_ambience_stream(biome_id)
		var stream_b: AudioStreamWAV = layer_b.get_ambience_stream(biome_id)
		t.assert_not_null(stream_a, "Layer A stream for '%s' should exist" % biome_id)
		t.assert_not_null(stream_b, "Layer B stream for '%s' should exist" % biome_id)
		if stream_a == null or stream_b == null:
			continue
		t.assert_true(
			stream_a.data == stream_b.data,
			"Ambience loop '%s' should be deterministic across instances" % biome_id
		)
		var sample_count: int = stream_a.data.size() / 2
		t.assert_eq(
			stream_a.loop_begin,
			0,
			"Ambience loop '%s' should begin at sample 0" % biome_id
		)
		t.assert_eq(
			stream_a.loop_end,
			sample_count,
			"Ambience loop '%s' loop_end should cover the full buffer" % biome_id
		)
		t.assert_eq(
			sample_count,
			int(roundf(AmbienceLayer.LOOP_DURATION_SEC * float(AmbienceLayer.MIX_RATE))),
			"Ambience loop '%s' sample count should match loop duration" % biome_id
		)
		# Seamless enough: wrap boundary sample delta stays modest vs clip peak.
		var peak: float = float(_wav_peak(stream_a))
		var first_sample: float = float(stream_a.data.decode_s16(0))
		var last_sample: float = float(stream_a.data.decode_s16((sample_count - 1) * 2))
		t.assert_lt(
			absf(last_sample - first_sample),
			peak * 0.35,
			"Ambience loop '%s' should not have a harsh boundary click" % biome_id
		)
	t.assert_null(layer_a.get_ambience_stream("unknown_biome"), "Unknown biome stream should be null")
	layer_a.free()
	layer_b.free()


func _test_music_layer_tracks_valid_wav_and_loop_metadata(t: TestContext) -> void:
	var music: MusicLayer = MusicLayer.new()
	t.assert_not_null(music, "MusicLayer should instantiate cleanly")
	t.assert_eq(music.list_tracks().size(), 5, "list_tracks() should return 5 tracks")
	t.assert_eq(MusicLayer.TRACK_IDS.size(), 5, "MusicLayer.TRACK_IDS should define 5 tracks")
	var tracks_copy: PackedStringArray = music.list_tracks()
	tracks_copy.append("mutated")
	t.assert_eq(music.list_tracks().size(), 5, "list_tracks() should return a defensive copy")
	for track_id: String in EXPECTED_MUSIC_TRACKS:
		t.assert_true(MusicLayer.TRACK_IDS.has(track_id), "TRACK_IDS should contain '%s'" % track_id)
		t.assert_true(music.list_tracks().has(track_id), "list_tracks() should include '%s'" % track_id)
		var stream: AudioStreamWAV = music.get_track_stream(track_id)
		t.assert_not_null(stream, "get_track_stream('%s') should return an AudioStreamWAV" % track_id)
		if stream == null:
			continue
		t.assert_eq(
			stream.format,
			AudioStreamWAV.FORMAT_16_BITS,
			"Music track '%s' must be 16-bit PCM" % track_id
		)
		t.assert_false(stream.stereo, "Music track '%s' must be mono" % track_id)
		t.assert_eq(
			stream.mix_rate,
			MusicLayer.MIX_RATE,
			"Music track '%s' must use MusicLayer.MIX_RATE" % track_id
		)
		t.assert_eq(
			stream.loop_mode,
			AudioStreamWAV.LOOP_FORWARD,
			"Music track '%s' must forward-loop" % track_id
		)
		var data: PackedByteArray = stream.data
		t.assert_gt(float(data.size()), 0.0, "Music track '%s' must have PCM data" % track_id)
		t.assert_eq(data.size() % 2, 0, "Music track '%s' 16-bit byte size must be even" % track_id)
		var sample_count: int = data.size() / 2
		t.assert_eq(stream.loop_begin, 0, "Music track '%s' loop_begin should be 0" % track_id)
		t.assert_eq(
			stream.loop_end,
			sample_count,
			"Music track '%s' loop_end should cover the full buffer" % track_id
		)
		var duration: float = _wav_duration(stream)
		if track_id == "victory" or track_id == "defeat":
			t.assert_gte(duration, 2.0, "Music track '%s' duration should be >= 2.0s" % track_id)
			t.assert_lte(duration, 4.0, "Music track '%s' duration should be <= 4.0s" % track_id)
		else:
			t.assert_gte(duration, 6.0, "Music track '%s' duration should be >= 6.0s" % track_id)
			t.assert_lte(duration, 10.0, "Music track '%s' duration should be <= 10.0s" % track_id)
		var peak: int = _wav_peak(stream)
		t.assert_gt(float(peak), 800.0, "Music track '%s' must be non-silent (peak > 800)" % track_id)
		t.assert_lt(float(peak), 32767.0, "Music track '%s' must not hard-clip at full scale" % track_id)
		var mean_abs: float = _wav_mean_abs(stream)
		t.assert_gt(mean_abs, 300.0, "Music track '%s' should have sustained musical energy" % track_id)
		var first_sample: float = float(data.decode_s16(0))
		var last_sample: float = float(data.decode_s16((sample_count - 1) * 2))
		t.assert_lt(
			absf(last_sample - first_sample),
			float(peak) * 0.35,
			"Music track '%s' loop boundary should not have a harsh click" % track_id
		)
	music.free()


func _test_music_layer_deterministic_and_stream_reuse(t: TestContext) -> void:
	var music_a: MusicLayer = MusicLayer.new()
	var music_b: MusicLayer = MusicLayer.new()
	for track_id: String in EXPECTED_MUSIC_TRACKS:
		var stream_a: AudioStreamWAV = music_a.get_track_stream(track_id)
		var stream_b: AudioStreamWAV = music_b.get_track_stream(track_id)
		t.assert_not_null(stream_a, "Instance A track '%s' should exist" % track_id)
		t.assert_not_null(stream_b, "Instance B track '%s' should exist" % track_id)
		if stream_a == null or stream_b == null:
			continue
		t.assert_eq(
			stream_a.data.size(),
			stream_b.data.size(),
			"Music track '%s' PCM size should match across instances" % track_id
		)
		t.assert_true(
			stream_a.data == stream_b.data,
			"Music track '%s' PCM data should be deterministic across instances" % track_id
		)
		# Cached stream lookup should return the exact same resource instance.
		var cached: AudioStreamWAV = music_a.get_track_stream(track_id)
		t.assert_true(cached == stream_a, "get_track_stream('%s') should reuse cached stream" % track_id)
	t.assert_null(
		music_a.get_track_stream("unknown_track"),
		"Unknown track stream lookup should return null"
	)
	# Default argument resolves to the current track stream.
	var current_stream: AudioStreamWAV = music_a.get_track_stream()
	t.assert_true(
		current_stream == music_a.get_track_stream(music_a.get_current_track()),
		"get_track_stream() with no arg should match current track"
	)
	# Distinct tracks should not be identical PCM.
	t.assert_false(
		music_a.get_track_stream("title").data == music_a.get_track_stream("battle").data,
		"Title and battle tracks should have distinct composition data"
	)
	music_a.free()
	music_b.free()


func _test_music_layer_invalid_track_and_signal_semantics(t: TestContext) -> void:
	var music: MusicLayer = MusicLayer.new()
	t.assert_eq(music.get_current_track(), "title", "Default current track should be title")
	t.assert_false(
		music.set_track("unknown_track"),
		"set_track() should reject unknown track IDs"
	)
	t.assert_eq(music.get_current_track(), "title", "Rejected track should not change current track")
	t.assert_false(music.set_track("", true), "Empty track id should be rejected")
	t.assert_eq(music.get_current_track(), "title", "Empty restart request should not change track")

	var events: Array[String] = []
	music.track_changed.connect(func(track_id: String) -> void: events.append(track_id))

	# Same track without restart: succeeds but emits nothing.
	t.assert_true(music.set_track("title"), "set_track(current) should succeed")
	t.assert_eq(events.size(), 0, "set_track(same, restart=false) must not emit track_changed")
	t.assert_true(music.set_track("title", false), "Explicit restart=false should succeed")
	t.assert_eq(events.size(), 0, "set_track(same, false) still must not emit")

	# Changing track emits once.
	t.assert_true(music.set_track("battle"), "set_track('battle') should succeed")
	t.assert_eq(music.get_current_track(), "battle", "Current track should become battle")
	t.assert_eq(events.size(), 1, "Changing track should emit track_changed once")
	if events.size() == 1:
		t.assert_eq(events[0], "battle", "track_changed payload should be 'battle'")

	# Re-selecting same track without restart: no emit.
	t.assert_true(music.set_track("battle"), "set_track(same) should succeed again")
	t.assert_eq(events.size(), 1, "Repeating same track without restart must not emit")

	# Restarting same track emits again.
	t.assert_true(music.set_track("battle", true), "set_track(same, restart=true) should succeed")
	t.assert_eq(events.size(), 2, "Restart should emit track_changed again")
	if events.size() == 2:
		t.assert_eq(events[1], "battle", "Restart signal payload should be 'battle'")

	# Invalid track never emits and keeps current track.
	t.assert_false(music.set_track("not_a_track", true), "Invalid track restart should be rejected")
	t.assert_eq(music.get_current_track(), "battle", "Invalid track should keep current track")
	t.assert_eq(events.size(), 2, "Rejected set_track must not emit track_changed")

	# Changing to another track emits new ID.
	t.assert_true(music.set_track("boss"), "set_track('boss') should succeed")
	t.assert_eq(events.size(), 3, "Changing to boss should emit track_changed")
	if events.size() == 3:
		t.assert_eq(events[2], "boss", "Signal payload should be 'boss'")
	music.free()


func _test_music_layer_start_stop_enabled_volume_headless_safe(t: TestContext) -> void:
	var music: MusicLayer = MusicLayer.new()
	t.assert_eq(
		music.volume_db,
		MusicLayer.DEFAULT_MUSIC_DB,
		"MusicLayer default volume_db should match constant"
	)
	t.assert_true(music.music_enabled, "MusicLayer should start enabled")
	t.assert_true(music.is_music_enabled(), "is_music_enabled() should reflect default true")
	t.assert_false(music.is_started(), "MusicLayer should not be started initially")
	t.assert_false(music.is_playing(), "MusicLayer should not be playing initially")

	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.add_child(music)
		if not music.is_node_ready():
			music._ready()

	# Exercise start/stop/enable/volume/restart across all tracks headlessly.
	for track_id: String in EXPECTED_MUSIC_TRACKS:
		t.assert_true(music.set_track(track_id, true), "set_track('%s', true) should succeed" % track_id)
		t.assert_eq(music.get_current_track(), track_id, "Current track should be '%s'" % track_id)
		music.start()
		t.assert_true(music.is_started(), "start() should mark music started for '%s'" % track_id)
		t.assert_false(
			music.is_playing(),
			"Music must not play on headless/dummy audio for '%s'" % track_id
		)
		music.start()
		t.assert_true(music.is_started(), "Repeated start() should be idempotent")
		music.set_music_enabled(false)
		t.assert_false(music.is_music_enabled(), "set_music_enabled(false) should disable music")
		t.assert_false(music.music_enabled, "music_enabled property should mirror disabled state")
		music.set_music_enabled(true)
		t.assert_true(music.is_music_enabled(), "set_music_enabled(true) should re-enable music")
		music.music_enabled = false
		t.assert_false(music.music_enabled, "music_enabled property setter should disable")
		music.music_enabled = true
		t.assert_true(music.music_enabled, "music_enabled property setter should enable")
		music.volume_db = -24.0
		t.assert_eq(music.volume_db, -24.0, "volume_db should be controllable for '%s'" % track_id)
		var stream: AudioStreamWAV = music.get_track_stream(track_id)
		t.assert_not_null(stream, "Track '%s' should synthesize a stream" % track_id)
		t.assert_false(
			music.is_playing(),
			"Music must remain silent on headless/dummy audio for '%s'" % track_id
		)

	# Restart while playing state is inactive stays safe; stop is idempotent.
	t.assert_true(music.set_track("title", true), "Restart on title while started should succeed")
	music.stop()
	t.assert_false(music.is_started(), "stop() should clear started state")
	t.assert_false(music.is_playing(), "stop() should leave music not playing")
	music.stop()
	t.assert_false(music.is_started(), "Repeated stop() should be idempotent")
	music.start()
	t.assert_true(music.is_started(), "start() after stop() should restart logical playback")
	t.assert_false(music.is_playing(), "Still headless-safe after restart")

	if music.get_parent() != null:
		music.get_parent().remove_child(music)
	music.free()


func _wav_mean_abs(stream: AudioStreamWAV) -> float:
	if stream == null:
		return 0.0
	var data: PackedByteArray = stream.data
	var sample_count: int = data.size() / 2
	if sample_count <= 0:
		return 0.0
	var total: float = 0.0
	for i: int in range(sample_count):
		total += float(absi(data.decode_s16(i * 2)))
	return total / float(sample_count)


func _wav_duration(stream: AudioStreamWAV) -> float:
	if stream == null or stream.mix_rate <= 0:
		return 0.0
	var sample_count: int = stream.data.size() / 2
	return float(sample_count) / float(stream.mix_rate)


func _wav_peak(stream: AudioStreamWAV) -> int:
	if stream == null:
		return 0
	var data: PackedByteArray = stream.data
	var sample_count: int = data.size() / 2
	var peak: int = 0
	for i: int in range(sample_count):
		var v: int = absi(data.decode_s16(i * 2))
		if v > peak:
			peak = v
	return peak
