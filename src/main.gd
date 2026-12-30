extends Node
## Main integration controller for Noname Tactical RPG.
## Wires DataRegistry, BattleState, BoardView, OnMapCombatPresenter,
## InputRouter, SfxBank, BattleHud, and UiStack strictly through public contracts.

enum Mode {
	TITLE,
	BROWSE,
	UNIT_SELECTED,
	ACTION_MENU,
	TARGET_SELECT,
	TERRAIN_TARGET_SELECT,
	HEAL_TARGET_SELECT,
	ASSIST_TARGET_SELECT,
	REPLAY,
	BUSY,
	BATTLE_OVER,
}

const MAX_SAVED_REPLAYS: int = 20
## Time to see who acts before the first step, and how much of it comes after a camera move or
## before a walk that leads to nothing.
const ACTION_BEAT: float = 0.18
const ARRIVAL_BEAT: float = 0.09
## After a fight, so that the last number can be read before the next unit is shown.
const FIGHT_BEAT: float = 0.06
## After a drawn fight the board is in view again; its bars need this long to show the outcome.
const BOARD_RETURN_BEAT: float = 0.3
## How long a level gained in a phase of the others stays readable before they go on.
const LEVEL_UP_BEAT: float = 1.35
const UNIT_POINT_HEIGHTS: Array[float] = [0.0, 0.7, 1.3]

var _registry: DataRegistry = null
var _settings: GameSettings = null
var _progress: ProgressManager = null
var _campaign: CampaignManager = null
var _state: BattleState = null
var _board: BoardView = null
var _presenter: OnMapCombatPresenter = null
var _input_router: InputRouter = null
var _sfx: SfxBank = null
var _ambience: AmbienceLayer = null
var _music: MusicLayer = null
var _ui_layer: CanvasLayer = null
var _hud: BattleHud = null
var _ui_stack: UiStack = null
var _scene_fade: SceneFade = null

var _mode: Mode = Mode.TITLE
var _current_map_id: String = "demo_skirmish"
var _rng_seed: int = 1337
var _use_fixed_rng_seed: bool = false

var _cursor_tile: Vector2i = Vector2i(0, 0)
var _selected_unit_id: String = ""
var _reachable_tiles: Dictionary = {}
var _attackable_targets: Array[String] = []
var _target_index: int = 0
var _attackable_terrain_tiles: Array[Vector2i] = []
var _terrain_target_index: int = 0
var _healable_targets: Array[String] = []
var _heal_target_index: int = 0
var _active_assist_id: String = ""
var _assist_targets: Array[String] = []
var _assist_target_index: int = 0
var _moved_before_action_menu: bool = false
var _pre_move_undo_depth: int = -1
var _battle_session_id: int = 0
var _danger_zone_enabled: bool = false
## True from the start of the enemy phase until control returns to the player.
var _other_phase_running: bool = false
## Unit on the unit card while something is being shown, instead of the one under the cursor.
var _presented_unit_id: String = ""
## Unit id -> its "xp", "level" and "hp_gain" from before the fight being shown, for the unit card
## (see BattleHud.update_unit_card).
var _values_before: Dictionary[String, Dictionary] = {}
var _battle_friendly_start_count: int = 0
var _battle_result_recorded: bool = false
## Seed and starting snapshot of the current battle, saved with its replay so playback is exact.
var _battle_seed: int = 1337
var _battle_initial_snapshot: Dictionary = {}
## True when the current battle was resumed from the suspend save (and so may delete it when it ends).
var _battle_from_suspend: bool = false
## Campaign roster revision this battle started from, or -1 when it is not a campaign battle.
## If the campaign has moved on by the time the battle ends, its units are not written back.
var _battle_campaign_revision: int = -1
## Suspend save deleted when the resumed battle ended, put back if that result is undone.
var _finished_suspend_save: Dictionary = {}
## Progress/campaign data from just before the last result, restored if that result is undone.
var _records_before_result: Dictionary = {}
var _replay_active: bool = false

var _active_action_menu: ActionMenu = null
var _active_forecast_panel: CombatForecastPanel = null
var _active_inventory_panel: InventoryPanel = null
var _active_inspect_panel: UnitInspectPanel = null
var _active_pause_menu: PauseControlsMenu = null
var _active_prep_panel: FormationPrepPanel = null
var _active_title_screen: TitleScreen = null
var _active_campaign_panel: CampaignConvoyPanel = null
var _active_mod_panel: ModManagerPanel = null
var _active_combat_anim_screen: CombatAnimationScreen = null
var _active_confirm_dialog: ConfirmDialog = null
var _active_cutscene_screen: StoryCutsceneScreen = null


func _ready() -> void:
	# _notification() asks first when closing the window would lose a battle.
	if is_inside_tree():
		get_tree().auto_accept_quit = false
	_registry = DataRegistry.new()
	var load_errors: Array[String] = _registry.load_all()
	if not load_errors.is_empty():
		for err: String in load_errors:
			printerr("[DataRegistry] %s" % err)

	_settings = GameSettings.new()
	_settings.load_from_disk()
	_apply_ui_skin()

	_progress = ProgressManager.new()
	_progress.load_from_disk()

	_campaign = CampaignManager.new()
	_campaign.set_registry(_registry)
	_campaign.load_from_disk()

	_sfx = SfxBank.new()
	_sfx.name = "SfxBank"
	_sfx.muted = _settings.sfx_muted
	add_child(_sfx)

	_ambience = AmbienceLayer.new()
	_ambience.name = "AmbienceLayer"
	_ambience.set_ambience_enabled(not _settings.sfx_muted)
	add_child(_ambience)

	_music = MusicLayer.new()
	_music.name = "MusicLayer"
	_music.set_music_enabled(_settings.music_enabled)
	add_child(_music)

	_apply_audio_volumes()
	_apply_display_mode()

	_input_router = InputRouter.new()
	_input_router.name = "InputRouter"
	add_child(_input_router)
	_connect_input_signals()

	_board = BoardView.new()
	_board.name = "BoardView"
	add_child(_board)

	_presenter = OnMapCombatPresenter.new()
	_presenter.name = "OnMapCombatPresenter"
	add_child(_presenter)
	_presenter.unit_presented.connect(_on_unit_presented)
	_presenter.health_presented.connect(_on_health_presented)
	_apply_presenter_speed()

	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "UiLayer"
	_ui_layer.layer = 10
	add_child(_ui_layer)

	_hud = BattleHud.new()
	_hud.name = "BattleHud"
	_hud.visible = false
	_ui_layer.add_child(_hud)
	_connect_hud_signals()

	_ui_stack = UiStack.new()
	_ui_stack.name = "UiStack"
	_ui_layer.add_child(_ui_stack)

	_scene_fade = SceneFade.new()
	_ui_layer.add_child(_scene_fade)

	var cli: Dictionary = _parse_cli_args()
	var requested_map: String = String(cli.get("map", "demo_skirmish"))
	if _registry.get_map_def(requested_map) == null:
		var maps: PackedStringArray = _registry.list_ids("maps")
		if not maps.is_empty():
			requested_map = maps[0]
	_current_map_id = requested_map

	var screenshot_path: String = String(cli.get("screenshot", ""))
	if cli.has("seed"):
		_rng_seed = int(cli["seed"])
		_use_fixed_rng_seed = true
	if screenshot_path != "":
		_use_fixed_rng_seed = true
		_start_battle(_current_map_id, true)
		call_deferred("_capture_screenshot_and_quit", screenshot_path)
		return

	# Render a live 2.5D board backdrop behind the TitleScreen.
	_build_backdrop_board(_current_map_id)
	_open_title_screen()


## Tells the camera which part of the board the HUD panels cover; their width depends on the theme.
func _update_camera_insets() -> void:
	if _state == null or _hud == null or not _hud.is_visible_in_tree():
		return
	var view: Vector2 = _hud.get_viewport_rect().size
	var free_area: Rect2 = _hud.get_visible_board_rect()
	_board.get_camera().set_view_insets(
		free_area.position.x, free_area.position.y, view.x - free_area.end.x, view.y - free_area.end.y
	)


## The first view of a battle: as many units as the free part of the screen can hold.
func _frame_opening_view(immediate: bool) -> void:
	_update_camera_insets()
	_board.frame_units(_state, _hud.get_covered_rects(), immediate)


## Shows the UI theme from the settings, or the default one while its pack is not loaded.
func _apply_ui_skin() -> void:
	var skin: Dictionary = _registry.get_ui_skin(_settings.ui_skin_id)
	if skin.is_empty():
		skin = _registry.get_ui_skin(GameSettings.DEFAULT_UI_SKIN_ID)
	TacticalUiTheme.apply_skin(skin)


func _parse_cli_args() -> Dictionary:
	var result: Dictionary = {}
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var i: int = 0
	while i < args.size():
		var arg: String = args[i]
		if arg == "--screenshot" and i + 1 < args.size():
			result["screenshot"] = args[i + 1]
			i += 2
		elif arg == "--map" and i + 1 < args.size():
			result["map"] = args[i + 1]
			i += 2
		elif arg == "--seed" and i + 1 < args.size():
			result["seed"] = int(args[i + 1])
			i += 2
		else:
			i += 1
	return result


func _capture_screenshot_and_quit(output_path: String) -> void:
	# Select the first player unit so overlays, 3D board, units, and HUD are all visible.
	var players: Array[UnitInstance] = _state.get_faction_units("player", true)
	if not players.is_empty():
		var first_unit: UnitInstance = players[0]
		_cursor_tile = first_unit.pos
		_board.set_cursor_tile(_cursor_tile)
		_select_unit(first_unit.unit_id)
		_board.get_camera().focus_tile(first_unit.pos, true)
		_refresh_hud_cards()

	for _frame: int in range(4):
		await get_tree().process_frame

	if DisplayServer.get_name() == "headless":
		print("SCREENSHOT_SKIPPED_HEADLESS: %s (run with display/GPU to capture PNG)" % output_path)
		get_tree().quit(0)
		return

	var vp: Viewport = get_viewport()
	if vp != null and vp.get_texture() != null:
		var img: Image = vp.get_texture().get_image()
		if img != null:
			var err: Error = img.save_png(output_path)
			if err == OK:
				print("SCREENSHOT_SAVED: %s" % output_path)
			else:
				printerr("Failed to save screenshot (%d): %s" % [err, output_path])
	get_tree().quit(0)


func _connect_input_signals() -> void:
	_input_router.action_triggered.connect(_on_action_triggered)
	_input_router.direction_pressed.connect(_on_direction_pressed)
	_input_router.pointer_moved.connect(_on_pointer_moved)
	_input_router.pointer_clicked.connect(_on_pointer_clicked)
	_input_router.camera_pan_drag.connect(_on_camera_pan_drag)
	_input_router.device_changed.connect(_on_device_changed)


func _connect_hud_signals() -> void:
	_hud.end_turn_clicked.connect(_request_end_phase)
	_hud.rollback_clicked.connect(_request_rollback)
	_hud.danger_zone_clicked.connect(_toggle_danger_zone)
	_hud.pause_clicked.connect(_open_pause_menu)
	_hud.return_to_title_clicked.connect(_return_to_title)
	_hud.restart_battle_clicked.connect(func() -> void: _start_battle(_current_map_id))
	_hud.minimap_tile_clicked.connect(_on_minimap_tile_clicked)
	_hud.resized.connect(_update_camera_insets)
	if _hud.has_signal("rotate_left_clicked"):
		_hud.connect("rotate_left_clicked", _on_action_triggered.bind("camera_rot_left"))
	if _hud.has_signal("rotate_right_clicked"):
		_hud.connect("rotate_right_clicked", _on_action_triggered.bind("camera_rot_right"))
	if _hud.has_signal("inspect_clicked"):
		_hud.connect("inspect_clicked", _on_action_triggered.bind("inspect"))
	if _hud.has_signal("skip_phase_clicked"):
		_hud.connect("skip_phase_clicked", _skip_other_phase)


# ==============================================================================
# Title Screen & Battle Lifecycle
# ==============================================================================

func _build_backdrop_board(map_id: String) -> void:
	var preview_state: BattleState = BattleState.new()
	preview_state.setup(_registry, map_id, _rng_seed)
	_board.build_from_state(preview_state)
	_board.clear_action_overlays()


func _open_title_screen() -> void:
	if _mode != Mode.TITLE:
		_scene_fade.carry_over()
	_battle_session_id += 1
	_other_phase_running = false
	_replay_active = false
	_mode = Mode.TITLE
	_stop_ambience()
	if _hud != null and _hud.has_method("set_replay_banner"):
		_hud.set_replay_banner(false)
	if _board != null:
		_board.set_fog_visibility([], [], false)
	if _progress != null:
		_progress.load_from_disk()
	if _campaign != null:
		_campaign.load_from_disk()
	_play_music_track("title")
	_clear_selection()
	_hud.visible = false
	_hud.hide_battle_result()
	_ui_stack.clear_screens(true)
	_clear_screen_refs()

	_active_title_screen = TitleScreen.new()
	_active_title_screen.fills_screen = true
	_active_title_screen.configure(_registry, _progress)
	_active_title_screen.select_map(_current_map_id)
	if _settings != null and _active_title_screen.has_method("set_difficulty_display"):
		_active_title_screen.set_difficulty_display(_settings.difficulty_id)
	if _campaign != null and _active_title_screen.has_method("set_campaign_summary"):
		_active_title_screen.set_campaign_summary(_campaign.enabled, _campaign.gold, _campaign.defeat_mode)
	if _active_title_screen.has_signal("campaign_convoy_requested"):
		_active_title_screen.campaign_convoy_requested.connect(_open_campaign_convoy_panel)
	if _active_title_screen.has_signal("mod_manager_requested"):
		_active_title_screen.mod_manager_requested.connect(_open_mod_manager_panel)
	if _active_title_screen.has_signal("difficulty_cycle_requested"):
		_active_title_screen.difficulty_cycle_requested.connect(_on_title_difficulty_cycle)
	var save_peek: Dictionary = SaveManager.peek_suspend_meta()
	if bool(save_peek.get("ok", false)):
		var meta: Dictionary = save_peek.get("meta", {})
		var map_label: String = String(meta.get("map_name", meta.get("map_id", "Battle")))
		var turn_num: int = int(meta.get("turn", 1))
		_active_title_screen.set_suspend_save_info(true, "%s — Turn %d" % [map_label, turn_num])
	else:
		_active_title_screen.set_suspend_save_info(false)
	_active_title_screen.continue_save_requested.connect(_on_title_continue_save)
	_active_title_screen.start_game_requested.connect(_on_title_start_game)
	_active_title_screen.controls_requested.connect(_on_title_controls_requested)
	_active_title_screen.quit_requested.connect(func() -> void: get_tree().quit(0))
	_ui_stack.push_screen(_active_title_screen)


func _on_title_continue_save() -> void:
	var loaded: Dictionary = SaveManager.load_suspend()
	if not bool(loaded.get("ok", false)):
		_sfx.play("cancel")
		_open_title_screen()
		return
	_sfx.play("confirm")
	_resume_from_suspend(loaded)


func _resume_from_suspend(loaded: Dictionary) -> void:
	_scene_fade.carry_over()
	_battle_session_id += 1
	_other_phase_running = false
	_replay_active = false
	_ui_stack.clear_screens(true)
	_clear_screen_refs()
	_hud.hide_battle_result()
	if _hud.has_method("set_replay_banner"):
		_hud.set_replay_banner(false)
	if _hud.has_method("clear_combat_log"):
		_hud.clear_combat_log()
	_hud.visible = true

	var snap: Dictionary = loaded.get("snapshot", {})
	var meta: Dictionary = loaded.get("meta", {})
	var target_map_id: String = String(snap.get("map_id", meta.get("map_id", ""))).strip_edges()
	if target_map_id == "" or _registry.get_map_def(target_map_id) == null:
		_sfx.play("cancel")
		_open_title_screen()
		_show_notice(
			"Can't continue this battle",
			"The map \"%s\" is not installed. Put its data pack back to continue." % String(meta.get("map_name", target_map_id))
		)
		return
	_current_map_id = target_map_id

	_state = BattleState.new()
	_state.registry = _registry
	_state.restore_snapshot(snap)
	if _state.grid == null or _state.grid.width <= 0 or _state.grid.height <= 0:
		_sfx.play("cancel")
		_open_title_screen()
		return
	_battle_result_recorded = false
	_records_before_result.clear()
	_battle_from_suspend = true
	_finished_suspend_save.clear()
	# Saves written before this field existed count as current.
	_battle_campaign_revision = int(meta.get("campaign_revision", _current_campaign_revision()))
	_battle_seed = int(_state.rng.serialize().get("seed", _rng_seed))
	var raw_initial: Variant = meta.get("initial_snapshot", {})
	_battle_initial_snapshot = (raw_initial as Dictionary).duplicate(true) if raw_initial is Dictionary else {}
	var saved_friendly_start: int = int(meta.get("friendly_start_count", -1))
	if saved_friendly_start >= 0:
		_battle_friendly_start_count = saved_friendly_start
	else:
		_battle_friendly_start_count = (
			_state.get_faction_units("player", true).size() + _state.get_faction_units("ally", true).size()
		)
	_presenter.fast_mode = (DisplayServer.get_name() == "headless")
	_presenter.bind_context(_state, _board, _sfx)
	_apply_presenter_speed()

	_board.build_from_state(_state)
	_danger_zone_enabled = false
	_clear_selection()

	var players: Array[UnitInstance] = _state.get_faction_units("player", true)
	if not players.is_empty():
		_cursor_tile = players[0].pos
	else:
		_cursor_tile = Vector2i(_state.grid.width / 2, _state.grid.height / 2)

	_board.set_cursor_tile(_cursor_tile)
	_board.get_camera().focus_tile(_cursor_tile, true)

	_start_ambience_for_map(_current_map_id)
	_play_music_track(_battle_music_track_for_map(_current_map_id))
	_refresh_all_hud()
	_frame_opening_view(true)
	if _state.battle_over:
		_handle_battle_over()
		return
	_mode = Mode.BROWSE
	_sfx.play("phase_player")
	if _campaign != null and _campaign.enabled and not _is_campaign_battle_current():
		_hud.show_status_toast("Your campaign has moved on. This battle won't change your units.")
	else:
		_hud.show_status_toast("Resumed on turn %d" % _state.get_turn_number())
	if _state.get_current_faction() != "player":
		await _run_enemy_phase()


func _on_title_start_game(map_id: String) -> void:
	_sfx.play("confirm")
	_start_battle(map_id)


func _on_title_controls_requested() -> void:
	_sfx.play("confirm")
	_open_pause_menu(false)


func _on_title_difficulty_cycle() -> void:
	var order: Array[String] = ["story", "normal", "trial"]
	var cur: String = _settings.difficulty_id if _settings != null else "normal"
	var idx: int = order.find(cur)
	var next_id: String = order[(idx + 1) % order.size()]
	_on_difficulty_changed(next_id)
	if _active_title_screen != null and _active_title_screen.has_method("set_difficulty_display"):
		_active_title_screen.set_difficulty_display(next_id)


func _open_campaign_convoy_panel() -> void:
	if _active_campaign_panel != null or _campaign == null:
		return
	_sfx.play("confirm")
	_active_campaign_panel = CampaignConvoyPanel.new()
	_refresh_panel_hints()
	_active_campaign_panel.configure(_campaign, _registry)
	_active_campaign_panel.campaign_toggled.connect(_on_campaign_toggled)
	_active_campaign_panel.defeat_mode_toggled.connect(_on_campaign_defeat_mode_toggled)
	_active_campaign_panel.buy_item_requested.connect(_on_campaign_buy_item)
	_active_campaign_panel.sell_convoy_requested.connect(_on_campaign_sell_convoy)
	if _active_campaign_panel.has_signal("withdraw_convoy_requested"):
		_active_campaign_panel.withdraw_convoy_requested.connect(_on_campaign_withdraw_convoy)
	if _active_campaign_panel.has_signal("deposit_bag_requested"):
		_active_campaign_panel.deposit_bag_requested.connect(_on_campaign_deposit_bag)
	if _active_campaign_panel.has_signal("equip_roster_item_requested"):
		_active_campaign_panel.equip_roster_item_requested.connect(_on_campaign_equip_roster_item)
	_active_campaign_panel.reset_campaign_requested.connect(_on_campaign_reset)
	_active_campaign_panel.closed.connect(_close_campaign_convoy_panel)
	_ui_stack.push_screen(_active_campaign_panel)


func _close_campaign_convoy_panel() -> void:
	_sfx.play("cancel")
	if _active_campaign_panel != null and _ui_stack.top_screen() == _active_campaign_panel:
		_ui_stack.pop_screen(true)
	_active_campaign_panel = null


func _refresh_campaign_panel_and_title() -> void:
	if _active_campaign_panel != null:
		_active_campaign_panel.refresh()
	if (
		_campaign != null
		and _active_title_screen != null
		and _active_title_screen.has_method("set_campaign_summary")
	):
		_active_title_screen.set_campaign_summary(_campaign.enabled, _campaign.gold, _campaign.defeat_mode)


func _on_campaign_toggled(enabled: bool) -> void:
	if _campaign == null:
		return
	_campaign.enabled = enabled
	_campaign.save_to_disk()
	_refresh_campaign_panel_and_title()


func _on_campaign_defeat_mode_toggled(mode: String) -> void:
	if _campaign == null:
		return
	_campaign.set_defeat_mode(mode)
	_campaign.save_to_disk()
	_refresh_campaign_panel_and_title()


func _on_campaign_buy_item(item_id: String) -> void:
	if _campaign == null:
		return
	var res: Dictionary = _campaign.buy_item(item_id, _registry)
	if bool(res.get("ok", false)):
		_sfx.play("confirm")
		_campaign.save_to_disk()
		_refresh_campaign_panel_and_title()
	else:
		_sfx.play("cancel")


func _on_campaign_sell_convoy(idx: int) -> void:
	if _campaign == null:
		return
	var res: Dictionary = _campaign.sell_convoy_item(idx, _registry)
	if bool(res.get("ok", false)):
		_sfx.play("confirm")
		_campaign.save_to_disk()
		_refresh_campaign_panel_and_title()
	else:
		_sfx.play("cancel")


func _on_campaign_withdraw_convoy(character_id: String, convoy_index: int) -> void:
	if _campaign == null or not _campaign.has_method("withdraw_from_convoy"):
		return
	var res: Dictionary = _campaign.withdraw_from_convoy(character_id, convoy_index, _registry)
	if bool(res.get("ok", false)):
		_sfx.play("confirm")
		_campaign.save_to_disk()
		_refresh_campaign_panel_and_title()
	else:
		_sfx.play("cancel")


func _on_campaign_deposit_bag(character_id: String, bag_index: int) -> void:
	if _campaign == null or not _campaign.has_method("deposit_to_convoy"):
		return
	var res: Dictionary = _campaign.deposit_to_convoy(character_id, bag_index, _registry)
	if bool(res.get("ok", false)):
		_sfx.play("confirm")
		_campaign.save_to_disk()
		_refresh_campaign_panel_and_title()
	else:
		_sfx.play("cancel")


func _on_campaign_equip_roster_item(character_id: String, bag_index: int) -> void:
	if _campaign == null or not _campaign.has_method("equip_roster_bag_item"):
		return
	var res: Dictionary = _campaign.equip_roster_bag_item(character_id, bag_index, _registry)
	if bool(res.get("ok", false)):
		_sfx.play("confirm")
		_campaign.save_to_disk()
		_refresh_campaign_panel_and_title()
	else:
		_sfx.play("cancel")


func _on_campaign_reset() -> void:
	if _campaign == null:
		return
	_open_confirm_dialog(
		"Reset the campaign?",
		"This erases all units, gold, items and support bonds. It can't be undone.",
		[
			{ "id": "cancel", "label": "Keep my campaign" },
			{ "id": "reset", "label": "Erase and start over" },
		],
		func(choice_id: String) -> void:
			if choice_id == "reset":
				_reset_campaign()
	)


func _reset_campaign() -> void:
	_campaign.reset(_campaign.enabled, _campaign.defeat_mode)
	_campaign.save_to_disk()
	_refresh_campaign_panel_and_title()


func _open_mod_manager_panel() -> void:
	if _active_mod_panel != null:
		return
	_sfx.play("confirm")
	_active_mod_panel = ModManagerPanel.new()
	_refresh_panel_hints()
	_active_mod_panel.configure(_registry, _progress)
	if _active_mod_panel.has_method("set_replays"):
		_active_mod_panel.set_replays(SaveManager.list_replays())
	if _active_mod_panel.has_signal("replay_requested"):
		_active_mod_panel.replay_requested.connect(_on_mod_replay_requested)
	if _active_mod_panel.has_signal("delete_replay_requested"):
		_active_mod_panel.delete_replay_requested.connect(_on_mod_delete_replay_requested)
	_active_mod_panel.closed.connect(_close_mod_manager_panel)
	_ui_stack.push_screen(_active_mod_panel)


func _on_mod_replay_requested(replay_path: String) -> void:
	_sfx.play("confirm")
	_close_mod_manager_panel()
	await _start_replay(replay_path)


func _on_mod_delete_replay_requested(replay_path: String) -> void:
	var err: Error = SaveManager.delete_replay(replay_path)
	if err == OK:
		_sfx.play("confirm")
	else:
		_sfx.play("cancel")
	if _active_mod_panel != null and _active_mod_panel.has_method("set_replays"):
		_active_mod_panel.set_replays(SaveManager.list_replays())


func _close_mod_manager_panel() -> void:
	_sfx.play("cancel")
	if _active_mod_panel != null and _ui_stack.top_screen() == _active_mod_panel:
		_ui_stack.pop_screen(true)
	_active_mod_panel = null


func _start_replay(replay_path: String) -> void:
	var loaded: Dictionary = SaveManager.load_replay(replay_path)
	if not bool(loaded.get("ok", false)):
		_sfx.play("cancel")
		return
	var map_id: String = String(loaded.get("map_id", "")).strip_edges()
	if map_id == "" or _registry.get_map_def(map_id) == null:
		_sfx.play("cancel")
		_show_notice("Can't play this replay", "Its map is not installed. Put its data pack back to watch it.")
		return

	_scene_fade.carry_over()
	_battle_session_id += 1
	var session: int = _battle_session_id
	_replay_active = true
	_current_map_id = map_id
	_ui_stack.clear_screens(true)
	_clear_screen_refs()
	_hud.hide_battle_result()
	if _hud.has_method("clear_combat_log"):
		_hud.clear_combat_log()
	_hud.visible = true

	var replay_seed: int = int(loaded.get("rng_seed", 1337))
	var replay_meta: Dictionary = loaded.get("meta", {}) as Dictionary
	var replay_cmds: Array[Dictionary] = []
	var raw_cmds: Variant = loaded.get("commands", [])
	if raw_cmds is Array:
		for entry: Variant in (raw_cmds as Array):
			if entry is Dictionary:
				replay_cmds.append(entry as Dictionary)

	_state = BattleState.new()
	var saved_diff: String = String(replay_meta.get("difficulty_id", replay_meta.get("difficulty", ""))).strip_edges().to_lower()
	if saved_diff != "":
		_state.difficulty_id = saved_diff
	_state.setup(_registry, map_id, replay_seed)
	# Newer replays carry the exact starting state (campaign roster, bonds, difficulty).
	var raw_initial: Variant = replay_meta.get("initial_snapshot", {})
	if (
		raw_initial is Dictionary
		and SaveManager.is_valid_snapshot(raw_initial as Dictionary)
		and String((raw_initial as Dictionary).get("map_id", "")) == map_id
	):
		_state.restore_snapshot(raw_initial as Dictionary)
	_battle_result_recorded = true
	_battle_from_suspend = false
	_battle_campaign_revision = -1
	_finished_suspend_save.clear()
	_records_before_result.clear()
	_battle_friendly_start_count = (
		_state.get_faction_units("player", true).size() + _state.get_faction_units("ally", true).size()
	)
	_presenter.fast_mode = (DisplayServer.get_name() == "headless")
	_presenter.bind_context(_state, _board, _sfx)
	_apply_presenter_speed()

	_board.build_from_state(_state)
	_danger_zone_enabled = false
	_clear_selection()
	_mode = Mode.REPLAY

	var players: Array[UnitInstance] = _state.get_faction_units("player", true)
	if not players.is_empty():
		_cursor_tile = players[0].pos
	else:
		_cursor_tile = Vector2i(_state.grid.width / 2, _state.grid.height / 2)
	_board.set_cursor_tile(_cursor_tile)
	_board.get_camera().focus_tile(_cursor_tile, true)

	_start_ambience_for_map(map_id)
	_play_music_track(_battle_music_track_for_map(map_id))
	var total_steps: int = replay_cmds.size()
	if _hud.has_method("set_replay_banner"):
		_hud.set_replay_banner(true, "REPLAY — Step 0/%d  •  Esc: Exit" % total_steps)
	_refresh_all_hud()
	_frame_opening_view(true)

	var acting_id: String = ""
	for idx: int in range(total_steps):
		if session != _battle_session_id or not _replay_active:
			return
		var cmd: BattleCommand = BattleCommand.deserialize(replay_cmds[idx])
		if cmd.actor_id != "" and cmd.actor_id != acting_id:
			var staging: ActionStaging = _plan_replay_action(replay_cmds, idx)
			await _stage_action(staging, true)
			if session != _battle_session_id or not _replay_active:
				return
			_presenter.follow_walks = false
		acting_id = cmd.actor_id
		var res: Dictionary = _state.execute(cmd)
		if bool(res.get("ok", false)):
			var events: Array[Dictionary] = res.get("events", [] as Array[Dictionary])
			await _play_battle_events(events, session)
			if session != _battle_session_id or not _replay_active:
				return
			_board.sync_tiles_from_state(_state)
			_board.sync_units(_state, true)
		if _hud.has_method("set_replay_banner"):
			_hud.set_replay_banner(
				true,
				"REPLAY — Turn %d • Step %d/%d  •  Esc: Exit" % [
					_state.get_turn_number(),
					idx + 1,
					total_steps,
				]
			)
		_refresh_all_hud()
		if not _presenter.fast_mode and is_inside_tree():
			await get_tree().create_timer(0.16 / _animation_speed_setting()).timeout
			if session != _battle_session_id or not _replay_active:
				return

	if session == _battle_session_id and _replay_active:
		if _hud.has_method("set_replay_banner"):
			_hud.set_replay_banner(
				true,
				"REPLAY COMPLETE (%d/%d steps)  •  Esc: Return to Title" % [total_steps, total_steps]
			)


## Everything the unit does from here on, up to the order of another one.
func _plan_replay_action(replay_cmds: Array[Dictionary], from: int) -> ActionStaging:
	var orders: Array[BattleCommand] = []
	var actor_id: String = String(replay_cmds[from].get("actor_id", ""))
	for idx: int in range(from, replay_cmds.size()):
		if String(replay_cmds[idx].get("actor_id", "")) != actor_id:
			break
		orders.append(BattleCommand.deserialize(replay_cmds[idx]))
	return ActionStaging.plan(_state, actor_id, orders)


func _exit_replay() -> void:
	if not _replay_active:
		return
	_replay_active = false
	_sfx.play("cancel")
	_open_title_screen()


func _return_to_title() -> void:
	_sfx.play("cancel")
	_open_title_screen()


func _start_battle(map_id: String, instant_camera: bool = false) -> void:
	_scene_fade.carry_over()
	_battle_session_id += 1
	_other_phase_running = false
	_replay_active = false
	_current_map_id = map_id
	_ui_stack.clear_screens(true)
	_clear_screen_refs()
	_hud.hide_battle_result()
	if _hud.has_method("set_replay_banner"):
		_hud.set_replay_banner(false)
	if _hud.has_method("clear_combat_log"):
		_hud.clear_combat_log()
	_hud.visible = true

	_state = BattleState.new()
	if _settings != null:
		_state.difficulty_id = _settings.difficulty_id
	var battle_seed: int = _rng_seed
	if not _use_fixed_rng_seed:
		var seeder: RandomNumberGenerator = RandomNumberGenerator.new()
		seeder.randomize()
		battle_seed = int(seeder.randi())
		if battle_seed == 0:
			battle_seed = 1337
		_rng_seed = battle_seed
	_state.setup(_registry, map_id, battle_seed)
	if _campaign != null and _campaign.enabled:
		if _state.has_method("apply_campaign_roster"):
			_state.apply_campaign_roster(_campaign.roster, _campaign.defeat_mode == "permadeath")
		if _state.has_method("set_support_bonds"):
			_state.set_support_bonds(_campaign.bonds)
	_battle_seed = battle_seed
	_battle_initial_snapshot = _state.serialize_snapshot()
	_battle_from_suspend = false
	_battle_campaign_revision = _current_campaign_revision()
	_finished_suspend_save.clear()
	_battle_result_recorded = false
	_records_before_result.clear()
	_battle_friendly_start_count = (
		_state.get_faction_units("player", true).size() + _state.get_faction_units("ally", true).size()
	)
	_presenter.fast_mode = (DisplayServer.get_name() == "headless")
	_presenter.bind_context(_state, _board, _sfx)
	_apply_presenter_speed()

	_board.build_from_state(_state)
	_danger_zone_enabled = false
	_clear_selection()

	var players: Array[UnitInstance] = _state.get_faction_units("player", true)
	if not players.is_empty():
		_cursor_tile = players[0].pos
	else:
		_cursor_tile = Vector2i(_state.grid.width / 2, _state.grid.height / 2)

	_board.set_cursor_tile(_cursor_tile)
	_board.get_camera().focus_tile(_cursor_tile, instant_camera)

	_start_ambience_for_map(map_id)
	_play_music_track(_battle_music_track_for_map(map_id))
	_refresh_all_hud()
	_frame_opening_view(instant_camera)
	if _state.battle_over:
		_handle_battle_over()
		return
	var map_def: MapDef = _registry.get_map_def(map_id)
	var intro_key: String = "%s:intro" % map_id
	if (
		map_def != null
		and not map_def.intro_cutscene.is_empty()
		and _should_play_cutscene(intro_key)
		and not instant_camera
	):
		_mark_cutscene_seen(intro_key)
		_launch_intro_cutscene(map_def, _battle_session_id)
		return

	_mode = Mode.BROWSE
	_sfx.play("phase_player")
	if not instant_camera:
		_open_player_phase()


## Shows the objective, returns to the squad, then announces the phase.
func _open_player_phase() -> void:
	var session: int = _battle_session_id
	_frame_opening_view(false)
	if _board.play_opening_pan(_state, _cursor_tile, _board.get_camera().get_target_focus()):
		await _board.get_camera().opening_pan_finished
		if session != _battle_session_id or _mode != Mode.BROWSE:
			return
	_hud.show_phase_banner(_state.get_current_faction(), _state.get_turn_number())


func _clear_screen_refs() -> void:
	_presented_unit_id = ""
	_values_before.clear()
	if _presenter != null:
		_presenter.follow_walks = true
		_presenter.next_walk_view = []
	_active_action_menu = null
	_active_forecast_panel = null
	_active_inventory_panel = null
	_active_inspect_panel = null
	_active_pause_menu = null
	_active_prep_panel = null
	_active_title_screen = null
	_active_campaign_panel = null
	_active_mod_panel = null
	_active_combat_anim_screen = null
	_active_cutscene_screen = null
	_active_confirm_dialog = null


# ==============================================================================
# Cinematic Cutscenes & Biome Ambience
# ==============================================================================

func _can_play_cutscenes() -> bool:
	if not is_inside_tree():
		return false
	if DisplayServer.get_name() == "headless":
		return false
	if _settings != null and not _settings.cutscenes_enabled:
		return false
	if _presenter == null or _presenter.fast_mode:
		return false
	return true


func _should_play_cutscene(cutscene_key: String) -> bool:
	if not _can_play_cutscenes():
		return false
	if (
		_settings != null
		and _settings.skip_seen_cutscenes
		and _progress != null
		and _progress.has_seen_cutscene(cutscene_key)
	):
		return false
	return true


func _mark_cutscene_seen(cutscene_key: String) -> void:
	if _progress == null or cutscene_key.strip_edges() == "":
		return
	if not _progress.has_seen_cutscene(cutscene_key):
		_progress.mark_cutscene_seen(cutscene_key)
		_progress.save_to_disk()


func _launch_intro_cutscene(map_def: MapDef, session: int) -> void:
	_mode = Mode.BUSY
	var screen: StoryCutsceneScreen = StoryCutsceneScreen.new()
	screen.fills_screen = true
	_active_cutscene_screen = screen
	screen.configure(map_def.intro_cutscene, {
		"map_name": map_def.name,
		"map_id": map_def.id,
		"backdrop_id": map_def.backdrop_id,
		"title": map_def.name,
		"sfx": _sfx,
		"speaker_factions": _speaker_factions(map_def),
	})
	screen.finished.connect(_on_intro_cutscene_finished.bind(screen, session), CONNECT_ONE_SHOT)
	_ui_stack.push_screen(screen)
	screen.play()


## Name -> faction of everyone on the map or still to arrive, for the name bands in cutscenes.
func _speaker_factions(map_def: MapDef) -> Dictionary:
	var sides: Dictionary = {}
	for wave: Dictionary in map_def.reinforcements:
		for spawn: Variant in wave.get("spawns", []):
			if spawn is Dictionary:
				var arriving: UnitInstance = UnitInstance.create_from_spawn(spawn as Dictionary, _registry)
				sides[arriving.display_name] = arriving.faction
	for unit: UnitInstance in _state.get_all_units(false):
		sides[unit.display_name] = unit.faction
	return sides


func _on_intro_cutscene_finished(_skipped: bool, screen: StoryCutsceneScreen, session: int) -> void:
	_cleanup_cutscene_screen(screen)
	if session != _battle_session_id:
		return
	if _state == null:
		return
	if _state.battle_over:
		_handle_battle_over()
		return
	_mode = Mode.BROWSE
	_sfx.play("phase_player")
	_open_player_phase()


func _cleanup_cutscene_screen(screen: StoryCutsceneScreen) -> void:
	if screen == null:
		return
	if _active_cutscene_screen == screen:
		_scene_fade.carry_over()
	if _ui_stack != null and _ui_stack.top_screen() == screen:
		_ui_stack.pop_screen(true)
	elif is_instance_valid(screen):
		screen.queue_free()
	if _active_cutscene_screen == screen:
		_active_cutscene_screen = null


func _biome_for_map(map_id: String) -> String:
	var map_def: MapDef = _registry.get_map_def(map_id) if _registry != null else null
	var key: String = map_id
	if map_def != null and map_def.backdrop_id != "":
		key = map_def.backdrop_id
	key = key.to_lower()
	if key.contains("dusk") or key.contains("marsh") or key.contains("night") or key.contains("shadow"):
		if _ambience != null and _ambience.has_biome("dusk"):
			return "dusk"
		return "citadel"
	if key.contains("ember"):
		return "ember"
	if key.contains("frost") or key.contains("glacier"):
		return "frost"
	if key.contains("desert"):
		return "desert"
	if key.contains("highland"):
		return "highland"
	if key.contains("citadel"):
		return "citadel"
	return "plains"


func _start_ambience_for_map(map_id: String) -> void:
	if _ambience == null:
		return
	_ambience.set_biome(_biome_for_map(map_id))
	if _settings != null:
		_ambience.set_ambience_enabled(not _settings.sfx_muted)
	_ambience.start()


func _stop_ambience() -> void:
	if _ambience != null:
		_ambience.stop()


func _play_music_track(track_id: String, restart: bool = false) -> void:
	if _music == null:
		return
	if _settings != null:
		_music.set_music_enabled(_settings.music_enabled)
	_music.set_track(track_id, restart)
	_music.start()


func _battle_music_track_for_map(map_id: String) -> String:
	var map_def: MapDef = _registry.get_map_def(map_id) if _registry != null else null
	if map_def != null:
		var obj_type: String = String(map_def.objective.get("type", "rout"))
		if obj_type == "defeat_boss":
			return "boss"
	return "battle"


# ==============================================================================
# Fog of War Presentation Sync
# ==============================================================================

func _is_fog_active() -> bool:
	if _state == null:
		return false
	if _state.has_method("is_fog_enabled"):
		return bool(_state.call("is_fog_enabled"))
	return false


func _update_fog_visibility() -> void:
	if _state == null or _board == null:
		return
	if not _board.has_method("set_fog_visibility"):
		return
	if _is_fog_active():
		var visible_tiles: Array[Vector2i] = _state.get_visible_tiles("player")
		var explored_tiles: Array[Vector2i] = _state.get_explored_tiles()
		_board.set_fog_visibility(visible_tiles, explored_tiles, true)
	else:
		_board.set_fog_visibility([], [], false)


# ==============================================================================
# Input Handling
# ==============================================================================

func _on_device_changed(device: String) -> void:
	if _hud != null and _input_router != null:
		_hud.update_control_hints(_input_router.get_config(), device)
	_refresh_panel_hints()


func _refresh_panel_hints() -> void:
	for panel: UiScreen in [
		_active_campaign_panel, _active_mod_panel, _active_prep_panel, _active_inventory_panel
	] as Array[UiScreen]:
		if panel != null and _input_router != null:
			panel.call("update_control_hints", _input_router.get_config(), _input_router.get_active_device())


func _on_direction_pressed(dir: Vector2i) -> void:
	var asking: bool = _active_confirm_dialog != null and _ui_stack.top_screen() == _active_confirm_dialog
	if (_mode == Mode.BUSY or _mode == Mode.REPLAY) and not asking:
		return

	if _ui_stack.is_blocking_board_input():
		var action_name: String = ""
		if dir.y < 0:
			action_name = "move_up"
		elif dir.y > 0:
			action_name = "move_down"
		elif dir.x < 0:
			action_name = "move_left"
		elif dir.x > 0:
			action_name = "move_right"
		if action_name != "" and _ui_stack.dispatch_action(action_name):
			_sfx.play("cursor")
		return

	if _state == null:
		return

	if _mode == Mode.BATTLE_OVER:
		if dir.x != 0 or dir.y != 0:
			var step: int = 1 if (dir.x > 0 or dir.y > 0) else -1
			if _hud != null and _hud.has_method("navigate_result_buttons"):
				_hud.navigate_result_buttons(step)
				_sfx.play("cursor")
		return

	if _mode in [Mode.TARGET_SELECT, Mode.TERRAIN_TARGET_SELECT, Mode.HEAL_TARGET_SELECT, Mode.ASSIST_TARGET_SELECT]:
		_pick_target_towards(dir)
		return

	if _mode == Mode.BROWSE or _mode == Mode.UNIT_SELECTED:
		var cam: TacticalCamera = _board.get_camera()
		var board_dir: Vector2i = cam.transform_input_dir(dir) if cam != null else dir
		var next_tile: Vector2i = _cursor_tile + board_dir
		if _state.grid.is_in_bounds(next_tile):
			_set_cursor_tile(next_tile, true)
			_sfx.play("cursor")


func _on_action_triggered(action: String) -> void:
	# The window can be closed at any time, so its question must work during animations too.
	if _active_confirm_dialog != null and _ui_stack.top_screen() == _active_confirm_dialog:
		_ui_stack.dispatch_action(action)
		return
	if _mode == Mode.BUSY:
		if action == "end_turn" and _skip_other_phase():
			return
		if _active_combat_anim_screen != null and (action == "cancel" or action == "confirm"):
			_ui_stack.dispatch_action(action)
		elif _active_cutscene_screen != null and (action == "cancel" or action == "confirm"):
			_ui_stack.dispatch_action(action)
		return

	# Route to top UI screen first when a menu/modal is active.
	if _ui_stack.is_blocking_board_input():
		if _ui_stack.dispatch_action(action):
			return
		# Allow pause toggle to dismiss PauseControlsMenu if unhandled.
		if action == "pause" and _active_pause_menu != null:
			_close_pause_menu()
		return

	if _state == null or _mode == Mode.TITLE:
		return
	if _board.get_camera().skip_opening_pan() and (action == "confirm" or action == "cancel"):
		return

	if _mode == Mode.REPLAY:
		match action:
			"cancel", "pause":
				_exit_replay()
			"camera_rot_left":
				_board.get_camera().rotate_left()
				_sfx.play("cursor")
			"camera_rot_right":
				_board.get_camera().rotate_right()
				_sfx.play("cursor")
			"camera_zoom_in":
				_board.get_camera().zoom_in()
			"camera_zoom_out":
				_board.get_camera().zoom_out()
		return

	if _mode == Mode.BATTLE_OVER:
		if action == "rollback":
			_request_rollback()
		elif action == "confirm":
			_activate_focused_result_button()
		return

	match action:
		"camera_rot_left":
			_board.get_camera().rotate_left()
			_sfx.play("cursor")
		"camera_rot_right":
			_board.get_camera().rotate_right()
			_sfx.play("cursor")
		"camera_zoom_in":
			_board.get_camera().zoom_in()
		"camera_zoom_out":
			_board.get_camera().zoom_out()
		"danger_zone":
			_toggle_danger_zone()
		"rollback":
			_request_rollback()
		"end_turn":
			_request_end_phase()
		"pause":
			_open_pause_menu(true)
		"confirm":
			_handle_board_confirm(_cursor_tile)
		"cancel":
			_handle_board_cancel()
		"inspect":
			_handle_inspect_tile(_cursor_tile)


func _activate_focused_result_button() -> void:
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var focus_owner: Control = vp.gui_get_focus_owner()
	if focus_owner is BaseButton:
		var btn: BaseButton = focus_owner as BaseButton
		if btn.visible and not btn.disabled:
			btn.pressed.emit()


func _on_pointer_moved(screen_pos: Vector2) -> void:
	if _state == null or _mode == Mode.BUSY or _mode == Mode.TITLE or _mode == Mode.BATTLE_OVER or _mode == Mode.REPLAY:
		return
	if _ui_stack.is_blocking_board_input():
		return

	var hovered: Vector2i = _board.screen_to_tile(screen_pos)
	if hovered != Vector2i(-1, -1) and hovered != _cursor_tile:
		_set_cursor_tile(hovered, false)


func _on_pointer_clicked(screen_pos: Vector2, button_index: int) -> void:
	if _state == null or _mode == Mode.BUSY or _mode == Mode.TITLE or _mode == Mode.BATTLE_OVER or _mode == Mode.REPLAY:
		return
	if _ui_stack.is_blocking_board_input():
		return

	# Right-click cancel is routed once via InputRouter.action_triggered("cancel").
	if button_index != MOUSE_BUTTON_LEFT:
		return
	if _board.get_camera().skip_opening_pan():
		return

	var clicked: Vector2i = _board.screen_to_tile(screen_pos)
	if clicked == Vector2i(-1, -1):
		return
	_set_cursor_tile(clicked, false)
	_handle_board_confirm(clicked, true)


func _on_camera_pan_drag(delta: Vector2) -> void:
	if _mode == Mode.TITLE or _ui_stack.is_blocking_board_input():
		return
	if _board != null and _board.get_camera() != null:
		_board.get_camera().pan_by_screen_delta(delta)


func _on_minimap_tile_clicked(tile: Vector2i) -> void:
	if _state == null or _mode == Mode.TITLE or _mode == Mode.BUSY or _mode == Mode.BATTLE_OVER:
		return
	if _ui_stack.is_blocking_board_input():
		return
	if not _state.grid.is_in_bounds(tile):
		return
	_set_cursor_tile(tile, false)
	if _board != null and _board.get_camera() != null:
		_board.get_camera().focus_tile(tile, false)
	_sfx.play("cursor")


# ==============================================================================
# Board Cursor, Selection & Movement
# ==============================================================================

func _is_unit_visible_for_ui(unit: UnitInstance) -> bool:
	if unit == null:
		return false
	if _state == null or not _state.has_method("is_unit_visible_to_player"):
		return true
	return bool(_state.call("is_unit_visible_to_player", unit.unit_id))


func _get_visible_unit_at(tile: Vector2i) -> UnitInstance:
	if _state == null:
		return null
	var unit: UnitInstance = _state.get_unit_at(tile)
	if unit != null and not _is_unit_visible_for_ui(unit):
		return null
	return unit


func _set_cursor_tile(tile: Vector2i, focus_camera: bool) -> void:
	_cursor_tile = tile
	_board.set_cursor_tile(tile)
	if focus_camera and _board.get_camera() != null:
		_board.get_camera().focus_tile(tile, false)

	var hovered_unit: UnitInstance = _get_visible_unit_at(tile)
	_board.set_hovered_unit(hovered_unit.unit_id if hovered_unit != null else "")

	if _mode == Mode.UNIT_SELECTED and _selected_unit_id != "":
		var preview_tile: Vector2i = tile
		if (
			hovered_unit != null
			and not _reachable_tiles.has(tile)
			and not _state.get_attackable_enemy_ids(_selected_unit_id).has(hovered_unit.unit_id)
		):
			preview_tile = _find_attack_approach_tile(_selected_unit_id, hovered_unit.unit_id)
		if _reachable_tiles.has(preview_tile):
			var path: Array[Vector2i] = _state.find_move_path(_selected_unit_id, preview_tile)
			_board.set_move_path_preview(path)
		else:
			_board.set_move_path_preview([])
	elif _mode == Mode.TERRAIN_TARGET_SELECT and _attackable_terrain_tiles.has(tile):
		_terrain_target_index = _attackable_terrain_tiles.find(tile)
	elif _mode == Mode.TARGET_SELECT and hovered_unit != null and _attackable_targets.has(hovered_unit.unit_id):
		_target_index = _attackable_targets.find(hovered_unit.unit_id)
	elif _mode == Mode.HEAL_TARGET_SELECT and hovered_unit != null and _healable_targets.has(hovered_unit.unit_id):
		_heal_target_index = _healable_targets.find(hovered_unit.unit_id)
	elif _mode == Mode.ASSIST_TARGET_SELECT and hovered_unit != null and _assist_targets.has(hovered_unit.unit_id):
		_assist_target_index = _assist_targets.find(hovered_unit.unit_id)

	_refresh_hud_cards()


## Puts the cursor on a tile the game chose. The camera only moves if that is not in view.
func _point_at_tile(tile: Vector2i) -> void:
	_set_cursor_tile(tile, false)
	_board.show_tiles([tile] as Array[Vector2i], _animation_speed_setting())


func _handle_board_confirm(tile: Vector2i, from_mouse: bool = false) -> void:
	if _state.get_current_faction() != "player":
		return

	if _mode == Mode.BROWSE:
		var unit: UnitInstance = _get_visible_unit_at(tile)
		if unit == null:
			_board.clear_action_overlays()
			return
		if _state.can_unit_act(unit.unit_id):
			_sfx.play("confirm")
			if unit.has_moved:
				_selected_unit_id = unit.unit_id
				_moved_before_action_menu = false
				_pre_move_undo_depth = -1
				_board.set_selected_unit(unit.unit_id)
				_open_action_menu(unit.unit_id)
			else:
				_select_unit(unit.unit_id)
		else:
			# Inspect enemy/acted unit's full movement & combined attack threat overlay.
			_sfx.play("cursor")
			var threat: Dictionary = _state.get_unit_threat_tiles(unit.unit_id)
			var move_tiles: Array[Vector2i] = threat.get("move_tiles", [] as Array[Vector2i])
			var atk_tiles: Array[Vector2i] = threat.get("attack_tiles", [] as Array[Vector2i])
			_board.set_move_overlay(move_tiles)
			_board.set_attack_overlay(atk_tiles)
			_hud.show_status_toast("%s (%s)" % [unit.display_name, "Acted" if unit.has_acted else unit.faction.capitalize()])
		return

	if _mode == Mode.UNIT_SELECTED:
		var selected: UnitInstance = _state.get_unit(_selected_unit_id)
		if selected == null:
			_clear_selection()
			return

		# Clicking a hostile enemy currently in attack range from current position jumps straight to forecast!
		var clicked_unit: UnitInstance = _state.get_unit_at(tile)
		if clicked_unit != null and BattleState.are_factions_hostile(selected.faction, clicked_unit.faction):
			var in_range_now: Array[String] = _state.get_attackable_enemy_ids(selected.unit_id)
			if in_range_now.has(clicked_unit.unit_id):
				_sfx.play("confirm")
				_moved_before_action_menu = false
				_attackable_targets = in_range_now
				_target_index = in_range_now.find(clicked_unit.unit_id)
				_open_combat_forecast(clicked_unit.unit_id)
				return
			var approach_tile: Vector2i = _find_attack_approach_tile(selected.unit_id, clicked_unit.unit_id)
			if approach_tile != Vector2i(-1, -1):
				_sfx.play("confirm")
				await _move_then_open_forecast(selected.unit_id, approach_tile, clicked_unit.unit_id)
				return

		if _reachable_tiles.has(tile):
			_sfx.play("confirm")
			if tile != selected.pos:
				_execute_move_then_open_menu(selected.unit_id, tile)
			else:
				_moved_before_action_menu = false
				_open_action_menu(selected.unit_id)
		else:
			# Clicking another actionable player unit switches selection smoothly.
			if clicked_unit != null and _state.can_unit_act(clicked_unit.unit_id):
				_sfx.play("confirm")
				_select_unit(clicked_unit.unit_id)
			else:
				_sfx.play("cancel")
				_clear_selection()
		return

	if _mode == Mode.TARGET_SELECT:
		var clicked_enemy: UnitInstance = _state.get_unit_at(tile)
		if clicked_enemy != null and _attackable_targets.has(clicked_enemy.unit_id):
			_target_index = _attackable_targets.find(clicked_enemy.unit_id)
			_sfx.play("confirm")
			_open_combat_forecast(clicked_enemy.unit_id)
		elif not from_mouse and not _attackable_targets.is_empty():
			_sfx.play("confirm")
			_open_combat_forecast(_attackable_targets[_target_index])
		else:
			_sfx.play("cancel")
		return

	if _mode == Mode.TERRAIN_TARGET_SELECT:
		if _attackable_terrain_tiles.has(tile):
			_terrain_target_index = _attackable_terrain_tiles.find(tile)
			_sfx.play("confirm")
			await _execute_and_present_player_command(BattleCommand.attack_terrain(_selected_unit_id, tile))
		elif not from_mouse and not _attackable_terrain_tiles.is_empty():
			var chosen_tile: Vector2i = _attackable_terrain_tiles[_terrain_target_index]
			_sfx.play("confirm")
			await _execute_and_present_player_command(BattleCommand.attack_terrain(_selected_unit_id, chosen_tile))
		else:
			_sfx.play("cancel")
		return

	if _mode == Mode.HEAL_TARGET_SELECT:
		var clicked_ally: UnitInstance = _state.get_unit_at(tile)
		var heal_target_id: String = ""
		if clicked_ally != null and _healable_targets.has(clicked_ally.unit_id):
			_heal_target_index = _healable_targets.find(clicked_ally.unit_id)
			heal_target_id = clicked_ally.unit_id
		elif not from_mouse and not _healable_targets.is_empty():
			heal_target_id = _healable_targets[_heal_target_index]
		if heal_target_id == "":
			_sfx.play("cancel")
			return
		_sfx.play("confirm")
		var healer: UnitInstance = _state.get_unit(_selected_unit_id)
		var staff_bag_idx: int = -1
		if healer != null and _state.has_method("find_usable_staff_bag_index"):
			staff_bag_idx = _state.find_usable_staff_bag_index(healer)
		await _execute_and_present_player_command(BattleCommand.heal(_selected_unit_id, heal_target_id, staff_bag_idx))
		return

	if _mode == Mode.ASSIST_TARGET_SELECT:
		var clicked_ally: UnitInstance = _state.get_unit_at(tile)
		var assist_target_id: String = ""
		if clicked_ally != null and _assist_targets.has(clicked_ally.unit_id):
			_assist_target_index = _assist_targets.find(clicked_ally.unit_id)
			assist_target_id = clicked_ally.unit_id
		elif not from_mouse and not _assist_targets.is_empty():
			assist_target_id = _assist_targets[_assist_target_index]
		if assist_target_id == "":
			_sfx.play("cancel")
			return
		_sfx.play("confirm")
		var actor_id: String = _selected_unit_id
		var assist_id: String = _active_assist_id
		await _execute_and_present_player_command(BattleCommand.assist(actor_id, assist_id, assist_target_id))
		return


func _handle_board_cancel() -> void:
	if _mode == Mode.ASSIST_TARGET_SELECT:
		_sfx.play("cancel")
		_board.clear_action_overlays()
		_active_assist_id = ""
		_assist_targets.clear()
		_assist_target_index = 0
		_open_action_menu(_selected_unit_id)
		return

	if _mode == Mode.TARGET_SELECT or _mode == Mode.TERRAIN_TARGET_SELECT or _mode == Mode.HEAL_TARGET_SELECT:
		_sfx.play("cancel")
		_board.clear_action_overlays()
		_open_action_menu(_selected_unit_id)
		return

	if _mode == Mode.UNIT_SELECTED:
		_sfx.play("cancel")
		_clear_selection()
		return

	if _mode == Mode.BROWSE:
		_board.clear_action_overlays()


func _handle_inspect_tile(tile: Vector2i) -> void:
	var unit: UnitInstance = _get_visible_unit_at(tile)
	if unit != null:
		_open_inspect_panel(unit.unit_id)
	else:
		var terr: TerrainDef = _state.grid.get_terrain(tile)
		if terr != null:
			_hud.show_status_toast("%s — Avoid +%d Def +%d Res +%d Heal %d%%" % [
				terr.name, terr.avoid, terr.def, terr.res, terr.heal_pct
			])


func _open_inspect_panel(unit_id: String) -> void:
	if _active_inspect_panel != null:
		return
	var unit: UnitInstance = _state.get_unit(unit_id)
	if unit == null or not _is_unit_visible_for_ui(unit):
		return
	_sfx.play("confirm")
	var allow_switch: bool = (unit.faction == "player" and _state.can_unit_act(unit.unit_id))
	var allowed_classes: Array[String] = []
	if allow_switch and _state.has_method("get_allowed_class_ids"):
		allowed_classes = _state.get_allowed_class_ids(unit.unit_id)
	_active_inspect_panel = UnitInspectPanel.new()
	_active_inspect_panel.configure(unit, _registry, allow_switch, allowed_classes)
	if _active_inspect_panel.has_method("set_support_bonds"):
		_active_inspect_panel.set_support_bonds(_collect_unit_bonds_for_ui(unit.character_id))
	_active_inspect_panel.closed.connect(_close_inspect_panel)
	_active_inspect_panel.class_change_requested.connect(_on_inspect_class_change)
	_ui_stack.push_screen(_active_inspect_panel)


func _collect_unit_bonds_for_ui(character_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var key_id: String = character_id.strip_edges()
	if key_id == "":
		return out
	var source: Dictionary = {}
	if _state != null and _state.has_method("get_support_bonds"):
		source = _state.get_support_bonds()
	if source.is_empty() and _campaign != null and _campaign.enabled:
		source = _campaign.bonds
	if source.is_empty():
		return out
	var helper: CampaignManager = CampaignManager.new()
	for raw_k: Variant in source.keys():
		var k: String = String(raw_k)
		var pts: int = int(source[raw_k])
		if pts > 0:
			helper.bonds[k] = pts
	var raw_entries: Array[Dictionary] = helper.get_character_bonds(key_id)
	for entry: Dictionary in raw_entries:
		var partner_id: String = String(entry.get("partner_id", ""))
		var partner_name: String = partner_id
		if _registry != null and partner_id != "":
			var cdef: CharacterDef = _registry.get_character_def(partner_id)
			if cdef != null and cdef.name != "":
				partner_name = cdef.name
		out.append({
			"partner_id": partner_id,
			"partner_name": partner_name,
			"points": int(entry.get("points", 0)),
			"rank": String(entry.get("rank", "")),
		})
	return out


func _close_inspect_panel() -> void:
	_sfx.play("cancel")
	if _active_inspect_panel != null and _ui_stack.top_screen() == _active_inspect_panel:
		_ui_stack.pop_screen(true)
	_active_inspect_panel = null


func _on_inspect_class_change(unit_id: String, new_class_id: String) -> void:
	var res: Dictionary = _state.execute(BattleCommand.change_class(unit_id, new_class_id))
	if not bool(res.get("ok", false)):
		_sfx.play("cancel")
		_hud.show_status_toast(String(res.get("error", "Cannot switch class.")))
		return
	_sfx.play("confirm")
	_board.sync_units(_state, true)
	# Refresh active movement / attack overlays if the currently selected unit switched class.
	if _selected_unit_id == unit_id:
		if _mode == Mode.UNIT_SELECTED:
			_select_unit(unit_id)
		elif _mode == Mode.TARGET_SELECT or _mode == Mode.TERRAIN_TARGET_SELECT:
			_clear_selection()
	_refresh_all_hud()
	var unit: UnitInstance = _state.get_unit(unit_id)
	var cls_def: ClassDef = _registry.get_class_def(new_class_id)
	_hud.show_status_toast("%s changed class to %s!" % [
		unit.display_name if unit != null else unit_id,
		cls_def.name if cls_def != null else new_class_id,
	])
	if _active_inspect_panel != null and unit != null:
		var allow_switch: bool = (unit.faction == "player" and _state.can_unit_act(unit.unit_id))
		var allowed_classes: Array[String] = []
		if allow_switch and _state.has_method("get_allowed_class_ids"):
			allowed_classes = _state.get_allowed_class_ids(unit.unit_id)
		_active_inspect_panel.configure(unit, _registry, allow_switch, allowed_classes)
		if _active_inspect_panel.has_method("set_support_bonds"):
			_active_inspect_panel.set_support_bonds(_collect_unit_bonds_for_ui(unit.character_id))


func _open_formation_prep() -> void:
	if _active_prep_panel != null:
		return
	_active_prep_panel = FormationPrepPanel.new()
	_refresh_panel_hints()
	_active_prep_panel.configure(_state, _registry)
	_active_prep_panel.swap_requested.connect(_on_prep_swap_requested)
	_active_prep_panel.inspect_requested.connect(_on_prep_inspect_requested)
	_active_prep_panel.closed.connect(_close_formation_prep)
	_ui_stack.push_screen(_active_prep_panel)


func _on_prep_swap_requested(unit_a_id: String, unit_b_id: String) -> void:
	if _state == null:
		return
	var res: Dictionary = _state.execute(BattleCommand.swap_positions(unit_a_id, unit_b_id))
	if not bool(res.get("ok", false)):
		_sfx.play("cancel")
		if _hud != null:
			_hud.show_status_toast(String(res.get("error", "Cannot swap positions.")))
		return
	_sfx.play("confirm")
	var events: Array[Dictionary] = res.get("events", [] as Array[Dictionary])
	_handle_battle_events_hud(events)
	_board.sync_units(_state, true)
	_refresh_all_hud()
	if _active_prep_panel != null:
		_active_prep_panel.configure(_state, _registry)


func _on_prep_inspect_requested(unit_id: String) -> void:
	if _active_prep_panel != null and _ui_stack.top_screen() == _active_prep_panel:
		_ui_stack.pop_screen(true)
	_active_prep_panel = null
	_clear_selection()
	_mode = Mode.BROWSE
	_open_inspect_panel(unit_id)


func _close_formation_prep() -> void:
	if _active_prep_panel != null and _ui_stack.top_screen() == _active_prep_panel:
		_ui_stack.pop_screen(true)
	_active_prep_panel = null
	_clear_selection()
	if _mode != Mode.TITLE and _mode != Mode.BATTLE_OVER and _mode != Mode.BUSY:
		_mode = Mode.BROWSE
	_refresh_all_hud()


func _select_unit(unit_id: String) -> void:
	_selected_unit_id = unit_id
	_mode = Mode.UNIT_SELECTED
	_moved_before_action_menu = false
	_board.set_selected_unit(unit_id)

	_reachable_tiles = _state.get_reachable_tiles(unit_id)
	var move_tiles: Array[Vector2i] = []
	for pos_key: Variant in _reachable_tiles.keys():
		move_tiles.append(pos_key as Vector2i)
	_board.set_move_overlay(move_tiles)

	# Compute combined attackable tiles across all reachable positions for clear threat preview.
	var atk_map: Dictionary = {}
	var unit: UnitInstance = _state.get_unit(unit_id)
	if unit != null:
		var wep: ItemInstance = unit.get_equipped_weapon()
		if wep != null and not wep.is_broken():
			var wep_def: ItemDef = _registry.get_item_def(wep.item_id)
			if wep_def != null:
				var all_atk: Array[Vector2i] = Pathfinder.get_attackable_tiles_from_positions(
					_state.grid, move_tiles, wep_def.min_range, wep_def.max_range
				)
				for pos: Vector2i in all_atk:
					if not _reachable_tiles.has(pos):
						atk_map[pos] = true
	var atk_tiles: Array[Vector2i] = []
	for pos_key: Variant in atk_map.keys():
		atk_tiles.append(pos_key as Vector2i)
	_board.set_attack_overlay(atk_tiles)
	_board.set_move_path_preview([])


func _clear_selection() -> void:
	_selected_unit_id = ""
	_reachable_tiles.clear()
	_attackable_targets.clear()
	_attackable_terrain_tiles.clear()
	_terrain_target_index = 0
	_healable_targets.clear()
	_heal_target_index = 0
	_active_assist_id = ""
	_assist_targets.clear()
	_assist_target_index = 0
	_moved_before_action_menu = false
	_pre_move_undo_depth = -1
	if _mode != Mode.TITLE and _mode != Mode.BATTLE_OVER and _mode != Mode.BUSY:
		_mode = Mode.BROWSE
	if _board != null:
		_board.set_selected_unit("")
		_board.clear_action_overlays()


## Best tile this unit can walk to and attack the target from, or (-1, -1).
## Prefers tiles that avoid a counterattack, then defensive terrain, then the shortest walk.
func _find_attack_approach_tile(unit_id: String, target_id: String) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	var unit: UnitInstance = _state.get_unit(unit_id)
	var target: UnitInstance = _state.get_unit(target_id)
	if unit == null or target == null or unit.has_moved:
		return best
	if not BattleState.are_factions_hostile(unit.faction, target.faction) or not _is_unit_visible_for_ui(target):
		return best
	var best_score: float = -INF
	for key: Variant in _reachable_tiles.keys():
		var tile: Vector2i = key as Vector2i
		var occupant: UnitInstance = _state.get_unit_at(tile)
		if occupant != null and occupant != unit:
			continue
		if not _state.get_attackable_enemy_ids(unit_id, tile).has(target_id):
			continue
		# _reachable_tiles holds the movement left on arrival, so more is a shorter walk.
		var score: float = 0.1 * float(_reachable_tiles[key])
		if not _state.get_combat_forecast(unit_id, target_id, tile).defender_can_counter:
			score += 100.0
		var terrain: TerrainDef = _state.grid.get_terrain(tile)
		if terrain != null:
			score += float(terrain.def) + float(terrain.res) + float(terrain.avoid) * 0.1
			if terrain.heal_pct < 0:
				score -= 50.0
		if score > best_score:
			best_score = score
			best = tile
	return best


func _move_then_open_forecast(unit_id: String, dest: Vector2i, target_id: String) -> void:
	var session: int = _battle_session_id
	# The walk's one camera move already ends over both fighters.
	_presenter.next_walk_view = [dest, _state.get_unit(target_id).pos] as Array[Vector2i]
	await _execute_move_then_open_menu(unit_id, dest)
	_presenter.next_walk_view = []
	if session != _battle_session_id or _mode != Mode.ACTION_MENU or _selected_unit_id != unit_id:
		return
	var targets: Array[String] = _state.get_attackable_enemy_ids(unit_id)
	if not targets.has(target_id):
		return
	_pop_action_menu()
	_mode = Mode.TARGET_SELECT
	_attackable_targets = targets
	_target_index = targets.find(target_id)
	var target: UnitInstance = _state.get_unit(target_id)
	_board.set_attack_overlay([target.pos] as Array[Vector2i])
	_set_cursor_tile(target.pos, false)
	_open_combat_forecast(target_id)


func _execute_move_then_open_menu(unit_id: String, dest: Vector2i) -> void:
	var path: Array[Vector2i] = _state.find_move_path(unit_id, dest)
	if path.is_empty():
		_sfx.play("cancel")
		return

	var pre_depth: int = _state.get_undo_depth()
	var cmd: BattleCommand = BattleCommand.move(unit_id, path)
	var res: Dictionary = _state.execute(cmd)
	if not bool(res.get("ok", false)):
		_hud.show_status_toast(String(res.get("error", "Cannot move there.")))
		_sfx.play("cancel")
		return

	var session: int = _battle_session_id
	_mode = Mode.BUSY
	_board.clear_action_overlays()
	var move_events: Array[Dictionary] = res.get("events", [] as Array[Dictionary])
	await _presenter.play_events(move_events, _state, _board, _sfx)
	if session != _battle_session_id:
		return
	_board.sync_units(_state, true)
	_presented_unit_id = ""
	_moved_before_action_menu = true
	_pre_move_undo_depth = pre_depth
	_cursor_tile = dest
	_board.set_cursor_tile(dest)
	_refresh_all_hud()
	if _state.battle_over:
		_clear_selection()
		_handle_battle_over()
		return
	_open_action_menu(unit_id)


# ==============================================================================
# Action Menu, Target Select, Combat Forecast, Inventory & Trade
# ==============================================================================

static func _count_text(count: int, one: String, many: String) -> String:
	return "%d %s" % [count, one if count == 1 else many]


func _open_action_menu(unit_id: String) -> void:
	var unit: UnitInstance = _state.get_unit(unit_id)
	if unit == null or not _state.can_unit_act(unit_id):
		_clear_selection()
		_refresh_all_hud()
		return

	_mode = Mode.ACTION_MENU
	_board.clear_action_overlays()

	var enemies_in_range: Array[String] = _state.get_attackable_enemy_ids(unit_id)
	var terrain_in_range: Array[Vector2i] = _state.get_attackable_terrain_tiles(unit_id)
	var adjacent_allies: Array[String] = _state.get_adjacent_ally_ids(unit_id)
	var heal_targets: Array[String] = _state.get_healable_ally_ids(unit_id) if _state.has_method("get_healable_ally_ids") else ([] as Array[String])

	var options: Array[Dictionary] = [
		{
			"id": "attack",
			"label": "Attack",
			"enabled": not enemies_in_range.is_empty(),
			"hint": _count_text(enemies_in_range.size(), "enemy", "enemies") + " in range" if not enemies_in_range.is_empty() else "No enemy in weapon range",
		},
	]
	if not heal_targets.is_empty():
		options.append({
			"id": "heal",
			"label": "Heal",
			"enabled": true,
			"hint": "%s to heal in reach" % _count_text(heal_targets.size(), "ally", "allies"),
		})
	if not terrain_in_range.is_empty():
		options.append({
			"id": "attack_terrain",
			"label": "Strike terrain",
			"enabled": true,
			"hint": "Break or burn %s in range" % _count_text(terrain_in_range.size(), "tile", "tiles"),
		})
	if _state.has_method("get_available_assists"):
		for a: Dictionary in _state.get_available_assists(unit_id):
			var assist_label: String = String(a["label"])
			options.append({
				"id": "assist:%s" % String(a["id"]),
				"label": assist_label,
				"enabled": true,
				"hint": _count_text((a["targets"] as Array).size(), "ally", "allies") + " in reach",
			})
	options.append({
		"id": "inventory",
		"label": "Items and gear",
		"enabled": true,
		"hint": "Change weapon (free), use or equip items",
	})
	options.append({
		"id": "trade",
		"label": "Trade",
		"enabled": not adjacent_allies.is_empty(),
		"hint": "Exchange items with an ally beside you" if not adjacent_allies.is_empty() else "Stand beside an ally to trade",
	})
	if (
		_state.has_method("can_swap_formation")
		and _state.can_swap_formation()
		and not _moved_before_action_menu
		and _state.get_faction_units("player", true).size() >= 2
	):
		options.append({
			"id": "formation",
			"label": "Swap formation",
			"enabled": true,
			"hint": "Swap starting tiles, on turn 1 only",
		})
	options.append({
		"id": "wait",
		"label": "Wait",
		"enabled": true,
		"hint": "End this unit's turn here",
	})

	_active_action_menu = ActionMenu.new()
	var anchor: Vector2 = _board.tile_to_screen_pos(unit.pos) + Vector2(36.0, -30.0)
	_active_action_menu.configure(options, anchor, _moved_before_action_menu)
	_active_action_menu.set_unit_points(_get_unit_screen_points(), _hud.get_covered_rects())
	_active_action_menu.action_selected.connect(_on_action_menu_selected)
	_active_action_menu.cancelled.connect(_on_action_menu_cancelled)
	_ui_stack.push_screen(_active_action_menu)


## The feet, the body and the health bar of every unit that can be seen.
func _get_unit_screen_points() -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for unit: UnitInstance in _state.get_all_units():
		if unit.alive and (_is_unit_visible_for_ui(unit)):
			for height: float in UNIT_POINT_HEIGHTS:
				points.append(_board.tile_to_screen_pos(unit.pos, height))
	return points


func _on_action_menu_selected(action_id: String) -> void:
	_sfx.play("confirm")
	var unit_id: String = _selected_unit_id

	if action_id.begins_with("assist:"):
		var aid: String = action_id.substr(7)
		var targets: Array[String] = _state.get_assist_targets(_selected_unit_id, aid)
		_pop_action_menu()
		if targets.is_empty():
			_clear_selection()
			_refresh_all_hud()
			return
		if aid == "rally":
			await _execute_and_present_player_command(BattleCommand.assist(_selected_unit_id, aid, targets[0]))
			return
		_active_assist_id = aid
		_assist_targets = targets
		_assist_target_index = 0
		_mode = Mode.ASSIST_TARGET_SELECT
		var target_tiles: Array[Vector2i] = []
		for target_id: String in _assist_targets:
			var target_unit: UnitInstance = _state.get_unit(target_id)
			if target_unit != null:
				target_tiles.append(target_unit.pos)
		_board.clear_action_overlays()
		if _board.has_method("set_assist_overlay"):
			_board.set_assist_overlay(target_tiles)
		else:
			_board.set_move_overlay(target_tiles)
		var first_target: UnitInstance = _state.get_unit(_assist_targets[0])
		if first_target != null:
			_point_at_tile(first_target.pos)
		var assist_name: String = String(BattleState.ASSIST_LABELS.get(aid, aid.capitalize()))
		_hud.show_status_toast("Select ally for %s (%d in reach)" % [
			assist_name,
			_assist_targets.size(),
		])
		return

	match action_id:
		"attack":
			_pop_action_menu()
			_begin_target_select(unit_id)
		"heal":
			_pop_action_menu()
			_begin_heal_target_select(unit_id)
		"attack_terrain":
			_pop_action_menu()
			_begin_terrain_target_select(unit_id)
		"formation":
			_pop_action_menu()
			_open_formation_prep()
		"inventory":
			_open_inventory_panel(unit_id, false)
		"trade":
			_open_inventory_panel(unit_id, true)
		"wait":
			_pop_action_menu()
			_execute_wait(unit_id)


func _on_action_menu_cancelled() -> void:
	_sfx.play("cancel")
	_pop_action_menu()
	if _moved_before_action_menu and _state.can_rollback():
		var steps: int = 1
		if _pre_move_undo_depth >= 0 and _state.get_undo_depth() > _pre_move_undo_depth:
			steps = _state.get_undo_depth() - _pre_move_undo_depth
		_state.rollback(steps)
		_board.sync_tiles_from_state(_state)
		_board.sync_units(_state, true)
		_moved_before_action_menu = false
		_pre_move_undo_depth = -1
		var unit: UnitInstance = _state.get_unit(_selected_unit_id)
		if unit != null:
			_cursor_tile = unit.pos
			_board.set_cursor_tile(unit.pos)
			_select_unit(unit.unit_id)
			_refresh_all_hud()
			return
	_clear_selection()
	_refresh_all_hud()


func _pop_action_menu() -> void:
	if _active_action_menu != null and _ui_stack.top_screen() == _active_action_menu:
		_ui_stack.pop_screen(true)
	_active_action_menu = null


func _begin_target_select(unit_id: String) -> void:
	_attackable_targets = _state.get_attackable_enemy_ids(unit_id)
	if _attackable_targets.is_empty():
		_open_action_menu(unit_id)
		return

	_mode = Mode.TARGET_SELECT
	_target_index = 0
	var atk_tiles: Array[Vector2i] = []
	for eid: String in _attackable_targets:
		var enemy: UnitInstance = _state.get_unit(eid)
		if enemy != null:
			atk_tiles.append(enemy.pos)
	_board.set_attack_overlay(atk_tiles)

	var first_enemy: UnitInstance = _state.get_unit(_attackable_targets[0])
	if first_enemy != null:
		_point_at_tile(first_enemy.pos)

	# Single enemy in range jumps directly to forecast; 2+ enemies let player pick target first.
	if _attackable_targets.size() == 1:
		_open_combat_forecast(_attackable_targets[0])
	else:
		_hud.show_status_toast("Choose target (%d in range): arrows/click + Confirm" % _attackable_targets.size())


## Moves the choice to the nearest target lying in the pressed direction on screen, if there is one.
func _pick_target_towards(dir: Vector2i) -> void:
	var tiles: Array[Vector2i] = []
	var current: int = 0
	match _mode:
		Mode.TARGET_SELECT:
			tiles = _unit_tiles(_attackable_targets)
			current = _target_index
		Mode.TERRAIN_TARGET_SELECT:
			tiles = _attackable_terrain_tiles
			current = _terrain_target_index
		Mode.HEAL_TARGET_SELECT:
			tiles = _unit_tiles(_healable_targets)
			current = _heal_target_index
		Mode.ASSIST_TARGET_SELECT:
			tiles = _unit_tiles(_assist_targets)
			current = _assist_target_index
	if dir == Vector2i.ZERO or current >= tiles.size():
		return

	var cam: TacticalCamera = _board.get_camera()
	var ahead: Vector2i = cam.transform_input_dir(dir) if cam != null else dir
	# The camera looks along the board diagonals, so straight up on screen is a diagonal step.
	ahead += Vector2i(ahead.y, -ahead.x)
	var best: int = -1
	var best_score: int = 0
	for i: int in range(tiles.size()):
		var offset: Vector2i = tiles[i] - tiles[current]
		var forward: int = offset.x * ahead.x + offset.y * ahead.y
		if forward <= 0:
			continue
		# Sideways distance counts double, so a target straight ahead wins over a diagonal one.
		var score: int = forward + 2 * absi(offset.x * ahead.y - offset.y * ahead.x)
		if best < 0 or score < best_score:
			best = i
			best_score = score
	if best < 0:
		return

	match _mode:
		Mode.TARGET_SELECT:
			_target_index = best
		Mode.TERRAIN_TARGET_SELECT:
			_terrain_target_index = best
		Mode.HEAL_TARGET_SELECT:
			_heal_target_index = best
		Mode.ASSIST_TARGET_SELECT:
			_assist_target_index = best
	_point_at_tile(tiles[best])
	_sfx.play("cursor")


func _unit_tiles(unit_ids: Array[String]) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	for unit_id: String in unit_ids:
		tiles.append(_state.get_unit(unit_id).pos)
	return tiles


func _begin_heal_target_select(unit_id: String) -> void:
	_healable_targets = _state.get_healable_ally_ids(unit_id) if _state.has_method("get_healable_ally_ids") else ([] as Array[String])
	if _healable_targets.is_empty():
		_open_action_menu(unit_id)
		return
	_heal_target_index = 0
	_mode = Mode.HEAL_TARGET_SELECT
	var target_tiles: Array[Vector2i] = []
	for ally_id: String in _healable_targets:
		var ally: UnitInstance = _state.get_unit(ally_id)
		if ally != null:
			target_tiles.append(ally.pos)
	_board.clear_action_overlays()
	if _board.has_method("set_assist_overlay"):
		_board.set_assist_overlay(target_tiles)
	else:
		_board.set_move_overlay(target_tiles)
	var first_target: UnitInstance = _state.get_unit(_healable_targets[0])
	if first_target != null:
		_point_at_tile(first_target.pos)
	_hud.show_status_toast("Select injured ally to heal (%d in range)" % _healable_targets.size())


func _begin_terrain_target_select(unit_id: String) -> void:
	_attackable_terrain_tiles = _state.get_attackable_terrain_tiles(unit_id)
	if _attackable_terrain_tiles.is_empty():
		_open_action_menu(unit_id)
		return

	_mode = Mode.TERRAIN_TARGET_SELECT
	_terrain_target_index = 0
	_board.set_terrain_target_overlay(_attackable_terrain_tiles)
	_point_at_tile(_attackable_terrain_tiles[0])
	_hud.show_status_toast("Select terrain tile to strike (%d in range)" % _attackable_terrain_tiles.size())


func _open_combat_forecast(target_id: String) -> void:
	var attacker: UnitInstance = _state.get_unit(_selected_unit_id)
	var defender: UnitInstance = _state.get_unit(target_id)
	if attacker == null or defender == null:
		return

	var forecast: CombatForecast = _state.get_combat_forecast(attacker.unit_id, defender.unit_id)
	_active_forecast_panel = CombatForecastPanel.new()
	_active_forecast_panel.configure(forecast, attacker, defender, _registry)
	_active_forecast_panel.attack_confirmed.connect(_on_forecast_attack_confirmed)
	_active_forecast_panel.weapon_swap_requested.connect(_on_forecast_weapon_swap)
	_active_forecast_panel.cancelled.connect(_on_forecast_cancelled)
	_ui_stack.push_screen(_active_forecast_panel)
	if _settings != null and _settings.combat_animations_enabled:
		DuelCasting.expect([attacker, defender], _registry)


func _on_forecast_weapon_swap(bag_index: int) -> void:
	var cmd: BattleCommand = BattleCommand.equip_weapon(_selected_unit_id, bag_index)
	var res: Dictionary = _state.execute(cmd)
	if not bool(res.get("ok", false)):
		_sfx.play("cancel")
		_hud.show_status_toast(String(res.get("error", "Cannot equip weapon")))
		return

	_sfx.play("cursor")
	_refresh_all_hud()
	if _active_forecast_panel != null and not _attackable_targets.is_empty():
		var target_id: String = _attackable_targets[_target_index]
		var attacker: UnitInstance = _state.get_unit(_selected_unit_id)
		var defender: UnitInstance = _state.get_unit(target_id)
		var forecast: CombatForecast = _state.get_combat_forecast(attacker.unit_id, defender.unit_id)
		_active_forecast_panel.configure(forecast, attacker, defender, _registry)


func _on_forecast_attack_confirmed(target_id: String) -> void:
	_sfx.play("confirm")
	if _active_forecast_panel != null and _ui_stack.top_screen() == _active_forecast_panel:
		_ui_stack.pop_screen(true)
	_active_forecast_panel = null

	var cmd: BattleCommand = BattleCommand.attack(_selected_unit_id, target_id)
	await _execute_and_present_player_command(cmd)


func _on_forecast_cancelled() -> void:
	_sfx.play("cancel")
	if _active_forecast_panel != null and _ui_stack.top_screen() == _active_forecast_panel:
		_ui_stack.pop_screen(true)
	_active_forecast_panel = null
	if _attackable_targets.size() >= 2:
		_mode = Mode.TARGET_SELECT
		var atk_tiles: Array[Vector2i] = []
		for eid: String in _attackable_targets:
			var enemy: UnitInstance = _state.get_unit(eid)
			if enemy != null:
				atk_tiles.append(enemy.pos)
		_board.set_attack_overlay(atk_tiles)
		return
	_board.clear_action_overlays()
	_open_action_menu(_selected_unit_id)


func _open_inventory_panel(unit_id: String, start_in_trade: bool) -> void:
	var unit: UnitInstance = _state.get_unit(unit_id)
	if unit == null:
		return

	var ally_ids: Array[String] = _state.get_adjacent_ally_ids(unit_id)
	var allies: Array[UnitInstance] = []
	for aid: String in ally_ids:
		var ally: UnitInstance = _state.get_unit(aid)
		if ally != null:
			allies.append(ally)

	_active_inventory_panel = InventoryPanel.new()
	_refresh_panel_hints()
	if start_in_trade and not allies.is_empty():
		_active_inventory_panel.configure_trade(unit, allies[0], _registry, allies)
	else:
		_active_inventory_panel.configure(unit, _registry, allies)

	_active_inventory_panel.equip_weapon_requested.connect(_on_inv_equip_weapon)
	_active_inventory_panel.equip_gear_requested.connect(_on_inv_equip_gear)
	_active_inventory_panel.unequip_gear_requested.connect(_on_inv_unequip_gear)
	_active_inventory_panel.use_item_requested.connect(_on_inv_use_item)
	_active_inventory_panel.trade_requested.connect(_on_inv_trade)
	_active_inventory_panel.closed.connect(_on_inv_closed)
	_ui_stack.push_screen(_active_inventory_panel)


func _refresh_open_inventory_panel() -> void:
	if _active_inventory_panel == null:
		return
	var unit: UnitInstance = _state.get_unit(_selected_unit_id)
	if unit == null:
		return
	var ally_ids: Array[String] = _state.get_adjacent_ally_ids(_selected_unit_id)
	var allies: Array[UnitInstance] = []
	for aid: String in ally_ids:
		var ally: UnitInstance = _state.get_unit(aid)
		if ally != null:
			allies.append(ally)
	_active_inventory_panel.configure(unit, _registry, allies)


func _on_inv_equip_weapon(bag_index: int) -> void:
	var res: Dictionary = _state.execute(BattleCommand.equip_weapon(_selected_unit_id, bag_index))
	if not bool(res.get("ok", false)):
		_sfx.play("cancel")
		_hud.show_status_toast(String(res.get("error", "Cannot swap weapon")))
		return
	_sfx.play("confirm")
	_hud.show_status_toast("Weapon swapped (free action)")
	_refresh_all_hud()
	_refresh_open_inventory_panel()


func _on_inv_equip_gear(slot_id: String, bag_index: int) -> void:
	var res: Dictionary = _state.execute(BattleCommand.equip_gear(_selected_unit_id, slot_id, bag_index))
	if not bool(res.get("ok", false)):
		_sfx.play("cancel")
		_hud.show_status_toast(String(res.get("error", "Cannot equip gear")))
		return
	_sfx.play("confirm")
	_board.sync_units(_state, true)
	_refresh_all_hud()
	var unit: UnitInstance = _state.get_unit(_selected_unit_id)
	if unit != null and unit.has_acted:
		_close_inventory_and_action_menus()
		var session: int = _battle_session_id
		_mode = Mode.BUSY
		var evs: Array[Dictionary] = res.get("events", [] as Array[Dictionary])
		await _play_battle_events(evs, session)
		if session != _battle_session_id:
			return
		_board.sync_units(_state, true)
		await _handle_post_command_events(evs)
	else:
		_refresh_open_inventory_panel()


func _on_inv_unequip_gear(slot_id: String) -> void:
	var res: Dictionary = _state.execute(BattleCommand.unequip_gear(_selected_unit_id, slot_id))
	if not bool(res.get("ok", false)):
		_sfx.play("cancel")
		_hud.show_status_toast(String(res.get("error", "Cannot unequip gear")))
		return
	_sfx.play("confirm")
	_board.sync_units(_state, true)
	_refresh_all_hud()
	var unit: UnitInstance = _state.get_unit(_selected_unit_id)
	if unit != null and unit.has_acted:
		_hud.show_status_toast("Accessory unequipped to bag — turn ended")
		_close_inventory_and_action_menus()
		var session: int = _battle_session_id
		_mode = Mode.BUSY
		var evs: Array[Dictionary] = res.get("events", [] as Array[Dictionary])
		await _play_battle_events(evs, session)
		if session != _battle_session_id:
			return
		_board.sync_units(_state, true)
		await _handle_post_command_events(evs)
	else:
		_refresh_open_inventory_panel()


func _on_inv_use_item(bag_index: int) -> void:
	var cmd: BattleCommand = BattleCommand.use_item(_selected_unit_id, bag_index, _selected_unit_id)
	var res: Dictionary = _state.execute(cmd)
	if not bool(res.get("ok", false)):
		_sfx.play("cancel")
		_hud.show_status_toast(String(res.get("error", "Cannot use item")))
		return
	_close_inventory_and_action_menus()
	var session: int = _battle_session_id
	_mode = Mode.BUSY
	var evs: Array[Dictionary] = res.get("events", [] as Array[Dictionary])
	await _play_battle_events(evs, session)
	if session != _battle_session_id:
		return
	_board.sync_units(_state, true)
	await _handle_post_command_events(evs)


func _on_inv_trade(partner_id: String, give_index: int, take_index: int) -> void:
	var cmd: BattleCommand = BattleCommand.trade(_selected_unit_id, partner_id, give_index, take_index)
	var res: Dictionary = _state.execute(cmd)
	if not bool(res.get("ok", false)):
		_sfx.play("cancel")
		_hud.show_status_toast(String(res.get("error", "Trade failed")))
		return
	_sfx.play("confirm")
	_hud.show_status_toast("Items traded")
	_refresh_all_hud()
	var unit: UnitInstance = _state.get_unit(_selected_unit_id)
	var partner: UnitInstance = _state.get_unit(partner_id)
	if _active_inventory_panel != null and unit != null and partner != null:
		var ally_ids: Array[String] = _state.get_adjacent_ally_ids(_selected_unit_id)
		var allies: Array[UnitInstance] = []
		for aid: String in ally_ids:
			var ally: UnitInstance = _state.get_unit(aid)
			if ally != null:
				allies.append(ally)
		_active_inventory_panel.configure_trade(unit, partner, _registry, allies)


func _on_inv_closed() -> void:
	_sfx.play("cancel")
	if _active_inventory_panel != null and _ui_stack.top_screen() == _active_inventory_panel:
		_ui_stack.pop_screen(true)
	_active_inventory_panel = null
	# Refresh action menu attack availability in case weapon was swapped!
	if _active_action_menu != null:
		_pop_action_menu()
		_open_action_menu(_selected_unit_id)


func _close_inventory_and_action_menus() -> void:
	if _active_inventory_panel != null and _ui_stack.top_screen() == _active_inventory_panel:
		_ui_stack.pop_screen(true)
	_active_inventory_panel = null
	_pop_action_menu()


func _execute_wait(unit_id: String) -> void:
	var cmd: BattleCommand = BattleCommand.wait(unit_id)
	await _execute_and_present_player_command(cmd)


func _execute_and_present_player_command(cmd: BattleCommand) -> void:
	var res: Dictionary = _state.execute(cmd)
	if not bool(res.get("ok", false)):
		_sfx.play("cancel")
		_hud.show_status_toast(String(res.get("error", "Action failed")))
		_clear_selection()
		_refresh_all_hud()
		return

	var session: int = _battle_session_id
	_clear_selection()
	_mode = Mode.BUSY
	var events: Array[Dictionary] = res.get("events", [] as Array[Dictionary])
	await _play_battle_events(events, session)
	if session != _battle_session_id:
		return
	_board.sync_tiles_from_state(_state)
	_board.sync_units(_state, true)
	await _handle_post_command_events(events)


func _play_battle_events(events: Array[Dictionary], session: int) -> void:
	if events.is_empty():
		return

	_handle_battle_events_hud(events)
	_remember_values_before(events)

	var combat_start_idx: int = -1
	for i: int in range(events.size()):
		if String(events[i].get("type", "")) == "combat_started":
			combat_start_idx = i
			break
	if combat_start_idx >= 0:
		_hud.clear_fight_messages()

	var use_cutscene: bool = (
		combat_start_idx >= 0
		and _settings != null
		and _settings.combat_animations_enabled
		and not _presenter.fast_mode
		and is_inside_tree()
	)

	if not use_cutscene:
		await _presenter.play_events(events, _state, _board, _sfx)
		if session != _battle_session_id:
			return
		_board.sync_tiles_from_state(_state)
		_board.sync_units(_state, true)
		_values_before.clear()
		_show_hud_xp_and_level_up(events)
		return

	# While an attacker still walks up, the figures of both can be read.
	var start: Dictionary = events[combat_start_idx]
	DuelCasting.expect([_state.get_unit(String(start.get("attacker_id", ""))), _state.get_unit(String(start.get("defender_id", "")))], _registry)

	# Split into pre-combat, combat cutscene block, and post-combat events.
	var pre_events: Array[Dictionary] = []
	for i: int in range(combat_start_idx):
		pre_events.append(events[i])

	var combat_end_idx: int = events.size() - 1
	for i: int in range(combat_start_idx, events.size()):
		if String(events[i].get("type", "")) == "combat_ended":
			combat_end_idx = i
			break

	var combat_events: Array[Dictionary] = []
	for i: int in range(combat_start_idx, combat_end_idx + 1):
		combat_events.append(events[i])

	var post_events: Array[Dictionary] = []
	for i: int in range(combat_end_idx + 1, events.size()):
		post_events.append(events[i])

	if not pre_events.is_empty():
		await _presenter.play_events(pre_events, _state, _board, _sfx)
		if session != _battle_session_id:
			return

	var anim_screen: CombatAnimationScreen = CombatAnimationScreen.new()
	_active_combat_anim_screen = anim_screen
	_ui_stack.push_screen(anim_screen)
	await anim_screen.play_combat_sequence(combat_events, _state, _sfx, _settings.animation_speed)
	var anim_was_skipped: bool = anim_screen.was_skipped()

	if _active_combat_anim_screen == anim_screen:
		if _ui_stack.top_screen() == anim_screen:
			_ui_stack.pop_screen(true)
		elif is_instance_valid(anim_screen):
			anim_screen.queue_free()
		_active_combat_anim_screen = null

	if session != _battle_session_id:
		return

	_board.sync_tiles_from_state(_state)
	_board.sync_units(_state, true)
	# The board's bars run down now that they can be seen again, and the card's with them.
	var defender: UnitInstance = _state.get_unit(String(combat_events[0].get("defender_id", "")))
	if _other_phase_running and defender != null and _state.is_tile_visible(defender.pos, "player"):
		_on_unit_presented(defender.unit_id, int(combat_events[0].get("defender_hp_before", defender.hp)))
		_on_health_presented(defender.unit_id, defender.hp)
		await _wait_unless_skipped(BOARD_RETURN_BEAT / _animation_speed_setting())
		if session != _battle_session_id:
			return
	_values_before.clear()
	if anim_was_skipped:
		_show_hud_xp_and_level_up(combat_events)

	if not post_events.is_empty():
		await _presenter.play_events(post_events, _state, _board, _sfx)
		if session != _battle_session_id:
			return
		_board.sync_tiles_from_state(_state)
		_board.sync_units(_state, true)


## The fight is decided before it is shown. The card must not tell how it ends.
func _remember_values_before(events: Array[Dictionary]) -> void:
	_values_before.clear()
	for ev: Dictionary in events:
		var values: Dictionary = {}
		match String(ev.get("type", "")):
			"xp_gained":
				values["xp"] = int(ev.get("xp_before", 0))
			"unit_leveled_up":
				values["level"] = int(ev.get("old_level", 1))
				values["hp_gain"] = int((ev.get("stat_gains", {}) as Dictionary).get("hp", 0))
			_:
				continue
		var unit_id: String = String(ev.get("unit_id", ""))
		_values_before[unit_id] = values.merged(_values_before.get(unit_id, {}) as Dictionary, true)


func _on_unit_presented(unit_id: String, hp: int) -> void:
	_presented_unit_id = unit_id
	var before: Dictionary = (_values_before.get(unit_id, {}) as Dictionary).duplicate()
	before["hp"] = hp
	_hud.update_unit_card(_state.get_unit(unit_id), _registry, before)


func _on_health_presented(unit_id: String, hp: int) -> void:
	if unit_id == _presented_unit_id and unit_id == _hud.get_card_unit_id():
		_hud.run_card_health(hp, _animation_speed_setting())


func _handle_battle_events_hud(events: Array[Dictionary]) -> void:
	if _hud == null:
		return
	for ev: Dictionary in events:
		var ev_type: String = String(ev.get("type", ""))
		if _is_event_visible_for_combat_log(ev) and _hud.has_method("append_combat_log"):
			_append_combat_log_event(ev)
		if ev_type == "reinforcements_arrived":
			var faction: String = String(ev.get("faction", "enemy"))
			var unit_ids: Variant = ev.get("unit_ids", [])
			var count: int = (unit_ids as Array).size() if unit_ids is Array else 0
			var suffix: String = " (%d)" % count if count > 0 else ""
			_hud.show_reinforcements_banner(
				"REINFORCEMENTS — %s%s" % [faction.to_upper(), suffix]
			)
			if _sfx != null and _sfx.has_sfx("reinforcements"):
				_sfx.play("reinforcements", 0.02)


func _append_combat_log_event(ev: Dictionary) -> void:
	var ev_type: String = String(ev.get("type", ""))
	var line: String = ""
	match ev_type:
		"combat_strike", "strike":
			var attacker_id: String = String(ev.get("attacker_id", ""))
			var defender_id: String = String(ev.get("defender_id", ""))
			var result_text: String = "MISS"
			if bool(ev.get("hit", true)):
				var dmg: int = int(ev.get("damage", 0))
				result_text = ("%d CRIT" % dmg) if bool(ev.get("crit", false)) else str(dmg)
			line = "%s → %s: %s" % [
				_unit_display_name(attacker_id),
				_unit_display_name(defender_id),
				result_text,
			]
		"unit_defeated":
			line = "%s fell!" % _unit_display_name(String(ev.get("unit_id", "")))
		"unit_healed":
			line = "%s healed %s (+%d HP)" % [
				_unit_display_name(String(ev.get("unit_id", ""))),
				_unit_display_name(String(ev.get("target_id", ""))),
				int(ev.get("amount", 0)),
			]
		"item_used":
			line = "%s used %s" % [
				_unit_display_name(String(ev.get("unit_id", ""))),
				_item_display_name(String(ev.get("item_id", ""))),
			]
		"status_applied":
			line = "%s inflicted with %s" % [
				_unit_display_name(String(ev.get("unit_id", ""))),
				_status_display_name(String(ev.get("status_id", ""))),
			]
		"status_tick":
			var delta: int = int(ev.get("delta", 0))
			var delta_text: String = ("+%d" % delta) if delta >= 0 else str(delta)
			line = "%s %s (%s HP)" % [
				_unit_display_name(String(ev.get("unit_id", ""))),
				_status_display_name(String(ev.get("status_id", ""))),
				delta_text,
			]
			if bool(ev.get("expired", false)):
				line += " — expired"
		"reinforcements_arrived":
			var faction: String = String(ev.get("faction", "enemy"))
			var ids_var: Variant = ev.get("unit_ids", [])
			var count: int = (ids_var as Array).size() if ids_var is Array else 0
			var detail: String = ("%d %s" % [count, faction]) if count > 0 else faction
			line = "Reinforcements arrived (%s)" % detail
		"terrain_changed":
			line = "Terrain changed to %s" % _terrain_display_name(String(ev.get("to_terrain", "")))
		"unit_leveled_up":
			line = "%s reached Lv %d!" % [
				_unit_display_name(String(ev.get("unit_id", ""))),
				int(ev.get("new_level", ev.get("level", 1))),
			]
		"class_changed":
			var to_class_id: String = String(ev.get("to_class_id", ev.get("class_id", "")))
			line = "%s changed class to %s" % [
				_unit_display_name(String(ev.get("unit_id", ""))),
				_class_display_name(to_class_id),
			]
		"units_swapped":
			line = "Swapped formation: %s ↔ %s" % [
				_unit_display_name(String(ev.get("unit_a", ""))),
				_unit_display_name(String(ev.get("unit_b", ""))),
			]
		"unit_assisted":
			var assist_id: String = String(ev.get("assist_id", ""))
			var actor_name: String = _unit_display_name(String(ev.get("unit_id", "")))
			if assist_id == "rally":
				line = "%s rallied adjacent allies!" % actor_name
			else:
				var assist_label: String = String(BattleState.ASSIST_LABELS.get(assist_id, assist_id.capitalize()))
				line = "%s used %s on %s" % [
					actor_name,
					assist_label,
					_unit_display_name(String(ev.get("target_id", ""))),
				]
		"status_cured":
			var cured_raw: Variant = ev.get("cured_statuses", [])
			var cured_names: PackedStringArray = PackedStringArray()
			if cured_raw is Array:
				for s_var: Variant in (cured_raw as Array):
					var s_name: String = _status_display_name(String(s_var))
					if s_name != "":
						cured_names.append(s_name)
			var cured_text: String = ", ".join(cured_names) if not cured_names.is_empty() else "status"
			line = "%s cured %s on %s" % [
				_unit_display_name(String(ev.get("unit_id", ""))),
				cured_text,
				_unit_display_name(String(ev.get("target_id", ""))),
			]
		"bond_gained":
			if bool(ev.get("ranked_up", false)):
				var rank_str: String = String(ev.get("rank", "C"))
				var name_a: String = _unit_display_name(String(ev.get("unit_a", ev.get("char_a", ""))))
				var name_b: String = _unit_display_name(String(ev.get("unit_b", ev.get("char_b", ""))))
				line = "%s & %s reached Support Rank %s!" % [name_a, name_b, rank_str]
	if line != "":
		_hud.append_combat_log(line)


func _is_event_visible_for_combat_log(ev: Dictionary) -> bool:
	if not _is_fog_active() or _state == null:
		return true
	var unit_keys: PackedStringArray = PackedStringArray([
		"unit_id", "attacker_id", "defender_id", "target_id",
		"source_id", "killer_id", "unit_a", "unit_b", "actor_id",
	])
	var found_unit_id: bool = false
	for key: String in unit_keys:
		var uid: String = String(ev.get(key, ""))
		if uid == "":
			continue
		found_unit_id = true
		if _state.has_method("is_unit_visible_to_player") and bool(_state.call("is_unit_visible_to_player", uid)):
			return true
	var raw_ids: Variant = ev.get("unit_ids", [])
	if raw_ids is Array:
		for id_var: Variant in (raw_ids as Array):
			var uid: String = String(id_var)
			if uid == "":
				continue
			found_unit_id = true
			if _state.has_method("is_unit_visible_to_player") and bool(_state.call("is_unit_visible_to_player", uid)):
				return true
	if found_unit_id:
		return false
	var raw_pos: Variant = ev.get("pos", null)
	if raw_pos is Vector2i and _state.has_method("is_tile_visible"):
		return bool(_state.call("is_tile_visible", raw_pos as Vector2i, "player"))
	return true


func _unit_display_name(unit_id: String) -> String:
	if _state != null:
		var unit: UnitInstance = _state.get_unit(unit_id)
		if unit != null and unit.display_name != "":
			return unit.display_name
	return unit_id


func _item_display_name(item_id: String) -> String:
	if _registry != null:
		var item_def: ItemDef = _registry.get_item_def(item_id)
		if item_def != null and item_def.name != "":
			return item_def.name
	return item_id


func _status_display_name(status_id: String) -> String:
	if status_id == "":
		return ""
	return status_id.replace("_", " ").capitalize()


func _terrain_display_name(terrain_id: String) -> String:
	if _registry != null:
		var terrain_def: TerrainDef = _registry.get_terrain(terrain_id)
		if terrain_def != null and terrain_def.name != "":
			return terrain_def.name
	return terrain_id


func _class_display_name(class_id: String) -> String:
	if _registry != null:
		var class_def: ClassDef = _registry.get_class_def(class_id)
		if class_def != null and class_def.name != "":
			return class_def.name
	return class_id


func _show_hud_xp_and_level_up(events: Array[Dictionary]) -> void:
	if _hud == null or _state == null or _presenter.fast_mode:
		return
	for ev: Dictionary in events:
		var ev_type: String = String(ev.get("type", ""))
		if ev_type == "xp_gained":
			var uid: String = String(ev.get("unit_id", ""))
			var unit: UnitInstance = _state.get_unit(uid)
			if unit == null or unit.faction != "player":
				continue
			var gained: int = int(ev.get("gained", 0))
			if gained > 0:
				_hud.show_xp_gain_banner(
					unit.display_name,
					int(ev.get("level_after", unit.level)),
					int(ev.get("xp_before", 0)),
					int(ev.get("xp_after", unit.xp)),
					gained,
					_other_phase_running
				)
		elif ev_type == "unit_leveled_up":
			var uid: String = String(ev.get("unit_id", ""))
			var unit: UnitInstance = _state.get_unit(uid)
			if unit == null or unit.faction != "player":
				continue
			var gains: Dictionary = ev.get("stat_gains", {}) as Dictionary
			_hud.show_level_up_banner(
				unit.display_name,
				int(ev.get("old_level", unit.level - 1)),
				int(ev.get("new_level", unit.level)),
				gains
			)


func _handle_post_command_events(events: Array[Dictionary]) -> void:
	_presented_unit_id = ""
	_clear_selection()
	_refresh_all_hud()

	if _state.battle_over:
		_handle_battle_over()
		return

	var phase_changed: bool = false
	for ev: Dictionary in events:
		if String(ev.get("type", "")) == "phase_started":
			phase_changed = true

	if _state.get_current_faction() != "player":
		await _run_enemy_phase()
	elif phase_changed:
		_sfx.play("phase_player")
		_hud.show_phase_banner(_state.get_current_faction(), _state.get_turn_number())
		_mode = Mode.BROWSE
	else:
		_mode = Mode.BROWSE


# ==============================================================================
# Rollback, Danger Zone, Pause Menu & Enemy AI Phase
# ==============================================================================

func _request_rollback() -> void:
	if _state == null or _replay_active or _mode == Mode.BUSY or _mode == Mode.TITLE:
		return
	if not _state.can_rollback():
		_sfx.play("cancel")
		_hud.show_status_toast("Nothing to undo")
		return

	var was_battle_over: bool = (_mode == Mode.BATTLE_OVER)
	_ui_stack.clear_screens(true)
	_clear_screen_refs()
	_hud.hide_battle_result()
	# Rewind at least 1 step, and keep rewinding past any Enemy/AI phase snapshots so
	# the player always lands cleanly back in their own Player Phase.
	var rolled: int = 0
	_presented_unit_id = ""
	# What the undone fight gained has not been gained any more.
	_hud.clear_fight_messages()
	while _state.can_rollback():
		_state.rollback(1)
		rolled += 1
		if _state.get_current_faction() == "player":
			break
	_board.sync_tiles_from_state(_state)
	_board.sync_units(_state, true)
	_clear_selection()
	_mode = Mode.BROWSE
	_battle_result_recorded = false
	if was_battle_over:
		_revert_recorded_result()
		_play_music_track(_battle_music_track_for_map(_current_map_id))
	_sfx.play("cancel")
	_refresh_all_hud()
	_hud.show_status_toast("Rolled back 1 step" if rolled == 1 else "Rolled back %d steps" % rolled)


## Takes back the rewards, clear record and replay of a result the player just undid,
## so winning again does not count (or pay) twice.
func _revert_recorded_result() -> void:
	if _records_before_result.is_empty():
		return
	if _progress != null:
		_progress.deserialize(_records_before_result["progress"] as Dictionary)
		_progress.save_to_disk()
	if _campaign != null:
		_campaign.deserialize(_records_before_result["campaign"] as Dictionary)
		_campaign.save_to_disk()
	var replay_path: String = String(_records_before_result.get("replay_path", ""))
	if replay_path != "":
		SaveManager.delete_replay(replay_path)
	if not _finished_suspend_save.is_empty() and not SaveManager.has_suspend_save():
		SaveManager.save_suspend(
			_finished_suspend_save["snapshot"] as Dictionary,
			_finished_suspend_save["meta"] as Dictionary
		)
	_finished_suspend_save.clear()
	_records_before_result.clear()


func _request_end_phase() -> void:
	if _state == null or _replay_active or _mode == Mode.BUSY or _mode == Mode.TITLE or _mode == Mode.BATTLE_OVER:
		return
	if _state.get_current_faction() != "player":
		return

	_ui_stack.clear_screens(true)
	_clear_screen_refs()
	_sfx.play("confirm")
	var res: Dictionary = _state.execute(BattleCommand.end_phase())
	if bool(res.get("ok", false)):
		var session: int = _battle_session_id
		_mode = Mode.BUSY
		var events: Array[Dictionary] = res.get("events", [] as Array[Dictionary])
		await _play_battle_events(events, session)
		if session != _battle_session_id:
			return
		_board.sync_units(_state, true)
		await _handle_post_command_events(events)


func _toggle_danger_zone() -> void:
	if _state == null:
		return
	_danger_zone_enabled = not _danger_zone_enabled
	_sfx.play("cursor")
	_refresh_danger_zone()
	_refresh_all_hud()


func _refresh_danger_zone() -> void:
	if _state == null or _board == null:
		return
	if _danger_zone_enabled:
		_board.set_danger_zone_overlay(_state.get_danger_zone("enemy"), true)
	else:
		_board.set_danger_zone_overlay([], false)


func _open_pause_menu(in_battle: bool = true) -> void:
	if _active_pause_menu != null:
		return
	if in_battle and (_mode == Mode.BUSY or _mode == Mode.BATTLE_OVER):
		return
	# A replay is not a live battle: no saving, undoing or ending turns from its menu.
	in_battle = in_battle and not _replay_active
	_sfx.play("confirm")
	_active_pause_menu = PauseControlsMenu.new()
	_active_pause_menu.configure(_input_router, in_battle)
	if _settings != null:
		_active_pause_menu.set_combat_animations_enabled(_settings.combat_animations_enabled)
		_active_pause_menu.set_sfx_muted(_settings.sfx_muted)
		_active_pause_menu.set_difficulty_id(_settings.difficulty_id)
		_active_pause_menu.set_cutscenes_enabled(_settings.cutscenes_enabled)
		if _active_pause_menu.has_method("set_skip_seen_cutscenes"):
			_active_pause_menu.set_skip_seen_cutscenes(_settings.skip_seen_cutscenes)
		_active_pause_menu.set_music_enabled(_settings.music_enabled)
		_active_pause_menu.set_animation_speed(_settings.animation_speed)
		_active_pause_menu.set_master_volume(_settings.master_volume)
		_active_pause_menu.set_music_volume(_settings.music_volume)
		_active_pause_menu.set_sfx_volume(_settings.sfx_volume)
		_active_pause_menu.set_fullscreen_enabled(_settings.fullscreen)
		_active_pause_menu.set_ui_skins(_registry, _settings.ui_skin_id)
	_active_pause_menu.combat_animations_toggled.connect(_on_combat_animations_toggled)
	_active_pause_menu.ui_skin_changed.connect(_on_ui_skin_changed)
	_active_pause_menu.sfx_muted_toggled.connect(_on_sfx_muted_toggled)
	_active_pause_menu.difficulty_changed.connect(_on_difficulty_changed)
	_active_pause_menu.cutscene_enabled_toggled.connect(_on_cutscene_enabled_toggled)
	if _active_pause_menu.has_signal("skip_seen_cutscenes_toggled"):
		_active_pause_menu.skip_seen_cutscenes_toggled.connect(_on_skip_seen_cutscenes_toggled)
	_active_pause_menu.music_enabled_toggled.connect(_on_music_enabled_toggled)
	_active_pause_menu.animation_speed_changed.connect(_on_animation_speed_changed)
	_active_pause_menu.master_volume_changed.connect(_on_master_volume_changed)
	_active_pause_menu.music_volume_changed.connect(_on_music_volume_changed)
	_active_pause_menu.sfx_volume_changed.connect(_on_sfx_volume_changed)
	_active_pause_menu.fullscreen_toggled.connect(_on_fullscreen_toggled)
	_active_pause_menu.resume_requested.connect(_close_pause_menu)
	_active_pause_menu.end_phase_requested.connect(func() -> void:
		_close_pause_menu()
		_request_end_phase()
	)
	_active_pause_menu.rollback_requested.connect(func() -> void:
		_close_pause_menu()
		_request_rollback()
	)
	_active_pause_menu.suspend_save_requested.connect(_on_pause_suspend_save)
	_active_pause_menu.return_to_title_requested.connect(_confirm_leave_battle.bind(false))
	_active_pause_menu.quit_requested.connect(_confirm_leave_battle.bind(true))
	_ui_stack.push_screen(_active_pause_menu)


func _on_combat_animations_toggled(enabled: bool) -> void:
	if _settings != null:
		_settings.combat_animations_enabled = enabled
		_settings.save_to_disk()
	_sfx.play("confirm")
	if _hud != null and _hud.visible:
		_hud.show_status_toast("Combat Animations: %s" % ("ON" if enabled else "OFF"))


## The menu has already put the skin on the interface; here it is only remembered.
func _on_ui_skin_changed(skin_id: String) -> void:
	if _settings != null:
		_settings.ui_skin_id = skin_id
		_settings.save_to_disk()
	_update_camera_insets()
	_sfx.play("confirm")


func _on_sfx_muted_toggled(muted: bool) -> void:
	if _settings != null:
		_settings.sfx_muted = muted
		_settings.save_to_disk()
	if _sfx != null:
		_sfx.muted = muted
		if not muted:
			_sfx.play("confirm")
	if _ambience != null:
		_ambience.set_ambience_enabled(not muted)
	if _hud != null and _hud.visible:
		_hud.show_status_toast("Sound FX: %s" % ("MUTED" if muted else "ON"))


func _on_difficulty_changed(difficulty_id: String) -> void:
	var valid_id: String = difficulty_id.strip_edges().to_lower()
	if not (valid_id in ["story", "normal", "trial"]):
		valid_id = "normal"
	if _settings != null:
		_settings.difficulty_id = valid_id
		_settings.save_to_disk()
	_sfx.play("confirm")
	if _active_title_screen != null and _active_title_screen.has_method("set_difficulty_display"):
		_active_title_screen.set_difficulty_display(valid_id)
	if _hud != null and _hud.visible:
		_hud.show_status_toast("Difficulty: %s (applies to new battles)" % valid_id.capitalize())


func _on_cutscene_enabled_toggled(enabled: bool) -> void:
	if _settings != null:
		_settings.cutscenes_enabled = enabled
		_settings.save_to_disk()
	_sfx.play("confirm")
	if _hud != null and _hud.visible:
		_hud.show_status_toast("Cutscenes: %s" % ("ON" if enabled else "OFF"))


func _on_skip_seen_cutscenes_toggled(enabled: bool) -> void:
	if _settings != null:
		_settings.skip_seen_cutscenes = enabled
		_settings.save_to_disk()
	_sfx.play("confirm")
	if _hud != null and _hud.visible:
		_hud.show_status_toast("Skip Seen Cutscenes: %s" % ("ON" if enabled else "OFF"))


func _on_music_enabled_toggled(enabled: bool) -> void:
	if _settings != null:
		_settings.music_enabled = enabled
		_settings.save_to_disk()
	if _music != null:
		_music.set_music_enabled(enabled)
	_sfx.play("confirm")
	if _hud != null and _hud.visible:
		_hud.show_status_toast("Music: %s" % ("ON" if enabled else "OFF"))


func _apply_audio_volumes() -> void:
	if _settings == null:
		return
	var master_vol: float = clampf(_settings.master_volume, 0.0, 1.0)
	var music_vol: float = clampf(_settings.music_volume, 0.0, 1.0)
	var sfx_vol: float = clampf(_settings.sfx_volume, 0.0, 1.0)
	var music_db: float = GameSettings.volume_to_db(master_vol * music_vol)
	var sfx_db: float = GameSettings.volume_to_db(master_vol * sfx_vol)
	if _music != null:
		_music.volume_db = clampf(
			MusicLayer.DEFAULT_MUSIC_DB + music_db,
			MusicLayer.MIN_VOLUME_DB,
			MusicLayer.MAX_VOLUME_DB
		)
	if _sfx != null:
		_sfx.volume_db = -80.0 if sfx_db <= -79.0 else clampf(-6.0 + sfx_db, -80.0, 6.0)
	if _ambience != null:
		_ambience.volume_db = -80.0 if sfx_db <= -79.0 else clampf(AmbienceLayer.DEFAULT_AMBIENCE_DB + sfx_db, -80.0, 6.0)


func _apply_display_mode() -> void:
	if _settings == null:
		return
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if _settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	)


func _on_master_volume_changed(volume: float) -> void:
	var clamped: float = clampf(volume, 0.0, 1.0)
	if _settings != null:
		_settings.master_volume = clamped
		_settings.save_to_disk()
	_apply_audio_volumes()
	_sfx.play("confirm")
	if _hud != null and _hud.visible:
		_hud.show_status_toast("Master Volume: %d%%" % int(roundf(clamped * 100.0)))


func _on_music_volume_changed(volume: float) -> void:
	var clamped: float = clampf(volume, 0.0, 1.0)
	if _settings != null:
		_settings.music_volume = clamped
		_settings.save_to_disk()
	_apply_audio_volumes()
	_sfx.play("confirm")
	if _hud != null and _hud.visible:
		_hud.show_status_toast("Music Volume: %d%%" % int(roundf(clamped * 100.0)))


func _on_sfx_volume_changed(volume: float) -> void:
	var clamped: float = clampf(volume, 0.0, 1.0)
	if _settings != null:
		_settings.sfx_volume = clamped
		_settings.save_to_disk()
	_apply_audio_volumes()
	_sfx.play("confirm")
	if _hud != null and _hud.visible:
		_hud.show_status_toast("SFX Volume: %d%%" % int(roundf(clamped * 100.0)))


func _on_fullscreen_toggled(enabled: bool) -> void:
	if _settings != null:
		_settings.fullscreen = enabled
		_settings.save_to_disk()
	_apply_display_mode()
	_sfx.play("confirm")
	if _hud != null and _hud.visible:
		_hud.show_status_toast("Display: %s" % ("Fullscreen" if enabled else "Windowed"))


func _apply_presenter_speed() -> void:
	if _presenter != null and _settings != null:
		_presenter.speed_scale = clampf(
			_settings.animation_speed,
			GameSettings.MIN_ANIMATION_SPEED,
			GameSettings.MAX_ANIMATION_SPEED
		)


func _animation_speed_setting() -> float:
	if _settings == null:
		return 1.0
	return clampf(_settings.animation_speed, GameSettings.MIN_ANIMATION_SPEED, GameSettings.MAX_ANIMATION_SPEED)


func _on_animation_speed_changed(speed: float) -> void:
	if _settings != null:
		_settings.animation_speed = clampf(speed, GameSettings.MIN_ANIMATION_SPEED, GameSettings.MAX_ANIMATION_SPEED)
		_settings.save_to_disk()
	_apply_presenter_speed()
	_sfx.play("confirm")
	if _hud != null and _hud.visible:
		_hud.show_status_toast("Animation Speed: %.1fx" % speed)


func _on_pause_suspend_save() -> void:
	if not _write_suspend_save():
		return
	_sfx.play("confirm")
	_open_title_screen()


func _write_suspend_save() -> bool:
	if _state == null or _replay_active:
		return false
	var map_def: MapDef = _registry.get_map_def(_current_map_id)
	var meta: Dictionary = {
		"map_id": _current_map_id,
		"map_name": map_def.name if map_def != null else _current_map_id,
		"turn": _state.get_turn_number(),
		"faction": _state.get_current_faction(),
		"friendly_start_count": _battle_friendly_start_count,
		"initial_snapshot": _battle_initial_snapshot,
		"campaign_revision": _battle_campaign_revision,
	}
	var err: Error = SaveManager.save_suspend(_state.serialize_snapshot(), meta)
	if err != OK:
		_sfx.play("cancel")
		_hud.show_status_toast("Failed to write suspend save (%d)" % err)
		return false
	return true


func _current_campaign_revision() -> int:
	return _campaign.roster_revision if _campaign != null and _campaign.enabled else -1


func _is_campaign_battle_current() -> bool:
	return _battle_campaign_revision >= 0 and _battle_campaign_revision == _current_campaign_revision()


func _is_live_battle() -> bool:
	return (
		_state != null
		and not _state.battle_over
		and not _replay_active
		and _mode != Mode.TITLE
		and _mode != Mode.BATTLE_OVER
	)


## Asks before a battle in progress is thrown away. Leaves at once when nothing would be lost.
func _confirm_leave_battle(quit_game: bool) -> void:
	if not _is_live_battle():
		_leave_battle(quit_game)
		return
	_open_confirm_dialog(
		"Leave this battle?",
		"Save to continue it later from the title screen.",
		[
			{ "id": "save", "label": "Save and quit" if quit_game else "Save and leave" },
			{ "id": "discard", "label": "Quit without saving" if quit_game else "Leave without saving" },
			{ "id": "cancel", "label": "Keep playing" },
		],
		func(choice_id: String) -> void:
			if choice_id == "discard" or (choice_id == "save" and _write_suspend_save()):
				_leave_battle(quit_game)
	)


func _leave_battle(quit_game: bool) -> void:
	if quit_game:
		get_tree().quit(0)
	else:
		_return_to_title()


func _open_confirm_dialog(
	title: String,
	body: String,
	choices: Array[Dictionary],
	on_chosen: Callable
) -> void:
	if _active_confirm_dialog != null:
		return
	var dialog: ConfirmDialog = ConfirmDialog.new()
	_active_confirm_dialog = dialog
	dialog.configure(title, body, choices)
	dialog.chosen.connect(func(choice_id: String) -> void:
		_active_confirm_dialog = null
		if _ui_stack.top_screen() == dialog:
			_ui_stack.pop_screen(true)
		on_chosen.call(choice_id)
	)
	_ui_stack.push_screen(dialog)


func _show_notice(title: String, body: String) -> void:
	_open_confirm_dialog(
		title, body, [{ "id": "ok", "label": "OK" }], func(_choice_id: String) -> void: pass
	)


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		DuelModels.forget()
	if what != NOTIFICATION_WM_CLOSE_REQUEST or not is_node_ready():
		return
	# Closing the window a second time, or with nothing to lose, always quits.
	if _is_live_battle() and _active_confirm_dialog == null:
		_confirm_leave_battle(true)
	else:
		get_tree().quit(0)


func _close_pause_menu() -> void:
	_sfx.play("cancel")
	if _active_pause_menu != null and _ui_stack.top_screen() == _active_pause_menu:
		_ui_stack.pop_screen(true)
	_active_pause_menu = null
	if _hud != null and _input_router != null:
		_hud.update_control_hints(_input_router.get_config(), _input_router.get_active_device())


## Plays the rest of the enemy or ally phase instantly. The results stay in the combat log.
func _skip_other_phase() -> bool:
	if not _other_phase_running or _replay_active or _presenter == null or _presenter.fast_mode:
		return false
	_presenter.fast_mode = true
	if _active_combat_anim_screen != null:
		_ui_stack.dispatch_action("cancel")
	return true


## Shows who is about to act before anything happens: the card names the unit, one camera move
## brings it, its way and its target into view, then comes a short beat. Units that do nothing or
## only walk out of view get neither. Returns false for those: their orders need no showing.
func _stage_action(staging: ActionStaging, is_always_shown: bool = false) -> bool:
	if _presenter.fast_mode:
		return true
	var tiles: Array[Vector2i] = staging.get_tiles()
	if tiles.is_empty() or (staging.path.size() < 2 and not staging.acts):
		return false
	var walk_ends: Array[Vector2i] = []
	if staging.is_in_sight():
		walk_ends = [staging.path[0], staging.path[-1]]
	if (
		not staging.acts
		and not is_always_shown
		and not _board.are_tiles_in_view([walk_ends[0]] as Array[Vector2i])
		and not _board.are_tiles_in_view([walk_ends[1]] as Array[Vector2i])
	):
		return false

	if staging.is_in_sight():
		_cursor_tile = staging.path[0]
		_board.set_cursor_tile(_cursor_tile)
	# One that comes out of the fog is named when it does.
	var is_actor_seen: bool = _is_unit_visible_for_ui(_state.get_unit(staging.actor_id))
	_presented_unit_id = staging.actor_id if is_actor_seen else ""
	_refresh_hud_cards()

	var arrival: float = 0.0
	if staging.acts or is_always_shown:
		if _board.can_show_tiles_together(tiles):
			arrival = _board.show_tiles(tiles, _animation_speed_setting())
		else:
			# Too far apart for one picture: first the unit, then along with its walk the target.
			arrival = _board.show_tiles([tiles[0]] as Array[Vector2i], _animation_speed_setting())
		_presenter.next_walk_view = staging.get_end_tiles()
	if staging.acts:
		arrival = maxf(arrival + ARRIVAL_BEAT / _animation_speed_setting(), ACTION_BEAT / _animation_speed_setting())
	else:
		arrival += ARRIVAL_BEAT / _animation_speed_setting()
	arrival = maxf(arrival, _hud.get_phase_banner_time_left())
	await _wait_unless_skipped(arrival)
	if staging.is_in_sight():
		_cursor_tile = staging.path[-1]
		_board.set_cursor_tile(_cursor_tile)
		_refresh_hud_cards()
	if staging.path.size() < 2:
		_presenter.next_walk_view = []
	return true


func _wait_unless_skipped(seconds: float) -> void:
	var session: int = _battle_session_id
	var left: float = seconds
	while left > 0.0 and is_inside_tree() and not _presenter.fast_mode and session == _battle_session_id:
		await get_tree().process_frame
		left -= get_process_delta_time()


func _end_other_phases() -> void:
	_presented_unit_id = ""
	_presenter.follow_walks = true
	_presenter.next_walk_view = []
	_other_phase_running = false
	_presenter.fast_mode = (DisplayServer.get_name() == "headless")


func _run_enemy_phase() -> void:
	var session: int = _battle_session_id
	_clear_selection()
	_mode = Mode.BUSY
	var active_faction: String = _state.get_current_faction()
	if active_faction == "":
		_mode = Mode.BROWSE
		return
	if not _other_phase_running and not _presenter.fast_mode and _input_router != null:
		_hud.show_status_toast("%s: skip to your turn" % _input_router.get_config().format_action_hint(
			"end_turn", _input_router.get_active_device()
		))
	_other_phase_running = true
	_sfx.play("phase_player" if active_faction == "ally" else "phase_enemy")
	_hud.show_phase_banner(active_faction, _state.get_turn_number(), true, _animation_speed_setting())
	_presenter.follow_walks = false
	# The camera may set out while the banner fades. Nobody acts before it is gone.
	await _wait_unless_skipped(
		_hud.get_phase_banner_time_left() - BattleHud.PHASE_BANNER_FADE_OUT / _animation_speed_setting()
	)
	if session != _battle_session_id:
		return
	var safety_steps: int = 0
	while not _state.battle_over and _state.get_current_faction() == active_faction and safety_steps < 64:
		safety_steps += 1
		var acting_unit: UnitInstance = null
		for u: UnitInstance in _state.get_faction_units(active_faction, true):
			if _state.can_unit_act(u.unit_id):
				acting_unit = u
				break

		if acting_unit == null:
			var end_res: Dictionary = _state.execute(BattleCommand.end_phase())
			if bool(end_res.get("ok", false)):
				var end_events: Array[Dictionary] = end_res.get("events", [] as Array[Dictionary])
				_handle_battle_events_hud(end_events)
				await _presenter.play_events(end_events, _state, _board, _sfx)
				if session != _battle_session_id:
					return
				_board.sync_units(_state, true)
			break

		var cmds: Array[BattleCommand] = AiController.decide_unit_actions(_state, acting_unit.unit_id)
		if cmds.is_empty():
			cmds.append(BattleCommand.wait(acting_unit.unit_id))
		var staging: ActionStaging = ActionStaging.plan(_state, acting_unit.unit_id, cmds)
		var is_shown: bool = await _stage_action(staging)
		if session != _battle_session_id:
			return

		for cmd: BattleCommand in cmds:
			if _state.battle_over or _state.get_current_faction() != active_faction:
				break
			var res: Dictionary = _state.execute(cmd)
			if bool(res.get("ok", false)):
				var evs: Array[Dictionary] = res.get("events", [] as Array[Dictionary])
				if is_shown or not ActionStaging.are_events_quiet(evs):
					await _play_battle_events(evs, session)
				else:
					_handle_battle_events_hud(evs)
				if session != _battle_session_id:
					return
				_board.sync_tiles_from_state(_state)
				_board.sync_units(_state, true)
				_refresh_all_hud(false)
			else:
				# Fallback wait so an edge-case invalid AI command never stalls the turn.
				var fallback: Dictionary = _state.execute(BattleCommand.wait(acting_unit.unit_id))
				if bool(fallback.get("ok", false)):
					var fb_evs: Array[Dictionary] = fallback.get("events", [] as Array[Dictionary])
					_handle_battle_events_hud(fb_evs)
					await _presenter.play_events(fb_evs, _state, _board, _sfx)
					if session != _battle_session_id:
						return
					_board.sync_units(_state, true)
				break

		if staging.acts:
			var beat: float = LEVEL_UP_BEAT if _hud.is_level_up_showing() else FIGHT_BEAT
			await _wait_unless_skipped(beat / _animation_speed_setting())
			if session != _battle_session_id:
				return

	_refresh_all_hud()
	if _state.battle_over:
		_end_other_phases()
		_handle_battle_over()
		return

	if _state.get_current_faction() != "player" and _state.get_current_faction() != "":
		# Support optional 3rd factions (e.g. ally) smoothly.
		await _run_enemy_phase()
		return

	_end_other_phases()
	_mode = Mode.BROWSE
	_sfx.play("phase_player")
	_hud.show_phase_banner(_state.get_current_faction(), _state.get_turn_number())
	var players: Array[UnitInstance] = _state.get_faction_units("player", true)
	if not players.is_empty():
		_set_cursor_tile(players[0].pos, false)
		_center_on_tile(players[0].pos)


## Back to the player's own units after the others have moved.
func _center_on_tile(tile: Vector2i) -> void:
	var cam: TacticalCamera = _board.get_camera()
	var spot: Vector3 = _board.get_tile_surface_world_pos(tile)
	if _presenter.fast_mode or not is_inside_tree():
		cam.focus_world_pos(spot, false)
		return
	var way: float = cam.get_target_focus().distance_to(spot)
	cam.glide_to(spot, TacticalCamera.glide_time_for(way) / _animation_speed_setting())


func _handle_battle_over() -> void:
	if _state == null:
		return
	_mode = Mode.BATTLE_OVER
	var session: int = _battle_session_id
	var player_won: bool = (_state.winner_faction == "player" or _state.winner_faction == "ally")
	# Record before the ending cutscene, so closing the game during it can't lose the result.
	_record_and_grade_battle(player_won)
	if _battle_from_suspend and not _replay_active and SaveManager.has_suspend_save():
		_finished_suspend_save = SaveManager.load_suspend()
		if not bool(_finished_suspend_save.get("ok", false)):
			_finished_suspend_save = {}
		SaveManager.delete_suspend_save()
	var summary: String = _build_battle_result_summary(player_won)
	var map_def: MapDef = _registry.get_map_def(_current_map_id)
	var outro_beats: Array[Dictionary] = []
	if map_def != null:
		outro_beats = map_def.outro_victory if player_won else map_def.outro_defeat
	var outro_key: String = "%s:%s" % [_current_map_id, "outro_victory" if player_won else "outro_defeat"]
	if not outro_beats.is_empty() and _should_play_cutscene(outro_key):
		_mark_cutscene_seen(outro_key)
		_scene_fade.carry_over()
		var screen: StoryCutsceneScreen = StoryCutsceneScreen.new()
		screen.fills_screen = true
		_active_cutscene_screen = screen
		screen.configure(outro_beats, {
			"map_name": map_def.name,
			"map_id": map_def.id,
			"backdrop_id": map_def.backdrop_id,
			"title": map_def.name,
			"sfx": _sfx,
			"speaker_factions": _speaker_factions(map_def),
		})
		screen.finished.connect(
			_on_outro_cutscene_finished.bind(screen, session, player_won, summary),
			CONNECT_ONE_SHOT
		)
		_ui_stack.push_screen(screen)
		screen.play()
		return
	_present_battle_result(player_won, summary)


func _build_battle_result_summary(player_won: bool) -> String:
	var turns: int = _state.get_turn_number()
	if not player_won:
		return _build_defeat_summary(turns)
	var objective: Dictionary = _state.get_objective_summary()
	var label: String = String(objective.get("label", "")).strip_edges()
	if label == "":
		label = "Objective complete"
	# A deed is worth telling; the counters of a finished rout or stand are not.
	var deed: String = "won"
	if String(objective.get("type", "")) in ["defeat_boss", "seize"]:
		deed = String(objective.get("progress", "won"))
	return "%s — %s in %d %s." % [label, deed, turns, "turn" if turns == 1 else "turns"]


## Says who was lost and what was still left to do, so a defeat explains itself.
func _build_defeat_summary(turns: int) -> String:
	var fallen: PackedStringArray = PackedStringArray()
	var anyone_left: bool = false
	for unit: UnitInstance in _state.get_all_units(false):
		if unit.faction != "player":
			continue
		if unit.alive:
			anyone_left = true
		else:
			fallen.append(unit.display_name)
	var text: String = "Lost on turn %d." % turns
	if not anyone_left:
		text = "Your whole squad fell by turn %d." % turns
	elif not fallen.is_empty():
		text += " Fallen: %s." % ", ".join(fallen)
	var objective: Dictionary = _state.get_objective_summary()
	var label: String = String(objective.get("label", "")).strip_edges()
	var progress: String = String(objective.get("progress", "")).strip_edges()
	if label != "":
		text += "\nObjective: %s%s" % [label, " (%s)" % progress if progress != "" and progress != label else ""]
	return text


func _on_outro_cutscene_finished(
	_skipped: bool,
	screen: StoryCutsceneScreen,
	session: int,
	player_won: bool,
	summary: String
) -> void:
	_cleanup_cutscene_screen(screen)
	if session != _battle_session_id:
		return
	_present_battle_result(player_won, summary)


func _present_battle_result(player_won: bool, summary: String) -> void:
	var grade: Dictionary = _record_and_grade_battle(player_won)
	_play_music_track("victory" if player_won else "defeat", true)
	var stinger_id: String = "victory_stinger" if player_won else "defeat_stinger"
	if _sfx != null and _sfx.has_sfx(stinger_id):
		_sfx.play(stinger_id, 0.0)
	elif _sfx != null:
		_sfx.play("victory" if player_won else "defeat")
	if _hud.has_method("set_result_can_rollback"):
		_hud.set_result_can_rollback(_state != null and _state.can_rollback())
	var result_badges: Array[String] = []
	var raw_badges: Variant = grade.get("badges", [])
	if raw_badges is Array:
		for badge_var: Variant in (raw_badges as Array):
			if badge_var is String:
				result_badges.append(badge_var as String)
	if _hud.has_method("set_result_badges"):
		_hud.set_result_badges(result_badges)
	_hud.show_battle_result(
		player_won,
		summary,
		String(grade.get("rank", "")),
		String(grade.get("detail", "")),
		_state != null and _state.can_rollback(),
		result_badges
	)


func _record_and_grade_battle(player_won: bool) -> Dictionary:
	var turns: int = _state.get_turn_number() if _state != null else 0
	var friendly_alive: int = 0
	var friendly_dead: int = 0
	if _state != null:
		for u: UnitInstance in _state.get_all_units(false):
			if u != null and (u.faction == "player" or u.faction == "ally"):
				if u.alive:
					friendly_alive += 1
				else:
					friendly_dead += 1
	var friendly_deaths: int = maxi(friendly_dead, maxi(0, _battle_friendly_start_count - friendly_alive))
	var rank: String = ProgressManager.compute_rank(turns, friendly_deaths)
	var difficulty: String = "normal"
	if _state != null and _state.difficulty_id != "":
		difficulty = _state.difficulty_id
	elif _settings != null and _settings.difficulty_id != "":
		difficulty = _settings.difficulty_id
	var used_rb: bool = bool(_state.get("used_rollback")) if _state != null else false
	var badges: Array[String] = ProgressManager.compute_challenge_badges(
		player_won,
		turns,
		friendly_deaths,
		used_rb,
		difficulty
	)
	var already_recorded: bool = _battle_result_recorded
	if not already_recorded and not _replay_active and _progress != null and _campaign != null:
		_records_before_result = {
			"progress": _progress.serialize(),
			"campaign": _campaign.serialize(),
		}
	if _progress != null and not already_recorded and not _replay_active:
		_battle_result_recorded = true
		_progress.record_result(
			_current_map_id,
			player_won,
			turns,
			rank if player_won else "C",
			difficulty,
			badges
		)
		_progress.save_to_disk()
	if (
		_campaign != null
		and _campaign.enabled
		and _battle_campaign_revision >= 0
		and not already_recorded
		and not _replay_active
	):
		_battle_result_recorded = true
		if _is_campaign_battle_current() and _state != null and _state.has_method("export_player_unit_snapshots"):
			var snapshots: Array[Dictionary] = _state.export_player_unit_snapshots()
			for snap: Dictionary in snapshots:
				_campaign.record_unit_snapshot(snap)
		if _state != null and _state.has_method("get_support_bonds"):
			var battle_bonds: Dictionary = _state.get_support_bonds()
			for bkey: Variant in battle_bonds.keys():
				var pair_key: String = String(bkey)
				var pts: int = clampi(int(battle_bonds[bkey]), 0, 100)
				if pts > int(_campaign.bonds.get(pair_key, 0)):
					_campaign.bonds[pair_key] = pts
		_campaign.record_map_clear(_current_map_id, player_won, 400)
		_campaign.save_to_disk()
	if not already_recorded and not _replay_active and _state != null and not _state.command_log.is_empty():
		_auto_save_battle_replay(player_won, turns, rank, difficulty)
	var total_friendly: int = maxi(_battle_friendly_start_count, friendly_alive)
	var detail: String = "Turns %d  •  Survivors %d/%d  •  Difficulty: %s" % [
		turns,
		friendly_alive,
		total_friendly,
		difficulty.capitalize(),
	]
	return {
		"rank": rank if player_won else "",
		"detail": detail,
		"badges": badges,
	}


func _auto_save_battle_replay(
	player_won: bool,
	turns: int,
	rank: String,
	difficulty: String
) -> void:
	if _state == null or _state.command_log.is_empty():
		return
	var map_def: MapDef = _registry.get_map_def(_current_map_id) if _registry != null else null
	var map_name: String = map_def.name if map_def != null and map_def.name != "" else _current_map_id
	var meta: Dictionary = {
		"map_name": map_name,
		"turns": turns,
		"victory": player_won,
		"result": "Victory" if player_won else "Defeat",
		"rank": rank if player_won else "C",
		"difficulty": difficulty,
		"difficulty_id": difficulty,
		"initial_snapshot": _battle_initial_snapshot,
	}
	var replay_path: String = SaveManager.build_replay_path(_current_map_id)
	var save_err: Error = SaveManager.save_replay(
		_current_map_id,
		_battle_seed,
		_state.command_log,
		replay_path,
		meta
	)
	if save_err != OK:
		return
	_records_before_result["replay_path"] = replay_path
	var existing: Array[Dictionary] = SaveManager.list_replays()
	for i: int in range(MAX_SAVED_REPLAYS, existing.size()):
		var old_path: String = String(existing[i].get("path", ""))
		if old_path != "":
			SaveManager.delete_replay(old_path)


# ==============================================================================
# HUD Refresh
# ==============================================================================

func _refresh_all_hud(update_danger_zone: bool = true) -> void:
	if _state == null or _hud == null:
		return
	var player_units_alive: Array[UnitInstance] = _state.get_faction_units("player", true)
	var player_alive: int = player_units_alive.size()
	var ready_player: int = 0
	for pu: UnitInstance in player_units_alive:
		if _state.can_unit_act(pu.unit_id):
			ready_player += 1
	var ally_alive: int = _state.get_faction_units("ally", true).size()
	var enemy_alive: int = _state.get_faction_units("enemy", true).size()
	_hud.update_turn_info(
		_state.get_turn_number(),
		_state.get_current_faction(),
		player_alive,
		enemy_alive,
		_state.can_rollback(),
		_danger_zone_enabled,
		ally_alive,
		ready_player
	)
	_hud.update_control_hints(_input_router.get_config(), _input_router.get_active_device())
	var fog_enabled: bool = _is_fog_active()
	if _state.has_method("get_objective_summary"):
		_hud.update_objective(_state.get_objective_summary(), fog_enabled)
	if _state.has_method("get_upcoming_reinforcements") and _hud.has_method("update_reinforcement_telegraph"):
		_hud.update_reinforcement_telegraph(_state.get_upcoming_reinforcements())
	_update_fog_visibility()
	if update_danger_zone:
		_refresh_danger_zone()
	_refresh_hud_cards()


func _refresh_hud_cards() -> void:
	if _state == null or _hud == null:
		return
	var hovered_unit: UnitInstance = _get_visible_unit_at(_cursor_tile)
	var presented: UnitInstance = _state.get_unit(_presented_unit_id) if _presented_unit_id != "" else null
	if presented != null and (not presented.alive or _is_unit_visible_for_ui(presented)):
		hovered_unit = presented
	if hovered_unit == null and _selected_unit_id != "":
		var selected_unit: UnitInstance = _state.get_unit(_selected_unit_id)
		if _is_unit_visible_for_ui(selected_unit):
			hovered_unit = selected_unit
	_hud.update_unit_card(hovered_unit, _registry)
	if _is_fog_active():
		var fog_visible: Array[Vector2i] = _state.get_visible_tiles("player")
		var fog_explored: Array[Vector2i] = _state.get_explored_tiles()
		_hud.update_minimap(_state, _cursor_tile, fog_visible, fog_explored, true)
	else:
		_hud.update_minimap(_state, _cursor_tile)

	if _state.grid.is_in_bounds(_cursor_tile):
		var preview: Dictionary = {}
		if _mode == Mode.TERRAIN_TARGET_SELECT and _selected_unit_id != "" and _attackable_terrain_tiles.has(_cursor_tile):
			preview = _state.get_terrain_attack_preview(_selected_unit_id, _cursor_tile)
		var move_type: String = ""
		if hovered_unit != null:
			move_type = hovered_unit.get_movement_type(_registry)
		_hud.update_terrain_card(
			_state.grid.get_terrain(_cursor_tile),
			_state.grid.get_elevation(_cursor_tile),
			_cursor_tile,
			_state.grid.get_tile_hp(_cursor_tile),
			_state.grid.get_tile_max_hp(_cursor_tile),
			preview,
			move_type
		)
	else:
		_hud.update_terrain_card(null, 0.0, _cursor_tile)
