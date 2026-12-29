extends SceneTree
## Run by test_campaign_and_mod_ui.gd in its own process, because focus and scrolling need
## panels inside the tree. Every action that recreates rows must leave the focus on the same
## button, or on the row that took its place, and the lists where they were.

var _failures: int = 0
var _registry: DataRegistry = DataRegistry.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_registry.load_all()
	await _check_shop()
	await _check_convoy()
	await _check_bag()
	await _check_replays()
	await _check_formation()
	print("PROBE DONE failures=%d" % _failures)
	quit(1 if _failures > 0 else 0)


## A panel wired to a campaign the way main.gd does it.
func _open_convoy(items: Array[String], bag: Array[String], gold: int) -> CampaignConvoyPanel:
	var campaign: CampaignManager = CampaignManager.new()
	campaign.reset(true, "casual")
	campaign.gold = gold
	for unit_id: String in ["rowan", "lyra", "maren"]:
		campaign.ensure_roster_entry(unit_id, _registry)
	for item_id: String in items:
		campaign.convoy.append({ "item_id": item_id, "uses": 1 })
	campaign.roster["rowan"]["bag"] = bag.map(func(id: String) -> Dictionary: return { "item_id": id, "uses": 1 })
	var panel: CampaignConvoyPanel = CampaignConvoyPanel.new()
	panel.set_meta("campaign", campaign)
	panel.configure(campaign, _registry)
	panel.buy_item_requested.connect(func(id: String) -> void:
		if bool(campaign.buy_item(id, _registry)["ok"]):
			panel.refresh())
	panel.sell_convoy_requested.connect(func(index: int) -> void:
		if bool(campaign.sell_convoy_item(index, _registry)["ok"]):
			panel.refresh())
	panel.withdraw_convoy_requested.connect(func(id: String, index: int) -> void:
		if bool(campaign.withdraw_from_convoy(id, index, _registry)["ok"]):
			panel.refresh())
	panel.deposit_bag_requested.connect(func(id: String, index: int) -> void:
		if bool(campaign.deposit_to_convoy(id, index, _registry)["ok"]):
			panel.refresh())
	panel.equip_roster_item_requested.connect(func(id: String, index: int) -> void:
		if bool(campaign.equip_roster_bag_item(id, index, _registry)["ok"]):
			panel.refresh())
	panel.defeat_mode_toggled.connect(func(mode: String) -> void:
		campaign.set_defeat_mode(mode)
		panel.refresh())
	root.add_child(panel)
	panel.select_character("rowan")
	return panel


func _check_shop() -> void:
	var panel: CampaignConvoyPanel = _open_convoy([], [], 100000)
	var campaign: CampaignManager = panel.get_meta("campaign")
	await _wait()
	var item_id: String = panel._shop_item_ids[30]
	await _press(panel._buy_buttons_by_id[item_id] as Button)
	_expect("buy", panel._buy_buttons_by_id[item_id] as Button)
	_expect_place("buy", panel._shop_scroll)

	campaign.gold = panel._get_item_price(item_id, panel._get_item_def(item_id))
	await _press(panel._buy_buttons_by_id[item_id] as Button)
	_expect("buy with the last gold", panel._buy_buttons_by_id[item_id] as Button)
	_check((panel._buy_buttons_by_id[item_id] as Button).disabled, "no gold should disable the button")
	var owned: int = campaign.convoy.size()
	panel.handle_semantic_action("confirm")
	await _wait()
	_check(campaign.convoy.size() == owned, "confirming again without gold should buy nothing")
	panel.handle_semantic_action("move_down")
	await _wait()
	_check(root.gui_get_focus_owner() != panel._buy_buttons_by_id[item_id], "the focus should be able to leave a disabled button")

	await _press(panel._defeat_btn)
	_expect("defeat mode", panel._defeat_btn)
	await _close(panel)


func _check_convoy() -> void:
	var items: Array[String] = []
	for index: int in range(14):
		items.append(["iron_sword", "vulnerary", "iron_bow"][index % 3])
	items[7] = "no_such_item"
	var panel: CampaignConvoyPanel = _open_convoy(items, ["vulnerary", "vulnerary", "vulnerary", "vulnerary"], 100)
	var campaign: CampaignManager = panel.get_meta("campaign")
	await _wait()
	# Other copies of the sold item stay in the list, and must not get the focus.
	await _press(panel._sell_buttons[9])
	_expect("sell", panel._sell_buttons[9])
	_expect_place("sell", panel._convoy_scroll)
	await _press(panel._sell_buttons[12])
	_expect("sell the last row", panel._sell_buttons[11])
	await _press(panel._sell_buttons[6])
	_expect("sell above a missing pack", panel._sell_buttons[5])

	await _press(panel._give_buttons[2])
	_expect("give", panel._give_buttons[2])
	_expect_place("give", panel._convoy_scroll)
	await _press(panel._give_buttons[2])
	_expect("give the last item that fits", panel._give_buttons[2])
	var owned: int = campaign.convoy.size()
	panel.handle_semantic_action("confirm")
	await _wait()
	_check(campaign.convoy.size() == owned, "confirming again with a full bag should move nothing")

	await _press(panel._roster_buttons[1])
	_expect("choose a unit", panel._roster_buttons[1])
	campaign.convoy = [{ "item_id": "iron_sword", "uses": 1 }] as Array[Dictionary]
	panel.refresh()
	await _wait()
	await _press(panel._sell_buttons[0])
	_expect("sell the only item", panel._roster_buttons[0])
	await _close(panel)


func _check_bag() -> void:
	var panel: CampaignConvoyPanel = _open_convoy(
		["iron_sword"], ["iron_sword", "vulnerary", "steel_sword", "vulnerary", "iron_sword"], 100
	)
	var campaign: CampaignManager = panel.get_meta("campaign")
	campaign.roster["rowan"]["equipment"] = { "weapon": { "item_id": "oathkeeper_blade", "uses": 3 } }
	panel.refresh()
	await _wait()
	# Bag rows without an Equip button have no entry in the list of those buttons.
	await _press(panel._loadout_equip_buttons[1])
	_expect("equip", panel._loadout_store_buttons[2])
	_check(panel._selected_bag_entries.size() == 5, "the old weapon should be in the bag")
	await _press(panel._loadout_equip_buttons[0])
	_expect("equip the first row", panel._loadout_store_buttons[0])
	await _press(panel._loadout_store_buttons[1])
	_expect("store", panel._loadout_store_buttons[1])
	await _press(panel._loadout_store_buttons[3])
	_expect("store the last row", panel._loadout_store_buttons[2])
	for left: int in range(2, -1, -1):
		await _press(panel._loadout_store_buttons[left])
	_expect("store the only item", panel._roster_buttons[-1])
	await _close(panel)


func _check_replays() -> void:
	var replays: Array[Dictionary] = []
	for index: int in range(6):
		replays.append({ "path": "user://saves/replays/%d.json" % index, "map_id": "demo_skirmish" })
	var panel: ModManagerPanel = ModManagerPanel.new()
	panel.configure(_registry)
	panel.set_replays(replays)
	panel.delete_replay_requested.connect(func(path: String) -> void:
		panel.set_replays(panel._replays.filter(func(entry: Dictionary) -> bool: return entry["path"] != path)))
	root.add_child(panel)
	await _wait()
	await _press(panel._replay_delete_buttons[2])
	_expect("delete a replay", panel._replay_delete_buttons[2])
	_check(panel.get_listed_replay_paths()[2].ends_with("3.json"), "the next replay should be in its place")
	_expect_place("delete a replay", panel._scroll)
	replays = replays.slice(0, 3)
	panel.set_replays(replays)
	await _wait()
	await _press(panel._replay_delete_buttons[2])
	_expect("delete the last replay", panel._replay_delete_buttons[1])
	panel.set_replays([] as Array[Dictionary])
	await _wait()
	_expect("no replays left", panel._row_buttons_by_id[panel._listed_pack_ids[-1]] as Button)
	panel.refresh()
	await _wait()
	_expect("refresh", panel._row_buttons_by_id[panel._listed_pack_ids[-1]] as Button)
	await _close(panel)


func _check_formation() -> void:
	var state: BattleState = BattleState.new()
	state.setup(_registry, "demo_skirmish")
	var panel: FormationPrepPanel = FormationPrepPanel.new()
	panel.configure(state, _registry)
	panel.swap_requested.connect(func(a: String, b: String) -> void:
		if bool(state.execute(BattleCommand.swap_positions(a, b)).get("ok", false)):
			panel.configure(state, _registry))
	root.add_child(panel)
	await _wait()
	var ids: Array[String] = panel.get_listed_unit_ids()
	await _press(panel._row_buttons_by_id[ids[0]] as Button)
	_expect("choose a unit to swap", panel._row_buttons_by_id[ids[0]] as Button)
	var old_row: Button = panel._row_buttons_by_id[ids[2]] as Button
	await _press(old_row)
	_check(not is_instance_valid(old_row), "a swap should recreate the rows")
	_expect("swap", panel._row_buttons_by_id[ids[2]] as Button)
	await _close(panel)


var _offsets: Dictionary = {}


## Moves the focus to a button and confirms, like a player with a keyboard.
func _press(btn: Button) -> void:
	btn.grab_focus()
	await _wait()
	_offsets.clear()
	for node: Node in root.find_children("*", "ScrollContainer", true, false):
		_offsets[node] = (node as ScrollContainer).scroll_vertical
	var screen: Node = btn
	while not screen is UiScreen:
		screen = screen.get_parent()
	(screen as UiScreen).handle_semantic_action("confirm")
	await _wait()


func _wait() -> void:
	for _frame: int in range(4):
		await process_frame


func _close(panel: Control) -> void:
	root.remove_child(panel)
	panel.queue_free()
	await _wait()


func _expect(action: String, wanted: Button) -> void:
	var focused: Control = root.gui_get_focus_owner()
	_check(focused == wanted, "%s: focus on %s instead of %s" % [action, _describe(focused), _describe(wanted)])
	var node: Node = wanted
	while not node is ScrollContainer and node != root:
		node = node.get_parent()
	if node is ScrollContainer:
		_check(
			(node as Control).get_global_rect().grow(1.0).encloses(wanted.get_global_rect()),
			"%s: the focused button should be in view" % action
		)


func _expect_place(action: String, scroll: ScrollContainer) -> void:
	_check(int(_offsets[scroll]) > 0, "%s: the list should be scrolled for this check" % action)
	_check(
		scroll.scroll_vertical == int(_offsets[scroll]),
		"%s: list moved from %d to %d" % [action, _offsets[scroll], scroll.scroll_vertical]
	)


func _describe(ctrl: Control) -> String:
	if ctrl == null:
		return "nothing"
	return "'%s' %s" % [(ctrl as Button).text if ctrl is Button else "", ctrl.get_path()]


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		print("PROBE FAIL %s" % message)
