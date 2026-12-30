extends RefCounted
## Regression tests for battle results, undo, suspend saves, replays, and campaign gear carry-over.
## Drives the real src/main.gd controller. User files are backed up and restored.

const MAIN_SCENE_PATH: String = "res://scenes/main.tscn"
const MainScript := preload("res://src/main.gd")
const MAX_SIM_COMMANDS: int = 4000

var _backups: Dictionary = {}
var _replays_before: Array[String] = []


func run_tests(t: TestContext) -> void:
	for case_def: Array in [
		["undo_after_victory_does_not_pay_rewards_twice", _test_undo_after_victory],
		["title_offers_the_map_played_last", _test_title_offers_last_map],
		["title_keeps_the_command_when_a_screen_closes", _test_title_keeps_command],
		["other_battle_keeps_suspend_save", _test_other_battle_keeps_suspend_save],
		["finished_resumed_battle_clears_suspend_save", _test_resumed_battle_clears_suspend_save],
		["campaign_replay_reproduces_battle", _test_campaign_replay],
		["replay_of_resumed_battle_reproduces_battle", _test_resumed_replay],
		["roster_unequipped_accessory_is_not_duplicated", _test_roster_accessory_not_duplicated],
		["click_enemy_in_threat_range_moves_and_targets", _test_click_enemy_in_threat_range],
		["approach_picks_the_shortest_equal_walk", _test_approach_prefers_short_walk],
		["stale_suspend_does_not_overwrite_campaign", _test_stale_suspend_keeps_campaign],
		["non_campaign_battle_does_not_touch_campaign", _test_non_campaign_suspend],
		["undoing_a_resumed_result_restores_its_save", _test_undo_restores_suspend_save],
		["replay_cannot_overwrite_suspend_save", _test_replay_cannot_suspend],
		["leaving_a_battle_asks_first", _test_leave_battle_asks],
		["campaign_reset_asks_first", _test_campaign_reset_asks],
		["defeat_says_who_fell_and_what_was_left", _test_defeat_summary],
		["victory_says_the_objective_and_the_turns", _test_victory_summary],
		["hud_blocks_player_buttons_outside_player_phase", _test_hud_phase_buttons],
	]:
		_backup_user_files()
		t.run_case(String(case_def[0]), func() -> void: (case_def[1] as Callable).call(t))
		_restore_user_files()


func _test_undo_after_victory(t: TestContext) -> void:
	var main: MainScript = _mount_main(t)
	if main == null:
		return
	main._campaign.reset(true, "casual")
	main._start_battle("demo_skirmish", true)
	var gold_start: int = main._campaign.gold
	_win_with_wait(main)
	t.assert_eq(main._mode, MainScript.Mode.BATTLE_OVER, "Battle should be over")
	t.assert_eq(main._campaign.gold, gold_start + 400, "Victory pays its reward once")
	t.assert_eq(_clears(main), 1, "Victory records one clear")
	var replay_count: int = SaveManager.list_replays().size()

	main._request_rollback()
	t.assert_eq(main._mode, MainScript.Mode.BROWSE, "Undo should return to the battle")
	t.assert_eq(main._campaign.gold, gold_start, "Undoing the win takes the reward back")
	t.assert_eq(_clears(main), 0, "Undoing the win takes the clear back")
	var disk: CampaignManager = CampaignManager.new()
	disk.load_from_disk()
	t.assert_eq(disk.gold, gold_start, "The refund is saved to disk")

	_win_with_wait(main)
	t.assert_eq(main._campaign.gold, gold_start + 400, "Winning again pays once in total")
	t.assert_eq(_clears(main), 1, "Winning again counts one clear in total")
	t.assert_eq(SaveManager.list_replays().size(), replay_count, "The undone result's replay is replaced")
	_unmount_main(main)


func _test_other_battle_keeps_suspend_save(t: TestContext) -> void:
	var main: MainScript = _mount_main(t)
	if main == null:
		return
	main._start_battle("ember_vale", true)
	main._on_pause_suspend_save()
	t.assert_true(SaveManager.has_suspend_save(), "Suspend save should exist")
	main._start_battle("demo_skirmish", true)
	_win_with_wait(main)
	t.assert_true(SaveManager.has_suspend_save(), "Finishing another battle must not delete the suspend save")
	_unmount_main(main)


func _test_resumed_battle_clears_suspend_save(t: TestContext) -> void:
	var main: MainScript = _mount_main(t)
	if main == null:
		return
	main._start_battle("demo_skirmish", true)
	main._on_pause_suspend_save()
	main._on_title_continue_save()
	_win_with_wait(main)
	t.assert_false(SaveManager.has_suspend_save(), "Finishing the resumed battle should clear its save")
	_unmount_main(main)


func _test_campaign_replay(t: TestContext) -> void:
	var main: MainScript = _mount_main(t)
	if main == null:
		return
	main._campaign.reset(true, "casual")
	var entry: Dictionary = main._campaign.ensure_roster_entry("rowan", main._registry)
	entry["level"] = 9
	entry["level_bonus_stats"] = { "hp": 9, "str": 7, "spd": 6, "def": 5 }
	main._campaign.roster["rowan"] = entry
	_fix_seed(main, 11)
	main._start_battle("demo_skirmish", true)
	_simulate_to_end(main)
	_assert_replay_matches(t, main)
	_unmount_main(main)


func _test_resumed_replay(t: TestContext) -> void:
	var main: MainScript = _mount_main(t)
	if main == null:
		return
	_fix_seed(main, 11)
	main._start_battle("demo_skirmish", true)
	_simulate(main, 12)
	main._on_pause_suspend_save()
	# Another battle picks another seed before the first one is resumed.
	_fix_seed(main, 12)
	main._start_battle("ember_vale", true)
	main._open_title_screen()
	main._on_title_continue_save()
	_simulate_to_end(main)
	_assert_replay_matches(t, main)
	_unmount_main(main)


func _test_roster_accessory_not_duplicated(t: TestContext) -> void:
	var registry: DataRegistry = DataRegistry.new()
	registry.load_all()
	var state: BattleState = BattleState.new()
	state.setup(registry, "demo_skirmish", 7)
	var rowan: UnitInstance = _find_character(state, "rowan")
	t.assert_not_null(rowan.get_equipped("accessory"), "Rowan starts with an accessory")
	var owned: int = _count_items(rowan)
	t.assert_true(bool(rowan.unequip_gear_to_bag("accessory", registry).get("ok", false)), "Unequip should work")

	var campaign: CampaignManager = CampaignManager.new()
	campaign.record_unit_snapshot(rowan.serialize())
	var next: BattleState = BattleState.new()
	next.setup(registry, "demo_skirmish", 8)
	next.apply_campaign_roster(campaign.roster)
	var next_rowan: UnitInstance = _find_character(next, "rowan")
	t.assert_null(next_rowan.get_equipped("accessory"), "The emptied slot should stay empty next battle")
	t.assert_eq(_count_items(next_rowan), owned, "Carry-over must not create extra items")

	var broken: Dictionary = rowan.serialize()
	(broken["equipment"] as Dictionary)["weapon"] = null
	campaign.record_unit_snapshot(broken)
	var last: BattleState = BattleState.new()
	last.setup(registry, "demo_skirmish", 9)
	last.apply_campaign_roster(campaign.roster)
	t.assert_not_null(
		_find_character(last, "rowan").get_equipped_weapon(),
		"A unit whose weapon broke still gets its default weapon"
	)


func _test_click_enemy_in_threat_range(t: TestContext) -> void:
	var main: MainScript = _mount_main(t)
	if main == null:
		return
	main._start_battle("demo_skirmish", true)
	var hero: UnitInstance = _find_character(main._state, "rowan")
	var foe: UnitInstance = main._state.get_faction_units("enemy", true)[0]
	main._select_unit(hero.unit_id)
	# Put the enemy just outside current range but inside move + attack range.
	for key: Variant in main._reachable_tiles.keys():
		var tile: Vector2i = key as Vector2i
		if TacticalGrid.manhattan(tile, hero.pos) == 3 and main._state.get_unit_at(tile) == null:
			foe.pos = tile
			break
	main._select_unit(hero.unit_id)
	var start: Vector2i = hero.pos
	t.assert_false(main._state.get_attackable_enemy_ids(hero.unit_id).has(foe.unit_id), "Enemy starts out of range")

	main._handle_board_confirm(foe.pos, true)
	t.assert_ne(hero.pos, start, "Clicking a red-tile enemy should walk into range")
	t.assert_not_null(main._active_forecast_panel, "Then open the combat forecast")
	t.assert_true(main._state.get_attackable_enemy_ids(hero.unit_id).has(foe.unit_id), "Enemy is now in range")

	main._on_forecast_cancelled()
	t.assert_eq(main._mode, MainScript.Mode.ACTION_MENU, "Cancelling the forecast goes to the action menu")
	main._on_action_menu_cancelled()
	t.assert_eq(_find_character(main._state, "rowan").pos, start, "Cancelling again undoes the walk")
	_unmount_main(main)


func _test_approach_prefers_short_walk(t: TestContext) -> void:
	var main: MainScript = _mount_main(t)
	if main == null:
		return
	main._start_battle("demo_skirmish", true)
	var checked: int = 0
	for foe: UnitInstance in main._state.get_faction_units("enemy", true).slice(1):
		foe.alive = false
	var foe: UnitInstance = main._state.get_faction_units("enemy", true)[0]
	for hero: UnitInstance in main._state.get_faction_units("player", true):
		main._select_unit(hero.unit_id)
		for key: Variant in main._reachable_tiles.keys():
			var spot: Vector2i = key as Vector2i
			if main._state.get_unit_at(spot) != null:
				continue
			foe.pos = spot
			main._select_unit(hero.unit_id)
			var best: Vector2i = main._find_attack_approach_tile(hero.unit_id, foe.unit_id)
			if best == Vector2i(-1, -1):
				continue
			var best_counter: bool = main._state.get_combat_forecast(hero.unit_id, foe.unit_id, best).defender_can_counter
			for other_key: Variant in main._reachable_tiles.keys():
				var other: Vector2i = other_key as Vector2i
				var occupant: UnitInstance = main._state.get_unit_at(other)
				if (occupant != null and occupant != hero) or not main._state.get_attackable_enemy_ids(hero.unit_id, other).has(foe.unit_id):
					continue
				if main._state.grid.get_terrain(other).id != main._state.grid.get_terrain(best).id:
					continue
				if main._state.get_combat_forecast(hero.unit_id, foe.unit_id, other).defender_can_counter != best_counter:
					continue
				checked += 1
				if int(main._reachable_tiles[other]) > int(main._reachable_tiles[best]):
					t.assert_true(false, "%s walks to %s although %s is closer and equal" % [hero.unit_id, best, other])
					_unmount_main(main)
					return
			main._clear_selection()
	t.assert_true(checked > 0, "The check must have compared some tiles")
	_unmount_main(main)


func _test_stale_suspend_keeps_campaign(t: TestContext) -> void:
	var main: MainScript = _mount_main(t)
	if main == null:
		return
	main._campaign.reset(true, "casual")
	main._campaign.save_to_disk()
	main._start_battle("demo_skirmish", true)
	main._on_pause_suspend_save()
	main._start_battle("ember_vale", true)
	var rowan: UnitInstance = _find_character(main._state, "rowan")
	rowan.level = 7
	_win_with_wait(main)
	t.assert_eq(int(main._campaign.roster["rowan"]["level"]), 7, "The newer battle is recorded")
	var gold: int = main._campaign.gold
	main._open_title_screen()
	main._on_title_continue_save()
	_win_with_wait(main)
	t.assert_eq(int(main._campaign.roster["rowan"]["level"]), 7, "An older suspended battle must not undo levels")
	t.assert_eq(main._campaign.gold, gold + 400, "It still pays its reward")

	# With no other battle in between, a resumed battle records its units as usual.
	main._start_battle("demo_skirmish", true)
	main._on_pause_suspend_save()
	main._on_title_continue_save()
	_find_character(main._state, "rowan").level = 8
	_win_with_wait(main)
	t.assert_eq(int(main._campaign.roster["rowan"]["level"]), 8, "A current suspended battle still counts")
	_unmount_main(main)


func _test_non_campaign_suspend(t: TestContext) -> void:
	var main: MainScript = _mount_main(t)
	if main == null:
		return
	main._campaign.reset(false, "casual")
	main._start_battle("demo_skirmish", true)
	main._on_pause_suspend_save()
	main._on_campaign_toggled(true)
	var gold: int = main._campaign.gold
	main._on_title_continue_save()
	_win_with_wait(main)
	t.assert_eq(main._campaign.gold, gold, "A battle started outside the campaign pays no campaign gold")
	t.assert_true(main._campaign.roster.is_empty(), "Nor does it record units")
	_unmount_main(main)


func _test_undo_restores_suspend_save(t: TestContext) -> void:
	var main: MainScript = _mount_main(t)
	if main == null:
		return
	main._start_battle("demo_skirmish", true)
	main._on_pause_suspend_save()
	main._on_title_continue_save()
	_win_with_wait(main)
	t.assert_false(SaveManager.has_suspend_save(), "Finishing clears the save")
	main._request_rollback()
	t.assert_true(SaveManager.has_suspend_save(), "Undoing the result brings the save back")
	_unmount_main(main)


func _test_replay_cannot_suspend(t: TestContext) -> void:
	var main: MainScript = _mount_main(t)
	if main == null:
		return
	main._start_battle("ember_vale", true)
	main._on_pause_suspend_save()
	main._start_battle("demo_skirmish", true)
	_win_with_wait(main)
	var path: String = ""
	for entry: Dictionary in SaveManager.list_replays():
		if not _replays_before.has(String(entry["path"])):
			path = String(entry["path"])
	main._start_replay(path)
	t.assert_true(main._replay_active, "Replay should be running")
	main._on_pause_suspend_save()
	t.assert_eq(
		String(SaveManager.peek_suspend_meta().get("meta", {}).get("map_id", "")),
		"ember_vale",
		"A replay must not replace the player's suspend save"
	)
	var turn: int = main._state.get_turn_number()
	main._request_end_phase()
	main._request_rollback()
	t.assert_eq(main._state.get_turn_number(), turn, "A replay can't be played from its menu")
	_unmount_main(main)


func _test_title_offers_last_map(t: TestContext) -> void:
	var main: MainScript = _mount_main(t)
	if main == null:
		return
	main._start_battle("ember_vale", true)
	main._open_title_screen()
	t.assert_eq(main._active_title_screen.get_selected_map_id(), "ember_vale", "The map just played stays chosen")
	main._active_title_screen.select_map("no_such_map")
	t.assert_eq(main._active_title_screen.get_selected_map_id(), "ember_vale", "An unknown map changes nothing")
	_unmount_main(main)


func _test_title_keeps_command(t: TestContext) -> void:
	var main: MainScript = _mount_main(t)
	if main == null:
		return
	main._open_title_screen()
	var title: TitleScreen = main._active_title_screen
	title._focus_control(title._controls_button)
	main._on_title_controls_requested()
	t.assert_true(main._active_pause_menu != null, "The settings are open")
	main._active_pause_menu.handle_semantic_action("cancel")
	t.assert_eq(main._ui_stack.top_screen(), title, "Back on the title")
	t.assert_eq(title._active_ctrl, title._controls_button, "The settings command is still chosen")
	_unmount_main(main)


func _test_leave_battle_asks(t: TestContext) -> void:
	var main: MainScript = _mount_main(t)
	if main == null:
		return
	main._start_battle("demo_skirmish", true)
	main._confirm_leave_battle(false)
	t.assert_not_null(main._active_confirm_dialog, "Leaving a live battle asks first")
	main._active_confirm_dialog.handle_semantic_action("cancel")
	t.assert_null(main._active_confirm_dialog, "Cancel closes the question")
	t.assert_eq(main._mode, MainScript.Mode.BROWSE, "Cancel keeps playing")
	main._confirm_leave_battle(false)
	main._active_confirm_dialog.chosen.emit("save")
	t.assert_eq(main._mode, MainScript.Mode.TITLE, "Save and leave goes to the title")
	t.assert_true(SaveManager.has_suspend_save(), "Save and leave writes the save")
	_unmount_main(main)


func _test_campaign_reset_asks(t: TestContext) -> void:
	var main: MainScript = _mount_main(t)
	if main == null:
		return
	main._campaign.reset(true, "casual")
	main._campaign.gold = 777
	main._on_campaign_reset()
	t.assert_eq(main._campaign.gold, 777, "Nothing is erased before the player confirms")
	main._active_confirm_dialog.chosen.emit("reset")
	t.assert_ne(main._campaign.gold, 777, "Confirming resets the campaign")
	_unmount_main(main)


func _test_defeat_summary(t: TestContext) -> void:
	var main: MainScript = _mount_main(t)
	if main == null:
		return
	main._start_battle("ember_vale", true)
	_find_character(main._state, "rowan").alive = false
	var text: String = main._build_battle_result_summary(false)
	t.assert_true(text.contains("Rowan"), "Names the fallen unit: %s" % text)
	t.assert_true(text.contains("Objective:"), "Names the objective: %s" % text)
	_unmount_main(main)


func _test_victory_summary(t: TestContext) -> void:
	var main: MainScript = _mount_main(t)
	if main == null:
		return
	main._start_battle("demo_skirmish", true)
	t.assert_eq(main._build_battle_result_summary(true), "Rout all enemy forces — won in 1 turn.", "One turn")
	main._state.scheduler._turn_number = 13
	t.assert_eq(main._build_battle_result_summary(true), "Rout all enemy forces — won in 13 turns.", "Many turns")
	main._start_battle("ember_vale", true)
	main._state.battle_over = true
	main._state.winner_faction = "player"
	t.assert_eq(main._build_battle_result_summary(true), "Defeat Captain Vael — Boss defeated in 1 turn.", "A deed is told")
	_unmount_main(main)


func _test_hud_phase_buttons(t: TestContext) -> void:
	var hud: BattleHud = BattleHud.new()
	hud.update_turn_info(1, "enemy", 5, 8, true, false)
	var ended: Array[int] = [0]
	hud.end_turn_clicked.connect(func() -> void: ended[0] += 1)
	hud._end_turn_btn.pressed.emit()
	t.assert_eq(ended[0], 0, "The turn cannot be ended during the enemy phase")
	t.assert_eq(hud._end_turn_btn.text, "Skip", "The button offers to skip the enemy phase instead")
	t.assert_true(hud._rollback_btn.disabled, "Undo is disabled during the enemy phase")
	hud.update_turn_info(2, "player", 5, 8, true, false)
	t.assert_false(hud._end_turn_btn.disabled, "End Turn is enabled during the player phase")
	t.assert_false(hud._rollback_btn.disabled, "Undo is enabled during the player phase")
	hud.free()


# ------------------------------------------------------------------------------
# Helpers
# ------------------------------------------------------------------------------

func _win_with_wait(main: MainScript) -> void:
	for foe: UnitInstance in main._state.get_faction_units("enemy", true):
		foe.hp = 0
		foe.alive = false
	for unit: UnitInstance in main._state.get_faction_units("player", true):
		if main._state.can_unit_act(unit.unit_id):
			main._execute_wait(unit.unit_id)
			return


## With some seeds the AI never finishes the battle.
func _fix_seed(main: MainScript, battle_seed: int) -> void:
	main._rng_seed = battle_seed
	main._use_fixed_rng_seed = true


func _simulate_to_end(main: MainScript) -> void:
	_simulate(main, MAX_SIM_COMMANDS)
	main._handle_battle_over()


func _simulate(main: MainScript, max_commands: int) -> void:
	var state: BattleState = main._state
	var executed: int = 0
	while not state.battle_over and executed < max_commands:
		var actor: UnitInstance = null
		for unit: UnitInstance in state.get_faction_units(state.get_current_faction(), true):
			if state.can_unit_act(unit.unit_id):
				actor = unit
				break
		if actor == null:
			state.execute(BattleCommand.end_phase())
			executed += 1
			continue
		for cmd: BattleCommand in AiController.decide_unit_actions(state, actor.unit_id):
			if state.battle_over:
				break
			state.execute(cmd)
			executed += 1


func _assert_replay_matches(t: TestContext, main: MainScript) -> void:
	t.assert_true(main._state.battle_over, "Simulated battle should finish")
	var expected: Dictionary = main._state.serialize_snapshot()
	var path: String = ""
	for entry: Dictionary in SaveManager.list_replays():
		if not _replays_before.has(String(entry["path"])):
			path = String(entry["path"])
	t.assert_ne(path, "", "Finishing a battle should save a replay")
	main._start_replay(path)
	# Headless replays still yield frames between steps, so apply them directly here.
	var actual: Dictionary = main._state.serialize_snapshot()
	t.assert_eq(actual["winner_faction"], expected["winner_faction"], "Replay should have the same winner")
	t.assert_eq(
		(actual["command_log"] as Array).size(),
		(expected["command_log"] as Array).size(),
		"Every replay command should be accepted"
	)
	t.assert_eq(
		JSON.stringify(actual["units"], "", true),
		JSON.stringify(expected["units"], "", true),
		"Replay should end with identical units"
	)


func _find_character(state: BattleState, character_id: String) -> UnitInstance:
	for unit: UnitInstance in state.get_all_units(false):
		if unit.character_id == character_id and unit.faction == "player":
			return unit
	return null


func _count_items(unit: UnitInstance) -> int:
	var count: int = unit.bag.size()
	for item: Variant in unit.equipment.values():
		if item != null:
			count += 1
	return count


func _clears(main: MainScript) -> int:
	return int(main._progress.get_map_record("demo_skirmish").get("clears", 0))


func _mount_main(t: TestContext) -> MainScript:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var main: MainScript = (load(MAIN_SCENE_PATH) as PackedScene).instantiate() as MainScript
	t.assert_not_null(main, "scenes/main.tscn must use src/main.gd")
	if main == null:
		return null
	tree.root.add_child(main)
	if not main.is_node_ready() and main._registry == null:
		main._ready()
		if main._input_router != null and not main._input_router.is_node_ready():
			main._input_router._ready()
	main._presenter.fast_mode = true
	return main


func _unmount_main(main: MainScript) -> void:
	if main.get_parent() != null:
		main.get_parent().remove_child(main)
	main.free()


func _backup_user_files() -> void:
	_backups.clear()
	for path: String in [
		CampaignManager.DEFAULT_CAMPAIGN_PATH,
		ProgressManager.DEFAULT_PROGRESS_PATH,
		SaveManager.DEFAULT_SUSPEND_PATH,
	]:
		_backups[path] = FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else null
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_replays_before.clear()
	for entry: Dictionary in SaveManager.list_replays():
		_replays_before.append(String(entry["path"]))


func _restore_user_files() -> void:
	for path: Variant in _backups.keys():
		if FileAccess.file_exists(String(path)):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(String(path)))
		if _backups[path] != null:
			var file: FileAccess = FileAccess.open(String(path), FileAccess.WRITE)
			file.store_string(String(_backups[path]))
			file.close()
	for entry: Dictionary in SaveManager.list_replays():
		if not _replays_before.has(String(entry["path"])):
			SaveManager.delete_replay(String(entry["path"]))
