extends RefCounted
## Regression tests for the campaign, packs, formation and inventory panels and for campaign,
## progress, settings and suspend files. User files are backed up and restored.

const MAIN_SCENE_PATH: String = "res://scenes/main.tscn"
const MainScript := preload("res://src/main.gd")
const PROBE_PATH: String = "res://tests/panel_click_probe.gd"
const TRUNCATED_JSON: String = "{\n  \"schema_version\": 1,\n  \"enabled\": true,\n  \"gold\": 98"

var _backups: Dictionary = {}


func run_tests(t: TestContext) -> void:
	for case_def: Array in [
		["pressed_rows_outlive_their_own_signal", _test_pressed_rows_survive],
		["ward_tonic_can_be_used_from_the_inventory", _test_ward_tonic_use],
		["consumables_describe_their_effect", _test_consumable_descriptions],
		["antidote_needs_an_ailment", _test_antidote_button],
		["inventory_does_not_open_on_unequip", _test_inventory_default_focus],
		["panel_hints_follow_device_and_bindings", _test_panel_hints],
		["interrupted_write_keeps_the_save", _test_interrupted_write],
		["unreadable_campaign_is_kept_as_bak", _test_unreadable_campaign],
		["unreadable_progress_is_kept_as_bak", _test_unreadable_progress],
		["missing_pack_content_survives_battles", _test_missing_pack_content],
		["missing_pack_content_overflows_to_convoy", _test_missing_pack_overflow],
		["convoy_panel_shows_remaining_uses", _test_remaining_uses],
		["convoy_panel_disables_dead_buttons", _test_dead_buttons],
		["roster_revision_counts_saved_changes", _test_roster_revision],
		["renamed_characters_keep_their_progress", _test_renamed_characters],
	]:
		_backup_user_files()
		t.run_case(String(case_def[0]), func() -> void: (case_def[1] as Callable).call(t))
		_restore_user_files()


# ------------------------------------------------------------------------------
# Panels
# ------------------------------------------------------------------------------

func _test_pressed_rows_survive(t: TestContext) -> void:
	var output: Array = []
	# --quit-after stops the probe if it fails to load.
	var exit_code: int = OS.execute(OS.get_executable_path(), [
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--quit-after", "600", "--script", PROBE_PATH,
	], output, true)
	var text: String = "\n".join(output)
	t.assert_true(text.contains("PROBE DONE failures=0"), "Probe should finish cleanly: %s" % text.right(1500))
	t.assert_eq(exit_code, 0, "Probe exit code")


func _test_ward_tonic_use(t: TestContext) -> void:
	var main: MainScript = _mount_main(t)
	if main == null:
		return
	main._start_battle("demo_skirmish", true)
	var unit: UnitInstance = main._state.get_faction_units("player", true)[0]
	unit.bag.clear()
	unit.bag.append(ItemInstance.from_def(main._registry.get_item_def("ward_tonic")))
	main._selected_unit_id = unit.unit_id
	main._open_inventory_panel(unit.unit_id, false)
	var btn: Button = _find_button(main._active_inventory_panel._bag_vbox, "Use")
	t.assert_not_null(btn, "Ward Tonic should be usable")
	if btn != null:
		btn.pressed.emit()
		t.assert_true(unit.has_status("guard_up"), "Using it applies its status")
	_unmount_main(main)


func _test_consumable_descriptions(t: TestContext) -> void:
	var registry: DataRegistry = _load_registry()
	var panel: InventoryPanel = _make_inventory(registry, ["ward_tonic", "torch", "antidote", "vulnerary"])
	var text: String = _collect_text(panel._bag_vbox)
	for expected: String in [
		"DEF/RES +3 for 3 turns", "Sight +3 for 3 turns", "Cures Poison, Slow", "Heal +",
	]:
		t.assert_true(text.contains(expected), "Bag should show '%s': %s" % [expected, text])
	panel.free()


func _test_antidote_button(t: TestContext) -> void:
	var registry: DataRegistry = _load_registry()
	var panel: InventoryPanel = _make_inventory(registry, ["antidote"])
	var btn: Button = _find_button(panel._bag_vbox, "Use (no ailment)")
	t.assert_true(btn != null and btn.disabled and btn.tooltip_text != "", "Nothing to cure is explained")
	var unit: UnitInstance = panel._unit
	unit.add_status("poison", 3, 4)
	panel.configure(unit, registry)
	btn = _find_button(panel._bag_vbox, "Use")
	t.assert_true(btn != null and not btn.disabled, "A poisoned unit can use it")
	panel.free()


func _test_inventory_default_focus(t: TestContext) -> void:
	var registry: DataRegistry = _load_registry()
	var panel: InventoryPanel = _make_inventory(registry, ["steel_sword", "vulnerary"])
	var unequip: Button = _find_button(panel._equip_vbox, "Unequip")
	t.assert_not_null(unequip, "Rowan has an accessory to unequip")
	t.assert_true(panel._bag_vbox.is_ancestor_of(panel._get_default_focus_control()), "Opens on the bag")
	panel._unit.bag.clear()
	panel.configure(panel._unit, registry)
	t.assert_eq(panel._get_default_focus_control(), panel._close_btn, "Opens on Close when the bag is empty")
	panel.free()


func _test_panel_hints(t: TestContext) -> void:
	var registry: DataRegistry = _load_registry()
	var config: InputConfig = InputConfig.new()
	config.set_primary_binding("cancel", { "type": InputConfig.TYPE_KEY, "code": KEY_K })
	var campaign_panel: CampaignConvoyPanel = CampaignConvoyPanel.new()
	var mods: ModManagerPanel = ModManagerPanel.new()
	var formation: FormationPrepPanel = FormationPrepPanel.new()
	var inventory: InventoryPanel = _make_inventory(registry, [])
	for panel: UiScreen in [campaign_panel, mods, formation, inventory] as Array[UiScreen]:
		var label_name: String = "_footer_hint_label" if panel == inventory else "_hint_label"
		for device: String in [InputRouter.DEVICE_KEYBOARD, InputRouter.DEVICE_GAMEPAD]:
			panel.call("update_control_hints", config, device)
			var expected: String = config.format_action_hint("cancel", device) + " "
			var text: String = (panel.get(label_name) as TacticalUiTheme.HintBar).text
			t.assert_true(text.contains(expected), "%s hint on %s should show %s: %s" % [panel, device, expected, text])
		panel.call("update_control_hints", config, InputRouter.DEVICE_MOUSE)
		t.assert_true((panel.get(label_name) as TacticalUiTheme.HintBar).text.contains("Right click"), "Mouse hint names the mouse button")
	inventory.update_control_hints(config, InputRouter.DEVICE_KEYBOARD)
	inventory.configure(inventory._unit, registry)
	t.assert_true(inventory._footer_hint_label.text.contains("K Close"), "A refresh keeps the hint")
	for panel: UiScreen in [campaign_panel, mods, formation, inventory] as Array[UiScreen]:
		panel.free()


func _test_remaining_uses(t: TestContext) -> void:
	var registry: DataRegistry = _load_registry()
	var campaign: CampaignManager = _make_campaign(registry)
	campaign.convoy.append({ "item_id": "steel_sword", "uses": 4.0 })
	(campaign.roster["rowan"]["bag"] as Array)[0] = { "item_id": "steel_sword", "uses": 7.0 }
	var panel: CampaignConvoyPanel = _make_convoy_panel(campaign, registry)
	var max_uses: int = registry.get_item_def("steel_sword").max_uses
	var text: String = _collect_text(panel)
	t.assert_true(text.contains("Uses: 4/%d" % max_uses), "Convoy row shows remaining uses")
	t.assert_true(text.contains("Uses: 7/%d" % max_uses), "Bag row shows remaining uses")
	panel.free()


func _test_dead_buttons(t: TestContext) -> void:
	var registry: DataRegistry = _load_registry()
	var campaign: CampaignManager = _make_campaign(registry)
	campaign.convoy.append({ "item_id": "no_such_item", "uses": 3 })
	campaign.roster["rowan"]["bag"] = [
		{ "item_id": "fire_tome", "uses": 5 },
		{ "item_id": "steel_sword", "uses": 5 },
	]
	var panel: CampaignConvoyPanel = _make_convoy_panel(campaign, registry)
	for btn: Button in [panel._sell_buttons[0], panel._give_buttons[0], panel._loadout_equip_buttons[0]] as Array[Button]:
		t.assert_true(btn.disabled, "'%s' would do nothing" % btn.text)
		t.assert_ne(btn.tooltip_text, "", "'%s' says why" % btn.text)
	t.assert_false(panel._loadout_equip_buttons[1].disabled, "A weapon the class can wield stays enabled")
	panel.free()


# ------------------------------------------------------------------------------
# Files
# ------------------------------------------------------------------------------

func _test_interrupted_write(t: TestContext) -> void:
	# A half-written temp file next to a good save is ignored.
	var campaign: CampaignManager = CampaignManager.new()
	campaign.reset(true, "casual")
	campaign.gold = 4321
	t.assert_true(campaign.save_to_disk(), "Save works")
	var path: String = CampaignManager.DEFAULT_CAMPAIGN_PATH
	t.assert_false(FileAccess.file_exists(path + ".tmp"), "No temp file stays behind")
	_write(path + ".tmp", TRUNCATED_JSON)
	var loaded: CampaignManager = CampaignManager.new()
	t.assert_true(loaded.load_from_disk(), "The good save still loads")
	t.assert_eq(loaded.gold, 4321, "With its gold")

	# A stop between removing the old file and renaming the new one leaves only the temp file.
	for file_path: String in [
		path, ProgressManager.DEFAULT_PROGRESS_PATH,
		GameSettings.DEFAULT_SETTINGS_PATH, SaveManager.DEFAULT_SUSPEND_PATH,
	]:
		_remove(file_path)
		_write(file_path + ".tmp", "{ \"schema_version\": 1 }")
	loaded.load_from_disk()
	ProgressManager.new().load_from_disk()
	GameSettings.new().load_from_disk()
	SaveManager.has_suspend_save()
	for file_path: String in [
		path, ProgressManager.DEFAULT_PROGRESS_PATH,
		GameSettings.DEFAULT_SETTINGS_PATH, SaveManager.DEFAULT_SUSPEND_PATH,
	]:
		t.assert_true(FileAccess.file_exists(file_path), "%s is finished from its temp file" % file_path)

	SaveManager.delete_suspend_save()
	t.assert_false(SaveManager.has_suspend_save(), "A deleted suspend save stays deleted")


func _test_unreadable_campaign(t: TestContext) -> void:
	var path: String = CampaignManager.DEFAULT_CAMPAIGN_PATH
	_write(path, TRUNCATED_JSON)
	var campaign: CampaignManager = CampaignManager.new()
	t.assert_false(campaign.load_from_disk(), "A half-written campaign can't load")
	campaign.reset(true, "casual")
	t.assert_true(campaign.save_to_disk(), "A new campaign can be saved")
	t.assert_eq(_read(path + ".bak"), TRUNCATED_JSON, "The unreadable file is kept")
	campaign.save_to_disk()
	t.assert_eq(_read(path + ".bak"), TRUNCATED_JSON, "Later saves leave the backup alone")


func _test_unreadable_progress(t: TestContext) -> void:
	var path: String = ProgressManager.DEFAULT_PROGRESS_PATH
	_write(path, TRUNCATED_JSON)
	var progress: ProgressManager = ProgressManager.new()
	t.assert_false(progress.load_from_disk(), "Half-written progress can't load")
	t.assert_true(progress.save_to_disk(), "New progress can be saved")
	t.assert_eq(_read(path + ".bak"), TRUNCATED_JSON, "The unreadable file is kept")


# ------------------------------------------------------------------------------
# Campaign roster
# ------------------------------------------------------------------------------

func _test_missing_pack_content(t: TestContext) -> void:
	var full: DataRegistry = _load_registry()
	var without: DataRegistry = _load_registry()
	without._items.erase("vampiric_blade")
	without._items.erase("elixir")
	without._classes.erase("paladin")

	var campaign: CampaignManager = _make_campaign(full)
	var entry: Dictionary = campaign.roster["rowan"]
	entry["active_class_id"] = "paladin"
	entry["equipment"]["weapon"] = { "item_id": "vampiric_blade", "uses": 11 }
	entry["bag"] = [{ "item_id": "vulnerary", "uses": 2 }, { "item_id": "elixir", "uses": 1 }]
	campaign.save_to_disk()

	# The pack is gone: two battles are recorded without it.
	campaign = CampaignManager.new()
	campaign.set_registry(without)
	campaign.load_from_disk()
	for i: int in range(2):
		campaign.record_unit_snapshot({
			"character_id": "rowan", "level": 4, "active_class_id": "vanguard",
			"equipment": { "weapon": null, "accessory": { "item_id": "iron_ring", "uses": -1 } },
			"bag": [{ "item_id": "vulnerary", "uses": 1 }],
		})
	campaign.save_to_disk()

	# The pack is back.
	campaign = CampaignManager.new()
	campaign.set_registry(full)
	campaign.load_from_disk()
	entry = campaign.roster["rowan"]
	t.assert_eq(int(entry["level"]), 4, "Battles without the pack count")
	t.assert_eq(String(entry["active_class_id"]), "paladin", "The class is back")
	var weapon: Variant = entry["equipment"]["weapon"]
	t.assert_true(weapon is Dictionary and String(weapon["item_id"]) == "vampiric_blade", "The weapon is back")
	t.assert_true(weapon is Dictionary and int(weapon["uses"]) == 11, "With its uses")
	t.assert_eq((entry["bag"] as Array).size(), 2, "The bag item is back, once: %s" % [entry["bag"]])
	t.assert_false(entry.has("missing_content"), "Nothing is left to return")


func _test_missing_pack_overflow(t: TestContext) -> void:
	var full: DataRegistry = _load_registry()
	var campaign: CampaignManager = _make_campaign(full)
	var bag: Array = []
	for i: int in range(full.get_ruleset().bag_capacity):
		bag.append({ "item_id": "vulnerary", "uses": 1 })
	campaign.roster["rowan"]["bag"] = bag
	campaign.roster["rowan"]["missing_content"] = { "bag": [{ "item_id": "elixir", "uses": 1.0 }] }
	campaign.set_registry(full)
	t.assert_eq(campaign.convoy, [{ "item_id": "elixir", "uses": 1 }] as Array[Dictionary], "A full bag sends it to the convoy")


func _test_renamed_characters(t: TestContext) -> void:
	var campaign: CampaignManager = CampaignManager.new()
	campaign.deserialize({
		"schema_version": CampaignManager.SCHEMA_VERSION,
		"enabled": true,
		"roster": { "cavalier_1": { "level": 7 }, "archer_1": { "level": 5 }, "talia": { "level": 6 } },
		"bonds": { "cavalier_1|rowan": 55, "archer_1|cavalier_1": 20 },
	})
	t.assert_eq(int(campaign.get_roster_entry("aldric_lancer").get("level", 0)), 7, "Aldric keeps his level")
	t.assert_false(campaign.roster.has("cavalier_1"), "The old id is gone")
	t.assert_eq(int(campaign.get_roster_entry("talia").get("level", 0)), 6, "An entry under the new id wins")
	t.assert_eq(campaign.get_bond_points("rowan", "aldric_lancer"), 55, "Bonds move too")
	t.assert_eq(campaign.get_bond_points("talia", "aldric_lancer"), 20, "Bonds between two renamed units move")


func _test_roster_revision(t: TestContext) -> void:
	var registry: DataRegistry = _load_registry()
	var campaign: CampaignManager = CampaignManager.new()
	t.assert_eq(campaign.roster_revision, 0, "Starts at 0")
	campaign.ensure_roster_entry("rowan", registry)
	t.assert_eq(campaign.roster_revision, 0, "Opening the panel changes nothing")
	campaign.equip_roster_bag_item("rowan", 0, registry)
	t.assert_eq(campaign.roster_revision, 1, "Equip counts")
	campaign.deposit_to_convoy("rowan", 0, registry)
	t.assert_eq(campaign.roster_revision, 2, "Deposit counts")
	campaign.withdraw_from_convoy("rowan", 0, registry)
	t.assert_eq(campaign.roster_revision, 3, "Withdraw counts")
	campaign.withdraw_from_convoy("rowan", 99, registry)
	t.assert_eq(campaign.roster_revision, 3, "A refused action does not")
	campaign.record_unit_snapshot({ "character_id": "rowan", "level": 2 })
	t.assert_eq(campaign.roster_revision, 4, "Recording a battle counts")

	campaign.save_to_disk()
	var loaded: CampaignManager = CampaignManager.new()
	loaded.load_from_disk()
	t.assert_eq(loaded.roster_revision, 4, "It is saved")
	loaded.reset(true, "casual")
	t.assert_eq(loaded.roster_revision, 5, "A reset differs from every earlier state")
	var root: Dictionary = campaign.serialize()
	root.erase("roster_revision")
	loaded.deserialize(root)
	t.assert_eq(loaded.roster_revision, 0, "Older saves load as 0")


# ------------------------------------------------------------------------------
# Helpers
# ------------------------------------------------------------------------------

func _load_registry() -> DataRegistry:
	var registry: DataRegistry = DataRegistry.new()
	registry.load_all()
	return registry


func _make_campaign(registry: DataRegistry) -> CampaignManager:
	var campaign: CampaignManager = CampaignManager.new()
	campaign.reset(true, "casual")
	campaign.ensure_roster_entry("rowan", registry)
	return campaign


func _make_convoy_panel(campaign: CampaignManager, registry: DataRegistry) -> CampaignConvoyPanel:
	var panel: CampaignConvoyPanel = CampaignConvoyPanel.new()
	panel.configure(campaign, registry)
	panel.select_character("rowan")
	return panel


func _make_inventory(registry: DataRegistry, bag_ids: Array[String]) -> InventoryPanel:
	var state: BattleState = BattleState.new()
	state.setup(registry, "demo_skirmish")
	var unit: UnitInstance = null
	for candidate: UnitInstance in state.get_faction_units("player", true):
		if candidate.character_id == "rowan":
			unit = candidate
	unit.hp = 1
	unit.bag.clear()
	for item_id: String in bag_ids:
		unit.bag.append(ItemInstance.from_def(registry.get_item_def(item_id)))
	var panel: InventoryPanel = InventoryPanel.new()
	panel.configure(unit, registry)
	return panel


func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text:
		return node as Button
	for child: Node in node.get_children():
		var found: Button = _find_button(child, text)
		if found != null:
			return found
	return null


func _collect_text(node: Node) -> String:
	var text: String = (node as Label).text + "\n" if node is Label else ""
	for child: Node in node.get_children():
		text += _collect_text(child)
	return text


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


func _write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _backup_user_files() -> void:
	_backups.clear()
	DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(SaveManager.DEFAULT_SUSPEND_PATH.get_base_dir())
	)
	for base: String in [
		CampaignManager.DEFAULT_CAMPAIGN_PATH,
		ProgressManager.DEFAULT_PROGRESS_PATH,
		GameSettings.DEFAULT_SETTINGS_PATH,
		SaveManager.DEFAULT_SUSPEND_PATH,
	]:
		for path: String in [base, base + ".tmp", base + ".bak"]:
			_backups[path] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null
			_remove(path)


func _restore_user_files() -> void:
	for path: Variant in _backups.keys():
		_remove(String(path))
		if _backups[path] != null:
			var file: FileAccess = FileAccess.open(String(path), FileAccess.WRITE)
			file.store_buffer(_backups[path] as PackedByteArray)
			file.close()
