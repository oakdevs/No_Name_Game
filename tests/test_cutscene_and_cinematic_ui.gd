extends RefCounted
## Headless tests for StoryCutsceneScreen, cinematic CombatAnimationScreen upgrades,
## BattleHud objective/reinforcements surfaces, and TitleScreen hero backdrop fallback.


func run_tests(t: TestContext) -> void:
	t.run_case("story_cutscene_plays_all_beat_kinds_and_finishes_once", func() -> void:
		_test_cutscene_flow(t)
	)
	t.run_case("story_cutscene_typewriter_process_and_confirm", func() -> void:
		_test_cutscene_typewriter(t)
	)
	t.run_case("story_cutscene_skip_semantic_mouse_and_empty", func() -> void:
		_test_cutscene_skip_and_input(t)
	)
	t.run_case("story_cutscene_text_does_not_move_while_typing_and_survives_skin_change", func() -> void:
		_test_cutscene_steady_text_and_skin(t)
	)
	t.run_case("story_cutscene_name_band_shows_the_side_of_the_speaker", func() -> void:
		_test_cutscene_speaker_side(t)
	)
	t.run_case("battle_hud_objective_summaries_and_reinforcements", func() -> void:
		_test_hud_objective_and_reinforcements(t)
	)
	t.run_case("battle_hud_panels_block_board_clicks_and_hints_fit_1280", func() -> void:
		_test_hud_mouse_blocking_and_layout(t)
	)
	t.run_case("battle_hud_result_rank_detail_and_fog_minimap", func() -> void:
		_test_hud_result_rank_and_fog_minimap(t)
	)
	t.run_case("battle_hud_reinforcement_telegraph_replay_banner_and_torch_status", func() -> void:
		_test_hud_wave_telegraph_replay_banner_and_torch(t)
	)
	t.run_case("unit_inspect_sight_badge_and_torch_status", func() -> void:
		_test_unit_inspect_sight_and_torch(t)
	)
	t.run_case("pause_menu_settings_difficulty_cutscene_music_speed_and_layout", func() -> void:
		_test_pause_settings_expansion(t)
	)
	t.run_case("unit_inspect_support_bonds_display_hide_and_clear_on_configure", func() -> void:
		_test_unit_inspect_support_bonds(t)
	)
	t.run_case("pause_menu_skip_seen_cutscenes_toggle_signal_and_layout", func() -> void:
		_test_pause_skip_seen_toggle(t)
	)
	t.run_case("combat_animation_cinematic_skip_and_cleanup", func() -> void:
		_test_combat_cinematic(t)
	)
	t.run_case("title_screen_with_and_without_hero_backdrop", func() -> void:
		_test_title_backdrop(t)
	)
	t.run_case("title_screen_mission_briefing_objectives_telegraphing_and_selection", func() -> void:
		_test_title_mission_briefing(t)
	)
	t.run_case("title_screen_mission_briefing_progress_fog_and_null_fallback", func() -> void:
		_test_title_briefing_progress_and_fog(t)
	)


# ---------------------------------------------------------------------------
# Test Helpers
# ---------------------------------------------------------------------------

func _mount_control(ctrl: Control, t: TestContext) -> Window:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
	if tree == null or tree.root == null:
		return null
	tree.root.add_child(ctrl)
	if not ctrl.is_node_ready() and ctrl.has_method("_ready"):
		ctrl.call("_ready")
	return tree.root


func _unmount_control(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	var parent: Node = ctrl.get_parent()
	if parent != null:
		parent.remove_child(ctrl)
	ctrl.free()


func _collect_label_texts(node: Node, out: Array[String]) -> void:
	if node == null:
		return
	if node is Label:
		out.append((node as Label).text)
	for child: Node in node.get_children():
		_collect_label_texts(child, out)


# ---------------------------------------------------------------------------
# StoryCutsceneScreen
# ---------------------------------------------------------------------------

func _test_cutscene_flow(t: TestContext) -> void:
	var screen: StoryCutsceneScreen = StoryCutsceneScreen.new()
	_mount_control(screen, t)
	var finishes: Array[bool] = []
	screen.finished.connect(func(skipped: bool) -> void:
		finishes.append(skipped)
	)

	var beats: Array[Dictionary] = [
		{
			"kind": "dialogue",
			"speaker": "Rowan",
			"portrait_id": "portrait_rowan",
			"side": "left",
			"text": "Hold the crossing!",
			"background": "border_crossing",
		},
		{
			"kind": "narration",
			"speaker": "",
			"portrait_id": "",
			"text": "The valley fell silent.",
			"background": "missing_backdrop_key_for_fallback",
		},
		{
			"kind": "title_card",
			"title": "Chapter One",
			"subtitle": "Border Crossing",
			"background": "border_crossing",
		},
	]
	var opts: Dictionary = {
		"map_name": "Border Crossing",
		"map_id": "demo_skirmish",
		"backdrop_id": "border_crossing",
		"accent_color": Color("#e5c158"),
		"title": "Prologue",
	}
	screen.configure(beats, opts)

	t.assert_eq(screen.get_beat_count(), 3, "Cutscene should hold all 3 configured beats")
	t.assert_eq(screen.get_current_beat_index(), 0, "Cutscene should start on beat 0")
	t.assert_false(screen.was_skipped(), "Freshly configured cutscene must not report skipped")
	t.assert_true(screen.blocks_board_input, "StoryCutsceneScreen must block underlying board input")
	t.assert_eq(screen._location_label.text, "Prologue", "Location chrome should prefer opts.title")
	t.assert_true(screen._backdrop_fallback != null, "Procedural backdrop fallback should exist")

	screen.play()
	t.assert_true(screen.is_playing(), "play() should mark cutscene playing")
	t.assert_true(screen._dialogue_root.visible, "Dialogue beat should show dialogue root")
	t.assert_false(screen._narration_root.visible, "Dialogue beat must hide narration root")
	t.assert_false(screen._title_card_root.visible, "Dialogue beat must hide title card root")
	t.assert_eq(screen._speaker_label.text, "Rowan", "Dialogue speaker nameplate should display speaker")
	t.assert_eq(screen._beat_counter_label.text, "1 / 3", "Dialogue bar beat counter should show current beat and total")
	t.assert_true(screen._beat_counter_label.visible, "Beat counter should be visible in dialogue bar")
	var dialogue_row_width: float = screen._dialogue_row.offset_right - screen._dialogue_row.offset_left
	t.assert_lte(
		dialogue_row_width,
		StoryCutsceneScreen.DIALOGUE_ROW_MAX_WIDTH + 0.01,
		"Dialogue row width should be clamped to max width for ultrawide viewports"
	)
	t.assert_true(
		absf(screen._dialogue_row.offset_left + screen._dialogue_row.offset_right) < 0.01,
		"Clamped dialogue row should remain horizontally centered"
	)
	t.assert_lt(screen._dialogue_root.modulate.a, 0.5, "Dialogue beat should begin a fade-in from transparent")
	t.assert_true(screen._hint_label.visible, "Control hint should be visible while playing")
	t.assert_true(screen._hint_label.text.contains("Enter/Space"), "Hint should mention Enter/Space advance")
	t.assert_true(screen._hint_label.text.contains("Esc skip"), "Hint should mention Esc skip")
	t.assert_false(screen.is_text_fully_revealed(), "Dialogue text should begin unrevealed")

	# First confirm completes the typewriter reveal without leaving the beat.
	screen.advance()
	t.assert_true(screen.is_text_fully_revealed(), "Advance while revealing should complete text instantly")
	t.assert_eq(screen.get_current_beat_index(), 0, "Completing reveal must stay on the current beat")
	var shown_chars: int = screen._text_label.visible_characters
	t.assert_true(
		shown_chars < 0 or shown_chars >= String(beats[0]["text"]).length(),
		"Completed typewriter should reveal the full body text"
	)

	# Next advance moves to narration.
	screen.advance()
	t.assert_eq(screen.get_current_beat_index(), 1, "Second advance should move to narration beat")
	t.assert_true(screen._narration_root.visible, "Narration beat should show narration root")
	t.assert_false(screen._dialogue_root.visible, "Narration beat must hide dialogue root")
	t.assert_false(screen._title_card_root.visible, "Narration beat must hide title card root")
	t.assert_eq(screen._beat_counter_label.text, "2 / 3", "Dialogue beat counter should update on narration beat")
	t.assert_eq(screen._narration_beat_counter_label.text, "2 / 3", "Narration bar should show beat counter")
	t.assert_false(screen.is_text_fully_revealed(), "Narration text should also typewrite")
	screen.advance()
	t.assert_true(screen.is_text_fully_revealed(), "Confirm should complete narration text instantly")
	screen.advance()

	# Title card beat.
	t.assert_eq(screen.get_current_beat_index(), 2, "Advance should move to title card beat")
	t.assert_true(screen._title_card_root.visible, "Title card beat should show title card root")
	t.assert_false(screen._dialogue_root.visible, "Title card beat must hide dialogue root")
	t.assert_false(screen._narration_root.visible, "Title card beat must hide narration root")
	t.assert_eq(screen._title_heading_label.text, "Chapter One", "Title card heading should use beat.title")
	t.assert_eq(screen._title_subtitle_label.text, "Border Crossing", "Title card subtitle should use beat.subtitle")
	t.assert_eq(screen._beat_counter_label.text, "3 / 3", "Beat counter should track final beat")
	t.assert_eq(screen._text_label.text, "Hold the crossing!", "Dialogue label should remain bound to dialogue beat text")
	t.assert_eq(screen._narration_label.text, "The valley fell silent.", "Narration label should carry narration text")

	screen.advance()
	t.assert_false(screen.is_playing(), "Advancing past the final beat should stop playback")
	t.assert_false(screen.was_skipped(), "Natural completion must not be marked skipped")
	t.assert_eq(finishes.size(), 1, "finished should emit exactly once on natural completion")
	if not finishes.is_empty():
		t.assert_eq(finishes[0], false, "Natural completion should emit finished(false)")
	t.assert_eq(screen.get_current_beat_index(), 2, "Final beat index should remain valid after finish")

	# Guard against double finish from extra advance / request_skip.
	screen.advance()
	screen.request_skip()
	t.assert_eq(finishes.size(), 1, "finished must not re-emit after completion")
	t.assert_false(screen.was_skipped(), "request_skip after natural finish must not flip was_skipped")

	_unmount_control(screen)


func _test_cutscene_typewriter(t: TestContext) -> void:
	var screen: StoryCutsceneScreen = StoryCutsceneScreen.new()
	_mount_control(screen, t)
	var beats: Array[Dictionary] = [
		{
			"kind": "dialogue",
			"speaker": "Lyra",
			"portrait_id": "portrait_definitely_missing_asset",
			"side": "right",
			"text": "Their archers own the high ground, Rowan. Give me a clear shot from the grove.",
			"background": "missing_backdrop_key_for_fallback",
		},
	]
	screen.configure(beats, {})
	screen.play()
	t.assert_lt(screen._dialogue_root.modulate.a, 0.1, "Beat fade starts transparent after play()")

	t.assert_true(screen._portrait_fallback.visible, "Missing portrait should fall back to monogram panel")
	t.assert_false(screen._portrait_texture.visible, "Missing portrait texture should stay hidden")
	t.assert_eq(screen._portrait_monogram_label.text, "L", "Monogram initial should derive from speaker")
	t.assert_gt(
		float(screen._portrait_frame.get_index()),
		float(screen._dialogue_panel.get_index()),
		"Right-side portrait should be laid out after dialogue panel"
	)
	t.assert_true(screen._backdrop_fallback.visible, "Missing backdrop should fall back to procedural backdrop")
	t.assert_false(screen._backdrop_texture.visible, "Missing backdrop texture should stay hidden")

	var text_len: int = String(beats[0]["text"]).length()
	t.assert_eq(screen._text_label.visible_characters, 0, "Typewriter should start at 0 visible chars")
	screen._process(0.25)
	t.assert_gt(screen._dialogue_root.modulate.a, 0.5, "Beat fade should become visible over time")
	var shown_early: int = screen._text_label.visible_characters
	t.assert_gt(float(shown_early), 0.0, "Typewriter should reveal characters over time")
	t.assert_lt(float(shown_early), float(text_len), "Typewriter should still be revealing mid-text")
	t.assert_false(screen.is_text_fully_revealed(), "Reveal should not be complete mid-text")
	t.assert_false(screen._next_indicator.visible, "Next indicator must hide while typing")

	screen._process(10.0)
	t.assert_true(screen.is_text_fully_revealed(), "Typewriter should complete when enough time elapses")
	var full_chars: int = screen._text_label.visible_characters
	t.assert_true(
		full_chars < 0 or full_chars >= text_len,
		"Completed typewriter should show whole text"
	)
	t.assert_true(screen._next_indicator.visible, "Next indicator should show after reveal completes")

	t.assert_false(screen.handle_semantic_action("move_up"), "Unrelated semantic action should be ignored")
	t.assert_true(screen.handle_semantic_action("confirm"), "confirm semantic action should be consumed")
	t.assert_false(screen.is_playing(), "Confirm on final completed beat should finish the cutscene")
	t.assert_false(screen.was_skipped(), "Confirm completion should be non-skipped")

	_unmount_control(screen)


func _test_cutscene_skip_and_input(t: TestContext) -> void:
	# 1. Semantic cancel -> instant skip
	var screen: StoryCutsceneScreen = StoryCutsceneScreen.new()
	_mount_control(screen, t)
	var finishes: Array[bool] = []
	screen.finished.connect(func(skipped: bool) -> void:
		finishes.append(skipped)
	)
	var beats: Array[Dictionary] = [
		{ "kind": "dialogue", "speaker": "A", "text": "One" },
		{ "kind": "dialogue", "speaker": "B", "text": "Two" },
	]
	screen.configure(beats, {})
	screen.play()
	t.assert_true(screen.is_skip_grace_active(), "play() should arm the short skip grace timer")
	t.assert_eq(
		screen.get_skip_grace_remaining(),
		StoryCutsceneScreen.SKIP_GRACE_SECONDS,
		"Skip grace timer should start at SKIP_GRACE_SECONDS"
	)
	t.assert_false(screen.handle_semantic_action("danger_zone"), "Unrelated action should not be handled")
	t.assert_true(screen.handle_semantic_action("confirm"), "confirm should be handled")
	screen.advance()
	if screen.get_current_beat_index() < 1:
		screen.advance()
	t.assert_eq(screen.get_current_beat_index(), 1, "Advancing should reach second dialogue beat")
	t.assert_true(screen.handle_semantic_action("cancel"), "cancel should be handled")
	t.assert_true(screen.was_skipped(), "cancel should mark cutscene skipped")
	t.assert_eq(finishes.size(), 1, "Skip should emit finished exactly once")
	if not finishes.is_empty():
		t.assert_eq(finishes[0], true, "Skip should emit finished(true)")
	screen.request_skip()
	screen.advance()
	t.assert_eq(finishes.size(), 1, "Repeated skip/advance after finish must not re-emit")
	_unmount_control(screen)

	# 2. Mouse left click advances/completes; right click skips
	var screen2: StoryCutsceneScreen = StoryCutsceneScreen.new()
	_mount_control(screen2, t)
	var finishes2: Array[bool] = []
	screen2.finished.connect(func(skipped: bool) -> void:
		finishes2.append(skipped)
	)
	var beats2: Array[Dictionary] = [
		{ "kind": "dialogue", "speaker": "N", "text": "Click me" },
		{ "kind": "narration", "text": "Second beat" },
	]
	screen2.configure(beats2, {})
	screen2.play()
	var left_click: InputEventMouseButton = InputEventMouseButton.new()
	left_click.button_index = MOUSE_BUTTON_LEFT
	left_click.pressed = true
	screen2._gui_input(left_click)
	t.assert_true(screen2.is_text_fully_revealed(), "Left click should complete the typewriter reveal")
	t.assert_eq(screen2.get_current_beat_index(), 0, "Left click completing reveal should stay on beat")
	screen2._gui_input(left_click)
	t.assert_eq(screen2.get_current_beat_index(), 1, "Left click after reveal should advance beat")
	var right_click: InputEventMouseButton = InputEventMouseButton.new()
	right_click.button_index = MOUSE_BUTTON_RIGHT
	right_click.pressed = true
	screen2._gui_input(right_click)
	t.assert_true(screen2.was_skipped(), "Right click should request skip")
	t.assert_eq(finishes2.size(), 1, "Right-click skip should emit finished once")
	if not finishes2.is_empty():
		t.assert_eq(finishes2[0], true, "Right-click skip should emit finished(true)")
	_unmount_control(screen2)

	# 3. Empty beat list finishes immediately as non-skipped
	var screen3: StoryCutsceneScreen = StoryCutsceneScreen.new()
	_mount_control(screen3, t)
	var finishes3: Array[bool] = []
	screen3.finished.connect(func(skipped: bool) -> void:
		finishes3.append(skipped)
	)
	var empty_beats: Array[Dictionary] = []
	screen3.configure(empty_beats, {})
	t.assert_eq(screen3.get_beat_count(), 0, "Empty configure should report 0 beats")
	screen3.play()
	t.assert_false(screen3.is_playing(), "Empty cutscene should not remain playing")
	t.assert_eq(finishes3.size(), 1, "Empty cutscene should emit finished once")
	if not finishes3.is_empty():
		t.assert_eq(finishes3[0], false, "Empty cutscene should finish non-skipped")
	_unmount_control(screen3)

	# 4. Held cancel input during the opening grace window must not skip; skip() still works immediately.
	var screen4: StoryCutsceneScreen = StoryCutsceneScreen.new()
	_mount_control(screen4, t)
	screen4.configure(beats, {})
	screen4.play()
	var grace_before: float = screen4.get_skip_grace_remaining()
	screen4._process(0.05)
	t.assert_lt(screen4.get_skip_grace_remaining(), grace_before, "Skip grace timer should count down in _process")
	if InputMap.has_action("ui_cancel"):
		Input.action_press("ui_cancel")
		t.assert_true(screen4.handle_semantic_action("cancel"), "Held cancel action should still be consumed")
		t.assert_false(screen4.was_skipped(), "Held cancel during skip grace must not skip the cutscene")
		t.assert_true(screen4.is_playing(), "Cutscene should remain playing while held cancel is blocked by grace")
		Input.action_release("ui_cancel")
	screen4.skip()
	t.assert_true(screen4.was_skipped(), "Explicit skip() should skip immediately")
	t.assert_false(screen4.is_playing(), "Explicit skip() should stop playback")
	_unmount_control(screen4)


func _test_cutscene_steady_text_and_skin(t: TestContext) -> void:
	var registry: DataRegistry = DataRegistry.new()
	registry.load_all()
	var skin_before: String = TacticalUiTheme.skin_id()
	var screen: StoryCutsceneScreen = StoryCutsceneScreen.new()
	_mount_control(screen, t)
	var finishes: Array[bool] = []
	screen.finished.connect(func(skipped: bool) -> void:
		finishes.append(skipped)
	)
	var beats: Array[Dictionary] = [
		{ "kind": "title_card", "title": "Chapter One" },
		{
			"kind": "dialogue",
			"speaker": "Maren",
			"side": "right",
			"text": "Give me a clear shot from the bridge and the palisade goes up. After that, Thorne's knight guards the gate; crack the walls around him or slip past onto the fort.",
		},
	]
	screen.configure(beats, { "title": "Prologue" })
	screen.play()
	screen.advance()
	t.assert_eq(
		screen._text_label.visible_characters_behavior,
		TextServer.VC_CHARS_AFTER_SHAPING,
		"Lines must be laid out in full before typing, so words do not jump to the next line"
	)
	screen._process(1.0)
	var typed: int = screen._text_label.visible_characters
	t.assert_gt(float(typed), 0.0, "Text should be typing before the skin changes")

	for skin_id: String in ["manuscript", "pixel_kingdom"]:
		var skin: Dictionary = registry.get_ui_skin(skin_id)
		t.assert_false(skin.is_empty(), "Skin should exist: " + skin_id)
		var child_count: int = screen.get_child_count()
		TacticalUiTheme.apply_skin(skin)
		t.assert_eq(screen.get_child_count(), child_count, "A rebuild must not stack up old controls: " + skin_id)
		t.assert_eq(screen.get_current_beat_index(), 1, "Skin change must stay on the beat")
		t.assert_true(screen.is_playing(), "Skin change must not stop playback")
		t.assert_true(screen._dialogue_root.visible, "The dialogue should still be shown")
		t.assert_eq(screen._speaker_label.text, "Maren", "The speaker should be kept")
		t.assert_eq(screen._location_label.text, "Prologue", "The location should be kept")
		t.assert_true(screen._hint_label.visible, "The hints should be kept")
		t.assert_eq(screen._text_label.visible_characters, typed, "Typing should carry on at the same letter")
		t.assert_false(screen.is_text_fully_revealed(), "Skin change must not complete the text")
		t.assert_gt(
			float(screen._portrait_frame.get_index()),
			float(screen._dialogue_panel.get_index()),
			"The portrait should stay on the right"
		)
	t.assert_true(finishes.is_empty(), "Skin change must not emit finished")
	screen._process(10.0)
	t.assert_true(screen.is_text_fully_revealed(), "Typing should finish after a skin change")
	_unmount_control(screen)
	TacticalUiTheme.apply_skin(registry.get_ui_skin(skin_before))


func _test_cutscene_speaker_side(t: TestContext) -> void:
	var registry: DataRegistry = DataRegistry.new()
	registry.load_all()
	var skin_before: String = TacticalUiTheme.skin_id()
	var screen: StoryCutsceneScreen = StoryCutsceneScreen.new()
	_mount_control(screen, t)
	var beats: Array[Dictionary] = [
		{ "kind": "dialogue", "speaker": "Ice King", "text": "Kneel." },
		{ "kind": "dialogue", "speaker": "Captain Halen", "text": "Hold the gate." },
		{ "kind": "dialogue", "speaker": "Eira", "text": "Never." },
		{ "kind": "dialogue", "speaker": "A Stranger", "text": "Hm." },
	]
	var sides: Array[String] = ["enemy", "ally", "player", "player"]
	screen.configure(beats, {
		"speaker_factions": { "Ice King": "enemy", "Captain Halen": "ally", "Eira": "player" },
	})
	screen.play()
	for i: int in range(beats.size()):
		for skin_id: String in registry.get_ui_skin_ids():
			TacticalUiTheme.apply_skin(registry.get_ui_skin(skin_id))
			var shown: TacticalUiTheme.SkinBox = screen._nameplate_panel.get_theme_stylebox("panel") as TacticalUiTheme.SkinBox
			var expected: TacticalUiTheme.SkinBox = TacticalUiTheme.box("band_" + sides[i])
			var same: bool = shown != null and shown.frame.get_class() == expected.frame.get_class()
			if same and expected.frame is StyleBoxTexture:
				same = (shown.frame as StyleBoxTexture).texture == (expected.frame as StyleBoxTexture).texture
			elif same and expected.frame is StyleBoxFlat:
				same = (shown.frame as StyleBoxFlat).bg_color == (expected.frame as StyleBoxFlat).bg_color
			t.assert_true(same, "%s should have the %s band in %s" % [beats[i]["speaker"], sides[i], skin_id])
		screen.advance()
		screen.advance()
	_unmount_control(screen)
	TacticalUiTheme.apply_skin(registry.get_ui_skin(skin_before))


# ---------------------------------------------------------------------------
# BattleHud Objective & Reinforcements
# ---------------------------------------------------------------------------

func _test_hud_objective_and_reinforcements(t: TestContext) -> void:
	var hud: BattleHud = BattleHud.new()
	_mount_control(hud, t)

	var summaries: Array[Dictionary] = [
		{
			"type": "rout",
			"label": "Rout all enemy forces",
			"progress": "Enemies remaining: 4",
			"completed": false,
		},
		{
			"type": "defeat_boss",
			"label": "Defeat Captain Vael",
			"progress": "Defeat Captain Vael",
			"completed": false,
		},
		{
			"type": "survive_turns",
			"label": "Hold the line",
			"progress": "Turns survived: 2/4",
			"completed": false,
		},
		{
			"type": "seize",
			"label": "Take the keep",
			"progress": "Tile secured",
			"completed": true,
		},
	]
	for i: int in range(summaries.size()):
		var summary: Dictionary = summaries[i]
		hud.update_objective(summary)
		t.assert_true(hud._objective_panel.visible, "Objective panel should be visible for %s" % String(summary["type"]))
		t.assert_eq(hud._objective_label.text, String(summary["label"]), "Objective label should match summary.label")
		# "Name: value" is split into a label column and a value column.
		t.assert_true(
			String(summary["progress"]).ends_with(hud._objective_progress_label.text)
			and hud._objective_progress_label.text != "",
			"Objective progress value should come from summary.progress"
		)
		t.assert_eq(
			hud._objective_progress_row.visible,
			String(summary["progress"]) != String(summary["label"]), "Progress should show unless it repeats the objective"
		)
		var expect_completed: bool = bool(summary["completed"])
		t.assert_eq(
			hud._objective_state_label.visible,
			expect_completed,
			"Completed state label visibility should match summary.completed"
		)
		if expect_completed:
			t.assert_true(
				hud._objective_state_label.text.contains("Complete"),
				"Completed objective should show the Complete state"
			)
			t.assert_eq(
				hud._objective_mark.color,
				TacticalUiTheme.HEALTH_HIGH,
				"Completed objective should use a green completion accent"
			)
		else:
			t.assert_eq(
				hud._objective_mark.color,
				TacticalUiTheme.GOLD,
				"In-progress objective should use a gold accent"
			)

	# Fallback labels by objective type when label is empty.
	var fallback_tokens: Dictionary = {
		"rout": "Rout",
		"defeat_boss": "Defeat",
		"survive_turns": "Survive",
		"seize": "Seize",
	}
	for type_key: String in fallback_tokens.keys():
		hud.update_objective({
			"type": type_key,
			"label": "",
			"progress": "",
			"completed": false,
		})
		t.assert_true(hud._objective_panel.visible, "Fallback objective %s should keep panel visible" % type_key)
		t.assert_true(
			hud._objective_label.text.contains(String(fallback_tokens[type_key])),
			"Objective type '%s' should generate fallback label (got: '%s')" % [type_key, hud._objective_label.text]
		)
		t.assert_false(
			hud._objective_progress_row.visible,
			"Empty progress text should hide the progress label for %s" % type_key
		)
		t.assert_false(hud._objective_state_label.visible, "Incomplete fallback should hide completion badge")

	var empty_summary: Dictionary = {}
	hud.update_objective(empty_summary)
	t.assert_false(hud._objective_panel.visible, "Empty summary should hide objective panel")
	hud.update_objective({
		"type": "rout",
		"label": "Rout all enemy forces",
		"progress": "Enemies remaining: 2",
		"completed": false,
	})
	t.assert_true(hud._objective_panel.visible, "Objective panel should re-show on next non-empty summary")
	t.assert_gt(
		hud._objective_panel.offset_top,
		hud._turn_panel.offset_top,
		"Objective panel should sit below the top-left turn panel"
	)
	t.assert_gt(
		hud._objective_panel.offset_left,
		0.0,
		"Objective panel should have left screen margin"
	)

	# Reinforcements banner (default + custom text, safe with active phase banner)
	hud.show_reinforcements_banner()
	t.assert_true(hud._reinforcements_panel.visible, "Reinforcements banner should become visible")
	t.assert_eq(
		hud._reinforcements_label.text,
		"Reinforcements have arrived",
		"Default reinforcements banner text should match"
	)
	hud.show_reinforcements_banner("REINFORCEMENTS: NORTH GATE!")
	t.assert_true(hud._reinforcements_panel.visible, "Custom reinforcements banner should stay visible")
	t.assert_eq(
		hud._reinforcements_label.text,
		"Reinforcements: north gate!",
		"Reinforcements banner should display custom text in sentence case"
	)
	hud.show_reinforcements_banner("REINFORCEMENTS — ENEMY (2)")
	t.assert_eq(hud._reinforcements_label.text, "2 enemies have arrived", "Arrival should read as a sentence")
	hud.show_phase_banner("enemy", 3)
	t.assert_true(hud._phase_banner_panel.visible, "Phase banner should still work alongside reinforcements")
	t.assert_true(hud._reinforcements_panel.visible, "Reinforcements banner should coexist with phase banner")
	t.assert_eq(hud._phase_banner_panel.anchor_top, 0.0, "Phase banner should sit at the top, off the middle of the board")
	t.assert_gte(
		hud._phase_banner_panel.offset_top,
		hud._reinforcements_panel.offset_top + hud._reinforcements_panel.get_combined_minimum_size().y,
		"Phase banner should not cover the reinforcements banner"
	)
	if hud._reinforcements_tween != null and hud._reinforcements_tween.is_valid():
		hud._reinforcements_tween.kill()
	if hud._phase_tween != null and hud._phase_tween.is_valid():
		hud._phase_tween.kill()

	_unmount_control(hud)


# ---------------------------------------------------------------------------
# BattleHud Wave Telegraph, Replay Banner & Torch Status
# ---------------------------------------------------------------------------

func _test_hud_wave_telegraph_replay_banner_and_torch(t: TestContext) -> void:
	var hud: BattleHud = BattleHud.new()
	_mount_control(hud, t)
	hud.update_objective({
		"type": "rout",
		"label": "Rout all enemy forces",
		"progress": "Enemies remaining: 3",
		"completed": false,
	})

	# Empty upcoming list hides telegraph.
	hud.update_reinforcement_telegraph([] as Array[Dictionary])
	t.assert_eq(hud.get_reinforcement_telegraph_text(), "", "Empty telegraph should clear text")
	t.assert_false(
		hud._objective_telegraph_label.visible,
		"Empty telegraph label should be hidden"
	)

	# Single wave formats soonest wave with turn, phase and spawn count.
	var single_wave: Dictionary = {
		"turn": 2,
		"phase": "enemy",
		"faction": "enemy",
		"spawns": [
			{ "unit_id": "reinforcement_1" },
			{ "unit_id": "reinforcement_2" },
		],
	}
	hud.update_reinforcement_telegraph([single_wave] as Array[Dictionary])
	t.assert_eq(
		hud.get_reinforcement_telegraph_text(),
		"2 enemies arrive after turn 2.",
		"Single wave telegraph should read as a sentence with count and turn"
	)
	t.assert_true(
		hud._objective_telegraph_label.visible,
		"Telegraph label should show inside the objective panel"
	)
	t.assert_eq(
		hud._objective_telegraph_label.text,
		"2 enemies arrive after turn 2.",
		"Telegraph label text should match getter"
	)

	# Multiple waves pick the soonest turn and append +N more.
	var waves: Array[Dictionary] = [
		{
			"turn": 4,
			"phase": "enemy",
			"faction": "enemy",
			"spawns": [{}, {}, {}],
		},
		{
			"turn": 2,
			"phase": "enemy",
			"faction": "enemy",
			"spawns": [{}, {}],
		},
		{
			"turn": 3,
			"phase": "ally",
			"faction": "ally",
			"count": 1,
		},
	]
	hud.update_reinforcement_telegraph(waves)
	t.assert_eq(
		hud.get_reinforcement_telegraph_text(),
		"2 enemies arrive after turn 2, more after turn 3.",
		"Multiple waves telegraph should show the soonest wave and when more come"
	)
	t.assert_eq(
		hud._objective_telegraph_label.text,
		hud.get_reinforcement_telegraph_text(),
		"Label should track multi-wave telegraph text"
	)
	hud.update_turn_info(2, "player", 3, 2, true, false, 0)
	hud.update_reinforcement_telegraph([single_wave] as Array[Dictionary])
	t.assert_eq(
		hud.get_reinforcement_telegraph_text(),
		"2 enemies arrive after this turn.",
		"A wave of the current turn comes when the player ends it"
	)
	hud.update_reinforcement_telegraph([] as Array[Dictionary])
	t.assert_eq(hud.get_reinforcement_telegraph_text(), "", "Telegraph should clear again on empty update")
	t.assert_false(hud._objective_telegraph_label.visible, "Telegraph label should hide again")

	# Replay mode banner: default text, custom text, hides End Turn / Undo, restores.
	hud.update_turn_info(2, "player", 3, 2, true, false, 0)
	t.assert_false(hud.is_replay_banner_visible(), "Replay banner should start hidden")
	hud.set_replay_banner(true)
	t.assert_true(hud.is_replay_banner_visible(), "Replay banner should become visible")
	t.assert_eq(
		hud.get_replay_banner_text(),
		"REPLAY MODE • Esc: Exit",
		"Replay banner default text should match contract"
	)
	t.assert_false(hud._end_turn_btn.visible, "End Turn button should hide during replay")
	t.assert_true(hud._end_turn_btn.disabled, "End Turn button should be disabled during replay")
	t.assert_false(hud._rollback_btn.visible, "Undo button should hide during replay")
	t.assert_true(hud._rollback_btn.disabled, "Undo button should be disabled during replay")

	hud.set_replay_banner(true, "REPLAY — Border Crossing")
	t.assert_true(hud.is_replay_banner_visible(), "Replay banner should stay visible with custom text")
	t.assert_eq(
		hud.get_replay_banner_text(),
		"REPLAY — Border Crossing",
		"Replay banner custom text should override default"
	)
	hud.set_replay_banner(false)
	t.assert_false(hud.is_replay_banner_visible(), "Replay banner should hide on deactivate")
	t.assert_true(hud._end_turn_btn.visible, "End Turn button should reappear after replay")
	t.assert_false(hud._end_turn_btn.disabled, "End Turn button should re-enable after replay")
	t.assert_true(hud._rollback_btn.visible, "Undo button should reappear after replay")
	t.assert_false(hud._rollback_btn.disabled, "Undo should restore can-rollback enabled state after replay")

	# Rollback disabled state is preserved when replay mode ends.
	hud.update_turn_info(2, "player", 3, 2, false, false, 0)
	hud.set_replay_banner(true)
	hud.set_replay_banner(false)
	t.assert_true(hud._rollback_btn.disabled, "Undo should remain disabled if rollback was unavailable")

	# Torch status pill formatting and color.
	var parsed: Array[Dictionary] = BattleHud.parse_status_effects([{ "id": "torch", "turns": 3 }])
	t.assert_eq(parsed.size(), 1, "Torch status should parse")
	if parsed.size() == 1:
		t.assert_eq(BattleHud.format_status_short(parsed[0]), "TOR 3", "Torch short pill should read TOR 3")
		t.assert_eq(BattleHud.format_status_full(parsed[0]), "Torch (3t)", "Torch full pill should read Torch (3t)")
		t.assert_eq(
			parsed[0].get("color", Color.BLACK),
			Color("#ffbe42"),
			"Torch pill should use warm gold color"
		)
	var direct_short: String = BattleHud.format_status_short({ "id": "torch", "turns": 2 })
	var direct_full: String = BattleHud.format_status_full({ "id": "torch", "turns": 2 })
	t.assert_eq(direct_short, "TOR 2", "format_status_short should map raw torch id")
	t.assert_eq(direct_full, "Torch (2t)", "format_status_full should map raw torch id")

	_unmount_control(hud)


func _test_unit_inspect_sight_and_torch(t: TestContext) -> void:
	var registry: DataRegistry = DataRegistry.new()
	var errors: Array[String] = registry.load_all()
	t.assert_empty(errors, "Registry should load all base/mod packs without errors")
	if not errors.is_empty():
		return
	var state: BattleState = BattleState.new()
	state.setup(registry, "demo_skirmish")
	var unit: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(unit, "player_1 should exist on demo_skirmish")
	if unit == null:
		return

	var panel: UnitInspectPanel = UnitInspectPanel.new()
	_mount_control(panel, t)
	panel.configure(unit, registry, false)
	t.assert_not_null(panel._sight_badge_label, "Inspect panel should build a sight badge")
	t.assert_true(panel._sight_row.visible, "Sight row should be visible while inspecting a unit")
	t.assert_eq(panel.get_sight_badge_text(), "Sight 5", "Vanguard base sight should be ruleset default 5")
	t.assert_eq(
		panel._derived_stats_row.get_child_count(),
		UnitInspectPanel.DERIVED_STAT_KEYS.size(),
		"Sight chip must not add a cell to the derived stats row"
	)

	unit.active_class_id = "cavalier"
	panel.configure(unit, registry, false)
	t.assert_eq(panel.get_sight_badge_text(), "Sight +1", "Cavalier sight_bonus should show Sight +1")
	t.assert_eq(panel._sight_detail_label.text, "(Total 6 tiles)", "Sight detail should show total tiles")

	unit.add_status("torch", 3, 3)
	panel.configure(unit, registry, false)
	t.assert_eq(panel.get_sight_badge_text(), "Sight +4", "Class + torch bonuses should total Sight +4")
	t.assert_eq(panel._sight_detail_label.text, "(Total 9 tiles)", "Sight detail should include torch bonus")
	t.assert_true(panel._status_effects_flow.visible, "Torch status should show in inspect status row")
	if panel._status_effects_flow.get_child_count() > 0:
		var badge: Control = panel._status_effects_flow.get_child(0) as Control
		var badge_texts: Array[String] = []
		_collect_label_texts(badge, badge_texts)
		t.assert_true(badge_texts.has("Torch (3t)"), "Inspect torch badge should use full Torch label")
		var badge_mark: ColorRect = badge.get_child(0) as ColorRect
		t.assert_not_null(badge_mark, "Torch badge should have a colour mark")
		if badge_mark != null:
			t.assert_eq(badge_mark.color, TacticalUiTheme.TORCHLIGHT, "Inspect torch badge should use warm gold accent")

	unit.clear_statuses()
	panel.configure(null, registry, false)
	t.assert_false(panel._sight_row.visible, "Empty inspect state should hide sight row")
	t.assert_eq(panel.get_sight_badge_text(), "Sight --", "Empty inspect state should reset sight badge")

	_unmount_control(panel)


# ---------------------------------------------------------------------------
# BattleHud Mouse Blocking & 1280x720 Layout Readability
# ---------------------------------------------------------------------------

func _test_hud_mouse_blocking_and_layout(t: TestContext) -> void:
	var hud: BattleHud = BattleHud.new()
	_mount_control(hud, t)

	# Information panels let clicks through to the board; only controls catch the mouse.
	for info: Control in [
		hud._turn_panel, hud._objective_panel, hud._unit_card_panel, hud._terrain_card_panel,
		hud._hints_panel, hud._minimap_panel,
	] as Array[Control]:
		t.assert_eq(info.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s must let clicks reach the board" % info.name)
		for child: Node in info.find_children("*", "Label", true, false):
			t.assert_eq(
				(child as Label).mouse_filter, Control.MOUSE_FILTER_IGNORE, "Text in %s must not catch clicks" % info.name
			)
	for control: Control in [hud._end_turn_btn, hud._minimap_canvas, hud._rotate_left_btn, hud._inspect_btn] as Array[Control]:
		t.assert_ne(control.mouse_filter, Control.MOUSE_FILTER_IGNORE, "HUD controls must catch their clicks")

	# The hints keep to the space between the columns, so that long rebound key names
	# cannot collide with the unit card or the terrain card.
	var hints_width: float = hud._hints_panel.offset_right - hud._hints_panel.offset_left
	t.assert_lte(
		hints_width,
		hud._center_width() + 0.01,
		"The hints should fit between the columns"
	)
	t.assert_true(
		hud._hints_panel.offset_left < 0.0 and hud._hints_panel.offset_right > 0.0,
		"Hints panel should stay centered on the bottom edge"
	)

	# Drive long rebound key names through update_control_hints without errors.
	var cfg: InputConfig = InputConfig.new()
	cfg.set_primary_binding("camera_rot_left", { "type": "key", "code": int(KEY_INSERT) })
	cfg.set_primary_binding("inspect", { "type": "key", "code": int(KEY_DELETE) })
	cfg.set_primary_binding("rollback", { "type": "key", "code": int(KEY_HOME) })
	cfg.set_primary_binding("pause", { "type": "key", "code": int(KEY_END) })
	hud.update_control_hints(cfg, InputRouter.DEVICE_MOUSE)
	t.assert_eq(hud._hints_flow.get_child_count(), 6, "Every key hint should be listed")
	t.assert_lte(
		hud._hints_panel.offset_right - hud._hints_panel.offset_left,
		hud._center_width() + 0.01,
		"Long rebound keys should drop the last hints instead of widening the bar"
	)

	# 1280x720 clearance checks (dock geometry is deterministic from offsets/min sizes).
	var view_w: float = 1280.0
	var view_h: float = 720.0
	var hints_left: float = view_w * 0.5 + hud._hints_panel.offset_left
	var hints_right: float = view_w * 0.5 + hud._hints_panel.offset_right
	var unit_left: float = hud._unit_card_panel.offset_left
	var unit_right: float = hud._unit_card_panel.offset_left + hud._unit_card_panel.custom_minimum_size.x
	var terrain_right: float = view_w + hud._terrain_card_panel.offset_right
	var terrain_left: float = terrain_right - hud._terrain_card_panel.custom_minimum_size.x
	t.assert_gte(hints_left, unit_right + 8.0, "Hints bar should keep clear of the unit card at 1280x720")
	t.assert_lte(hints_right, terrain_left - 8.0, "Hints bar should keep clear of the terrain card at 1280x720")
	t.assert_lte(hints_right, view_w, "Hints bar should stay on-screen at 1280x720")
	t.assert_lte(hud._hints_panel.offset_bottom, 0.0, "Hints bar should sit above the bottom screen edge")

	# Objective panel sits below the top-left turn panel; minimap/objective are
	# horizontally separated on opposite sides, and cards sit at the bottom corners.
	t.assert_gt(
		hud._objective_panel.offset_top,
		hud._turn_panel.offset_top + hud._turn_panel.get_combined_minimum_size().y,
		"Objective panel should be positioned below the turn panel"
	)
	var objective_right: float = hud._objective_panel.offset_left + maxf(hud._objective_panel.custom_minimum_size.x, 286.0)
	var minimap_left: float = view_w + hud._minimap_panel.offset_left - maxf(hud._minimap_panel.custom_minimum_size.x, BattleHud.MINIMAP_MAX_SIZE.x)
	t.assert_lt(
		objective_right,
		minimap_left,
		"Objective panel and top-right minimap should not overlap horizontally at 1280"
	)
	t.assert_lte(
		hud._objective_panel.offset_top + 100.0,
		view_h * 0.5,
		"Objective panel should remain in the top HUD region"
	)

	_unmount_control(hud)


# ---------------------------------------------------------------------------
# BattleHud Result Rank/Detail & Fog of War Minimap
# ---------------------------------------------------------------------------

func _test_hud_result_rank_and_fog_minimap(t: TestContext) -> void:
	var hud: BattleHud = BattleHud.new()
	_mount_control(hud, t)

	# Legacy 2-arg show_battle_result remains compatible and hides optional rank/detail.
	hud.show_battle_result(true, "All enemies routed.")
	t.assert_true(hud._result_overlay.visible, "Result overlay should become visible")
	t.assert_eq(hud._result_title_label.text, "Victory", "Victory result title")
	t.assert_eq(hud._result_summary_label.text, "All enemies routed.", "Legacy summary text preserved")
	t.assert_false(hud._result_rank_panel.visible, "Rank badge must hide when rank arg is empty")
	t.assert_false(hud._result_facts.visible, "Facts must hide when detail arg is empty")
	hud.hide_battle_result()
	t.assert_false(hud._result_overlay.visible, "hide_battle_result should hide overlay")
	t.assert_eq(hud._result_overlay.mouse_filter, Control.MOUSE_FILTER_IGNORE, "Hidden overlay must not block input")

	# Rank and the facts of the battle.
	hud.show_battle_result(false, "Your forces fell on the field.", "B", "Turns: 9 · Survivors: 2")
	t.assert_eq(hud._result_title_label.text, "Defeat", "Defeat result title")
	t.assert_true(hud._result_rank_panel.visible, "Rank badge should show when rank is supplied")
	t.assert_eq(hud._result_rank_label.text, "B", "Rank badge label should show rank letter")
	t.assert_true(hud._result_facts.visible, "Facts should show when detail is supplied")
	t.assert_eq(
		hud.get_result_facts(),
		[PackedStringArray(["Turns", "9"]), PackedStringArray(["Survivors", "2"])] as Array[PackedStringArray],
		"Detail text should be split into label/value rows"
	)

	hud.show_battle_result(true, "Routed the enemy.", "S", "")
	t.assert_eq(hud._result_rank_label.text, "S", "S rank shown")
	t.assert_false(hud._result_facts.visible, "Empty detail hides the facts")
	hud.show_battle_result(true, "Routed the enemy.")
	t.assert_false(hud._result_rank_panel.visible, "Rank badge should hide again on 2-arg call")
	t.assert_false(hud._result_facts.visible, "Facts should hide again on 2-arg call")
	hud.hide_battle_result()

	# Minimap fog of war behavior.
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base + mod data packs should load without errors")
	if not errors.is_empty():
		_unmount_control(hud)
		return
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish")
	var p1: UnitInstance = state.get_unit("player_1")
	var e1: UnitInstance = state.get_unit("enemy_1")
	t.assert_not_null(p1, "player_1 should exist on demo_skirmish")
	t.assert_not_null(e1, "enemy_1 should exist on demo_skirmish")
	if p1 == null or e1 == null:
		_unmount_control(hud)
		return
	var all_living: Array[UnitInstance] = state.get_all_units(true)
	var canvas: BattleHud._MinimapCanvas = hud._minimap_canvas
	var cursor_tile: Vector2i = Vector2i(1, 1)

	# Legacy 2-arg call: no fog overlay, all living unit markers rendered.
	hud.update_minimap(state, cursor_tile)
	t.assert_false(canvas._fog_enabled, "Legacy 2-arg update_minimap keeps fog disabled")
	t.assert_null(canvas._fog_texture, "Legacy 2-arg call should not create fog overlay texture")
	t.assert_eq(canvas._fog_rebuild_count, 0, "Legacy 2-arg call should not build fog overlay")
	t.assert_eq(
		canvas.get_visible_unit_markers().size(),
		all_living.size(),
		"Legacy minimap renders all living units including enemies"
	)

	# Fog enabled: visible player tile, explored enemy tile (hidden marker), unexplored tile.
	var visible_tiles: Array[Vector2i] = [p1.pos]
	var explored_tiles: Array[Vector2i] = [p1.pos, e1.pos]
	var unexplored_tile: Vector2i = Vector2i(-1, -1)
	for ty: int in range(state.grid.height):
		for tx: int in range(state.grid.width):
			var tile: Vector2i = Vector2i(tx, ty)
			if tile != p1.pos and tile != e1.pos:
				unexplored_tile = tile
				break
		if unexplored_tile.x >= 0:
			break
	t.assert_gte(float(unexplored_tile.x), 0.0, "Should find an unexplored tile for fog test")

	hud.update_minimap(state, cursor_tile, visible_tiles, explored_tiles, true)
	t.assert_true(canvas._fog_enabled, "Fog state should activate on minimap with fog_enabled=true")
	t.assert_true(canvas.is_fog_enabled(), "is_fog_enabled getter should reflect fog state")
	t.assert_not_null(canvas._fog_texture, "Fog overlay texture should be built")
	t.assert_eq(canvas.get_fog_tile_state(p1.pos), 0, "Visible tile should be clear (state 0)")
	t.assert_eq(canvas.get_fog_tile_state(e1.pos), 1, "Explored non-visible tile state should be 1")
	t.assert_eq(canvas.get_fog_tile_state(unexplored_tile), 2, "Unexplored tile state should be 2")
	var visible_pixel: Color = canvas.get_fog_pixel_color(p1.pos)
	var explored_pixel: Color = canvas.get_fog_pixel_color(e1.pos)
	var unexplored_pixel: Color = canvas.get_fog_pixel_color(unexplored_tile)
	t.assert_eq(visible_pixel.a, 0.0, "Visible fog overlay pixel should be transparent")
	t.assert_gt(explored_pixel.a, 0.0, "Explored fog overlay pixel should be dimmed")
	t.assert_gt(
		unexplored_pixel.a,
		explored_pixel.a,
		"Unexplored fog overlay should be darker than explored-but-not-visible overlay"
	)

	var markers_fog: Array[Dictionary] = canvas.get_visible_unit_markers()
	var has_player_marker: bool = false
	var has_hidden_enemy_marker: bool = false
	for entry: Dictionary in markers_fog:
		var marker_pos: Vector2i = entry["pos"] as Vector2i
		var marker_faction: String = String(entry["faction"])
		if marker_pos == p1.pos and marker_faction == "player":
			has_player_marker = true
		if marker_pos == e1.pos and marker_faction == "enemy":
			has_hidden_enemy_marker = true
	t.assert_true(has_player_marker, "Player marker should always render under fog")
	t.assert_false(has_hidden_enemy_marker, "Hidden hostile unit on non-visible tile must not render on fog minimap")

	var expected_marker_count: int = 0
	var visible_lookup: Dictionary = {}
	for tile: Vector2i in visible_tiles:
		visible_lookup[tile] = true
	for unit: UnitInstance in all_living:
		if unit == null or not unit.alive:
			continue
		var fac: String = unit.faction.to_lower()
		if fac == "player" or fac == "ally" or visible_lookup.has(unit.pos):
			expected_marker_count += 1
	t.assert_eq(
		markers_fog.size(),
		expected_marker_count,
		"Fog minimap should render player/ally markers plus only visible hostile markers"
	)

	# Revealing the enemy tile shows the enemy marker and clears its fog tile.
	visible_tiles.append(e1.pos)
	hud.update_minimap(state, cursor_tile, visible_tiles, explored_tiles, true)
	t.assert_eq(canvas.get_fog_tile_state(e1.pos), 0, "Revealed enemy tile should become visible")
	t.assert_eq(canvas.get_fog_pixel_color(e1.pos).a, 0.0, "Revealed enemy tile overlay should clear")
	var markers_revealed: Array[Dictionary] = canvas.get_visible_unit_markers()
	var has_revealed_enemy: bool = false
	for entry: Dictionary in markers_revealed:
		if (entry["pos"] as Vector2i) == e1.pos and String(entry["faction"]) == "enemy":
			has_revealed_enemy = true
	t.assert_true(has_revealed_enemy, "Revealed hostile unit should render on fog minimap")

	# Repeated identical fog updates are cached/idempotent (no texture rebuild churn).
	var rebuild_count_before: int = canvas._fog_rebuild_count
	var fog_texture_id_before: int = canvas._fog_texture.get_instance_id()
	hud.update_minimap(state, cursor_tile, visible_tiles, explored_tiles, true)
	hud.update_minimap(state, cursor_tile, visible_tiles, explored_tiles, true)
	t.assert_eq(canvas._fog_rebuild_count, rebuild_count_before, "Repeated fog updates must not rebuild fog image")
	t.assert_eq(canvas._fog_texture.get_instance_id(), fog_texture_id_before, "Fog texture instance should be reused")
	t.assert_eq(canvas.get_visible_unit_markers().size(), markers_revealed.size(), "Repeated fog updates keep marker snapshot stable")

	# Returning to the legacy 2-arg call disables fog and restores legacy minimap behavior.
	hud.update_minimap(state, cursor_tile)
	t.assert_false(canvas._fog_enabled, "Legacy call after fog should disable fog overlay")
	t.assert_null(canvas._fog_texture, "Legacy call after fog should clear fog overlay texture")
	t.assert_eq(canvas.get_fog_tile_state(p1.pos), -1, "Fog tile state unavailable when fog disabled")
	t.assert_eq(
		canvas.get_visible_unit_markers().size(),
		all_living.size(),
		"Legacy minimap after fog should render all living units again"
	)

	# Objective fog tag (optional 2nd arg and optional summary key).
	hud.update_objective({
		"type": "rout",
		"label": "Rout all enemy forces",
		"progress": "Enemies remaining: 3",
		"completed": false,
	}, true)
	t.assert_true(hud._objective_fog_label.visible, "Fog tag should show when fog_enabled arg is true")
	t.assert_eq(hud._objective_fog_label.text, "Fog", "Objective fog tag text")
	hud.update_objective({
		"type": "rout",
		"label": "Rout all enemy forces",
		"progress": "Enemies remaining: 3",
		"completed": false,
	})
	t.assert_false(hud._objective_fog_label.visible, "Fog tag should hide when fog disabled")
	hud.update_objective({
		"type": "rout",
		"label": "Rout all enemy forces",
		"progress": "Enemies remaining: 3",
		"completed": false,
		"fog_of_war": true,
	})
	t.assert_true(hud._objective_fog_label.visible, "Optional summary fog_of_war key should show fog tag")
	var empty_summary: Dictionary = {}
	hud.update_objective(empty_summary, true)
	t.assert_false(hud._objective_panel.visible, "Empty summary still hides objective panel")
	t.assert_false(hud._objective_fog_label.visible, "Empty summary hides fog tag")

	_unmount_control(hud)


# ---------------------------------------------------------------------------
# PauseControlsMenu Expanded Gameplay Settings
# ---------------------------------------------------------------------------

func _test_pause_settings_expansion(t: TestContext) -> void:
	var router: InputRouter = InputRouter.new()
	var menu: PauseControlsMenu = PauseControlsMenu.new()
	_mount_control(menu, t)
	menu.configure(router, true)

	var difficulty_events: Array[String] = []
	var cutscene_events: Array[bool] = []
	var music_events: Array[bool] = []
	var speed_events: Array[float] = []
	menu.difficulty_changed.connect(func(id: String) -> void:
		difficulty_events.append(id)
	)
	menu.cutscene_enabled_toggled.connect(func(enabled: bool) -> void:
		cutscene_events.append(enabled)
	)
	menu.music_enabled_toggled.connect(func(enabled: bool) -> void:
		music_events.append(enabled)
	)
	menu.animation_speed_changed.connect(func(speed: float) -> void:
		speed_events.append(speed)
	)

	# Defaults & existing settings labels preserved.
	t.assert_eq(menu._difficulty_id, "normal", "Default difficulty id should be normal")
	t.assert_true(menu._cutscenes_enabled, "Default cutscenes should be enabled")
	t.assert_true(menu._music_enabled, "Default music should be enabled")
	t.assert_eq(menu._animation_speed, 1.0, "Default animation speed should be 1.0")
	t.assert_eq(menu.get_difficulty_id(), "normal", "get_difficulty_id default")
	t.assert_true(menu.is_cutscenes_enabled(), "is_cutscenes_enabled default")
	t.assert_true(menu.is_music_enabled(), "is_music_enabled default")
	t.assert_eq(menu.get_animation_speed(), 1.0, "get_animation_speed default")
	t.assert_eq(_shown_setting(menu._combat_anim_btn), "Combat animations: On", "Existing combat animation toggle label preserved")
	t.assert_eq(_shown_setting(menu._sfx_mute_btn), "Sound FX: On", "Existing SFX toggle label preserved")
	t.assert_eq(_shown_setting(menu._difficulty_btn), "Difficulty: Normal", "Difficulty button default label")
	t.assert_eq(_shown_setting(menu._cutscenes_btn), "Cutscenes: On", "Cutscenes button default label")
	t.assert_eq(_shown_setting(menu._music_btn), "Music: On", "Music button default label")
	t.assert_eq(_shown_setting(menu._anim_speed_btn), "Animation speed: 1.0x", "Animation speed button default label")

	# Difficulty cycles Story / Normal / Trial and emits on change.
	menu._difficulty_btn.pressed.emit()
	t.assert_eq(menu._difficulty_id, "trial", "Difficulty cycle normal -> trial")
	t.assert_eq(_shown_setting(menu._difficulty_btn), "Difficulty: Trial", "Difficulty button text updates to Trial")
	menu._difficulty_btn.pressed.emit()
	t.assert_eq(menu._difficulty_id, "story", "Difficulty cycle trial -> story")
	t.assert_eq(_shown_setting(menu._difficulty_btn), "Difficulty: Story", "Difficulty button text updates to Story")
	menu._difficulty_btn.pressed.emit()
	t.assert_eq(menu._difficulty_id, "normal", "Difficulty cycle story -> normal")
	t.assert_eq(difficulty_events.size(), 3, "difficulty_changed should emit per cycle press")
	if difficulty_events.size() == 3:
		t.assert_eq(difficulty_events[0], "trial", "difficulty_changed emitted trial")
		t.assert_eq(difficulty_events[1], "story", "difficulty_changed emitted story")
		t.assert_eq(difficulty_events[2], "normal", "difficulty_changed emitted normal")
	t.assert_true(menu._status_label.text.contains("Difficulty"), "Status text should update on difficulty change")

	# Setters update state/text without emitting change signals; invalid difficulty falls back to normal.
	menu.set_difficulty_id("story")
	t.assert_eq(menu._difficulty_id, "story", "set_difficulty_id updates state")
	t.assert_eq(_shown_setting(menu._difficulty_btn), "Difficulty: Story", "set_difficulty_id updates button text")
	menu.set_difficulty_id("unknown_difficulty")
	t.assert_eq(menu._difficulty_id, "normal", "Unknown difficulty setter falls back to normal")
	t.assert_eq(_shown_setting(menu._difficulty_btn), "Difficulty: Normal", "Fallback difficulty updates button text")
	t.assert_eq(difficulty_events.size(), 3, "Setters must not emit difficulty_changed")

	# Cutscene toggle + setter.
	menu._cutscenes_btn.pressed.emit()
	t.assert_false(menu._cutscenes_enabled, "Cutscene press toggles OFF")
	t.assert_eq(_shown_setting(menu._cutscenes_btn), "Cutscenes: Off", "Cutscenes button text updates OFF")
	menu._cutscenes_btn.pressed.emit()
	t.assert_true(menu._cutscenes_enabled, "Cutscene press toggles ON")
	t.assert_eq(_shown_setting(menu._cutscenes_btn), "Cutscenes: On", "Cutscenes button text updates ON")
	t.assert_eq(cutscene_events.size(), 2, "cutscene_enabled_toggled emits per press")
	if cutscene_events.size() == 2:
		t.assert_false(cutscene_events[0], "Cutscene signal emitted false first")
		t.assert_true(cutscene_events[1], "Cutscene signal emitted true second")
	menu.set_cutscenes_enabled(false)
	t.assert_false(menu._cutscenes_enabled, "set_cutscenes_enabled updates state")
	t.assert_eq(_shown_setting(menu._cutscenes_btn), "Cutscenes: Off", "set_cutscenes_enabled updates button text")
	t.assert_eq(cutscene_events.size(), 2, "set_cutscenes_enabled must not emit signal")
	menu.set_cutscenes_enabled(true)

	# Music toggle + setter.
	menu._music_btn.pressed.emit()
	t.assert_false(menu._music_enabled, "Music press toggles OFF")
	t.assert_eq(_shown_setting(menu._music_btn), "Music: Off", "Music button text updates OFF")
	menu._music_btn.pressed.emit()
	t.assert_true(menu._music_enabled, "Music press toggles ON")
	t.assert_eq(_shown_setting(menu._music_btn), "Music: On", "Music button text updates ON")
	t.assert_eq(music_events.size(), 2, "music_enabled_toggled emits per press")
	if music_events.size() == 2:
		t.assert_false(music_events[0], "Music signal emitted false first")
		t.assert_true(music_events[1], "Music signal emitted true second")
	menu.set_music_enabled(false)
	t.assert_false(menu._music_enabled, "set_music_enabled updates state")
	t.assert_eq(_shown_setting(menu._music_btn), "Music: Off", "set_music_enabled updates button text")
	t.assert_eq(music_events.size(), 2, "set_music_enabled must not emit signal")
	menu.set_music_enabled(true)

	# Animation speed cycle 0.5x / 1.0x / 1.5x / 2.0x + nearest-step setter.
	menu._anim_speed_btn.pressed.emit()
	t.assert_eq(menu._animation_speed, 1.5, "Speed cycle 1.0 -> 1.5")
	t.assert_eq(_shown_setting(menu._anim_speed_btn), "Animation speed: 1.5x", "Speed button updates 1.5x")
	menu._anim_speed_btn.pressed.emit()
	t.assert_eq(menu._animation_speed, 2.0, "Speed cycle 1.5 -> 2.0")
	menu._anim_speed_btn.pressed.emit()
	t.assert_eq(menu._animation_speed, 0.5, "Speed cycle 2.0 -> 0.5")
	menu._anim_speed_btn.pressed.emit()
	t.assert_eq(menu._animation_speed, 1.0, "Speed cycle 0.5 -> 1.0")
	t.assert_eq(speed_events.size(), 4, "animation_speed_changed emits per cycle press")
	if speed_events.size() == 4:
		t.assert_eq(speed_events[0], 1.5, "Speed signal emitted 1.5")
		t.assert_eq(speed_events[1], 2.0, "Speed signal emitted 2.0")
		t.assert_eq(speed_events[2], 0.5, "Speed signal emitted 0.5")
		t.assert_eq(speed_events[3], 1.0, "Speed signal emitted 1.0")
	t.assert_true(menu._status_label.text.to_lower().contains("animation speed"), "Status text updates on speed change")
	menu.set_animation_speed(0.74)
	t.assert_eq(menu._animation_speed, 0.5, "set_animation_speed snaps 0.74 to nearest 0.5")
	t.assert_eq(_shown_setting(menu._anim_speed_btn), "Animation speed: 0.5x", "Speed button shows 0.5x")
	menu.set_animation_speed(0.76)
	t.assert_eq(menu._animation_speed, 1.0, "set_animation_speed snaps 0.76 to nearest 1.0")
	menu.set_animation_speed(1.3)
	t.assert_eq(menu._animation_speed, 1.5, "set_animation_speed snaps 1.3 to nearest 1.5")
	menu.set_animation_speed(1.8)
	t.assert_eq(menu._animation_speed, 2.0, "set_animation_speed snaps 1.8 to nearest 2.0")
	menu.set_animation_speed(99.0)
	t.assert_eq(menu._animation_speed, 2.0, "Extreme high speed clamps to 2.0 step")
	menu.set_animation_speed(-4.0)
	t.assert_eq(menu._animation_speed, 0.5, "Extreme low speed clamps to 0.5 step")
	t.assert_eq(speed_events.size(), 4, "set_animation_speed must not emit signal")

	# Focus ring includes the new setting buttons; existing controls remain reachable.
	for settings_btn: Button in [
		menu._combat_anim_btn,
		menu._sfx_mute_btn,
		menu._difficulty_btn,
		menu._cutscenes_btn,
		menu._music_btn,
		menu._anim_speed_btn,
	]:
		t.assert_not_null(settings_btn, "Settings button should exist")
		t.assert_true(menu._focus_ring.has(settings_btn), "Focus ring should include settings button '%s'" % _shown_setting(settings_btn))

	# Layout: the settings stand in two columns of the same width.
	for pair: Array in menu._setting_pairs():
		t.assert_lte(pair.size(), 2, "A settings line holds at most two settings")
		for setting: Button in pair:
			t.assert_true(menu._settings_rows.is_ancestor_of(setting), "Setting '%s' stands in the settings list" % _shown_setting(setting))
			t.assert_eq(setting.size_flags_horizontal, Control.SIZE_EXPAND_FILL, "Setting '%s' fills its column" % _shown_setting(setting))
	var panel_min: Vector2 = menu._panel.get_combined_minimum_size()
	t.assert_lte(panel_min.x, 1280.0 - 48.0, "Expanded pause/settings panel should fit 1280 width")
	t.assert_lte(panel_min.y, 720.0 - 48.0, "Expanded pause/settings panel should fit 720 height")

	_unmount_control(menu)
	router.free()


# ---------------------------------------------------------------------------
# CombatAnimationScreen Cinematic Upgrade
# ---------------------------------------------------------------------------

func _test_combat_cinematic(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base data pack should load without errors")
	if not errors.is_empty():
		return

	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish")
	var p1: UnitInstance = state.get_unit("player_1")
	var e1: UnitInstance = state.get_unit("enemy_1")
	t.assert_not_null(p1, "player_1 should exist on demo_skirmish")
	t.assert_not_null(e1, "enemy_1 should exist on demo_skirmish")
	if p1 == null or e1 == null:
		return

	var before_snapshot: String = JSON.stringify(state.serialize_snapshot())
	var events: Array[Dictionary] = [
		{
			"type": "combat_started",
			"attacker_id": "player_1",
			"defender_id": "enemy_1",
			"distance": 1,
			"attacker_hp_before": p1.hp,
			"defender_hp_before": e1.hp,
			"attacker_weapon_id": "iron_sword",
			"defender_weapon_id": "iron_axe",
			"attacker_triangle": 1,
			"defender_triangle": -1,
			"attacker_effective": false,
			"defender_effective": false,
		},
		{
			"type": "combat_strike",
			"attacker_id": "player_1",
			"defender_id": "enemy_1",
			"weapon_id": "iron_sword",
			"hit": true,
			"crit": true,
			"damage": 24,
			"base_damage": 8,
			"hit_chance": 92,
			"crit_chance": 8,
			"target_hp_before": e1.hp,
			"target_hp_after": 0,
		},
		{
			"type": "unit_defeated",
			"unit_id": "enemy_1",
		},
		{
			"type": "combat_ended",
			"attacker_id": "player_1",
			"defender_id": "enemy_1",
		},
	]

	var screen: CombatAnimationScreen = CombatAnimationScreen.new()
	_mount_control(screen, t)
	t.assert_not_null(screen._cinematic_backdrop, "Cinematic backdrop layer should be built")
	t.assert_not_null(screen._stage_backdrop_tex, "Stage backdrop texture layer should be built")
	t.assert_not_null(screen._stage_vignette, "Stage vignette layer should be built")
	t.assert_not_null(screen._versus_layer, "Versus intro overlay should be built")
	t.assert_not_null(screen._outro_layer, "Finishing beat outro overlay should be built")
	t.assert_true(screen._versus_layer.visible == false, "Versus overlay should start hidden")
	t.assert_true(screen._outro_layer.visible == false, "Outro overlay should start hidden")

	# Under test_runner's _initialize(), SceneTree.root is not yet inside the tree, so
	# play_combat_sequence early-outs safely instead of starting a frame-bound coroutine.
	screen.play_combat_sequence(events, state, null, 4.0)
	t.assert_false(screen._is_playing, "play_combat_sequence should no-op safely outside the live tree")

	# Full stage preparation must remain read-only and populate cinematic layers.
	screen._reset_combat_state()
	t.assert_true(screen._prepare_duel_stage(events, state), "Stage preparation should succeed read-only")
	t.assert_eq(
		screen._backdrop_key,
		"border_crossing",
		"Combat backdrop key should resolve from map's backdrop_id"
	)
	t.assert_eq(
		screen._versus_left_name_label.text,
		p1.display_name,
		"Versus left plate should show player unit name"
	)
	t.assert_eq(
		screen._versus_right_name_label.text,
		e1.display_name,
		"Versus right plate should show enemy unit name"
	)
	t.assert_gt(
		float(screen._versus_left_weapon_label.text.length()),
		0.0,
		"Versus left plate should show equipped weapon name"
	)
	var missing_tex: Texture2D = CombatAnimationScreen._load_backdrop_texture("definitely_missing_backdrop_key")
	t.assert_null(missing_tex, "Missing backdrop key should return null without error")

	# Skip flow must remain prompt and fast-path every handler headlessly.
	screen.request_skip()
	t.assert_true(screen.was_skipped(), "was_skipped() should reflect request_skip()")
	t.assert_true(screen._skip_requested, "_skip_requested flag should be set")
	screen._play_combat_strike(events[1], state, null)
	screen._play_unit_defeated(events[2], state)
	screen._play_versus_intro(state)
	screen._play_finishing_beat(events, state, null)
	t.assert_false(screen._versus_layer.visible, "Skipped versus intro should leave overlay hidden")
	t.assert_false(screen._outro_layer.visible, "Skipped finishing beat should leave outro hidden")
	t.assert_eq(screen._right_hp_display, 0.0, "Skipped crit strike should fast-forward target HP visual to 0")

	# Enhancements: crit cut-in & VFX cleanup helpers are headless-safe.
	screen._vfx_layer.start_crit_cutin(1.0)
	screen._vfx_layer.update_crit_cutin(0.5)
	t.assert_true(screen._vfx_layer._cutin_active, "Crit cut-in VFX should activate")
	screen._vfx_layer.clear_crit_cutin()
	t.assert_false(screen._vfx_layer._cutin_active, "clear_crit_cutin should deactivate cut-in")
	screen._vfx_layer.trigger_screen_flash(Color(1.0, 0.9, 0.5, 0.4), 0.2, 1.3)
	screen._vfx_layer._process(0.1)
	t.assert_true(screen._vfx_layer.has_active_vfx(), "Screen flash should remain active mid-duration")
	screen._vfx_layer.clear_vfx()
	t.assert_false(screen._vfx_layer.has_active_vfx(), "clear_vfx should clear all transient VFX")

	# Starting a new combat must reset stale state from the previous one.
	screen._reset_combat_state()
	t.assert_false(screen._skip_requested, "New combat should reset _skip_requested")
	t.assert_false(screen._versus_layer.visible, "New combat should start with versus overlay hidden")
	t.assert_false(screen._outro_layer.visible, "New combat should start with outro overlay hidden")
	t.assert_eq(screen._panel.scale, Vector2.ONE, "Panel zoom punch scale should reset between combats")
	t.assert_false(screen._vfx_layer.has_active_vfx(), "VFX layer should be clear at start of new combat")
	t.assert_eq(screen._left_base_offset, Vector2.ZERO, "Left fighter offset should reset between combats")
	t.assert_eq(screen._right_base_offset, Vector2.ZERO, "Right fighter offset should reset between combats")
	screen._prepare_duel_stage(events, state)
	t.assert_true(screen._right_fighter_pivot.visible, "Defeated fighter visual should reappear for a new combat")

	# Intro/outro must complete without hanging when headless (no live frame pump).
	screen._play_versus_intro(state)
	t.assert_false(screen._versus_layer.visible, "Headless versus intro should finish/hide promptly")
	screen._play_finishing_beat(events, state, null)
	t.assert_true(screen._outro_layer.visible, "Lethal finishing beat should present outro overlay")
	t.assert_true(screen._outro_label.text.ends_with(" defeated"), "A kill names the fallen enemy, not VICTORY")
	screen._hide_outro_overlay()
	screen.request_skip()

	# Strictly read-only: BattleState snapshot must be unchanged.
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		before_snapshot,
		"CombatAnimationScreen must never mutate BattleState"
	)

	_unmount_control(screen)


# ---------------------------------------------------------------------------
# TitleScreen Hero Backdrop
# ---------------------------------------------------------------------------

func _test_title_backdrop(t: TestContext) -> void:
	var title: TitleScreen = TitleScreen.new()
	_mount_control(title, t)
	t.assert_not_null(title._backdrop, "TitleScreen should build its backdrop control")
	if title._backdrop == null:
		_unmount_control(title)
		return

	var backdrop_ctrl: Control = title._backdrop
	t.assert_true(
		backdrop_ctrl.has_method("set_hero_texture"),
		"TitleScreen backdrop should support an optional hero texture"
	)

	# Fallback path (no hero texture) must remain valid.
	backdrop_ctrl.call("set_hero_texture", null)
	t.assert_false(
		bool(backdrop_ctrl.call("has_hero_texture")),
		"Null hero texture should report absent fallback state"
	)
	t.assert_true(
		title._map_ids.has(TitleScreen.DEFAULT_MAP_ID),
		"TitleScreen should still populate its default map list"
	)

	# Forced hero-texture path (headless-safe generated image).
	var img: Image = Image.create(16, 9, false, Image.FORMAT_RGBA8)
	img.fill(Color("#334466"))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	backdrop_ctrl.call("set_hero_texture", tex)
	t.assert_true(
		bool(backdrop_ctrl.call("has_hero_texture")),
		"Injected hero texture should be accepted by backdrop"
	)
	title._backdrop.call("queue_redraw")

	var cover: Rect2 = TitleScreen.compute_backdrop_cover_rect(Vector2(1280.0, 720.0), Vector2(16.0, 9.0))
	t.assert_gte(cover.size.x, 1280.0, "Cover rect width should fill 1280x720 view")
	t.assert_gte(cover.size.y, 720.0, "Cover rect height should fill 1280x720 view")
	t.assert_lte(cover.position.x, 0.001, "Cover rect should horizontally crop/center")
	t.assert_lte(cover.position.y, 0.001, "Cover rect should vertically crop/center")

	# Real asset lookup path: loaded iff available, never errors when absent.
	var loaded_tex: Texture2D = TacticalUiTheme.load_ui_texture(TitleScreen.TEX_BACKDROP_TITLE)
	t.assert_eq(
		title._title_backdrop_texture != null,
		loaded_tex != null,
		"TitleScreen hero texture presence should match resource availability"
	)
	if loaded_tex != null:
		t.assert_true(
			title._title_backdrop_texture is Texture2D,
			"Loaded title backdrop should be a Texture2D"
		)

	# Mission briefing panel exists and degrades gracefully with registry == null.
	t.assert_not_null(title._briefing_panel, "TitleScreen should build the mission briefing panel")
	t.assert_not_null(title._briefing_header_label, "Briefing header label should exist")
	t.assert_true(
		title._briefing_objective_label.text.contains("unavailable")
		or title._briefing_objective_label.text.contains("No mission"),
		"Briefing objective should show a safe fallback without registry data (got: '%s')" % title._briefing_objective_label.text
	)
	t.assert_false(
		title._briefing_commander_label.visible,
		"Commander line should stay hidden when no mission data is available"
	)

	_unmount_control(title)


# ---------------------------------------------------------------------------
# TitleScreen Mission Briefing Telegraphing
# ---------------------------------------------------------------------------

func _count_map_spawns_for_test(mdef: MapDef, faction: String) -> int:
	var count: int = 0
	if mdef == null:
		return count
	for spawn: Dictionary in mdef.spawns:
		if String(spawn.get("faction", "")).strip_edges().to_lower() == faction:
			count += 1
	return count


func _count_enemy_reinforcements_for_test(mdef: MapDef) -> int:
	var count: int = 0
	if mdef == null:
		return count
	for wave: Dictionary in mdef.reinforcements:
		var wave_faction: String = String(wave.get("faction", "")).strip_edges().to_lower()
		var raw_spawns: Variant = wave.get("spawns", [])
		if raw_spawns is Array:
			for raw_spawn: Variant in (raw_spawns as Array):
				if raw_spawn is Dictionary:
					var sp: Dictionary = raw_spawn as Dictionary
					var sp_faction: String = String(sp.get("faction", "")).strip_edges().to_lower()
					if sp_faction == "":
						sp_faction = wave_faction
					if sp_faction == "enemy":
						count += 1
	return count


func _select_title_map(t: TestContext, title: TitleScreen, map_id: String) -> bool:
	var idx: int = title._map_ids.find(map_id)
	t.assert_gte(float(idx), 0.0, "TitleScreen map list should include '%s'" % map_id)
	if idx < 0:
		return false
	title._map_selector.select(idx)
	title._map_selector.item_selected.emit(idx)
	t.assert_eq(title.get_selected_map_id(), map_id, "get_selected_map_id should update to '%s'" % map_id)
	t.assert_eq(title._selected_map_id, map_id, "_selected_map_id should update to '%s'" % map_id)
	return true


func _test_title_mission_briefing(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base + mod data packs should load without errors")
	if not errors.is_empty():
		return

	var title: TitleScreen = TitleScreen.new()
	_mount_control(title, t)
	title.configure(reg)

	t.assert_not_null(title._briefing_panel, "TitleScreen should build the mission briefing panel")
	t.assert_eq(title._briefing_header_label.text, "Border Crossing", "Briefing should be headed by the map name")
	t.assert_eq(title.get_selected_map_id(), "demo_skirmish", "TitleScreen should default to demo_skirmish")

	# Layout bounds: fixed compact width, wrapped labels, total columns fit inside 1280x720 margins.
	t.assert_lte(
		title._briefing_panel.custom_minimum_size.x,
		400.0,
		"Briefing panel width should be compact (<= 400px)"
	)
	t.assert_eq(
		title._briefing_panel.custom_minimum_size.x,
		TitleScreen.BRIEFING_PANEL_WIDTH,
		"Briefing panel should honor BRIEFING_PANEL_WIDTH"
	)
	var briefing_labels: Array[Label] = [
		title._briefing_objective_label,
		title._briefing_forces_label,
		title._briefing_threat_label,
		title._briefing_commander_label,
		title._briefing_reinforcements_label,
	]
	for lbl: Label in briefing_labels:
		t.assert_not_null(lbl, "Briefing line labels should be built")
		t.assert_eq(
			lbl.autowrap_mode,
			TextServer.AUTOWRAP_WORD_SMART,
			"Briefing labels should wrap long text"
		)
		t.assert_lte(
			lbl.custom_minimum_size.x,
			TitleScreen.BRIEFING_PANEL_WIDTH + 0.01,
			"Briefing label width should stay within the panel text column"
		)
	# 460+ menu column + 14px gap + 380px briefing column fits 1280px with 36px margins.
	t.assert_lte(
		TitleScreen.BRIEFING_PANEL_WIDTH + 500.0 + 14.0,
		1280.0 - 72.0,
		"Side-by-side menu + briefing columns should fit 1280px width with margins"
	)

	# 1. Rout map (demo_skirmish): labeled objective, force counts, no reinforcements, cutscene beats.
	var rout_def: MapDef = reg.get_map_def("demo_skirmish")
	t.assert_not_null(rout_def, "demo_skirmish MapDef should exist")
	if rout_def != null:
		var rout_player: int = _count_map_spawns_for_test(rout_def, "player")
		var rout_ally: int = _count_map_spawns_for_test(rout_def, "ally")
		var rout_enemy: int = _count_map_spawns_for_test(rout_def, "enemy")
		t.assert_eq(
			title._briefing_objective_label.text,
			String(rout_def.objective.get("label", "Rout all enemy forces")),
			"Rout map should show objective.label"
		)
		t.assert_eq(title._briefing_forces_label.text, str(rout_player), "Rout briefing should count your units")
		t.assert_eq(title._briefing_allies_label.visible, rout_ally > 0, "Allies are listed only when there are some")
		t.assert_eq(title._briefing_threat_label.text, str(rout_enemy), "Rout briefing should count the enemies")
		t.assert_false(title._briefing_commander_label.visible, "Rout map should hide commander line")
		t.assert_false(title._briefing_reinforcements_label.visible, "A map without waves should have no arrival row")

	# 2. Defeat boss map (ember_vale): boss name resolved via registry character (Captain Vael), 1 wave.
	if _select_title_map(t, title, "ember_vale"):
		var boss_def: MapDef = reg.get_map_def("ember_vale")
		t.assert_not_null(boss_def, "ember_vale MapDef should exist")
		if boss_def != null:
			var boss_player: int = _count_map_spawns_for_test(boss_def, "player")
			var boss_enemy: int = _count_map_spawns_for_test(boss_def, "enemy")
			var boss_reinf_enemy: int = _count_enemy_reinforcements_for_test(boss_def)
			t.assert_eq(
				title._briefing_objective_label.text,
				String(boss_def.objective.get("label", "")),
				"Boss map should show objective.label"
			)
			t.assert_true(
				title._briefing_commander_label.visible,
				"Defeat boss map should show commander line"
			)
			t.assert_true(
				title._briefing_commander_label.text.contains("Captain Vael"),
				"Commander line should resolve boss display name from registry character (got: '%s')" % title._briefing_commander_label.text
			)
			t.assert_true(
				title._briefing_reinforcements_label.text.contains("Turn 3"),
				"Boss map should say when reinforcements arrive (got: '%s')" % title._briefing_reinforcements_label.text
			)
			t.assert_eq(
				title._briefing_threat_label.text,
				"%d, then %d more" % [boss_enemy, boss_reinf_enemy],
				"Boss map should count initial and arriving enemies"
			)
			t.assert_eq(title._briefing_forces_label.text, str(boss_player), "Boss map should count your units")

	# 3. Survive turns map (highland_fortress): tag includes turn count, no reinforcements.
	if _select_title_map(t, title, "highland_fortress"):
		var survive_def: MapDef = reg.get_map_def("highland_fortress")
		t.assert_not_null(survive_def, "highland_fortress MapDef should exist")
		if survive_def != null:
			var survive_player: int = _count_map_spawns_for_test(survive_def, "player")
			var survive_enemy: int = _count_map_spawns_for_test(survive_def, "enemy")
			var survive_turns: int = int(survive_def.objective.get("turns", 0))
			t.assert_true(
				title._briefing_objective_label.text.contains(str(survive_turns)),
				"Survive objective label should mention turn count (got: '%s')" % title._briefing_objective_label.text
			)
			t.assert_eq(title._briefing_forces_label.text, str(survive_player), "Survive map should count your units")
			t.assert_false(title._briefing_commander_label.visible, "Survive map should hide commander line")
			t.assert_false(title._briefing_reinforcements_label.visible, "Survive map without waves has no arrival row")
			t.assert_eq(title._briefing_threat_label.text, str(survive_enemy), "Survive map should count the enemies")

	# 4. Seize map (glacier_keep): SEIZE tag, seize objective, reinforcement intel updates.
	if _select_title_map(t, title, "glacier_keep"):
		var seize_def: MapDef = reg.get_map_def("glacier_keep")
		t.assert_not_null(seize_def, "glacier_keep MapDef should exist")
		if seize_def != null:
			var seize_player: int = _count_map_spawns_for_test(seize_def, "player")
			var seize_enemy: int = _count_map_spawns_for_test(seize_def, "enemy")
			var seize_reinf: int = _count_enemy_reinforcements_for_test(seize_def)
			t.assert_true(
				title._briefing_objective_label.text.to_lower().contains("seize"),
				"Seize map objective should mention seizing (got: '%s')" % title._briefing_objective_label.text
			)
			t.assert_eq(title._briefing_forces_label.text, str(seize_player), "Seize map should count your units")
			t.assert_false(title._briefing_commander_label.visible, "Seize map should hide commander line")
			t.assert_true(
				title._briefing_reinforcements_label.text.contains("Turn 3"),
				"Seize map should say when its wave arrives (got: '%s')" % title._briefing_reinforcements_label.text
			)
			t.assert_eq(
				title._briefing_threat_label.text,
				"%d, then %d more" % [seize_enemy, seize_reinf],
				"Seize map should count initial and arriving enemies"
			)

	# 5. Synthetic MapDef coverage: auto labels, boss display_name/fallback, multiple waves, truncation.
	var rout_synth: MapDef = MapDef.from_dict({
		"id": "synth_rout",
		"name": "Synth Rout",
		"width": 6,
		"height": 6,
		"spawns": [
			{ "unit_id": "p1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "a1", "character_id": "lyra", "faction": "ally", "x": 2, "y": 1 },
			{ "unit_id": "e1", "character_id": "brigand_1", "faction": "enemy", "x": 3, "y": 1 },
		],
	})
	var rout_data: Dictionary = title._compute_briefing_data(rout_synth, "synth_rout")
	t.assert_eq(String(rout_data.get("type_tag", "")), "ROUT", "Synthetic rout tag")
	t.assert_eq(
		String(rout_data.get("objective_label", "")),
		"Rout all enemy forces",
		"Synthetic rout with empty label should auto-generate label"
	)
	t.assert_true(
		String(rout_data.get("forces_text", "")).contains("Player: 1")
		and String(rout_data.get("forces_text", "")).contains("Allied: 1")
		and String(rout_data.get("forces_text", "")).contains("Enemy: 1"),
		"Synthetic force counts should include player/ally/enemy"
	)
	t.assert_eq(String(rout_data.get("reinforcements_text", "")), "No reinforcements reported", "Synthetic no-reinforcements text")
	t.assert_eq(String(rout_data.get("cutscene_text", "")), "No briefing cutscene", "Synthetic no-cutscene text")
	t.assert_false(bool(rout_data.get("show_commander", true)), "Rout map hides commander")

	var boss_synth: MapDef = MapDef.from_dict({
		"id": "synth_boss",
		"name": "Synth Boss",
		"width": 6,
		"height": 6,
		"spawns": [
			{ "unit_id": "warlord_1", "character_id": "rowan", "faction": "enemy", "x": 4, "y": 4, "display_name": "Warlord Zog" },
		],
		"objective": { "type": "defeat_boss", "boss_id": "warlord_1", "label": "" },
		"reinforcements": [
			{
				"turn": 2,
				"phase": "enemy",
				"faction": "enemy",
				"spawns": [
					{ "unit_id": "r1", "character_id": "brigand_1", "faction": "enemy", "x": 1, "y": 1 },
					{ "unit_id": "r2", "character_id": "brigand_1", "faction": "enemy", "x": 2, "y": 1 },
				],
			},
			{
				"turn": 3,
				"phase": "",
				"faction": "enemy",
				"spawns": [
					{ "unit_id": "r3", "character_id": "brigand_1", "faction": "enemy", "x": 3, "y": 1 },
				],
			},
		],
		"intro_cutscene": [
			{ "kind": "narration", "text": "One beat." },
		],
	})
	var boss_data: Dictionary = title._compute_briefing_data(boss_synth, "synth_boss")
	t.assert_eq(String(boss_data.get("type_tag", "")), "DEFEAT BOSS", "Synthetic boss tag")
	t.assert_true(
		String(boss_data.get("objective_label", "")).to_lower().contains("defeat"),
		"Synthetic boss with empty label should auto-generate defeat objective"
	)
	t.assert_true(bool(boss_data.get("show_commander", false)), "Boss map should show commander")
	t.assert_true(
		String(boss_data.get("commander_text", "")).contains("Warlord Zog"),
		"Boss commander should prefer spawn display_name (got: '%s')" % String(boss_data.get("commander_text", ""))
	)
	t.assert_eq(
		String(boss_data.get("reinforcements_text", "")),
		"Reinforcements: Turn 2 (enemy), Turn 3 (enemy)",
		"Multiple reinforcement waves should format turns/phases cleanly"
	)
	t.assert_eq(int(boss_data.get("enemy_threat_total", 0)), 4, "Threat total should include enemy reinforcement spawns")
	t.assert_true(
		String(boss_data.get("threat_text", "")).contains("4 total (1 initial + 3 reinforcements)"),
		"Threat text should break down initial + reinforcement enemies (got: '%s')" % String(boss_data.get("threat_text", ""))
	)
	t.assert_eq(String(boss_data.get("cutscene_text", "")), "Briefing: 1 cutscene beat", "Singular beat wording")

	var boss_fallback_synth: MapDef = MapDef.from_dict({
		"id": "synth_boss_fallback",
		"name": "Synth Boss Fallback",
		"width": 4,
		"height": 4,
		"spawns": [
			{ "unit_id": "boss_x", "character_id": "missing_char", "faction": "enemy", "x": 2, "y": 2 },
		],
		"objective": { "type": "defeat_boss", "boss_id": "boss_x" },
	})
	var boss_fb_data: Dictionary = title._compute_briefing_data(boss_fallback_synth, "synth_boss_fallback")
	t.assert_true(
		String(boss_fb_data.get("commander_text", "")).contains("boss_x"),
		"Unresolvable boss should fall back to unit_id"
	)

	var survive_synth: MapDef = MapDef.from_dict({
		"id": "synth_survive",
		"name": "Synth Survive",
		"width": 4,
		"height": 4,
		"objective": { "type": "survive_turns", "turns": 5, "label": "" },
	})
	var survive_data: Dictionary = title._compute_briefing_data(survive_synth, "synth_survive")
	t.assert_eq(String(survive_data.get("type_tag", "")), "SURVIVE 5 TURNS", "Survive tag should include turns")
	t.assert_eq(String(survive_data.get("objective_label", "")), "Survive 5 turns", "Survive auto label should include turns")

	var seize_synth: MapDef = MapDef.from_dict({
		"id": "synth_seize",
		"name": "Synth Seize",
		"width": 4,
		"height": 4,
		"objective": { "type": "seize", "tile_x": 3, "tile_y": 2, "label": "" },
	})
	var seize_data: Dictionary = title._compute_briefing_data(seize_synth, "synth_seize")
	t.assert_eq(String(seize_data.get("type_tag", "")), "SEIZE", "Seize tag")
	t.assert_eq(String(seize_data.get("objective_label", "")), "Seize the objective", "Seize auto label")

	var long_label: String = "Defend the ancient bridge against the endless siege horde while protecting every scholar, villager, and caravan wagon crossing at dawn"
	var long_synth: MapDef = MapDef.from_dict({
		"id": "synth_long",
		"name": "Synth Long",
		"width": 4,
		"height": 4,
		"objective": { "type": "rout", "label": long_label },
	})
	var long_data: Dictionary = title._compute_briefing_data(long_synth, "synth_long")
	t.assert_lte(
		float(String(long_data.get("objective_label", "")).length()),
		float(TitleScreen.BRIEFING_MAX_OBJECTIVE_CHARS),
		"Very long objective labels should be truncated to the briefing limit"
	)
	t.assert_true(
		String(long_data.get("objective_label", "")).ends_with("…"),
		"Truncated objective labels should end with an ellipsis"
	)
	title._apply_briefing_data(long_data)
	t.assert_lte(
		float(title._briefing_objective_label.text.length()),
		float(TitleScreen.BRIEFING_MAX_OBJECTIVE_CHARS),
		"Applied long objective label should remain within truncation bound"
	)

	var null_data: Dictionary = title._compute_briefing_data(null, "missing_map")
	t.assert_true(
		String(null_data.get("objective_label", "")).contains("unavailable"),
		"Missing map data should degrade to unavailable objective text"
	)
	t.assert_false(bool(null_data.get("show_commander", true)), "Missing map data should hide commander line")

	# Re-selecting a real map should restore briefing content after synthetic checks.
	if _select_title_map(t, title, "demo_skirmish"):
		t.assert_eq(title._briefing_objective_label.text, "Rout all enemy forces", "Selection change should refresh objective label")

	_unmount_control(title)


func _test_title_briefing_progress_and_fog(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base + mod data packs should load without errors for progress/fog briefing test")
	if not errors.is_empty():
		return

	var progress: ProgressManager = ProgressManager.new()
	progress.record_result("demo_skirmish", true, 7, "A", "normal")
	progress.record_result("demo_skirmish", true, 9, "B", "normal")

	var title: TitleScreen = TitleScreen.new()
	_mount_control(title, t)
	title.configure(reg, progress)
	t.assert_eq(title._progress, progress, "configure(registry, progress) should store progress reference")
	t.assert_not_null(title._briefing_status_label, "Briefing status label should be built")
	t.assert_not_null(title._briefing_fog_label, "Briefing fog label should be built")

	# Cleared map shows clear status / best rank / best turns / clears.
	if _select_title_map(t, title, "demo_skirmish"):
		t.assert_eq(
			title._briefing_status_label.text,
			"Rank A, 7 turns, 2 clears",
			"Cleared map briefing should show best rank/turns/clear count"
		)
		t.assert_true(title._briefing_status_label.visible, "Cleared status label should be visible")
		t.assert_false(title._briefing_fog_label.visible, "Non-fog map should hide fog indicator")
		t.assert_eq(title._briefing_fog_label.text, "", "Non-fog map should clear fog indicator text")

	# Uncleared map shows 'Not yet cleared' and updates when selection changes.
	if _select_title_map(t, title, "ember_vale"):
		t.assert_eq(
			title._briefing_status_label.text,
			"Not cleared yet",
			"Uncleared map briefing should show Not cleared yet"
		)
		t.assert_false(title._briefing_fog_label.visible, "Non-fog ember_vale hides fog indicator")

	# Real fog-of-war map if present in registry (nightwatch campaign) shows fog indicator.
	var fog_map_id: String = ""
	for map_id: String in title._map_ids:
		var map_def: MapDef = reg.get_map_def(map_id)
		if map_def != null and map_def.fog_of_war:
			fog_map_id = map_id
			break
	if fog_map_id != "":
		if _select_title_map(t, title, fog_map_id):
			t.assert_true(title._briefing_fog_label.visible, "Fog map should show FOG OF WAR indicator")
			t.assert_true(
				title._briefing_fog_label.text.to_lower().contains("hidden"),
				"Fog note should explain hidden enemies until scouted"
			)
			t.assert_eq(
				title._briefing_status_label.text,
				"Not cleared yet",
				"Fog map with no progress record shows Not cleared yet"
			)
		# Switching back restores cleared status and hides fog indicator.
		if _select_title_map(t, title, "demo_skirmish"):
			t.assert_eq(
				title._briefing_status_label.text,
				"Rank A, 7 turns, 2 clears",
				"Selection change back to cleared map restores clear status"
			)
			t.assert_false(title._briefing_fog_label.visible, "Selection change hides fog indicator")
			t.assert_eq(title._briefing_fog_label.text, "", "Fog text cleared after leaving fog map")

	# Synthetic fog MapDef always exercises fog detection + display even if mod map absent.
	var fog_synth: MapDef = MapDef.from_dict({
		"id": "synth_fog",
		"name": "Synth Fog",
		"width": 6,
		"height": 6,
		"fog_of_war": true,
		"spawns": [
			{ "unit_id": "p1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "e1", "character_id": "brigand_1", "faction": "enemy", "x": 4, "y": 4 },
		],
		"objective": { "type": "rout", "label": "Scout the marsh" },
	})
	var fog_data: Dictionary = title._compute_briefing_data(fog_synth, "synth_fog")
	t.assert_true(bool(fog_data.get("fog_enabled", false)), "fog_of_war MapDef should enable fog briefing note")
	t.assert_true(
		String(fog_data.get("fog_text", "")).contains("FOG OF WAR"),
		"Synthetic fog data should contain FOG OF WAR text"
	)
	title._apply_briefing_data(fog_data)
	t.assert_true(title._briefing_fog_label.visible, "Applied fog data should show fog label")
	t.assert_true(title._briefing_fog_label.text.contains("hidden"), "Applied fog row should explain the fog")

	var no_fog_synth: MapDef = MapDef.from_dict({
		"id": "synth_no_fog",
		"name": "Synth No Fog",
		"width": 4,
		"height": 4,
		"fog_of_war": false,
	})
	var no_fog_data: Dictionary = title._compute_briefing_data(no_fog_synth, "synth_no_fog")
	t.assert_false(bool(no_fog_data.get("fog_enabled", true)), "fog_of_war false should disable fog note")
	title._apply_briefing_data(no_fog_data)
	t.assert_false(title._briefing_fog_label.visible, "Applied non-fog data hides fog label")
	t.assert_eq(title._briefing_fog_label.text, "", "Applied non-fog data clears fog text")

	# Null progress fallback degrades gracefully to 'Not yet cleared' and still supports fog note.
	title.configure(reg, null)
	t.assert_null(title._progress, "configure(registry, null) should clear progress reference")
	if _select_title_map(t, title, "demo_skirmish"):
		t.assert_eq(
			title._briefing_status_label.text,
			"Not cleared yet",
			"Null progress should show Not cleared yet for previously cleared map"
		)
		t.assert_true(title._briefing_status_label.visible, "Status label should remain visible without progress")
		t.assert_false(title._briefing_fog_label.visible, "Non-fog map keeps fog hidden without progress")
	if fog_map_id != "":
		if _select_title_map(t, title, fog_map_id):
			t.assert_true(title._briefing_fog_label.visible, "Fog indicator should still show when progress is null")
			t.assert_true(title._briefing_fog_label.text.contains("hidden"), "Fog text still present without progress")
	if _select_title_map(t, title, "ember_vale"):
		t.assert_eq(title._briefing_status_label.text, "Not cleared yet", "Null progress uncleared fallback")

	# Briefing layout bounds/wrap remain clean at 1280x720 with status + fog lines.
	for detail_lbl: Label in [title._briefing_status_label, title._briefing_fog_label]:
		t.assert_eq(
			detail_lbl.autowrap_mode,
			TextServer.AUTOWRAP_WORD_SMART,
			"Progress/fog briefing labels should wrap long text"
		)
		t.assert_lte(
			detail_lbl.custom_minimum_size.x,
			TitleScreen.BRIEFING_PANEL_WIDTH + 0.01,
			"Progress/fog labels should stay within briefing text column width"
		)
	t.assert_lte(
		title._briefing_panel.custom_minimum_size.x,
		400.0,
		"Briefing panel should stay compact with progress/fog lines"
	)
	var briefing_min_size: Vector2 = title._briefing_panel.get_combined_minimum_size()
	t.assert_lte(briefing_min_size.x, 400.0, "Briefing panel minimum width should fit compact column")
	t.assert_lte(briefing_min_size.y, 720.0 - 2.0 * TitleScreen.PAGE_MARGIN, "Briefing panel minimum height should fit 1280x720 layout")
	t.assert_lte(
		TitleScreen.BRIEFING_PANEL_WIDTH + 500.0 + 14.0,
		1280.0 - 72.0,
		"Menu + briefing columns still fit 1280x720 width"
	)

	_unmount_control(title)

func _test_unit_inspect_support_bonds(t: TestContext) -> void:
	var registry: DataRegistry = DataRegistry.new()
	var errors: Array[String] = registry.load_all()
	t.assert_empty(errors, "Registry should load all base/mod packs without errors")
	if not errors.is_empty():
		return
	var state: BattleState = BattleState.new()
	state.setup(registry, "demo_skirmish")
	var unit: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(unit, "player_1 should exist on demo_skirmish")
	if unit == null:
		return

	var panel: UnitInspectPanel = UnitInspectPanel.new()
	_mount_control(panel, t)
	panel.configure(unit, registry, false)
	t.assert_not_null(panel._bonds_row, "Inspect panel should build support bonds row")
	t.assert_not_null(panel._bonds_flow, "Inspect panel should build support bonds flow")
	t.assert_false(panel._bonds_row.visible, "Bonds row hidden until set_support_bonds is populated")
	t.assert_eq(panel.get_displayed_bonds_text(), "", "Empty bonds helper returns empty string")

	var bonds: Array[Dictionary] = [
		{ "partner_id": "lyra", "points": 50, "rank": "B" },
		{ "partner_id": "maren", "points": 10 },
	]
	panel.set_support_bonds(bonds)
	t.assert_true(panel._bonds_row.visible, "Bonds row visible when bonds are populated")
	t.assert_eq(panel._bonds_flow.get_child_count(), 2, "One bond chip per entry")
	t.assert_eq(
		panel.get_displayed_bonds_text(),
		"Bonds: Lyra [B] • Maren (10)",
		"Bonds helper should resolve partner names and format rank or fallback points"
	)
	var chip_texts: Array[String] = []
	_collect_label_texts(panel._bonds_flow, chip_texts)
	t.assert_true(chip_texts.has("Lyra [B]"), "Lyra chip should show resolved name and rank")
	t.assert_true(chip_texts.has("Maren (10)"), "Maren chip should show points when rank is empty")
	if panel._bonds_flow.get_child_count() > 0:
		var first_lbl: Label = panel._bonds_flow.get_child(0) as Label
		t.assert_not_null(first_lbl, "A bond should be a line of text")
		if first_lbl != null:
			t.assert_eq(
				first_lbl.get_theme_color("font_color"), TacticalUiTheme.BONE, "Bonds should use the normal text colour"
			)

	# Explicit partner_name overrides registry lookup.
	var explicit_bonds: Array[Dictionary] = [
		{ "partner_id": "rowan", "partner_name": "Captain Rowan", "points": 30, "rank": "C" },
	]
	panel.set_support_bonds(explicit_bonds)
	t.assert_eq(
		panel.get_displayed_bonds_text(),
		"Bonds: Captain Rowan [C]",
		"Explicit partner_name should be preserved"
	)

	# Empty array hides row and clears chips.
	panel.set_support_bonds([] as Array[Dictionary])
	t.assert_false(panel._bonds_row.visible, "Empty bonds array hides bonds row")
	t.assert_eq(panel._bonds_flow.get_child_count(), 0, "Empty bonds array clears chips")
	t.assert_eq(panel.get_displayed_bonds_text(), "", "Empty bonds array clears helper text")

	# Reconfiguring clears previously set bonds until populated again.
	panel.set_support_bonds(bonds)
	t.assert_true(panel._bonds_row.visible, "Bonds row visible before reconfigure")
	panel.configure(unit, registry, false)
	t.assert_false(panel._bonds_row.visible, "configure() hides old bonds row")
	t.assert_eq(panel._bonds_flow.get_child_count(), 0, "configure() clears old bond chips")
	t.assert_eq(panel.get_displayed_bonds_text(), "", "configure() clears displayed bonds text")

	panel.configure(null, registry, false)
	t.assert_false(panel._bonds_row.visible, "Empty inspect state leaves bonds row hidden")
	_unmount_control(panel)


## What a settings row of the menu shows, as "name: value".
func _shown_setting(setting: Button) -> String:
	var texts: PackedStringArray = PackedStringArray()
	for cell: Node in setting.find_children("*", "Label", true, false):
		texts.append((cell as Label).text)
	return ": ".join(texts)


func _test_pause_skip_seen_toggle(t: TestContext) -> void:
	var router: InputRouter = InputRouter.new()
	var menu: PauseControlsMenu = PauseControlsMenu.new()
	_mount_control(menu, t)
	menu.configure(router, true)

	var skip_events: Array[bool] = []
	menu.skip_seen_cutscenes_toggled.connect(func(enabled: bool) -> void:
		skip_events.append(enabled)
	)
	t.assert_not_null(menu._skip_seen_btn, "Pause menu should build a Skip Seen cutscenes settings button")
	t.assert_false(menu.is_skip_seen_cutscenes_enabled(), "Skip seen cutscenes defaults to OFF")
	t.assert_eq(_shown_setting(menu._skip_seen_btn), "Skip seen cutscenes: Off", "Skip Seen button default label")
	t.assert_true(menu._focus_ring.has(menu._skip_seen_btn), "Focus ring should include Skip Seen button")
	t.assert_true(menu._settings_rows.is_ancestor_of(menu._cutscenes_row), "Cutscene settings row stays in the settings list")
	t.assert_true(menu._cutscenes_row.is_ancestor_of(menu._skip_seen_btn), "Skip Seen sits next to Cutscenes toggle")
	t.assert_true(menu._cutscenes_row.is_ancestor_of(menu._cutscenes_btn), "The Cutscenes toggle is in the same row")

	menu._skip_seen_btn.pressed.emit()
	t.assert_true(menu.is_skip_seen_cutscenes_enabled(), "Clicking Skip Seen toggles ON")
	t.assert_eq(_shown_setting(menu._skip_seen_btn), "Skip seen cutscenes: On", "Skip Seen button label updates ON")
	t.assert_eq(skip_events, [true] as Array[bool], "skip_seen_cutscenes_toggled emits true")
	t.assert_true(menu._status_label.text.to_lower().contains("skip"), "Status text updates on skip toggle")

	menu._skip_seen_btn.pressed.emit()
	t.assert_false(menu.is_skip_seen_cutscenes_enabled(), "Clicking Skip Seen toggles OFF")
	t.assert_eq(_shown_setting(menu._skip_seen_btn), "Skip seen cutscenes: Off", "Skip Seen button label updates OFF")
	t.assert_eq(skip_events, [true, false] as Array[bool], "skip_seen_cutscenes_toggled emits false")

	menu.set_skip_seen_cutscenes(true)
	t.assert_true(menu.is_skip_seen_cutscenes_enabled(), "set_skip_seen_cutscenes updates state")
	t.assert_eq(_shown_setting(menu._skip_seen_btn), "Skip seen cutscenes: On", "set_skip_seen_cutscenes updates button label")
	t.assert_eq(skip_events.size(), 2, "set_skip_seen_cutscenes must not emit signal")
	menu.set_skip_seen_cutscenes(false)

	var panel_min: Vector2 = menu._panel.get_combined_minimum_size()
	t.assert_lte(panel_min.x, 1280.0 - 48.0, "Pause panel with Skip Seen control fits 1280 width")
	t.assert_lte(panel_min.y, 720.0 - 48.0, "Pause panel with Skip Seen control fits 720 height")

	_unmount_control(menu)
	router.free()

