extends RefCounted
## End-to-end headless SceneTree UI & controller flow integration tests for src/main.gd.
## Mounts scenes/main.tscn onto SceneTree.root synchronously, drives live UI/controller flows,
## and detaches/frees all mounted nodes + deletes any temporary suspend saves cleanly.

const MAIN_SCENE_PATH: String = "res://scenes/main.tscn"
const MainScript := preload("res://src/main.gd")

const EXPECTED_MAPS: PackedStringArray = [
	"demo_skirmish",
	"ember_vale",
	"desert_canyon",
	"highland_fortress",
	"border_citadel",
	"frostspire_pass",
	"glacier_keep",
	"armory_trials",
	"trial_blitz",
	"trial_last_stand",
	"trial_vanguard_seize",
	"trial_iron_gauntlet",
]


func run_tests(t: TestContext) -> void:
	SaveManager.delete_suspend_save()

	t.run_case("boot_title_screen_and_start_all_maps", func() -> void:
		_test_boot_title_screen_and_start_all_maps(t)
	)
	t.run_case("inspect_panel_class_change_and_cleanup", func() -> void:
		_test_inspect_panel_class_change_and_cleanup(t)
	)
	t.run_case("suspend_save_and_continue_flow", func() -> void:
		_test_suspend_save_and_continue_flow(t)
	)
	t.run_case("action_menu_swap_and_cancel_reverts_move_cleanly", func() -> void:
		_test_action_menu_swap_and_cancel_reverts_move_cleanly(t)
	)
	t.run_case("ui_stack_zero_orphan_screen_leaks", func() -> void:
		_test_ui_stack_zero_orphan_screen_leaks(t)
	)
	t.run_case("minimap_syncs_and_click_navigates_cursor", func() -> void:
		_test_minimap_sync_and_click_navigation(t)
	)
	t.run_case("cinematic_wiring_objective_hud_reinforcements_and_ambience", func() -> void:
		_test_cinematic_wiring_and_objective_hud(t)
	)
	t.run_case("difficulty_progress_music_settings_and_fog_wiring", func() -> void:
		_test_difficulty_progress_music_settings_and_fog_wiring(t)
	)
	t.run_case("seize_move_victory_exits_busy_and_rollback_restores_music", func() -> void:
		_test_seize_move_victory_and_rollback_music(t)
	)
	t.run_case("wave4_staff_heal_formation_prep_combat_log_and_av_settings", func() -> void:
		_test_wave4_staff_heal_formation_prep_combat_log_and_av_settings(t)
	)
	t.run_case("wave5_campaign_convoy_mod_manager_badges_and_assists", func() -> void:
		_test_wave5_campaign_convoy_mod_manager_badges_and_assists(t)
	)
	t.run_case("wave6_convoy_loadout_replay_browser_assist_overlay_and_telegraph", func() -> void:
		_test_wave6_convoy_loadout_replay_browser_assist_overlay_and_telegraph(t)
	)
	t.run_case("wave7_support_bonds_campaign_sync_inspect_and_skip_seen_cutscenes", func() -> void:
		_test_wave7_support_bonds_campaign_sync_inspect_and_skip_seen_cutscenes(t)
	)

	SaveManager.delete_suspend_save()
	t.assert_false(
		SaveManager.has_suspend_save(),
		"Temporary suspend save should be cleaned up after suite completes"
	)


func _mount_main(t: TestContext) -> MainScript:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
	if tree == null or tree.root == null:
		return null

	var packed: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	t.assert_not_null(packed, "Failed to load res://scenes/main.tscn")
	if packed == null:
		return null

	var main: MainScript = packed.instantiate() as MainScript
	t.assert_not_null(main, "Instantiated scenes/main.tscn must use src/main.gd")
	if main == null:
		return null

	tree.root.add_child(main)
	# SceneTree._initialize() runs before root propagates NOTIFICATION_READY,
	# so trigger Main._ready() synchronously when running inside test_runner.gd.
	if not main.is_node_ready() and main._registry == null:
		main._ready()
		if main._input_router != null and not main._input_router.is_node_ready():
			main._input_router._ready()
	if main._presenter != null:
		main._presenter.fast_mode = true
	return main


func _unmount_main(main: MainScript) -> void:
	if main == null or not is_instance_valid(main):
		return
	var parent: Node = main.get_parent()
	if parent != null:
		parent.remove_child(main)
	main.free()


func _test_boot_title_screen_and_start_all_maps(t: TestContext) -> void:
	SaveManager.delete_suspend_save()
	var main: MainScript = _mount_main(t)
	if main == null:
		return

	# Verify initial TitleScreen boot state
	t.assert_eq(main._mode, MainScript.Mode.TITLE, "Main should boot into Mode.TITLE")
	t.assert_false(main._hud.visible, "BattleHud should be hidden on TitleScreen")
	t.assert_eq(main._ui_stack.depth(), 1, "UiStack should have depth 1 on boot (TitleScreen)")
	t.assert_eq(main._ui_stack.get_child_count(), 1, "UiStack should have 1 child screen on boot")
	t.assert_not_null(main._active_title_screen, "_active_title_screen should be populated on boot")
	t.assert_true(
		main._ui_stack.top_screen() is TitleScreen,
		"Top UiStack screen on boot should be a TitleScreen"
	)
	t.assert_eq(
		main._ui_stack.top_screen(),
		main._active_title_screen,
		"Top UiStack screen should match _active_title_screen"
	)
	t.assert_eq(
		main._active_title_screen.get_selected_map_id(),
		"demo_skirmish",
		"TitleScreen should default to selecting 'demo_skirmish'"
	)

	# Verify all 5 base + mod maps are registered on TitleScreen
	var title_maps: Array[String] = main._active_title_screen._map_ids
	for expected_map: String in EXPECTED_MAPS:
		t.assert_true(
			title_maps.has(expected_map),
			"TitleScreen should list map '%s' (found: %s)" % [expected_map, str(title_maps)]
		)
	t.assert_gte(
		float(main._active_title_screen._map_selector.item_count),
		float(EXPECTED_MAPS.size()),
		"TitleScreen OptionButton should contain at least all 5 maps"
	)

	# Start every map synchronously and assert live battle state, BoardView sync & spawn counts
	for map_id: String in EXPECTED_MAPS:
		main._start_battle(map_id, true)
		main._presenter.fast_mode = true

		t.assert_eq(main._mode, MainScript.Mode.BROWSE, "Starting '%s' should enter Mode.BROWSE" % map_id)
		t.assert_true(main._hud.visible, "Starting '%s' should make BattleHud visible" % map_id)
		t.assert_eq(main._ui_stack.depth(), 0, "Starting '%s' should clear UiStack to depth 0" % map_id)
		t.assert_eq(main._ui_stack.get_child_count(), 0, "Starting '%s' should leave 0 UiStack children" % map_id)
		t.assert_null(main._active_title_screen, "_active_title_screen should be cleared after starting '%s'" % map_id)
		t.assert_not_null(main._state, "_state should be initialized for '%s'" % map_id)
		t.assert_eq(main._state.map_id, map_id, "_state.map_id should equal '%s'" % map_id)

		var map_def: MapDef = main._registry.get_map_def(map_id)
		t.assert_not_null(map_def, "Registry should contain MapDef for '%s'" % map_id)
		if map_def != null:
			t.assert_eq(
				main._state.units.size(),
				map_def.spawns.size(),
				"Total spawned units on '%s' should match MapDef.spawns.size()" % map_id
			)
			t.assert_eq(
				main._board._unit_views.size(),
				map_def.spawns.size(),
				"BoardView should create 1 UnitView per spawned unit on '%s'" % map_id
			)

			var expected_by_faction: Dictionary = {}
			for spawn_entry: Dictionary in map_def.spawns:
				var fac: String = String(spawn_entry.get("faction", ""))
				expected_by_faction[fac] = int(expected_by_faction.get(fac, 0)) + 1

			for fac_key: Variant in expected_by_faction.keys():
				var fac: String = String(fac_key)
				var actual_count: int = main._state.get_faction_units(fac, true).size()
				t.assert_eq(
					actual_count,
					int(expected_by_faction[fac]),
					"Map '%s' faction '%s' alive unit count should match spawns" % [map_id, fac]
				)

	_unmount_main(main)
	SaveManager.delete_suspend_save()


func _test_inspect_panel_class_change_and_cleanup(t: TestContext) -> void:
	SaveManager.delete_suspend_save()
	var main: MainScript = _mount_main(t)
	if main == null:
		return

	main._start_battle("demo_skirmish", true)
	main._presenter.fast_mode = true

	var p1: UnitInstance = main._state.get_unit("player_1")
	t.assert_not_null(p1, "player_1 should exist in demo_skirmish")
	if p1 == null:
		_unmount_main(main)
		return

	t.assert_eq(p1.active_class_id, "vanguard", "player_1 should start in class 'vanguard'")

	# Open inspect panel on player_1
	main._open_inspect_panel("player_1")
	t.assert_eq(main._ui_stack.depth(), 1, "Opening UnitInspectPanel should push 1 screen onto UiStack")
	t.assert_eq(main._ui_stack.get_child_count(), 1, "UiStack should have 1 child while inspect panel is open")
	t.assert_not_null(main._active_inspect_panel, "_active_inspect_panel should be non-null when open")
	t.assert_true(
		main._ui_stack.top_screen() is UnitInspectPanel,
		"Top screen should be UnitInspectPanel"
	)
	t.assert_eq(main._ui_stack.top_screen(), main._active_inspect_panel)
	t.assert_true(
		main._active_inspect_panel._class_change_panel.visible,
		"Class change controls should be visible for an actionable player unit"
	)
	t.assert_eq(
		main._active_inspect_panel._class_badge_label.text,
		"Vanguard",
		"Inspect panel should display current class badge 'Vanguard'"
	)

	# Re-opening while already open should be a no-op (no duplicate screen pushed)
	main._open_inspect_panel("player_1")
	t.assert_eq(main._ui_stack.depth(), 1, "Repeated _open_inspect_panel should not duplicate screens")

	# Trigger class change through Main controller handler
	main._on_inspect_class_change("player_1", "cavalier")
	var p1_after_change: UnitInstance = main._state.get_unit("player_1")
	t.assert_eq(
		p1_after_change.active_class_id,
		"cavalier",
		"player_1 active_class_id should update to 'cavalier'"
	)
	t.assert_eq(
		p1_after_change.get_movement_type(main._registry),
		"cavalry",
		"player_1 movement type should reflect 'cavalier' class"
	)
	t.assert_eq(
		main._active_inspect_panel._class_badge_label.text,
		"Cavalier",
		"Inspect panel should live-refresh class badge to 'Cavalier'"
	)

	# Close inspect panel and verify clean teardown
	main._close_inspect_panel()
	t.assert_eq(main._ui_stack.depth(), 0, "Closing UnitInspectPanel should return UiStack depth to 0")
	t.assert_eq(main._ui_stack.get_child_count(), 0, "Closing UnitInspectPanel should leave 0 UiStack children")
	t.assert_null(main._active_inspect_panel, "_active_inspect_panel should be null after close")

	# Rollback via Main controller and verify original class is restored
	t.assert_true(main._state.can_rollback(), "BattleState should be able to rollback class change")
	main._request_rollback()
	var p1_after_rollback: UnitInstance = main._state.get_unit("player_1")
	t.assert_eq(
		p1_after_rollback.active_class_id,
		"vanguard",
		"Rollback should restore player_1 active_class_id back to 'vanguard'"
	)
	t.assert_eq(main._mode, MainScript.Mode.BROWSE, "Mode should remain Mode.BROWSE after rollback")

	_unmount_main(main)
	SaveManager.delete_suspend_save()


func _test_suspend_save_and_continue_flow(t: TestContext) -> void:
	SaveManager.delete_suspend_save()
	t.assert_false(SaveManager.has_suspend_save(), "Suspend save should not exist before test starts")

	var main: MainScript = _mount_main(t)
	if main == null:
		return

	main._start_battle("demo_skirmish", true)
	main._presenter.fast_mode = true

	var p1: UnitInstance = main._state.get_unit("player_1")
	t.assert_not_null(p1, "player_1 should exist in demo_skirmish")
	if p1 == null:
		_unmount_main(main)
		return

	var orig_pos: Vector2i = p1.pos
	var moved_pos: Vector2i = Vector2i(9, 9)
	t.assert_ne(moved_pos, orig_pos, "Move target should differ from starting tile")

	var path: Array[Vector2i] = main._state.find_move_path("player_1", moved_pos)
	t.assert_gte(float(path.size()), 2.0, "player_1 should have a valid move path to (9, 9)")
	var move_res: Dictionary = main._state.execute(BattleCommand.move("player_1", path))
	t.assert_true(bool(move_res.get("ok", false)), "BattleCommand.move for player_1 should succeed")
	t.assert_eq(main._state.get_unit("player_1").pos, moved_pos, "player_1 should be at moved_pos before suspend")

	# Open pause menu and trigger Save & Suspend
	main._open_pause_menu(true)
	t.assert_eq(main._ui_stack.depth(), 1, "Pause menu should push 1 screen onto UiStack")
	t.assert_not_null(main._active_pause_menu, "_active_pause_menu should be active")
	t.assert_eq(main._ui_stack.top_screen(), main._active_pause_menu)

	main._on_pause_suspend_save()

	t.assert_eq(main._mode, MainScript.Mode.TITLE, "Suspend save should return cleanly to Mode.TITLE")
	t.assert_false(main._hud.visible, "BattleHud should be hidden on TitleScreen after suspend save")
	t.assert_eq(main._ui_stack.depth(), 1, "UiStack should hold only TitleScreen after suspend save")
	t.assert_eq(main._ui_stack.get_child_count(), 1, "UiStack should have 1 child after suspend save")
	t.assert_null(main._active_pause_menu, "_active_pause_menu should be cleared after returning to title")
	t.assert_true(SaveManager.has_suspend_save(), "SaveManager.has_suspend_save() should be true after suspend")
	t.assert_not_null(main._active_title_screen, "_active_title_screen should be active after suspend save")
	t.assert_true(
		main._active_title_screen._has_suspend_save,
		"TitleScreen should detect and display suspend save info"
	)
	t.assert_true(
		main._active_title_screen._continue_section.visible,
		"TitleScreen Continue Suspend Save section should be visible"
	)
	t.assert_true(
		main._active_title_screen._continue_button.visible,
		"TitleScreen Continue Suspend Save button should be visible"
	)
	t.assert_true(
		main._active_title_screen._continue_subtitle_label.text.contains("Border Crossing"),
		"TitleScreen suspend subtitle should display map name"
	)
	t.assert_true(
		main._active_title_screen._continue_subtitle_label.text.contains("Turn 1"),
		"TitleScreen suspend subtitle should display turn number"
	)

	# Continue from suspend save
	main._on_title_continue_save()
	main._presenter.fast_mode = true

	t.assert_eq(main._mode, MainScript.Mode.BROWSE, "Continuing suspend save should enter Mode.BROWSE")
	t.assert_true(main._hud.visible, "BattleHud should be visible after continuing suspend save")
	t.assert_eq(main._ui_stack.depth(), 0, "UiStack should be empty after continuing suspend save")
	t.assert_eq(main._ui_stack.get_child_count(), 0, "UiStack should have 0 children after continuing suspend save")
	t.assert_null(main._active_title_screen, "_active_title_screen should be cleared after continue")
	t.assert_eq(main._state.map_id, "demo_skirmish", "Resumed BattleState should restore map_id")

	var resumed_p1: UnitInstance = main._state.get_unit("player_1")
	t.assert_not_null(resumed_p1, "player_1 should exist in resumed state")
	if resumed_p1 != null:
		t.assert_eq(resumed_p1.pos, moved_pos, "Resumed player_1.pos should match moved position")
		t.assert_true(resumed_p1.has_moved, "Resumed player_1.has_moved should remain true")
	t.assert_not_null(main._board.get_unit_view("player_1"), "BoardView should rebuild player_1 view on resume")

	SaveManager.delete_suspend_save()
	t.assert_false(SaveManager.has_suspend_save(), "Suspend save should be deleted after cleanup")
	_unmount_main(main)


func _test_action_menu_swap_and_cancel_reverts_move_cleanly(t: TestContext) -> void:
	SaveManager.delete_suspend_save()
	var main: MainScript = _mount_main(t)
	if main == null:
		return

	main._start_battle("demo_skirmish", true)
	main._presenter.fast_mode = true

	var p1: UnitInstance = main._state.get_unit("player_1")
	t.assert_not_null(p1, "player_1 should exist in demo_skirmish")
	if p1 == null:
		_unmount_main(main)
		return

	var orig_pos: Vector2i = p1.pos
	var orig_weapon: ItemInstance = p1.get_equipped_weapon()
	t.assert_not_null(orig_weapon, "player_1 should start with an equipped weapon")
	var orig_weapon_id: String = orig_weapon.item_id if orig_weapon != null else ""
	t.assert_eq(orig_weapon_id, "iron_sword", "Rowan should start equipped with iron_sword")
	t.assert_gt(float(p1.bag.size()), 0.0, "Rowan should have a backup weapon in bag slot 0")
	var bag0_weapon_id: String = p1.bag[0].item_id
	t.assert_ne(bag0_weapon_id, orig_weapon_id, "Bag slot 0 weapon should differ from equipped weapon")

	# Select player_1, execute move synchronously, and open ActionMenu with pre-move undo depth recorded
	main._select_unit("player_1")
	var pre_depth: int = main._state.get_undo_depth()
	var dest_pos: Vector2i = Vector2i(9, 9)
	var path: Array[Vector2i] = main._state.find_move_path("player_1", dest_pos)
	t.assert_gte(float(path.size()), 2.0, "Valid move path should exist for player_1")

	var move_res: Dictionary = main._state.execute(BattleCommand.move("player_1", path))
	t.assert_true(bool(move_res.get("ok", false)), "Move command should succeed")
	main._board.sync_units(main._state, true)
	main._moved_before_action_menu = true
	main._pre_move_undo_depth = pre_depth
	main._cursor_tile = dest_pos
	main._board.set_cursor_tile(dest_pos)
	main._open_action_menu("player_1")

	t.assert_eq(main._mode, MainScript.Mode.ACTION_MENU, "Mode should be Mode.ACTION_MENU after move")
	t.assert_eq(main._ui_stack.depth(), 1, "ActionMenu should be on UiStack (depth 1)")
	t.assert_eq(main._state.get_unit("player_1").pos, dest_pos, "player_1 should stand at dest_pos")
	t.assert_true(main._state.get_unit("player_1").has_moved, "player_1.has_moved should be true after move")

	# Open Inventory from ActionMenu, perform free weapon swap, then close Inventory back to ActionMenu
	main._on_action_menu_selected("inventory")
	t.assert_eq(main._ui_stack.depth(), 2, "Opening InventoryPanel over ActionMenu should give depth 2")
	t.assert_not_null(main._active_inventory_panel, "_active_inventory_panel should be active")

	main._on_inv_equip_weapon(0)
	var p1_swapped: UnitInstance = main._state.get_unit("player_1")
	t.assert_eq(
		p1_swapped.get_equipped_weapon().item_id,
		bag0_weapon_id,
		"Free weapon swap should equip bag slot 0 weapon"
	)
	t.assert_false(p1_swapped.has_acted, "Free weapon swap must not end unit's turn")
	t.assert_eq(
		main._state.get_undo_depth(),
		pre_depth + 2,
		"Move + free weapon swap should push 2 undo snapshots"
	)

	main._on_inv_closed()
	t.assert_eq(main._ui_stack.depth(), 1, "Closing InventoryPanel should return to refreshed ActionMenu (depth 1)")
	t.assert_null(main._active_inventory_panel, "_active_inventory_panel should be null after closing")
	t.assert_not_null(main._active_action_menu, "_active_action_menu should remain active after inventory close")

	# Cancel ActionMenu — must rewind BOTH the free weapon swap AND the move!
	main._on_action_menu_cancelled()

	t.assert_eq(main._ui_stack.depth(), 0, "Cancelling ActionMenu should leave UiStack depth 0")
	t.assert_eq(main._ui_stack.get_child_count(), 0, "Cancelling ActionMenu should leave 0 UiStack children")
	t.assert_null(main._active_action_menu, "_active_action_menu should be null after cancel")
	t.assert_eq(main._mode, MainScript.Mode.UNIT_SELECTED, "Cancelling post-move ActionMenu should re-select unit")
	t.assert_eq(main._cursor_tile, orig_pos, "Cursor should snap back to original unit tile")
	t.assert_false(main._moved_before_action_menu, "_moved_before_action_menu flag should reset to false")
	t.assert_eq(main._pre_move_undo_depth, -1, "_pre_move_undo_depth should reset to -1")
	t.assert_eq(main._state.get_undo_depth(), pre_depth, "Undo depth should rewind all the way to pre_depth")

	var p1_reverted: UnitInstance = main._state.get_unit("player_1")
	t.assert_eq(p1_reverted.pos, orig_pos, "player_1 should revert all the way back to original position")
	t.assert_false(p1_reverted.has_moved, "player_1.has_moved should be reverted to false")
	t.assert_not_null(p1_reverted.get_equipped_weapon(), "player_1 should still have an equipped weapon after revert")
	if p1_reverted.get_equipped_weapon() != null:
		t.assert_eq(
			p1_reverted.get_equipped_weapon().item_id,
			orig_weapon_id,
			"Original equipped weapon should be restored after move+swap cancel"
		)
	t.assert_gt(float(p1_reverted.bag.size()), 0.0, "Bag should still contain original backup weapon")
	if not p1_reverted.bag.is_empty():
		t.assert_eq(
			p1_reverted.bag[0].item_id,
			bag0_weapon_id,
			"Bag slot 0 should be restored to original backup weapon"
		)

	_unmount_main(main)
	SaveManager.delete_suspend_save()


func _test_minimap_sync_and_click_navigation(t: TestContext) -> void:
	SaveManager.delete_suspend_save()
	var main: MainScript = _mount_main(t)
	if main == null:
		return

	main._start_battle("ember_vale", true)
	main._presenter.fast_mode = true

	t.assert_true(main._hud._minimap_panel.visible, "Minimap panel should be visible during battle")
	t.assert_eq(
		main._hud._minimap_title_label.text,
		"MAP 24×18",
		"Minimap title should reflect Ember Vale grid dimensions"
	)
	t.assert_eq(
		main._hud._minimap_canvas._grid_width,
		24,
		"Minimap canvas should cache grid width"
	)

	var target_tile: Vector2i = Vector2i(3, 4)
	t.assert_ne(main._cursor_tile, target_tile, "Cursor should start away from test target tile")
	main._hud._minimap_canvas.tile_clicked.emit(target_tile)
	t.assert_eq(main._cursor_tile, target_tile, "Minimap click should move board cursor to clicked tile")
	t.assert_eq(main._board.get_cursor_tile(), target_tile, "BoardView cursor should sync with minimap click")

	# Closing the minimap collapses the frame without hiding the panel.
	main._hud._minimap_toggle_btn.pressed.emit()
	t.assert_false(main._hud._minimap_frame.visible, "Minimap frame should collapse on toggle")
	main._hud._minimap_toggle_btn.pressed.emit()
	t.assert_true(main._hud._minimap_frame.visible, "Minimap frame should re-expand on second toggle")

	# Minimap clicks must be ignored while a blocking modal is open.
	main._open_inspect_panel("player_1")
	var modal_tile: Vector2i = Vector2i(8, 9)
	main._hud._minimap_canvas.tile_clicked.emit(modal_tile)
	t.assert_ne(main._cursor_tile, modal_tile, "Minimap click should be ignored while modal blocks board input")
	main._on_action_triggered("cancel")

	_unmount_main(main)
	SaveManager.delete_suspend_save()


func _test_cinematic_wiring_and_objective_hud(t: TestContext) -> void:
	SaveManager.delete_suspend_save()
	var main: MainScript = _mount_main(t)
	if main == null:
		return

	# Objective HUD syncs from BattleState.get_objective_summary() on battle start.
	main._start_battle("demo_skirmish", true)
	main._presenter.fast_mode = true
	t.assert_true(main._hud._objective_panel.visible, "Objective HUD panel should be visible during battle")
	var obj_summary: Dictionary = main._state.get_objective_summary()
	t.assert_eq(
		main._hud._objective_label.text,
		String(obj_summary.get("label", "")),
		"Objective HUD label should match BattleState objective summary"
	)
	t.assert_eq(
		main._hud._objective_progress_label.text,
		String(obj_summary.get("progress", "")),
		"Objective HUD progress should match BattleState objective summary"
	)

	# Biome ambience follows the map's backdrop/biome.
	t.assert_not_null(main._ambience, "Main should own an AmbienceLayer")
	if main._ambience != null:
		main._start_battle("frostspire_pass", true)
		t.assert_eq(main._ambience.get_current_biome(), "frost", "Frostspire map should switch ambience to frost")
		main._start_battle("desert_canyon", true)
		t.assert_eq(main._ambience.get_current_biome(), "desert", "Desert map should switch ambience to desert")
		main._start_battle("border_citadel", true)
		t.assert_eq(main._ambience.get_current_biome(), "citadel", "Citadel map should switch ambience to citadel")
		main._start_battle("demo_skirmish", true)

	# Reinforcement battle events surface a HUD banner.
	main._handle_battle_events_hud([
		{
			"type": "reinforcements_arrived",
			"turn": 2,
			"faction": "enemy",
			"unit_ids": ["reinforcement_1", "reinforcement_2"],
		} as Dictionary,
	])
	t.assert_true(main._hud._reinforcements_panel.visible, "Reinforcement banner should become visible")
	t.assert_true(
		main._hud._reinforcements_label.text.contains("REINFORCEMENTS"),
		"Reinforcement banner label should announce reinforcements"
	)
	t.assert_true(
		main._hud._reinforcements_label.text.contains("2"),
		"Reinforcement banner should include spawned unit count"
	)

	# Intro cutscene screen wiring: launch -> skip -> clean pop + BROWSE mode.
	var map_def: MapDef = main._registry.get_map_def("demo_skirmish")
	t.assert_not_null(map_def, "demo_skirmish MapDef should exist")
	if map_def != null:
		t.assert_gte(float(map_def.intro_cutscene.size()), 2.0, "demo_skirmish should have intro cutscene beats")
		main._launch_intro_cutscene(map_def, main._battle_session_id)
		t.assert_eq(main._mode, MainScript.Mode.BUSY, "Intro cutscene should hold Mode.BUSY")
		t.assert_not_null(main._active_cutscene_screen, "_active_cutscene_screen should be set")
		t.assert_eq(main._ui_stack.depth(), 1, "Intro cutscene should be on UiStack")
		t.assert_true(
			main._ui_stack.top_screen() is StoryCutsceneScreen,
			"Top screen should be StoryCutsceneScreen"
		)
		if main._active_cutscene_screen != null:
			main._active_cutscene_screen.request_skip()
		t.assert_null(main._active_cutscene_screen, "_active_cutscene_screen should clear after finish")
		t.assert_eq(main._ui_stack.depth(), 0, "Cutscene skip should pop screen cleanly")
		t.assert_eq(main._mode, MainScript.Mode.BROWSE, "Skipping intro cutscene should return to Mode.BROWSE")

	# Outro result summary respects objectives and allied/ally victory.
	main._start_battle("ember_vale", true)
	var ember_def: MapDef = main._registry.get_map_def("ember_vale")
	if ember_def != null:
		var boss_id: String = String(ember_def.objective.get("boss_id", ""))
		var boss_unit: UnitInstance = main._state.get_unit(boss_id)
		if boss_unit != null:
			boss_unit.alive = false
			boss_unit.hp = 0
	main._state.battle_over = true
	main._state.winner_faction = "ally"
	main._handle_battle_over()
	t.assert_true(main._hud._result_overlay.visible, "Battle result overlay should show in headless/fast mode")
	t.assert_eq(main._hud._result_title_label.text, "VICTORY", "Ally victory should display VICTORY")
	t.assert_true(
		main._hud._result_summary_label.text.contains("Captain Vael"),
		"Victory summary should derive from the map objective label"
	)
	t.assert_true(
		main._hud._result_summary_label.text.contains("Boss defeated"),
		"Victory summary should include objective progress"
	)

	# Rollback semantic action should still work from BATTLE_OVER.
	main._start_battle("demo_skirmish", true)
	main._presenter.fast_mode = true
	main._state.execute(BattleCommand.end_phase())
	main._mode = MainScript.Mode.BATTLE_OVER
	main._on_action_triggered("rollback")
	t.assert_ne(main._mode, MainScript.Mode.BATTLE_OVER, "Rollback action from BATTLE_OVER should rewind and leave BATTLE_OVER")

	_unmount_main(main)
	SaveManager.delete_suspend_save()


func _backup_user_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return { "exists": false, "bytes": PackedByteArray() }
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	var bytes: PackedByteArray = PackedByteArray()
	if f != null:
		bytes = f.get_buffer(f.get_length())
		f.close()
	return { "exists": true, "bytes": bytes }


func _restore_user_file(path: String, backup: Dictionary) -> void:
	if bool(backup.get("exists", false)):
		var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_buffer(backup.get("bytes", PackedByteArray()) as PackedByteArray)
			f.close()
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_difficulty_progress_music_settings_and_fog_wiring(t: TestContext) -> void:
	SaveManager.delete_suspend_save()
	var settings_backup: Dictionary = _backup_user_file(GameSettings.DEFAULT_SETTINGS_PATH)
	var progress_backup: Dictionary = _backup_user_file(ProgressManager.DEFAULT_PROGRESS_PATH)
	var main: MainScript = _mount_main(t)
	if main == null:
		_restore_user_file(GameSettings.DEFAULT_SETTINGS_PATH, settings_backup)
		_restore_user_file(ProgressManager.DEFAULT_PROGRESS_PATH, progress_backup)
		return

	# Music track selection follows map objective type.
	main._start_battle("demo_skirmish", true)
	main._presenter.fast_mode = true
	t.assert_not_null(main._music, "Main should own a MusicLayer")
	if main._music != null:
		t.assert_eq(main._music.get_current_track(), "battle", "Rout map should play battle track")
		main._start_battle("ember_vale", true)
		t.assert_eq(main._music.get_current_track(), "boss", "Defeat-boss map should play boss track")

	# Difficulty setting applies to newly spawned hostile units, not players.
	main._on_difficulty_changed("story")
	t.assert_eq(main._settings.difficulty_id, "story", "Difficulty handler should persist story setting")
	main._start_battle("demo_skirmish", true)
	t.assert_eq(main._state.difficulty_id, "story", "New battle should inherit selected difficulty")
	var enemies: Array[UnitInstance] = main._state.get_faction_units("enemy", true)
	t.assert_gt(float(enemies.size()), 0.0, "demo_skirmish should have enemies")
	if not enemies.is_empty():
		t.assert_true(
			enemies[0].difficulty_stat_mult < 1.0,
			"Story difficulty should scale hostile units below 1.0"
		)
	var players: Array[UnitInstance] = main._state.get_faction_units("player", true)
	if not players.is_empty():
		t.assert_eq(players[0].difficulty_stat_mult, 1.0, "Player units must not be difficulty-scaled")
	main._on_difficulty_changed("normal")

	# Settings handlers update GameSettings and live subsystems.
	main._on_cutscene_enabled_toggled(false)
	t.assert_false(main._settings.cutscenes_enabled, "Cutscene toggle should update settings")
	main._on_cutscene_enabled_toggled(true)
	main._on_music_enabled_toggled(false)
	t.assert_false(main._settings.music_enabled, "Music toggle should update settings")
	if main._music != null:
		t.assert_false(main._music.is_music_enabled(), "Music layer should honor disabled setting")
	main._on_music_enabled_toggled(true)
	main._on_animation_speed_changed(1.5)
	t.assert_true(
		absf(main._settings.animation_speed - 1.5) < 0.001,
		"Animation speed handler should persist speed"
	)
	main._on_animation_speed_changed(1.0)

	# Victory result records progress, computes rank, shows rank/detail, switches music.
	main._start_battle("ember_vale", true)
	var ember_def: MapDef = main._registry.get_map_def("ember_vale")
	if ember_def != null:
		var boss_id: String = String(ember_def.objective.get("boss_id", ""))
		var boss_unit: UnitInstance = main._state.get_unit(boss_id)
		if boss_unit != null:
			boss_unit.alive = false
			boss_unit.hp = 0
	main._state.battle_over = true
	main._state.winner_faction = "ally"
	main._handle_battle_over()
	t.assert_true(main._hud._result_rank_panel.visible, "Victory should show rank badge")
	t.assert_eq(main._hud._result_rank_label.text, "S", "Flawless fast victory should award S rank")
	t.assert_true(main._hud._result_detail_label.visible, "Victory should show result detail line")
	t.assert_true(
		main._hud._result_detail_label.text.contains("Difficulty: Normal"),
		"Result detail should show difficulty"
	)
	t.assert_true(main._progress.has_cleared("ember_vale"), "Victory should persist map clear record")
	if main._music != null:
		t.assert_eq(main._music.get_current_track(), "victory", "Victory should switch to victory music")

	# Title briefing reflects clear record and title music resumes.
	main._open_title_screen()
	if main._music != null:
		t.assert_eq(main._music.get_current_track(), "title", "Title screen should play title track")
	if main._active_title_screen != null:
		var title_idx: int = main._active_title_screen._map_ids.find("ember_vale")
		if title_idx >= 0:
			main._active_title_screen._map_selector.select(title_idx)
			main._active_title_screen._map_selector.item_selected.emit(title_idx)
		t.assert_true(
			main._active_title_screen._briefing_status_label.text.contains("Cleared"),
			"Title briefing should show cleared status from ProgressManager"
		)

	# Fog-of-war wiring on a fog-enabled map (nightwatch campaign).
	if main._registry.get_map_def("dusk_marsh") != null:
		main._start_battle("dusk_marsh", true)
		main._presenter.fast_mode = true
		t.assert_true(main._state.is_fog_enabled(), "dusk_marsh should enable core fog of war")
		t.assert_true(main._board.is_fog_enabled(), "BoardView should receive fog visibility")
		t.assert_gt(float(main._board.get_fog_overlay_child_count()), 0.0, "Fog overlay meshes should exist")
		t.assert_true(main._hud._objective_fog_label.visible, "Objective HUD should show FOG OF WAR tag")
		if main._hud._minimap_canvas != null and main._hud._minimap_canvas.has_method("is_fog_enabled"):
			t.assert_true(
				main._hud._minimap_canvas.is_fog_enabled(),
				"Minimap should enable fog rendering"
			)

	_unmount_main(main)
	SaveManager.delete_suspend_save()
	_restore_user_file(GameSettings.DEFAULT_SETTINGS_PATH, settings_backup)
	_restore_user_file(ProgressManager.DEFAULT_PROGRESS_PATH, progress_backup)


func _test_ui_stack_zero_orphan_screen_leaks(t: TestContext) -> void:
	SaveManager.delete_suspend_save()
	var main: MainScript = _mount_main(t)
	if main == null:
		return

	# Exercise TitleScreen -> Controls (PauseControlsMenu) -> Close back to TitleScreen
	t.assert_eq(main._ui_stack.depth(), 1, "TitleScreen should start at depth 1")
	main._on_title_controls_requested()
	t.assert_eq(main._ui_stack.depth(), 2, "Opening Controls over TitleScreen should give depth 2")
	t.assert_eq(main._ui_stack.get_child_count(), 2, "UiStack should have 2 children (Title + Controls)")
	main._on_action_triggered("cancel")
	t.assert_eq(main._ui_stack.depth(), 1, "Semantic cancel should pop Controls back to TitleScreen")
	t.assert_eq(main._ui_stack.get_child_count(), 1, "UiStack should have 1 child (TitleScreen)")
	t.assert_null(main._active_pause_menu, "_active_pause_menu should be null after closing from TitleScreen")

	main._start_battle("demo_skirmish", true)
	main._presenter.fast_mode = true

	t.assert_eq(main._ui_stack.depth(), 0, "UiStack should start at depth 0 in battle")
	t.assert_eq(main._ui_stack.get_child_count(), 0, "UiStack should start with 0 children in battle")

	for cycle: int in range(3):
		# 1. ActionMenu open & semantic cancel
		main._select_unit("player_1")
		main._open_action_menu("player_1")
		t.assert_eq(main._ui_stack.depth(), 1, "Cycle %d: ActionMenu depth == 1" % cycle)
		t.assert_eq(main._ui_stack.get_child_count(), 1, "Cycle %d: ActionMenu child_count == 1" % cycle)
		main._on_action_triggered("cancel")
		t.assert_eq(main._ui_stack.depth(), 0, "Cycle %d: ActionMenu closed depth == 0" % cycle)
		t.assert_eq(main._ui_stack.get_child_count(), 0, "Cycle %d: ActionMenu closed child_count == 0" % cycle)

		# 2. ActionMenu -> InventoryPanel open & close
		main._select_unit("player_1")
		main._open_action_menu("player_1")
		main._on_action_menu_selected("inventory")
		t.assert_eq(main._ui_stack.depth(), 2, "Cycle %d: ActionMenu+Inventory depth == 2" % cycle)
		t.assert_eq(main._ui_stack.get_child_count(), 2, "Cycle %d: ActionMenu+Inventory child_count == 2" % cycle)
		main._on_action_triggered("cancel")
		t.assert_eq(main._ui_stack.depth(), 1, "Cycle %d: Inventory closed depth == 1" % cycle)
		t.assert_eq(main._ui_stack.get_child_count(), 1, "Cycle %d: Inventory closed child_count == 1" % cycle)
		main._on_action_menu_cancelled()
		t.assert_eq(main._ui_stack.depth(), 0, "Cycle %d: ActionMenu after Inventory depth == 0" % cycle)
		t.assert_eq(main._ui_stack.get_child_count(), 0, "Cycle %d: ActionMenu after Inventory child_count == 0" % cycle)

		# 3. UnitInspectPanel open & close
		main._open_inspect_panel("player_1")
		t.assert_eq(main._ui_stack.depth(), 1, "Cycle %d: UnitInspectPanel depth == 1" % cycle)
		t.assert_eq(main._ui_stack.get_child_count(), 1, "Cycle %d: UnitInspectPanel child_count == 1" % cycle)
		main._on_action_triggered("cancel")
		t.assert_eq(main._ui_stack.depth(), 0, "Cycle %d: UnitInspectPanel closed depth == 0" % cycle)
		t.assert_eq(main._ui_stack.get_child_count(), 0, "Cycle %d: UnitInspectPanel closed child_count == 0" % cycle)

		# 4. PauseControlsMenu open & close
		main._open_pause_menu(true)
		t.assert_eq(main._ui_stack.depth(), 1, "Cycle %d: PauseControlsMenu depth == 1" % cycle)
		t.assert_eq(main._ui_stack.get_child_count(), 1, "Cycle %d: PauseControlsMenu child_count == 1" % cycle)
		main._close_pause_menu()
		t.assert_eq(main._ui_stack.depth(), 0, "Cycle %d: PauseControlsMenu closed depth == 0" % cycle)
		t.assert_eq(main._ui_stack.get_child_count(), 0, "Cycle %d: PauseControlsMenu closed child_count == 0" % cycle)

		# 5. CombatForecastPanel open -> cancel -> ActionMenu -> cancel
		main._select_unit("player_1")
		main._attackable_targets = ["enemy_1"] as Array[String]
		main._target_index = 0
		main._open_combat_forecast("enemy_1")
		t.assert_eq(main._ui_stack.depth(), 1, "Cycle %d: CombatForecastPanel depth == 1" % cycle)
		t.assert_eq(main._ui_stack.get_child_count(), 1, "Cycle %d: CombatForecastPanel child_count == 1" % cycle)
		main._on_forecast_cancelled()
		t.assert_eq(main._ui_stack.depth(), 1, "Cycle %d: Forecast cancel returns to ActionMenu (depth 1)" % cycle)
		t.assert_null(main._active_forecast_panel, "Cycle %d: _active_forecast_panel cleared" % cycle)
		main._on_action_menu_cancelled()
		t.assert_eq(main._ui_stack.depth(), 0, "Cycle %d: Forecast->ActionMenu cancel depth == 0" % cycle)
		t.assert_eq(main._ui_stack.get_child_count(), 0, "Cycle %d: Forecast->ActionMenu cancel child_count == 0" % cycle)

		# 6. Deeply nested stack: ActionMenu -> InventoryPanel -> PauseControlsMenu -> unwind all
		main._select_unit("player_1")
		main._open_action_menu("player_1")
		main._on_action_menu_selected("inventory")
		main._open_pause_menu(true)
		t.assert_eq(main._ui_stack.depth(), 3, "Cycle %d: Nested 3-screen stack depth == 3" % cycle)
		t.assert_eq(main._ui_stack.get_child_count(), 3, "Cycle %d: Nested 3-screen stack child_count == 3" % cycle)
		main._close_pause_menu()
		t.assert_eq(main._ui_stack.depth(), 2, "Cycle %d: After Pause pop depth == 2" % cycle)
		main._on_inv_closed()
		t.assert_eq(main._ui_stack.depth(), 1, "Cycle %d: After Inventory pop depth == 1" % cycle)
		main._on_action_menu_cancelled()
		t.assert_eq(main._ui_stack.depth(), 0, "Cycle %d: After full unwind depth == 0" % cycle)
		t.assert_eq(main._ui_stack.get_child_count(), 0, "Cycle %d: After full unwind child_count == 0" % cycle)

	# Verify zero lingering child screens and all active screen refs cleared
	t.assert_eq(main._ui_stack.depth(), 0, "Final UiStack depth must be 0")
	t.assert_eq(main._ui_stack.get_child_count(), 0, "Final UiStack child count must be 0 (zero lingering screens)")
	t.assert_null(main._active_action_menu, "_active_action_menu must be null")
	t.assert_null(main._active_inventory_panel, "_active_inventory_panel must be null")
	t.assert_null(main._active_inspect_panel, "_active_inspect_panel must be null")
	t.assert_null(main._active_pause_menu, "_active_pause_menu must be null")
	t.assert_null(main._active_forecast_panel, "_active_forecast_panel must be null")
	t.assert_null(main._active_title_screen, "_active_title_screen must be null")

	_unmount_main(main)
	SaveManager.delete_suspend_save()


func _test_seize_move_victory_and_rollback_music(t: TestContext) -> void:
	var progress_backup: Dictionary = _backup_user_file(ProgressManager.DEFAULT_PROGRESS_PATH)
	var main: MainScript = _mount_main(t)
	if main == null:
		_restore_user_file(ProgressManager.DEFAULT_PROGRESS_PATH, progress_backup)
		return

	main._start_battle("glacier_keep", true)
	main._presenter.fast_mode = true
	var target_tile: Vector2i = main._state.get_objective_target_tile()
	t.assert_ne(target_tile, Vector2i(-1, -1), "glacier_keep must define a valid seize target tile")

	var players: Array[UnitInstance] = main._state.get_faction_units("player", true)
	t.assert_false(players.is_empty(), "glacier_keep must have at least one player unit")
	var mover: UnitInstance = players[0]

	var staging: Vector2i = target_tile + Vector2i(0, 1)
	if not main._state.grid.is_in_bounds(staging) or main._state.grid.get_move_cost(staging, mover.get_movement_type(main._registry)) < 0:
		staging = target_tile + Vector2i(-1, 0)
	var occupant: UnitInstance = main._state.get_unit_at(staging)
	if occupant != null and occupant.unit_id != mover.unit_id:
		occupant.alive = false
	var target_occ: UnitInstance = main._state.get_unit_at(target_tile)
	if target_occ != null and target_occ.unit_id != mover.unit_id:
		target_occ.alive = false
	mover.pos = staging
	mover.has_moved = false
	mover.has_acted = false
	main._board.sync_units(main._state, true)

	main._select_unit(mover.unit_id)
	main._execute_move_then_open_menu(mover.unit_id, target_tile)

	t.assert_true(main._state.battle_over, "Moving player onto seize tile must end the battle")
	t.assert_eq(main._mode, MainScript.Mode.BATTLE_OVER, "Seize move victory must transition to BATTLE_OVER instead of softlocking in BUSY")
	t.assert_eq(main._music.get_current_track(), "victory", "Seize victory must switch music to victory")

	main._request_rollback()
	t.assert_false(main._state.battle_over, "Rollback from seize victory must restore active battle")
	t.assert_eq(main._mode, MainScript.Mode.BROWSE, "Rollback from BATTLE_OVER must restore Mode.BROWSE")
	t.assert_eq(main._music.get_current_track(), "battle", "Rollback from BATTLE_OVER must restore battle music")

	_unmount_main(main)
	SaveManager.delete_suspend_save()
	_restore_user_file(ProgressManager.DEFAULT_PROGRESS_PATH, progress_backup)


func _test_wave4_staff_heal_formation_prep_combat_log_and_av_settings(t: TestContext) -> void:
	SaveManager.delete_suspend_save()
	var settings_backup: Dictionary = _backup_user_file(GameSettings.DEFAULT_SETTINGS_PATH)
	var main: MainScript = _mount_main(t)
	if main == null:
		_restore_user_file(GameSettings.DEFAULT_SETTINGS_PATH, settings_backup)
		return

	# --- Staff Healing Flow ---
	main._start_battle("demo_skirmish", true)
	main._presenter.fast_mode = true
	var p1: UnitInstance = main._state.get_unit("player_1")
	var maren: UnitInstance = main._state.get_unit("player_3")
	t.assert_not_null(p1, "player_1 should exist in demo_skirmish")
	t.assert_not_null(maren, "player_3 (Maren) should exist in demo_skirmish")
	if p1 == null or maren == null:
		_unmount_main(main)
		_restore_user_file(GameSettings.DEFAULT_SETTINGS_PATH, settings_backup)
		return

	# Place player_1 adjacent to Maren on a free passable tile and injure them.
	var adjacent_tiles: Array[Vector2i] = [
		maren.pos + Vector2i(0, -1),
		maren.pos + Vector2i(-1, 0),
		maren.pos + Vector2i(1, 0),
		maren.pos + Vector2i(0, 1),
	]
	var chosen_tile: Vector2i = Vector2i(-1, -1)
	for tile: Vector2i in adjacent_tiles:
		if not main._state.grid.is_in_bounds(tile):
			continue
		if main._state.get_unit_at(tile) != null:
			continue
		if main._state.grid.get_move_cost(tile, p1.get_movement_type(main._registry)) < 0:
			continue
		chosen_tile = tile
		break
	t.assert_ne(chosen_tile, Vector2i(-1, -1), "Should find a free passable tile adjacent to Maren")
	if chosen_tile == Vector2i(-1, -1):
		_unmount_main(main)
		_restore_user_file(GameSettings.DEFAULT_SETTINGS_PATH, settings_backup)
		return
	p1.pos = chosen_tile
	p1.has_moved = false
	p1.has_acted = false
	var p1_max_hp: int = p1.get_max_hp(main._registry)
	var hp_before_heal: int = maxi(1, p1_max_hp / 2)
	p1.hp = hp_before_heal
	main._board.sync_units(main._state, true)

	main._selected_unit_id = "player_3"
	main._select_unit("player_3")
	main._open_action_menu("player_3")
	t.assert_not_null(main._active_action_menu, "ActionMenu should open for Maren")
	var found_heal_option: bool = false
	var heal_option_enabled: bool = false
	for opt: Dictionary in main._active_action_menu._options:
		if String(opt.get("id", "")) == "heal":
			found_heal_option = true
			heal_option_enabled = bool(opt.get("enabled", false))
			break
	t.assert_true(found_heal_option, "ActionMenu should include 'heal' option when an injured ally is in staff range")
	t.assert_true(heal_option_enabled, "'heal' option should be enabled")
	main._on_action_menu_selected("heal")
	t.assert_eq(main._mode, MainScript.Mode.HEAL_TARGET_SELECT, "Selecting Heal should enter HEAL_TARGET_SELECT")
	t.assert_true(
		main._healable_targets.has("player_1"),
		"player_1 should be listed as a healable target"
	)
	main._set_cursor_tile(chosen_tile, false)
	t.assert_eq(
		main._heal_target_index,
		main._healable_targets.find("player_1"),
		"Hovering a heal target should sync _heal_target_index"
	)
	main._handle_board_confirm(chosen_tile)
	var p1_after_heal: UnitInstance = main._state.get_unit("player_1")
	t.assert_gt(
		float(p1_after_heal.hp),
		float(hp_before_heal),
		"Executing staff heal should increase player_1 HP"
	)
	var log_entries: PackedStringArray = main._hud.get_combat_log_entries()
	var found_heal_log: bool = false
	for entry: String in log_entries:
		if entry.contains("healed") and entry.contains("+") and entry.contains("HP"):
			found_heal_log = true
			break
	t.assert_true(found_heal_log, "Combat log should record the staff heal")

	# --- Turn-1 Formation Prep Modal ---
	main._start_battle("demo_skirmish", true)
	main._presenter.fast_mode = true
	main._select_unit("player_1")
	main._open_action_menu("player_1")
	t.assert_not_null(main._active_action_menu, "ActionMenu should open for player_1 on Turn 1")
	var found_formation_option: bool = false
	for opt: Dictionary in main._active_action_menu._options:
		if String(opt.get("id", "")) == "formation":
			found_formation_option = bool(opt.get("enabled", false))
			break
	t.assert_true(found_formation_option, "ActionMenu should offer enabled Swap Formation on Turn 1")

	main._on_action_menu_selected("formation")
	t.assert_not_null(main._active_prep_panel, "_active_prep_panel should be active after opening formation prep")
	t.assert_true(
		main._ui_stack.top_screen() is FormationPrepPanel,
		"Top UiStack screen should be FormationPrepPanel"
	)
	t.assert_eq(main._ui_stack.depth(), 1, "FormationPrepPanel should sit at UiStack depth 1")

	var p1_before_swap: UnitInstance = main._state.get_unit("player_1")
	var p2_before_swap: UnitInstance = main._state.get_unit("player_2")
	var pos1_before: Vector2i = p1_before_swap.pos
	var pos2_before: Vector2i = p2_before_swap.pos
	t.assert_ne(pos1_before, pos2_before, "Player 1 and Player 2 should start on different tiles")
	main._on_prep_swap_requested("player_1", "player_2")
	t.assert_eq(
		main._state.get_unit("player_1").pos,
		pos2_before,
		"_on_prep_swap_requested should move player_1 to player_2's tile"
	)
	t.assert_eq(
		main._state.get_unit("player_2").pos,
		pos1_before,
		"_on_prep_swap_requested should move player_2 to player_1's tile"
	)
	var found_swap_log: bool = false
	for entry: String in main._hud.get_combat_log_entries():
		if entry.begins_with("Swapped formation:"):
			found_swap_log = true
			break
	t.assert_true(found_swap_log, "Combat log should record formation swap")

	main._close_formation_prep()
	t.assert_null(main._active_prep_panel, "_active_prep_panel should clear after closing formation prep")
	t.assert_eq(main._ui_stack.depth(), 0, "Closing formation prep should leave UiStack depth 0")
	t.assert_eq(main._ui_stack.get_child_count(), 0, "Closing formation prep should leave 0 UiStack children")
	t.assert_eq(main._mode, MainScript.Mode.BROWSE, "Closing formation prep should return to Mode.BROWSE")
	t.assert_eq(main._selected_unit_id, "", "Closing formation prep should clear unit selection")

	# --- Audio Volume & Fullscreen Settings Wiring ---
	main._open_pause_menu(true)
	t.assert_not_null(main._active_pause_menu, "Pause menu should open for A/V settings wiring")
	if main._active_pause_menu != null:
		var fullscreen_before: bool = bool(main._settings.fullscreen)
		main._active_pause_menu.master_volume_changed.emit(0.6)
		t.assert_true(
			absf(main._settings.master_volume - 0.6) < 0.001,
			"master_volume_changed should update _settings.master_volume"
		)
		main._active_pause_menu.music_volume_changed.emit(0.4)
		t.assert_true(
			absf(main._settings.music_volume - 0.4) < 0.001,
			"music_volume_changed should update _settings.music_volume"
		)
		main._active_pause_menu.sfx_volume_changed.emit(0.2)
		t.assert_true(
			absf(main._settings.sfx_volume - 0.2) < 0.001,
			"sfx_volume_changed should update _settings.sfx_volume"
		)
		main._active_pause_menu.fullscreen_toggled.emit(not fullscreen_before)
		t.assert_eq(
			main._settings.fullscreen,
			not fullscreen_before,
			"fullscreen_toggled should update _settings.fullscreen"
		)
		if main._music != null:
			t.assert_lt(
				main._music.volume_db,
				MusicLayer.DEFAULT_MUSIC_DB,
				"Lowered music/master volumes should reduce MusicLayer.volume_db"
			)
		if main._sfx != null:
			t.assert_lt(main._sfx.volume_db, -6.0, "Lowered sfx/master volumes should reduce SfxBank.volume_db")
		if main._ambience != null:
			t.assert_lt(
				main._ambience.volume_db,
				AmbienceLayer.DEFAULT_AMBIENCE_DB,
				"Lowered sfx/master volumes should reduce AmbienceLayer.volume_db"
			)
		var persisted: GameSettings = GameSettings.new()
		t.assert_true(persisted.load_from_disk(), "A/V handlers should persist settings to disk")
		t.assert_true(
			absf(persisted.master_volume - 0.6) < 0.001 and absf(persisted.music_volume - 0.4) < 0.001,
			"Persisted settings should match updated master/music volumes"
		)
		t.assert_true(
			absf(persisted.sfx_volume - 0.2) < 0.001,
			"Persisted settings should match updated sfx volume"
		)
		t.assert_eq(persisted.fullscreen, not fullscreen_before, "Persisted fullscreen should match toggled value")
		main._close_pause_menu()
		main._open_pause_menu(true)
		if main._active_pause_menu != null:
			t.assert_true(
				absf(main._active_pause_menu.get_master_volume() - 0.6) < 0.001,
				"Reopened pause menu should display persisted master volume"
			)
			t.assert_true(
				absf(main._active_pause_menu.get_music_volume() - 0.4) < 0.001,
				"Reopened pause menu should display persisted music volume"
			)
			t.assert_true(
				absf(main._active_pause_menu.get_sfx_volume() - 0.2) < 0.001,
				"Reopened pause menu should display persisted sfx volume"
			)
			t.assert_eq(
				main._active_pause_menu.is_fullscreen_enabled(),
				not fullscreen_before,
				"Reopened pause menu should display persisted fullscreen setting"
			)
			main._close_pause_menu()

	_unmount_main(main)
	SaveManager.delete_suspend_save()
	_restore_user_file(GameSettings.DEFAULT_SETTINGS_PATH, settings_backup)


func _test_wave5_campaign_convoy_mod_manager_badges_and_assists(t: TestContext) -> void:
	SaveManager.delete_suspend_save()
	var campaign_backup: Dictionary = _backup_user_file(CampaignManager.DEFAULT_CAMPAIGN_PATH)
	var progress_backup: Dictionary = _backup_user_file(ProgressManager.DEFAULT_PROGRESS_PATH)
	if FileAccess.file_exists(CampaignManager.DEFAULT_CAMPAIGN_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CampaignManager.DEFAULT_CAMPAIGN_PATH))
	if FileAccess.file_exists(ProgressManager.DEFAULT_PROGRESS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ProgressManager.DEFAULT_PROGRESS_PATH))

	var main: MainScript = _mount_main(t)
	if main == null:
		_restore_user_file(CampaignManager.DEFAULT_CAMPAIGN_PATH, campaign_backup)
		_restore_user_file(ProgressManager.DEFAULT_PROGRESS_PATH, progress_backup)
		return

	# --- Campaign / Convoy / Mod Manager wiring on TitleScreen ---
	t.assert_not_null(main._campaign, "Main should create a CampaignManager in _ready()")
	t.assert_eq(main._ui_stack.depth(), 1, "TitleScreen should sit at depth 1")
	t.assert_not_null(main._active_title_screen, "_active_title_screen should be active")
	if main._campaign == null or main._active_title_screen == null:
		_unmount_main(main)
		_restore_user_file(CampaignManager.DEFAULT_CAMPAIGN_PATH, campaign_backup)
		_restore_user_file(ProgressManager.DEFAULT_PROGRESS_PATH, progress_backup)
		return
	t.assert_true(
		main._active_title_screen._campaign_summary_set,
		"TitleScreen should receive initial campaign summary from Main"
	)
	t.assert_true(
		main._active_title_screen._briefing_campaign_panel.visible,
		"TitleScreen briefing campaign summary panel should be visible"
	)

	main._active_title_screen.campaign_convoy_requested.emit()
	t.assert_not_null(main._active_campaign_panel, "Title campaign signal should open CampaignConvoyPanel")
	t.assert_eq(main._ui_stack.depth(), 2, "Campaign panel over TitleScreen should give depth 2")
	t.assert_true(
		main._ui_stack.top_screen() is CampaignConvoyPanel,
		"Top UiStack screen should be CampaignConvoyPanel"
	)
	var campaign_panel: CampaignConvoyPanel = main._active_campaign_panel
	if campaign_panel == null:
		_unmount_main(main)
		_restore_user_file(CampaignManager.DEFAULT_CAMPAIGN_PATH, campaign_backup)
		_restore_user_file(ProgressManager.DEFAULT_PROGRESS_PATH, progress_backup)
		return

	var item_id: String = "iron_sword"
	var item_def: ItemDef = main._registry.get_item_def(item_id)
	t.assert_not_null(item_def, "iron_sword ItemDef should exist for armory buy test")
	var expected_price: int = item_def.get_shop_price() if item_def != null else 0
	var gold_before: int = main._campaign.gold
	var convoy_before: int = main._campaign.convoy.size()
	main._on_campaign_buy_item(item_id)
	t.assert_eq(
		main._campaign.gold,
		gold_before - expected_price,
		"Buying an armory item should deduct its shop price from campaign gold"
	)
	t.assert_eq(
		main._campaign.convoy.size(),
		convoy_before + 1,
		"Buying an armory item should append it to the shared convoy"
	)
	if not main._campaign.convoy.is_empty():
		t.assert_eq(
			String(main._campaign.convoy[main._campaign.convoy.size() - 1].get("item_id", "")),
			item_id,
			"Purchased armory item should be stored at the end of convoy"
		)
	t.assert_eq(
		campaign_panel.get_displayed_gold(),
		main._campaign.gold,
		"Campaign panel should refresh displayed gold after buy"
	)
	t.assert_eq(
		campaign_panel._gold_label.text,
		"%d G" % main._campaign.gold,
		"Campaign panel gold label should refresh after buy"
	)
	t.assert_eq(
		campaign_panel.get_convoy_count(),
		convoy_before + 1,
		"Campaign panel convoy count should refresh after buy"
	)
	var disk_after_buy: CampaignManager = CampaignManager.new()
	t.assert_true(disk_after_buy.load_from_disk(), "Campaign purchase should persist to disk")
	t.assert_eq(disk_after_buy.gold, main._campaign.gold, "Persisted campaign gold should match in-memory gold")
	t.assert_eq(
		disk_after_buy.convoy.size(),
		main._campaign.convoy.size(),
		"Persisted campaign convoy should match in-memory convoy"
	)

	main._on_campaign_toggled(true)
	t.assert_true(main._campaign.enabled, "Campaign toggle handler should enable campaign mode")
	t.assert_eq(campaign_panel._campaign_btn.text, "Campaign Mode: ON", "Campaign button should refresh")
	t.assert_true(
		main._active_title_screen._campaign_summary_enabled,
		"TitleScreen campaign summary should refresh after toggle"
	)
	var disk_campaign_on: CampaignManager = CampaignManager.new()
	t.assert_true(disk_campaign_on.load_from_disk(), "Campaign toggle should persist to disk")
	t.assert_true(disk_campaign_on.enabled, "Persisted campaign should be enabled")

	main._on_campaign_defeat_mode_toggled("permadeath")
	t.assert_eq(main._campaign.defeat_mode, "permadeath", "Defeat mode handler should set permadeath")
	t.assert_eq(campaign_panel._defeat_btn.text, "Defeat Mode: Permadeath", "Defeat button should refresh")
	var disk_permadeath: CampaignManager = CampaignManager.new()
	t.assert_true(disk_permadeath.load_from_disk(), "Defeat mode should persist to disk")
	t.assert_eq(disk_permadeath.defeat_mode, "permadeath", "Persisted defeat mode should be permadeath")

	# Restore campaign mode to OFF before the combat assist test.
	main._on_campaign_toggled(false)
	var disk_campaign_off: CampaignManager = CampaignManager.new()
	t.assert_true(disk_campaign_off.load_from_disk(), "Campaign toggle off should persist to disk")
	t.assert_false(disk_campaign_off.enabled, "Persisted campaign should be disabled after second toggle")

	campaign_panel.closed.emit()
	t.assert_eq(main._ui_stack.depth(), 1, "Closing campaign panel should return to TitleScreen depth 1")
	t.assert_eq(main._ui_stack.get_child_count(), 1, "Closing campaign panel should leave 0 leaked screens")
	t.assert_null(main._active_campaign_panel, "_active_campaign_panel should clear after close")

	main._active_title_screen.mod_manager_requested.emit()
	t.assert_not_null(main._active_mod_panel, "Title mod manager signal should open ModManagerPanel")
	t.assert_eq(main._ui_stack.depth(), 2, "Mod manager panel over TitleScreen should give depth 2")
	t.assert_true(
		main._ui_stack.top_screen() is ModManagerPanel,
		"Top UiStack screen should be ModManagerPanel"
	)
	var mod_panel: ModManagerPanel = main._active_mod_panel
	if mod_panel != null:
		t.assert_eq(
			mod_panel.get_listed_pack_ids().size(),
			main._registry.get_manifests().size(),
			"Mod manager panel should list every loaded data pack"
		)
		mod_panel.closed.emit()
	t.assert_eq(main._ui_stack.depth(), 1, "Closing mod manager panel should return to TitleScreen depth 1")
	t.assert_eq(main._ui_stack.get_child_count(), 1, "Closing mod manager panel should leave 0 leaked screens")
	t.assert_null(main._active_mod_panel, "_active_mod_panel should clear after close")

	# --- Active Assist Skills via ActionMenu & ASSIST_TARGET_SELECT ---
	main._start_battle("demo_skirmish", true)
	main._presenter.fast_mode = true
	var p1: UnitInstance = main._state.get_unit("player_1")
	var p3: UnitInstance = main._state.get_unit("player_3")
	t.assert_not_null(p1, "player_1 should exist in demo_skirmish")
	t.assert_not_null(p3, "player_3 should exist in demo_skirmish")
	if p1 == null or p3 == null:
		_unmount_main(main)
		SaveManager.delete_suspend_save()
		_restore_user_file(CampaignManager.DEFAULT_CAMPAIGN_PATH, campaign_backup)
		_restore_user_file(ProgressManager.DEFAULT_PROGRESS_PATH, progress_backup)
		return

	# Relocate player_3 adjacent to player_1 on a free passable tile with open shove destination.
	var chosen_tile: Vector2i = Vector2i(-1, -1)
	var adjacent_candidates: Array[Vector2i] = [
		p1.pos + Vector2i(1, 0),
		p1.pos + Vector2i(0, 1),
		p1.pos + Vector2i(-1, 0),
		p1.pos + Vector2i(0, -1),
	]
	for tile: Vector2i in adjacent_candidates:
		if not main._state.grid.is_in_bounds(tile):
			continue
		var occupant: UnitInstance = main._state.get_unit_at(tile)
		if occupant != null and occupant.unit_id != p3.unit_id:
			continue
		if main._state.grid.get_move_cost(tile, p3.get_movement_type(main._registry)) < 0:
			continue
		var shove_dest: Vector2i = tile + (tile - p1.pos)
		if not main._state.grid.is_in_bounds(shove_dest):
			continue
		if main._state.get_unit_at(shove_dest) != null:
			continue
		if main._state.grid.get_move_cost(shove_dest, p3.get_movement_type(main._registry)) < 0:
			continue
		chosen_tile = tile
		break
	t.assert_ne(chosen_tile, Vector2i(-1, -1), "Should find free passable tile adjacent to player_1")
	if chosen_tile == Vector2i(-1, -1):
		_unmount_main(main)
		SaveManager.delete_suspend_save()
		_restore_user_file(CampaignManager.DEFAULT_CAMPAIGN_PATH, campaign_backup)
		_restore_user_file(ProgressManager.DEFAULT_PROGRESS_PATH, progress_backup)
		return
	p3.pos = chosen_tile
	p3.has_moved = false
	p3.has_acted = false
	main._board.sync_units(main._state, true)

	main._select_unit("player_1")
	main._open_action_menu("player_1")
	t.assert_eq(main._mode, MainScript.Mode.ACTION_MENU, "ActionMenu should open for player_1")
	var assist_option_ids: Array[String] = []
	if main._active_action_menu != null:
		for opt: Dictionary in main._active_action_menu._options:
			assist_option_ids.append(String(opt.get("id", "")))
	t.assert_true(
		assist_option_ids.has("assist:shove"),
		"ActionMenu should list 'assist:shove' for adjacent vanguard"
	)
	t.assert_true(
		assist_option_ids.has("assist:rally"),
		"ActionMenu should list 'assist:rally' for adjacent vanguard"
	)

	# Selecting a targeted assist enters ASSIST_TARGET_SELECT and cancel returns to ActionMenu.
	main._on_action_menu_selected("assist:shove")
	t.assert_eq(
		main._mode,
		MainScript.Mode.ASSIST_TARGET_SELECT,
		"Selecting shove should enter ASSIST_TARGET_SELECT"
	)
	t.assert_eq(main._active_assist_id, "shove", "_active_assist_id should be shove")
	t.assert_true(main._assist_targets.has("player_3"), "player_3 should be a shove target")
	t.assert_eq(main._ui_stack.depth(), 0, "ActionMenu should pop when entering assist target select")
	t.assert_eq(main._cursor_tile, chosen_tile, "Cursor should focus the first assist target")
	main._handle_board_cancel()
	t.assert_eq(main._mode, MainScript.Mode.ACTION_MENU, "Cancelling assist target select returns to ActionMenu")
	t.assert_eq(main._active_assist_id, "", "_active_assist_id should clear on cancel")
	t.assert_eq(main._ui_stack.depth(), 1, "ActionMenu should be back on UiStack after cancel")

	# Rally executes immediately and buffs adjacent allies, recording a combat log line.
	main._on_action_menu_selected("assist:rally")
	var p3_after: UnitInstance = main._state.get_unit("player_3")
	t.assert_true(p3_after.has_status("power_up"), "Rally should grant adjacent ally power_up")
	t.assert_true(p3_after.has_status("guard_up"), "Rally should grant adjacent ally guard_up")
	t.assert_true(main._state.get_unit("player_1").has_acted, "Rally should mark the acting unit as having acted")
	var found_rally_log: bool = false
	for entry: String in main._hud.get_combat_log_entries():
		if entry.contains("rallied adjacent allies") or entry.contains("Rally"):
			found_rally_log = true
			break
	t.assert_true(found_rally_log, "Combat log should record the rally assist")

	# --- Per-Difficulty Challenge Badges Flow ---
	var turns: int = main._state.get_turn_number()
	var difficulty: String = main._state.difficulty_id
	var expected_badges: Array[String] = ProgressManager.compute_challenge_badges(
		true,
		turns,
		0,
		false,
		difficulty
	)
	var grade: Dictionary = main._record_and_grade_battle(true)
	var grade_badges: Array[String] = []
	var raw_grade_badges: Variant = grade.get("badges", [])
	if raw_grade_badges is Array:
		for badge_var: Variant in (raw_grade_badges as Array):
			if badge_var is String:
				grade_badges.append(badge_var as String)
	t.assert_eq(
		grade_badges,
		expected_badges,
		"_record_and_grade_battle should return computed challenge badges"
	)
	t.assert_true(grade_badges.has("no_rollback"), "Unrolled victory should award no_rollback badge")
	t.assert_true(grade_badges.has("no_casualties"), "Zero-death victory should award no_casualties badge")
	t.assert_true(grade_badges.has("speed_clear"), "Fast victory should award speed_clear badge")
	var recorded_badges: Array[String] = main._progress.get_map_badges("demo_skirmish")
	for badge: String in expected_badges:
		t.assert_true(
			recorded_badges.has(badge),
			"ProgressManager should persist computed badge '%s'" % badge
		)

	main._present_battle_result(true, "Challenge badge verification")
	t.assert_true(
		main._hud.get_result_badges().has("no_rollback"),
		"Result HUD should display computed challenge badges"
	)

	_unmount_main(main)
	SaveManager.delete_suspend_save()
	_restore_user_file(CampaignManager.DEFAULT_CAMPAIGN_PATH, campaign_backup)
	_restore_user_file(ProgressManager.DEFAULT_PROGRESS_PATH, progress_backup)


func _test_wave6_convoy_loadout_replay_browser_assist_overlay_and_telegraph(t: TestContext) -> void:
	var campaign_backup: Dictionary = _backup_user_file(CampaignManager.DEFAULT_CAMPAIGN_PATH)
	var progress_backup: Dictionary = _backup_user_file(ProgressManager.DEFAULT_PROGRESS_PATH)
	var pre_replays: Array[Dictionary] = SaveManager.list_replays()
	var pre_paths: Dictionary = {}
	for entry: Dictionary in pre_replays:
		pre_paths[String(entry.get("path", ""))] = true

	var main: MainScript = _mount_main(t)
	if main == null:
		_restore_user_file(CampaignManager.DEFAULT_CAMPAIGN_PATH, campaign_backup)
		_restore_user_file(ProgressManager.DEFAULT_PROGRESS_PATH, progress_backup)
		return

	# --- 1. CampaignConvoyPanel Convoy <-> Roster Loadout Transfers ---
	main._campaign.reset(true, "casual")
	main._campaign.gold = 2000
	main._campaign.save_to_disk()
	main._active_title_screen.campaign_convoy_requested.emit()
	var panel: CampaignConvoyPanel = main._active_campaign_panel
	t.assert_not_null(panel, "CampaignConvoyPanel should open from TitleScreen")
	if panel != null:
		panel.buy_item_requested.emit("venom_blade")
		t.assert_eq(main._campaign.convoy.size(), 1, "Buying venom_blade should add it to convoy")
		panel.withdraw_convoy_requested.emit("rowan", 0)
		t.assert_eq(main._campaign.convoy.size(), 0, "Withdrawing from convoy should move item to rowan bag")
		var rowan_entry: Dictionary = main._campaign.get_roster_entry("rowan")
		var rowan_bag: Array = rowan_entry.get("bag", []) as Array
		t.assert_gt(float(rowan_bag.size()), 0.0, "Rowan roster bag should hold withdrawn item")
		var venom_idx: int = -1
		for bi: int in range(rowan_bag.size()):
			var bag_entry: Variant = rowan_bag[bi]
			if bag_entry is Dictionary and String((bag_entry as Dictionary).get("item_id", "")) == "venom_blade":
				venom_idx = bi
				break
		t.assert_gte(venom_idx, 0, "venom_blade should be present in rowan's bag")
		if venom_idx >= 0:
			panel.equip_roster_item_requested.emit("rowan", venom_idx)
			var after_equip: Dictionary = main._campaign.get_roster_entry("rowan")
			var eq: Dictionary = after_equip.get("equipment", {}) as Dictionary
			var wpn: Dictionary = eq.get("weapon", {}) as Dictionary
			t.assert_eq(String(wpn.get("item_id", "")), "venom_blade", "Equipping bag item should update roster weapon")
			panel.deposit_bag_requested.emit("rowan", 0)
			t.assert_eq(main._campaign.convoy.size(), 1, "Depositing bag item should return 1 item to convoy")
		panel.closed.emit()

	# --- 2. Reinforcement Telegraph & Assist Overlay in Battle ---
	main._start_battle("trial_last_stand", true)
	main._presenter.fast_mode = true
	var telegraph: String = main._hud.get_reinforcement_telegraph_text()
	t.assert_true(
		telegraph.contains("Next Wave"),
		"Reinforcement telegraph should display upcoming waves on trial_last_stand (got '%s')" % telegraph
	)

	# Verify heal target select uses dedicated BoardView assist overlay.
	var p_units: Array[UnitInstance] = main._state.get_faction_units("player", true)
	if p_units.size() >= 2:
		var healer: UnitInstance = null
		var patient: UnitInstance = null
		for u: UnitInstance in p_units:
			if main._state.find_usable_staff_bag_index(u) != -1:
				healer = u
			elif patient == null:
				patient = u
		if healer != null and patient != null:
			patient.pos = healer.pos + Vector2i(1, 0)
			patient.hp = maxi(1, patient.hp - 5)
			main._board.sync_units(main._state, true)
			main._select_unit(healer.unit_id)
			main._begin_heal_target_select(healer.unit_id)
			t.assert_eq(main._mode, MainScript.Mode.HEAL_TARGET_SELECT)
			t.assert_true(
				main._board.get_assist_overlay_tiles().has(patient.pos),
				"Heal target selection should highlight injured ally using BoardView assist overlay"
			)
			main._handle_board_cancel()

	# --- 3. Auto-Saved Replay -> ModManagerPanel Browser -> Replay Playback & Delete ---
	main._start_battle("demo_skirmish", true)
	main._presenter.fast_mode = true
	var move_unit: UnitInstance = main._state.get_unit("player_1")
	t.assert_not_null(move_unit)
	if move_unit != null:
		var wait_res: Dictionary = main._state.execute(BattleCommand.wait(move_unit.unit_id))
		t.assert_true(bool(wait_res.get("ok", false)))
	main._record_and_grade_battle(true)

	var after_replays: Array[Dictionary] = SaveManager.list_replays()
	var created_replay_path: String = ""
	for entry: Dictionary in after_replays:
		var p: String = String(entry.get("path", ""))
		if p != "" and not pre_paths.has(p):
			created_replay_path = p
			break
	t.assert_ne(created_replay_path, "", "Completing a battle with commands should auto-save a replay")

	main._open_title_screen()
	main._active_title_screen.mod_manager_requested.emit()
	var mod_panel: ModManagerPanel = main._active_mod_panel
	t.assert_not_null(mod_panel, "ModManagerPanel should open from TitleScreen")
	if mod_panel != null and created_replay_path != "":
		t.assert_true(
			mod_panel.get_listed_replay_paths().has(created_replay_path),
			"ModManagerPanel should list the auto-saved replay"
		)
		# Trigger replay playback directly (headless fast_mode finishes synchronously).
		mod_panel.replay_requested.emit(created_replay_path)
		t.assert_eq(main._mode, MainScript.Mode.REPLAY, "Watching replay should enter Mode.REPLAY")
		t.assert_true(main._replay_active, "_replay_active should be true during replay")
		t.assert_true(main._hud.is_replay_banner_visible(), "Replay banner should be visible in replay mode")
		t.assert_true(
			main._hud.get_replay_banner_text().contains("REPLAY"),
			"Replay banner text should indicate replay status"
		)
		# Pressing cancel exits replay cleanly back to TitleScreen.
		main._on_action_triggered("cancel")
		t.assert_eq(main._mode, MainScript.Mode.TITLE, "Cancel in replay mode should return to TitleScreen")
		t.assert_false(main._replay_active, "_replay_active should clear on exit")
		t.assert_false(main._hud.is_replay_banner_visible(), "Replay banner should hide on exit")

		# Delete replay via ModManagerPanel signal.
		main._active_title_screen.mod_manager_requested.emit()
		var mod_panel2: ModManagerPanel = main._active_mod_panel
		t.assert_not_null(mod_panel2)
		if mod_panel2 != null:
			mod_panel2.delete_replay_requested.emit(created_replay_path)
			t.assert_false(
				mod_panel2.get_listed_replay_paths().has(created_replay_path),
				"Deleted replay should be removed from ModManagerPanel list"
			)
			mod_panel2.closed.emit()

	# Clean up any newly created replay files.
	for entry: Dictionary in SaveManager.list_replays():
		var p: String = String(entry.get("path", ""))
		if p != "" and not pre_paths.has(p):
			SaveManager.delete_replay(p)

	_unmount_main(main)
	SaveManager.delete_suspend_save()
	_restore_user_file(CampaignManager.DEFAULT_CAMPAIGN_PATH, campaign_backup)
	_restore_user_file(ProgressManager.DEFAULT_PROGRESS_PATH, progress_backup)


func _test_wave7_support_bonds_campaign_sync_inspect_and_skip_seen_cutscenes(t: TestContext) -> void:
	var campaign_backup: Dictionary = _backup_user_file(CampaignManager.DEFAULT_CAMPAIGN_PATH)
	var progress_backup: Dictionary = _backup_user_file(ProgressManager.DEFAULT_PROGRESS_PATH)
	var settings_backup: Dictionary = _backup_user_file(GameSettings.DEFAULT_SETTINGS_PATH)
	var pre_replays: Array[Dictionary] = SaveManager.list_replays()
	var pre_paths: Dictionary = {}
	for entry: Dictionary in pre_replays:
		pre_paths[String(entry.get("path", ""))] = true

	var main: MainScript = _mount_main(t)
	if main == null:
		_restore_user_file(CampaignManager.DEFAULT_CAMPAIGN_PATH, campaign_backup)
		_restore_user_file(ProgressManager.DEFAULT_PROGRESS_PATH, progress_backup)
		_restore_user_file(GameSettings.DEFAULT_SETTINGS_PATH, settings_backup)
		return

	# --- 1. Campaign bonds carry into battle, grow in combat/assist, display in Inspect, and persist back ---
	main._campaign.reset(true, "casual")
	main._campaign.add_bond_points("rowan", "maren", 15)
	main._campaign.save_to_disk()

	main._start_battle("demo_skirmish", true)
	main._presenter.fast_mode = true
	var bkey: String = CampaignManager.make_bond_key("rowan", "maren")
	t.assert_eq(
		int(main._state.get_support_bonds().get(bkey, 0)),
		15,
		"Starting a campaign battle should seed BattleState.support_bonds from CampaignManager"
	)

	var p1: UnitInstance = main._state.get_unit("player_1")
	var p3: UnitInstance = main._state.get_unit("player_3")
	t.assert_not_null(p1)
	t.assert_not_null(p3)
	if p1 != null and p3 != null:
		# Place Maren adjacent to Rowan and trigger Rally to cross Rank C (15 + 6 = 21).
		p3.pos = p1.pos + Vector2i(1, 0)
		main._board.sync_units(main._state, true)
		var rally_res: Dictionary = main._state.execute(BattleCommand.assist(p1.unit_id, "rally", p3.unit_id))
		t.assert_true(bool(rally_res.get("ok", false)), "Rally assist should succeed")
		var events: Array[Dictionary] = rally_res.get("events", [] as Array[Dictionary])
		main._handle_battle_events_hud(events)
		t.assert_eq(
			int(main._state.get_support_bonds().get(bkey, 0)),
			21,
			"Rally should raise Rowan-Maren bond points from 15 to 21 (Rank C)"
		)
		var found_rank_log: bool = false
		for line: String in main._hud.get_combat_log_entries():
			if line.contains("Support Rank C"):
				found_rank_log = true
				break
		t.assert_true(found_rank_log, "Combat log should record Support Rank C rank-up")

		# UnitInspectPanel should display Rowan's Maren [C] bond.
		main._open_inspect_panel(p1.unit_id)
		t.assert_not_null(main._active_inspect_panel, "Inspect panel should open for player_1")
		if main._active_inspect_panel != null:
			var bonds_text: String = main._active_inspect_panel.get_displayed_bonds_text()
			t.assert_true(
				bonds_text.contains("Maren") and bonds_text.contains("C"),
				"Inspect panel should display Maren [C] bond (got '%s')" % bonds_text
			)
			main._active_inspect_panel.closed.emit()

		# Recording battle completion persists grown bonds back to CampaignManager.
		main._record_and_grade_battle(true)
		t.assert_eq(
			main._campaign.get_bond_points("rowan", "maren"),
			21,
			"Battle end should sync grown bond points back to CampaignManager"
		)
		t.assert_eq(main._campaign.get_bond_rank("rowan", "maren"), "C")

	# --- 2. PauseControlsMenu Skip Seen Cutscenes & ProgressManager seen tracking ---
	main._open_pause_menu(true)
	t.assert_not_null(main._active_pause_menu)
	if main._active_pause_menu != null:
		main._active_pause_menu.skip_seen_cutscenes_toggled.emit(true)
		t.assert_true(main._settings.skip_seen_cutscenes, "Settings should persist skip_seen_cutscenes = true")
		var reloaded_settings: GameSettings = GameSettings.new()
		t.assert_true(reloaded_settings.load_from_disk())
		t.assert_true(reloaded_settings.skip_seen_cutscenes, "skip_seen_cutscenes should persist on disk")
		main._active_pause_menu.resume_requested.emit()

	main._progress.reset()
	main._mark_cutscene_seen("demo_skirmish:intro")
	t.assert_true(main._progress.has_seen_cutscene("demo_skirmish:intro"))
	t.assert_false(
		main._should_play_cutscene("demo_skirmish:intro"),
		"Seen cutscene must not play when skip_seen_cutscenes is enabled"
	)

	# Clean up auto-saved test replays.
	for entry: Dictionary in SaveManager.list_replays():
		var p: String = String(entry.get("path", ""))
		if p != "" and not pre_paths.has(p):
			SaveManager.delete_replay(p)

	_unmount_main(main)
	SaveManager.delete_suspend_save()
	_restore_user_file(CampaignManager.DEFAULT_CAMPAIGN_PATH, campaign_backup)
	_restore_user_file(ProgressManager.DEFAULT_PROGRESS_PATH, progress_backup)
	_restore_user_file(GameSettings.DEFAULT_SETTINGS_PATH, settings_backup)
