extends RefCounted
## Headless tests for CampaignConvoyPanel and ModManagerPanel.
## Verifies configure/read-only observation, intent signal emission, metadata listing,
## semantic navigation, layout bounds, and zero orphan leaks on mount/unmount.

const CAMPAIGN_PANEL_SCRIPT: GDScript = preload("res://src/ui/campaign_convoy_panel.gd")
const MOD_PANEL_SCRIPT: GDScript = preload("res://src/ui/mod_manager_panel.gd")


class MockCampaign extends RefCounted:
	var gold: int = 80
	var campaign_mode_enabled: bool = true
	var defeat_mode: String = "permadeath"
	var convoy_items: Array = []
	var roster_units: Array = []
	var shop_ids: Array[String] = []
	var price_overrides: Dictionary = {}
	var bonds: Dictionary = {}

	func get_gold() -> int:
		return gold

	func is_campaign_enabled() -> bool:
		return campaign_mode_enabled

	func get_defeat_mode() -> String:
		return defeat_mode

	func get_convoy() -> Array:
		return convoy_items

	func get_roster() -> Array:
		return roster_units

	func get_shop_item_ids() -> Array[String]:
		var copy: Array[String] = []
		copy.assign(shop_ids)
		return copy

	func get_item_price(item_id: String) -> int:
		if price_overrides.has(item_id):
			return int(price_overrides[item_id])
		return -1


func run_tests(t: TestContext) -> void:
	t.run_case("campaign_convoy_panel_configure_and_signal_intents", func() -> void:
		_test_campaign_configure_and_signals(t)
	)
	t.run_case("campaign_convoy_panel_duck_typed_object_and_disabled_buy", func() -> void:
		_test_campaign_object_and_disabled_buy(t)
	)
	t.run_case("campaign_convoy_panel_mount_unmount_zero_orphan_leaks", func() -> void:
		_test_campaign_orphan_cleanup(t)
	)
	t.run_case("campaign_convoy_panel_selection_loadout_intents_fallen_and_full_bag", func() -> void:
		_test_campaign_loadout_intents_and_states(t)
	)
	t.run_case("campaign_convoy_panel_support_bonds_display_hide_and_zero_orphans", func() -> void:
		_test_campaign_support_bonds_display_and_orphans(t)
	)
	t.run_case("actions_keep_focus_and_scroll_position", func() -> void:
		_test_actions_keep_focus(t)
	)
	t.run_case("campaign_and_mod_panels_rebuild_for_a_new_skin", func() -> void:
		_test_rebuild_for_new_skin(t)
	)
	t.run_case("mod_manager_panel_lists_packs_counts_progress_and_cancel", func() -> void:
		_test_mod_manager_lists_and_cancel(t)
	)
	t.run_case("mod_manager_panel_replay_browser_listing_watch_delete_and_empty", func() -> void:
		_test_mod_manager_replay_browser(t)
	)
	t.run_case("mod_manager_panel_mount_unmount_zero_orphan_leaks", func() -> void:
		_test_mod_manager_orphan_cleanup(t)
	)


func _load_registry(t: TestContext) -> DataRegistry:
	var registry: DataRegistry = DataRegistry.new()
	var errors: Array[String] = registry.load_all()
	t.assert_empty(errors, "Registry should load all base/mod packs without errors")
	if not errors.is_empty():
		return null
	return registry


func _mount(node: Node, t: TestContext) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
	if tree == null or tree.root == null:
		return
	tree.root.add_child(node)
	if not node.is_node_ready() and node.has_method("_ready"):
		node.call("_ready")


func _unmount(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var parent: Node = node.get_parent()
	if parent != null:
		parent.remove_child(node)
	node.free()


func _collect_label_texts(node: Node, out: Array[String]) -> void:
	if node == null:
		return
	if node is Label:
		out.append((node as Label).text)
	for child: Node in node.get_children():
		_collect_label_texts(child, out)


func _has_label_prefix(labels: Array[String], prefix: String) -> bool:
	for text: String in labels:
		if text.begins_with(prefix):
			return true
	return false


func _has_label_containing(labels: Array[String], needle: String) -> bool:
	for text: String in labels:
		if text.contains(needle):
			return true
	return false


func _make_mock_campaign_dict(registry: DataRegistry) -> Dictionary:
	var char_ids: PackedStringArray = registry.list_ids("characters")
	var roster_a_id: String = char_ids[0] if char_ids.size() > 0 else ""
	var roster_b_id: String = char_ids[1] if char_ids.size() > 1 else roster_a_id
	var char_a: CharacterDef = registry.get_character_def(roster_a_id)
	var char_b: CharacterDef = registry.get_character_def(roster_b_id)
	var class_a: String = char_a.starting_class_id if char_a != null else ""
	var class_b: String = char_b.starting_class_id if char_b != null else ""
	return {
		"gold": 1200,
		"campaign_mode": false,
		"defeat_mode": "casual",
		"convoy": ["vulnerary", "iron_sword"],
		"roster": [
			{
				"character_id": roster_a_id,
				"level": 3,
				"class_id": class_a,
				"fallen": false,
			},
			{
				"character_id": roster_b_id,
				"level": 2,
				"class_id": class_b,
				"fallen": true,
			},
		],
	}


func _test_campaign_configure_and_signals(t: TestContext) -> void:
	var registry: DataRegistry = _load_registry(t)
	if registry == null:
		return
	var campaign: Dictionary = _make_mock_campaign_dict(registry)
	var panel: Variant = CAMPAIGN_PANEL_SCRIPT.new()
	t.assert_true(panel is UiScreen, "CampaignConvoyPanel must extend UiScreen")
	t.assert_true(panel.blocks_board_input, "CampaignConvoyPanel should block board input")
	_mount(panel, t)
	panel.configure(campaign, registry)

	t.assert_eq(panel._title_label.text, "Campaign, armory & convoy", "Header title text")
	t.assert_eq(panel._gold_label.text, "1200 G", "Gold pill text")
	t.assert_eq(panel.get_displayed_gold(), 1200, "Displayed gold should match campaign")
	t.assert_eq(panel._campaign_btn.text, "Campaign Mode: OFF", "Campaign toggle default text")
	t.assert_eq(panel._defeat_btn.text, "Defeat Mode: Casual", "Defeat toggle default text")
	t.assert_eq(panel._reset_btn.text, "Reset Campaign", "Reset button text")
	t.assert_eq(panel._close_btn.text, "Close", "Footer Close button text")
	t.assert_true(panel._shop_scroll.follow_focus, "Shop scroll should follow focus")
	t.assert_true(panel._convoy_scroll.follow_focus, "Convoy/roster scroll should follow focus")
	t.assert_lte(panel._panel.custom_minimum_size.x, 1280.0, "Modal width must fit inside 1280")
	t.assert_lte(panel._panel.custom_minimum_size.y, 720.0, "Modal height must fit inside 720")

	var shop_ids: Array[String] = panel.get_shop_item_ids()
	t.assert_true(shop_ids.has("iron_sword"), "Shop should list loaded weapons (iron_sword)")
	t.assert_true(shop_ids.has("heal_staff"), "Shop should list healing staffs (heal_staff)")
	t.assert_true(shop_ids.has("vulnerary"), "Shop should list consumables (vulnerary)")
	t.assert_false(shop_ids.has("iron_ring"), "Shop should not list accessories (iron_ring)")
	t.assert_eq(panel.get_convoy_count(), 2, "Convoy count should match campaign convoy items")

	var iron_sword_def: ItemDef = registry.get_item_def("iron_sword")
	var expected_sword_price: int = 440
	if iron_sword_def != null and iron_sword_def.has_method("get_shop_price"):
		expected_sword_price = int(iron_sword_def.call("get_shop_price"))
	var iron_sword_btn: Button = panel._buy_buttons_by_id.get("iron_sword") as Button
	t.assert_not_null(iron_sword_btn, "iron_sword buy button should exist")
	if iron_sword_btn != null:
		t.assert_eq(
			iron_sword_btn.text,
			"Buy %dG" % expected_sword_price,
			"iron_sword price should match ItemDef shop price"
		)
		t.assert_false(iron_sword_btn.disabled, "iron_sword should be affordable with 1200G")
	t.assert_eq(panel._sell_buttons.size(), 2, "One Sell button should exist per convoy item")
	if panel._sell_buttons.size() > 0:
		t.assert_eq(panel._sell_buttons[0].text, "Sell (+50%)", "Convoy sell button label")

	var labels: Array[String] = []
	_collect_label_texts(panel, labels)
	var char_a_id: String = String((campaign["roster"] as Array)[0]["character_id"])
	var char_a_def: CharacterDef = registry.get_character_def(char_a_id)
	if char_a_def != null:
		t.assert_true(labels.has(char_a_def.name), "Roster summary should list carried unit name")
	var class_a_def: ClassDef = registry.get_class_def(String((campaign["roster"] as Array)[0]["class_id"]))
	if class_a_def != null:
		t.assert_true(labels.has(class_a_def.name), "Roster summary should list carried unit class")
	t.assert_true(labels.has("Lv 3"), "Roster summary should list carried unit level")
	t.assert_false(labels.has("Fallen"), "Casual mode should not show fallen badge")

	var campaign_events: Array = []
	var defeat_events: Array = []
	var buy_events: Array = []
	var sell_events: Array = []
	var reset_events: Array = []
	var closed_events: Array = []
	panel.campaign_toggled.connect(func(enabled: bool) -> void:
		campaign_events.append(enabled)
	)
	panel.defeat_mode_toggled.connect(func(mode: String) -> void:
		defeat_events.append(mode)
	)
	panel.buy_item_requested.connect(func(item_id: String) -> void:
		buy_events.append(item_id)
	)
	panel.sell_convoy_requested.connect(func(convoy_index: int) -> void:
		sell_events.append(convoy_index)
	)
	panel.reset_campaign_requested.connect(func() -> void:
		reset_events.append(true)
	)
	panel.closed.connect(func() -> void:
		closed_events.append(true)
	)

	panel._campaign_btn.pressed.emit()
	t.assert_eq(campaign_events, [true], "Campaign toggle should emit campaign_toggled(true)")
	t.assert_eq(panel._campaign_btn.text, "Campaign Mode: ON", "Campaign toggle text should update")
	panel._campaign_btn.pressed.emit()
	t.assert_eq(campaign_events, [true, false], "Second toggle should emit campaign_toggled(false)")
	t.assert_eq(panel._campaign_btn.text, "Campaign Mode: OFF", "Campaign toggle text should toggle back")

	panel._defeat_btn.pressed.emit()
	t.assert_eq(defeat_events, ["permadeath"], "Defeat toggle should emit permadeath")
	t.assert_eq(panel._defeat_btn.text, "Defeat Mode: Permadeath", "Defeat toggle text should show Permadeath")
	var labels_permadeath: Array[String] = []
	_collect_label_texts(panel, labels_permadeath)
	t.assert_true(labels_permadeath.has("Fallen"), "Permadeath mode should show fallen roster badge")
	panel._defeat_btn.pressed.emit()
	t.assert_eq(defeat_events, ["permadeath", "casual"], "Second defeat toggle should emit casual")

	if iron_sword_btn != null:
		iron_sword_btn.pressed.emit()
	t.assert_eq(buy_events, ["iron_sword"], "Buy button should emit buy_item_requested(item_id)")
	if panel._sell_buttons.size() > 0:
		panel._sell_buttons[0].pressed.emit()
	t.assert_eq(sell_events, [0], "Sell button should emit sell_convoy_requested(index)")
	panel._reset_btn.pressed.emit()
	t.assert_eq(reset_events.size(), 1, "Reset button should emit reset_campaign_requested")
	panel._close_btn.pressed.emit()
	t.assert_eq(closed_events.size(), 1, "Close button should emit closed")

	t.assert_true(panel.handle_semantic_action("move_down"), "move_down should be handled")
	t.assert_true(panel.handle_semantic_action("move_up"), "move_up should be handled")
	t.assert_true(panel.handle_semantic_action("move_left"), "move_left should be handled")
	t.assert_true(panel.handle_semantic_action("move_right"), "move_right should be handled")
	t.assert_true(panel.handle_semantic_action("confirm"), "confirm should be handled")
	t.assert_true(panel.handle_semantic_action("cancel"), "cancel should be handled")
	t.assert_eq(closed_events.size(), 2, "cancel semantic action should emit closed")
	t.assert_false(panel.handle_semantic_action("unknown_action"), "Unknown action should return false")

	# Panel is a read-only observer: mock campaign dictionary must remain untouched.
	t.assert_eq(int(campaign["gold"]), 1200, "Panel must not mutate campaign gold")
	t.assert_eq(String(campaign["defeat_mode"]), "casual", "Panel must not mutate defeat mode")
	t.assert_eq((campaign["convoy"] as Array).size(), 2, "Panel must not mutate convoy")
	t.assert_false(bool(campaign["campaign_mode"]), "Panel must not mutate campaign mode flag")

	# Low gold disables unaffordable buy buttons cleanly.
	var poor_campaign: Dictionary = campaign.duplicate(true)
	poor_campaign["gold"] = 100
	panel.configure(poor_campaign, registry)
	t.assert_eq(panel.get_displayed_gold(), 100, "Displayed gold should refresh on configure")
	t.assert_eq(panel._gold_label.text, "100 G", "Gold pill should refresh on configure")
	var poor_sword_btn: Button = panel._buy_buttons_by_id.get("iron_sword") as Button
	t.assert_not_null(poor_sword_btn, "iron_sword button should exist after reconfigure")
	if poor_sword_btn != null:
		t.assert_true(poor_sword_btn.disabled, "iron_sword should be disabled when gold < price")

	_unmount(panel)


func _test_campaign_object_and_disabled_buy(t: TestContext) -> void:
	var registry: DataRegistry = _load_registry(t)
	if registry == null:
		return
	var char_ids: PackedStringArray = registry.list_ids("characters")
	var char_id: String = char_ids[0] if char_ids.size() > 0 else ""
	var char_def: CharacterDef = registry.get_character_def(char_id)
	var class_id: String = char_def.starting_class_id if char_def != null else ""

	var mock: MockCampaign = MockCampaign.new()
	mock.gold = 80
	mock.campaign_mode_enabled = true
	mock.defeat_mode = "permadeath"
	mock.convoy_items = ["vulnerary"]
	mock.roster_units = [{
		"character_id": char_id,
		"level": 5,
		"class_id": class_id,
		"fallen": true,
	}]
	mock.shop_ids = ["steel_sword"]
	mock.price_overrides = {"steel_sword": 500}

	var panel: Variant = CAMPAIGN_PANEL_SCRIPT.new()
	_mount(panel, t)
	panel.configure(mock, registry)

	t.assert_eq(panel.get_displayed_gold(), 80, "Duck-typed object gold should be read")
	t.assert_eq(panel._gold_label.text, "80 G", "Gold pill should render object gold")
	t.assert_eq(panel._campaign_btn.text, "Campaign Mode: ON", "Object campaign mode should be read")
	t.assert_eq(panel._defeat_btn.text, "Defeat Mode: Permadeath", "Object defeat mode should be read")
	var shop_ids: Array[String] = panel.get_shop_item_ids()
	t.assert_eq(shop_ids, ["steel_sword"], "Object shop list should be used")
	t.assert_eq(panel.get_convoy_count(), 1, "Object convoy should be counted")
	var steel_btn: Button = panel._buy_buttons_by_id.get("steel_sword") as Button
	t.assert_not_null(steel_btn, "steel_sword button should exist")
	if steel_btn != null:
		t.assert_eq(steel_btn.text, "Buy 500G", "Object item price should be used")
		t.assert_true(steel_btn.disabled, "Un affordable item should be disabled")

	var labels: Array[String] = []
	_collect_label_texts(panel, labels)
	t.assert_true(labels.has("Fallen"), "Permadeath fallen badge should render for object roster")

	var evil_events: Array = []
	panel.defeat_mode_toggled.connect(func(mode: String) -> void:
		evil_events.append(mode)
	)
	panel._defeat_btn.pressed.emit()
	t.assert_eq(evil_events, ["casual"], "Object permadeath toggle should emit casual")
	t.assert_eq(mock.defeat_mode, "permadeath", "Panel must not mutate mock campaign object")

	_unmount(panel)


func _test_campaign_orphan_cleanup(t: TestContext) -> void:
	var registry: DataRegistry = _load_registry(t)
	if registry == null:
		return
	var campaign: Dictionary = _make_mock_campaign_dict(registry)

	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "SceneTree should exist")
	if tree == null or tree.root == null:
		return
	var root_children_before: int = tree.root.get_child_count()
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var panel: Variant = CAMPAIGN_PANEL_SCRIPT.new()
	_mount(panel, t)
	panel.configure(campaign, registry)
	panel.configure(campaign, registry)
	t.assert_eq(panel._convoy_list.get_child_count(), 2, "Reconfigure should keep one row per convoy entry")
	t.assert_eq(panel.get_convoy_count(), 2, "Reconfigure should keep convoy count intact")
	panel._defeat_btn.pressed.emit()
	panel.handle_semantic_action("move_down")
	panel.handle_semantic_action("move_right")
	panel.handle_semantic_action("cancel")

	_unmount(panel)
	t.assert_false(is_instance_valid(panel), "Panel should be freed after unmount")
	t.assert_eq(tree.root.get_child_count(), root_children_before, "Root should have no lingering panel children")

	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	t.assert_eq(orphans_after, orphans_before, "Mount/unmount should leave zero orphan node leaks")


func _test_campaign_loadout_intents_and_states(t: TestContext) -> void:
	var registry: DataRegistry = _load_registry(t)
	if registry == null:
		return
	var campaign: CampaignManager = CampaignManager.new()
	campaign.reset(true, "casual")
	campaign.gold = 1200
	t.assert_true(campaign.add_to_convoy("torch", -1, registry), "Torch should be addable to convoy")
	t.assert_true(campaign.add_to_convoy("iron_sword", -1, registry), "Iron Sword should be addable to convoy")

	var panel: Variant = CAMPAIGN_PANEL_SCRIPT.new()
	_mount(panel, t)
	panel.configure(campaign, registry)

	# Before any battle, player-faction registry characters are selectable.
	t.assert_true(
		panel._roster_buttons_by_id.has("rowan")
		and panel._roster_buttons_by_id.has("lyra")
		and panel._roster_buttons_by_id.has("maren"),
		"Roster should include player-faction characters from registry before first battle"
	)
	var initial_selection: String = panel.get_selected_character_id()
	t.assert_true(initial_selection != "", "First selection should auto-select a living character")
	t.assert_true(
		panel._roster_buttons_by_id.has(initial_selection),
		"Auto-selected character should be a listed roster unit"
	)

	panel.select_character("rowan")
	t.assert_eq(panel.get_selected_character_id(), "rowan", "select_character should select rowan")
	var rowan_btn: Button = panel._roster_buttons_by_id.get("rowan") as Button
	t.assert_not_null(rowan_btn, "Rowan should have a selectable roster row button")
	if rowan_btn != null:
		t.assert_true(rowan_btn.button_pressed, "Selected roster row should keep its pressed look")
		t.assert_eq(
			(panel._roster_marks_by_id["rowan"] as Label).text,
			CampaignConvoyPanel.SELECTED_MARK,
			"Selected roster row should be marked"
		)
		t.assert_false(
			(panel._roster_buttons_by_id["lyra"] as Button).button_pressed, "Only the selected row should be highlighted"
		)

	var labels: Array[String] = []
	_collect_label_texts(panel, labels)
	t.assert_true(labels.has("Selected unit loadout"), "Loadout section header should be visible")
	t.assert_true(
		panel._loadout_equipped_label.text.contains("Iron Sword"),
		"Rowan fallback equipped weapon should render"
	)
	t.assert_true(
		panel._loadout_equipped_label.text.contains("Guard Ring"),
		"Rowan fallback equipped accessory should render"
	)
	t.assert_true(labels.has("Steel Sword"), "Rowan fallback bag weapon should render")
	t.assert_true(labels.has("Vulnerary"), "Rowan fallback bag consumable should render")

	t.assert_eq(panel._give_buttons.size(), 2, "Each convoy row should have a Give button")
	t.assert_eq(panel._loadout_equip_buttons.size(), 1, "Only equippable bag items should show an Equip button")
	t.assert_eq(panel._loadout_store_buttons.size(), 2, "Each bag item should show a Store button")
	for give_btn: Button in panel._give_buttons:
		t.assert_false(give_btn.disabled, "Give should be enabled for a living unit with bag space")
	for equip_btn: Button in panel._loadout_equip_buttons:
		t.assert_false(equip_btn.disabled, "Equip should be enabled for a living unit")
	for store_btn: Button in panel._loadout_store_buttons:
		t.assert_false(store_btn.disabled, "Store should be enabled for a living unit")

	var withdraw_events: Array = []
	var deposit_events: Array = []
	var equip_events: Array = []
	var sell_events: Array = []
	panel.withdraw_convoy_requested.connect(func(character_id: String, convoy_index: int) -> void:
		withdraw_events.append([character_id, convoy_index])
	)
	panel.deposit_bag_requested.connect(func(character_id: String, bag_index: int) -> void:
		deposit_events.append([character_id, bag_index])
	)
	panel.equip_roster_item_requested.connect(func(character_id: String, bag_index: int) -> void:
		equip_events.append([character_id, bag_index])
	)
	panel.sell_convoy_requested.connect(func(convoy_index: int) -> void:
		sell_events.append(convoy_index)
	)

	var before_snapshot: String = JSON.stringify(campaign.serialize())
	panel._give_buttons[1].pressed.emit()
	panel._loadout_equip_buttons[0].pressed.emit()
	panel._loadout_store_buttons[1].pressed.emit()
	panel._sell_buttons[0].pressed.emit()
	t.assert_eq(withdraw_events, [["rowan", 1]], "Give should emit withdraw_convoy_requested(rowan, 1)")
	t.assert_eq(equip_events, [["rowan", 0]], "Equip should emit equip_roster_item_requested(rowan, 0)")
	t.assert_eq(deposit_events, [["rowan", 1]], "Store should emit deposit_bag_requested(rowan, 1)")
	t.assert_eq(sell_events, [0], "Sell should continue emitting sell_convoy_requested(0)")
	t.assert_eq(
		JSON.stringify(campaign.serialize()),
		before_snapshot,
		"Panel intent signals must not mutate CampaignManager state"
	)

	# Clicking a roster row selects that unit; selection survives refresh while present.
	var lyra_btn: Button = panel._roster_buttons_by_id.get("lyra") as Button
	t.assert_not_null(lyra_btn, "Lyra roster row should exist")
	if lyra_btn != null:
		lyra_btn.pressed.emit()
	t.assert_eq(panel.get_selected_character_id(), "lyra", "Roster row press should select that unit")
	panel.refresh()
	t.assert_eq(panel.get_selected_character_id(), "lyra", "Selection should persist across refresh()")
	panel.select_character("rowan")

	# Fallen unit under permadeath disables Give/Equip/Store and blocks signal emission.
	campaign.set_defeat_mode("permadeath")
	campaign.ensure_roster_entry("rowan", registry)
	var rowan_entry: Dictionary = campaign.roster["rowan"] as Dictionary
	rowan_entry["fallen"] = true
	campaign.roster["rowan"] = rowan_entry
	panel.refresh()
	panel.select_character("rowan")
	t.assert_true(panel._give_buttons.size() > 0, "Give buttons should exist for fallen unit test")
	for give_btn: Button in panel._give_buttons:
		t.assert_true(give_btn.disabled, "Give must be disabled when selected unit is fallen")
	for equip_btn: Button in panel._loadout_equip_buttons:
		t.assert_true(equip_btn.disabled, "Equip must be disabled when selected unit is fallen")
	for store_btn: Button in panel._loadout_store_buttons:
		t.assert_true(store_btn.disabled, "Store must be disabled when selected unit is fallen")
	var labels_fallen: Array[String] = []
	_collect_label_texts(panel, labels_fallen)
	t.assert_true(labels_fallen.has("Fallen"), "Fallen roster row should show the Fallen mark under permadeath")
	var withdraw_count_before: int = withdraw_events.size()
	var equip_count_before: int = equip_events.size()
	var deposit_count_before: int = deposit_events.size()
	if panel._give_buttons.size() > 0:
		panel._give_buttons[0].pressed.emit()
	if panel._loadout_equip_buttons.size() > 0:
		panel._loadout_equip_buttons[0].pressed.emit()
	if panel._loadout_store_buttons.size() > 0:
		panel._loadout_store_buttons[0].pressed.emit()
	t.assert_eq(withdraw_events.size(), withdraw_count_before, "Fallen unit Give must not emit intent")
	t.assert_eq(equip_events.size(), equip_count_before, "Fallen unit Equip must not emit intent")
	t.assert_eq(deposit_events.size(), deposit_count_before, "Fallen unit Store must not emit intent")

	# Full bag disables Give while keeping Store available.
	campaign.set_defeat_mode("casual")
	rowan_entry = campaign.roster["rowan"] as Dictionary
	rowan_entry["fallen"] = false
	var bag_capacity: int = registry.get_ruleset().bag_capacity
	var full_bag: Array = []
	for i: int in range(bag_capacity):
		full_bag.append({ "item_id": "vulnerary", "uses": 3 })
	rowan_entry["bag"] = full_bag
	campaign.roster["rowan"] = rowan_entry
	panel.refresh()
	panel.select_character("rowan")
	t.assert_true(panel._give_buttons.size() > 0, "Give buttons should exist for full bag test")
	for give_btn: Button in panel._give_buttons:
		t.assert_true(give_btn.disabled, "Give must be disabled when selected unit's bag is full")
	for store_btn: Button in panel._loadout_store_buttons:
		t.assert_false(store_btn.disabled, "Store should stay enabled when bag is full and unit alive")
	t.assert_eq(
		panel._loadout_bag_header_label.text,
		"Bag (%d / %d)" % [bag_capacity, bag_capacity],
		"Bag header should reflect full capacity"
	)
	var withdraw_before_full: int = withdraw_events.size()
	if panel._give_buttons.size() > 0:
		panel._give_buttons[0].pressed.emit()
	t.assert_eq(withdraw_events.size(), withdraw_before_full, "Full bag Give must not emit withdraw intent")

	_unmount(panel)


func _tree_shape(node: Node) -> String:
	var shape: String = node.get_class()
	if node is Label:
		shape += (node as Label).text
	if node is Button:
		shape += "%s%s%s" % [(node as Button).text, (node as Button).disabled, (node as Button).button_pressed]
	for child: Node in node.get_children():
		shape += "(%s)" % _tree_shape(child)
	return shape


## Focus and scrolling need panels inside the tree, which the runner's nodes never are.
func _test_actions_keep_focus(t: TestContext) -> void:
	var output: Array = []
	# --quit-after stops the probe if it fails to load.
	var exit_code: int = OS.execute(OS.get_executable_path(), [
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--quit-after", "3000", "--script", "res://tests/panel_focus_probe.gd",
	], output, true)
	var text: String = "\n".join(output)
	t.assert_true(text.contains("PROBE DONE failures=0"), "Probe should finish cleanly: %s" % text.right(1500))
	t.assert_false(text.contains("SCRIPT ERROR"), "Probe should run without script errors")
	t.assert_eq(exit_code, 0, "Probe exit code")


func _test_rebuild_for_new_skin(t: TestContext) -> void:
	var registry: DataRegistry = _load_registry(t)
	if registry == null:
		return
	var campaign: CampaignManager = CampaignManager.new()
	campaign.reset(true, "permadeath")
	campaign.gold = 500
	campaign.add_to_convoy("iron_sword", -1, registry)
	campaign.add_bond_points("rowan", "lyra", 50)
	var campaign_panel: CampaignConvoyPanel = CampaignConvoyPanel.new()
	campaign_panel.configure(campaign, registry)
	campaign_panel.select_character("lyra")
	campaign_panel._focused_control = campaign_panel._give_buttons[0]
	var mod_panel: ModManagerPanel = ModManagerPanel.new()
	mod_panel.configure(registry, null)
	mod_panel.set_replays([{ "path": "user://a.json", "map_id": "demo_skirmish" }] as Array[Dictionary])
	mod_panel._focused_control = mod_panel._replay_watch_buttons[0]

	for panel: Variant in [campaign_panel, mod_panel]:
		panel.update_control_hints(InputConfig.new(), InputRouter.DEVICE_GAMEPAD)
		var before: String = _tree_shape(panel)
		var skin_before: String = TacticalUiTheme.skin_id()
		for skin_id: String in ["manuscript", "pixel_kingdom", skin_before]:
			var old_panel_id: int = panel._panel.get_instance_id()
			TacticalUiTheme.apply_skin(registry.get_ui_skin(skin_id))
			t.assert_ne(panel._panel.get_instance_id(), old_panel_id, "A new skin should rebuild the screen")
			t.assert_eq(_tree_shape(panel), before, "The rebuilt screen should have the same tree, texts and states")
	t.assert_eq(campaign_panel.get_selected_character_id(), "lyra", "A rebuild should keep the selected unit")
	t.assert_eq(campaign_panel._focused_control, campaign_panel._give_buttons[0], "A rebuild should keep the focus")
	t.assert_eq(mod_panel._focused_control, mod_panel._replay_watch_buttons[0], "A rebuild should keep the focus")
	campaign_panel.free()
	mod_panel.free()


func _test_mod_manager_replay_browser(t: TestContext) -> void:
	var registry: DataRegistry = _load_registry(t)
	if registry == null:
		return
	var progress: ProgressManager = ProgressManager.new()
	var panel: Variant = MOD_PANEL_SCRIPT.new()
	_mount(panel, t)
	panel.configure(registry, progress)

	t.assert_eq(panel.get_listed_replay_paths(), [] as Array[String], "Fresh panel should list no replay paths")
	var empty_labels: Array[String] = []
	_collect_label_texts(panel, empty_labels)
	t.assert_true(
		empty_labels.has("No saved replays yet — complete a battle to record one."),
		"Empty replay browser should show guidance text"
	)
	t.assert_true(panel._replay_empty_label.visible, "Empty replay label should be visible with no replays")

	var watch_events: Array = []
	var delete_events: Array = []
	var closed_events: Array = []
	panel.replay_requested.connect(func(replay_path: String) -> void:
		watch_events.append(replay_path)
	)
	panel.delete_replay_requested.connect(func(replay_path: String) -> void:
		delete_events.append(replay_path)
	)
	panel.closed.connect(func() -> void:
		closed_events.append(true)
	)

	var path_one: String = "user://saves/replays/replay_demo_skirmish_1.json"
	var path_two: String = "user://saves/replays/replay_ember_vale_2.json"
	var replay_entries: Array[Dictionary] = [
		{
			"path": path_one,
			"filename": "replay_demo_skirmish_1.json",
			"map_id": "demo_skirmish",
			"command_count": 12,
			"meta": {
				"map_name": "Border Crossing",
				"turns": 7,
				"result": "Victory",
			},
		},
		{
			"path": path_two,
			"filename": "replay_ember_vale_2.json",
			"map_id": "ember_vale",
			"command_count": 1,
			"meta": {},
		},
	]
	panel.set_replays(replay_entries)
	t.assert_eq(
		panel.get_listed_replay_paths(),
		[path_one, path_two] as Array[String],
		"get_listed_replay_paths should return displayed replay paths in order"
	)
	t.assert_eq(panel._replay_list_vbox.get_child_count(), 2, "Replay list should render one row per replay")
	t.assert_false(panel._replay_empty_label.visible, "Empty replay label should hide when replays exist")

	var labels: Array[String] = []
	_collect_label_texts(panel, labels)
	t.assert_true(labels.has("Border Crossing"), "Replay row should prefer meta.map_name")
	t.assert_true(
		_has_label_containing(labels, "Turns: 7"),
		"Replay row should display meta turns"
	)
	t.assert_true(
		_has_label_containing(labels, "Victory"),
		"Replay row should display meta result"
	)
	t.assert_true(
		_has_label_containing(labels, "12 commands"),
		"Replay row should display command count"
	)
	t.assert_true(labels.has("ember_vale"), "Replay row should fall back to map_id when meta.map_name is absent")
	t.assert_true(
		_has_label_containing(labels, "1 command"),
		"Replay row should use singular command wording for one command"
	)

	t.assert_eq(panel._replay_watch_buttons.size(), 2, "Each replay row should have a Watch button")
	t.assert_eq(panel._replay_delete_buttons.size(), 2, "Each replay row should have a Delete button")
	for replay_btn: Button in panel._replay_watch_buttons + panel._replay_delete_buttons:
		t.assert_true(panel._focus_ring.has(replay_btn), "Focus ring should include replay action buttons")
	panel._replay_watch_buttons[0].pressed.emit()
	t.assert_eq(watch_events, [path_one], "Watch should emit replay_requested(path)")
	panel._replay_delete_buttons[1].pressed.emit()
	t.assert_eq(delete_events, [path_two], "Delete should emit delete_replay_requested(path)")

	# Focus navigation works across packs, replays, and Close.
	var nav_steps: int = panel._focus_ring.size() + 2
	for _i: int in range(nav_steps):
		t.assert_true(panel.handle_semantic_action("move_down"), "move_down should navigate focus across packs/replays/Close")
		t.assert_true(panel.handle_semantic_action("move_up"), "move_up should navigate focus across packs/replays/Close")
	t.assert_true(panel.handle_semantic_action("cancel"), "cancel should still be handled")
	t.assert_eq(closed_events.size(), 1, "cancel should emit closed")

	# Clearing replays restores empty state and frees replay rows.
	panel.set_replays([] as Array[Dictionary])
	t.assert_eq(panel.get_listed_replay_paths(), [] as Array[String], "Clearing replays should clear listed paths")
	t.assert_eq(panel._replay_list_vbox.get_child_count(), 0, "Clearing replays should leave zero replay rows")
	t.assert_true(panel._replay_empty_label.visible, "Empty replay label should return when cleared")

	# Input entries are copied, not mutated by the panel.
	var original_entry: Dictionary = replay_entries[0]
	t.assert_eq(String(original_entry.get("path", "")), path_one, "Panel must not mutate replay entries")

	_unmount(panel)


func _test_mod_manager_lists_and_cancel(t: TestContext) -> void:
	var registry: DataRegistry = _load_registry(t)
	if registry == null:
		return
	var progress: ProgressManager = ProgressManager.new()
	var map_ids: PackedStringArray = registry.list_ids("maps")
	var total_maps: int = map_ids.size()
	t.assert_gte(total_maps, 1, "Registry should have at least one map")
	if total_maps > 0:
		progress.record_result(map_ids[0], true, 5, "S", "normal")

	var panel: Variant = MOD_PANEL_SCRIPT.new()
	t.assert_true(panel is UiScreen, "ModManagerPanel must extend UiScreen")
	t.assert_true(panel.blocks_board_input, "ModManagerPanel should block board input")
	_mount(panel, t)
	panel.configure(registry, progress)

	t.assert_eq(panel._title_label.text, "Data packs, codex & progress", "Header title text")
	t.assert_eq(panel._close_btn.text, "Close", "Footer Close button text")
	t.assert_true(panel._scroll.follow_focus, "Pack list ScrollContainer should follow focus")
	t.assert_lte(panel._panel.custom_minimum_size.x, 1280.0, "Modal width must fit inside 1280")
	t.assert_lte(panel._panel.custom_minimum_size.y, 720.0, "Modal height must fit inside 720")

	var expected_ids: Array[String] = []
	var manifests: Array[ManifestDef] = registry.get_manifests()
	for manifest: ManifestDef in manifests:
		expected_ids.append(manifest.id)
	var listed_ids: Array[String] = panel.get_listed_pack_ids()
	t.assert_eq(listed_ids, expected_ids, "Should list every loaded pack in registry load order")
	t.assert_eq(listed_ids.size(), 8, "Current data set should list all 8 loaded packs")
	t.assert_eq(panel._list_vbox.get_child_count(), expected_ids.size(), "List container should hold one row per pack")

	var labels: Array[String] = []
	_collect_label_texts(panel, labels)
	for manifest: ManifestDef in manifests:
		t.assert_true(labels.has(manifest.name), "Pack row should show manifest name %s" % manifest.name)
		t.assert_true(labels.has("ID: %s" % manifest.id), "Pack row should show ID for %s" % manifest.id)
		t.assert_true(labels.has("Version: %s" % manifest.version), "Pack row should show version for %s" % manifest.id)
		t.assert_true(labels.has("Load Order: %d" % manifest.load_order), "Pack row should show load order for %s" % manifest.id)
		t.assert_true(_has_label_prefix(labels, "Author: "), "Pack row should show author metadata")
		t.assert_true(_has_label_prefix(labels, "Dependencies: "), "Pack row should show dependencies metadata")
		for dep: String in manifest.dependencies:
			var dep_found: bool = false
			for text: String in labels:
				if text.begins_with("Dependencies: ") and text.contains(dep):
					dep_found = true
					break
			t.assert_true(dep_found, "Dependencies should mention %s for pack %s" % [dep, manifest.id])

	for pair: Array in [
		["maps", "Maps"],
		["classes", "Classes"],
		["characters", "Characters"],
		["items", "Items"],
		["skills", "Skills"],
		["terrains", "Terrains"],
	]:
		var category: String = String(pair[0])
		var display_name: String = String(pair[1])
		var expected_count_text: String = "%s: %d" % [display_name, registry.list_ids(category).size()]
		t.assert_true(
			labels.has(expected_count_text),
			"Summary should show overall content count %s" % expected_count_text
		)

	t.assert_true(
		labels.has("Cleared 1 / %d maps" % total_maps),
		"Summary should show cleared progress"
	)
	t.assert_true(labels.has("user://saves/replays/"), "Summary should show replay storage directory")

	var closed_events: Array = []
	panel.closed.connect(func() -> void:
		closed_events.append(true)
	)
	t.assert_true(panel.handle_semantic_action("move_down"), "move_down should be handled")
	t.assert_true(panel.handle_semantic_action("move_up"), "move_up should be handled")
	t.assert_true(panel.handle_semantic_action("confirm"), "confirm should be handled")
	t.assert_true(panel.handle_semantic_action("cancel"), "cancel should be handled")
	t.assert_eq(closed_events.size(), 1, "cancel semantic action should emit closed")
	t.assert_false(panel.handle_semantic_action("move_left"), "Unsupported action should return false")
	panel._close_btn.pressed.emit()
	t.assert_eq(closed_events.size(), 2, "Close button should emit closed")

	# Null progress should still render cleanly with zero clears.
	panel.configure(registry, null)
	var labels_no_progress: Array[String] = []
	_collect_label_texts(panel, labels_no_progress)
	t.assert_true(
		labels_no_progress.has("Cleared 0 / %d maps" % total_maps),
		"Null ProgressManager should show 0 cleared maps"
	)

	_unmount(panel)


func _test_mod_manager_orphan_cleanup(t: TestContext) -> void:
	var registry: DataRegistry = _load_registry(t)
	if registry == null:
		return
	var progress: ProgressManager = ProgressManager.new()

	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "SceneTree should exist")
	if tree == null or tree.root == null:
		return
	var root_children_before: int = tree.root.get_child_count()
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var panel: Variant = MOD_PANEL_SCRIPT.new()
	_mount(panel, t)
	panel.configure(registry, progress)
	panel.configure(registry, progress)
	var orphan_replay_entries: Array[Dictionary] = [
		{
			"path": "user://saves/replays/replay_orphan_test.json",
			"map_id": "demo_skirmish",
			"command_count": 4,
			"meta": {},
		},
	]
	panel.set_replays(orphan_replay_entries)
	t.assert_eq(
		panel._list_vbox.get_child_count(),
		registry.get_manifests().size(),
		"Reconfigure should keep one row per loaded pack"
	)
	t.assert_eq(panel._replay_list_vbox.get_child_count(), 1, "Replays should render one row per replay entry")
	panel.handle_semantic_action("move_down")
	panel.handle_semantic_action("move_up")
	panel.handle_semantic_action("cancel")

	_unmount(panel)
	t.assert_false(is_instance_valid(panel), "Panel should be freed after unmount")
	t.assert_eq(tree.root.get_child_count(), root_children_before, "Root should have no lingering panel children")

	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	t.assert_eq(orphans_after, orphans_before, "Mount/unmount should leave zero orphan node leaks")

func _test_campaign_support_bonds_display_and_orphans(t: TestContext) -> void:
	var registry: DataRegistry = _load_registry(t)
	if registry == null:
		return
	var campaign: CampaignManager = CampaignManager.new()
	campaign.reset(true, "casual")
	campaign.add_bond_points("rowan", "lyra", 50)
	campaign.add_bond_points("rowan", "maren", 25)

	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "SceneTree should exist")
	if tree == null or tree.root == null:
		return
	var root_children_before: int = tree.root.get_child_count()
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var campaign_snapshot: String = JSON.stringify(campaign.serialize())

	var panel: Variant = CAMPAIGN_PANEL_SCRIPT.new()
	_mount(panel, t)
	panel.configure(campaign, registry)
	panel.select_character("rowan")
	t.assert_not_null(panel._loadout_bonds_label, "Loadout should build a support bonds label")
	if panel._loadout_bonds_label == null:
		_unmount(panel)
		return
	t.assert_true(panel._loadout_bonds_label.visible, "Bonds label visible when selected unit has bonds")
	t.assert_eq(
		panel.get_selected_character_bonds_text(),
		"Bonds: Lyra (B) • Maren (C)",
		"Selected unit bonds should resolve names and sort by points desc"
	)
	t.assert_eq(
		panel._loadout_bonds_label.text,
		"Bonds: Lyra (B) • Maren (C)",
		"Bonds label should render the formatted bonds summary"
	)
	t.assert_eq(
		panel._loadout_bonds_label.theme_type_variation,
		TacticalUiTheme.TEXT_BODY,
		"Bonds label should take its colour from the shared text styles"
	)
	var labels: Array[String] = []
	_collect_label_texts(panel, labels)
	t.assert_true(
		labels.has("Bonds: Lyra (B) • Maren (C)"),
		"Bonds summary should appear in the Selected Unit Loadout labels"
	)

	panel.select_character("maren")
	t.assert_eq(
		panel.get_selected_character_bonds_text(),
		"Bonds: Rowan (C)",
		"Switching selected character should show that character's bonds"
	)

	# Dictionary campaign with a bonds map (no get_character_bonds method).
	var dict_campaign: Dictionary = _make_mock_campaign_dict(registry)
	dict_campaign["bonds"] = { "lyra|rowan": 50, "maren|rowan": 25 }
	panel.configure(dict_campaign, registry)
	panel.select_character("rowan")
	t.assert_eq(
		panel.get_selected_character_bonds_text(),
		"Bonds: Lyra (B) • Maren (C)",
		"Dictionary campaign bonds map should render selected unit bonds"
	)

	# Duck-typed object exposing a public bonds dictionary.
	var mock: MockCampaign = MockCampaign.new()
	mock.bonds = { "lyra|rowan": 50 }
	panel.configure(mock, registry)
	panel.select_character("rowan")
	t.assert_eq(
		panel.get_selected_character_bonds_text(),
		"Bonds: Lyra (B)",
		"Duck-typed campaign object bonds dictionary should render selected unit bonds"
	)
	t.assert_true(panel._loadout_bonds_label.visible, "Object bonds label visible with bonds")

	# Character with no bonds hides the label cleanly.
	var empty_campaign: CampaignManager = CampaignManager.new()
	empty_campaign.reset(true, "casual")
	panel.configure(empty_campaign, registry)
	panel.select_character("rowan")
	t.assert_eq(panel.get_selected_character_bonds_text(), "", "No bonds yields empty helper text")
	t.assert_false(panel._loadout_bonds_label.visible, "Bonds label hides when selected unit has no bonds")
	t.assert_eq(panel._loadout_bonds_label.text, "", "Hidden bonds label clears its text")

	t.assert_eq(
		JSON.stringify(campaign.serialize()),
		campaign_snapshot,
		"Observing bonds must not mutate CampaignManager state"
	)

	_unmount(panel)
	t.assert_false(is_instance_valid(panel), "Panel should be freed after unmount")
	t.assert_eq(tree.root.get_child_count(), root_children_before, "Root should have no lingering panel children")
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	t.assert_eq(orphans_after, orphans_before, "Support bonds mount/unmount should leave zero orphan node leaks")
