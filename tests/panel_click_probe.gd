extends SceneTree
## Run by test_campaign_ui_regressions.gd in its own process, because the test runner's
## nodes are never inside the tree. Presses buttons whose handler rebuilds their own list,
## and exits with 0 only if the pressed row outlives its own signal.

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var registry: DataRegistry = DataRegistry.new()
	registry.load_all()

	var campaign: CampaignManager = CampaignManager.new()
	campaign.reset(true, "casual")
	campaign.gold = 100000
	campaign.ensure_roster_entry("rowan", registry)
	var convoy: CampaignConvoyPanel = CampaignConvoyPanel.new()
	root.add_child(convoy)
	convoy.configure(campaign, registry)
	convoy.buy_item_requested.connect(func(item_id: String) -> void:
		campaign.buy_item(item_id, registry)
		convoy.refresh()
	)
	convoy.sell_convoy_requested.connect(func(index: int) -> void:
		campaign.sell_convoy_item(index, registry)
		convoy.refresh()
	)
	convoy.deposit_bag_requested.connect(func(character_id: String, index: int) -> void:
		campaign.deposit_to_convoy(character_id, index, registry)
		convoy.refresh()
	)
	_press(convoy._buy_buttons_by_id["vulnerary"] as Button, "buy")
	_press(convoy._sell_buttons[0], "sell")
	convoy.select_character("rowan")
	_press(convoy._loadout_store_buttons[0], "store")

	var mods: ModManagerPanel = ModManagerPanel.new()
	root.add_child(mods)
	mods.configure(registry)
	mods.set_replays([{ "path": "user://saves/replays/probe.json", "map_id": "demo_skirmish" }] as Array[Dictionary])
	mods.delete_replay_requested.connect(func(_path: String) -> void: mods.set_replays([] as Array[Dictionary]))
	_press(mods._replay_delete_buttons[0], "delete replay")

	var state: BattleState = BattleState.new()
	state.setup(registry, "demo_skirmish")
	var formation: FormationPrepPanel = FormationPrepPanel.new()
	root.add_child(formation)
	formation.configure(state, registry)
	formation.swap_requested.connect(func(_a: String, _b: String) -> void: formation.configure(state, registry))
	var rows: Array = formation._row_buttons_by_id.values()
	(rows[0] as Button).pressed.emit()
	_press(rows[1] as Button, "swap formation")

	await process_frame
	print("PROBE DONE failures=%d" % _failures)
	quit(1 if _failures > 0 else 0)


func _press(btn: Button, action: String) -> void:
	btn.pressed.emit()
	if not is_instance_valid(btn):
		_fail("%s freed the pressed button during its own signal" % action)
		return
	var node: Node = btn
	while node != null and not node.is_queued_for_deletion():
		node = node.get_parent()
	if node == null:
		_fail("%s left the old row behind" % action)


func _fail(message: String) -> void:
	_failures += 1
	print("PROBE FAIL %s" % message)
