extends RefCounted
## How the item list opens.

const NEEDS_TREE: bool = true


func run_tests(t: TestContext) -> void:
	await _test_full_bag(t)


## With a full bag the list used to open scrolled down, although the chosen row is near its top.
func _test_full_bag(t: TestContext) -> void:
	var registry: DataRegistry = DataRegistry.new()
	registry.load_all()
	var state: BattleState = BattleState.new()
	state.setup(registry, "demo_skirmish")
	var unit: UnitInstance = state.get_faction_units("player", true)[0]
	unit.bag.clear()
	for i: int in range(8):
		unit.bag.append(ItemInstance.from_def(registry.get_item_def(["iron_sword", "vulnerary"][i % 2])))
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var holder: Control = Control.new()
	holder.size = Vector2(1280.0, 640.0)
	tree.root.add_child(holder)
	var panel: InventoryPanel = InventoryPanel.new()
	panel.configure(unit, registry)
	holder.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.on_pushed()
	for i: int in range(InventoryPanel.OPENING_FRAMES + 2):
		await tree.process_frame
	t.run_case("full_bag_opens_at_its_top", func() -> void:
		t.assert_gt(panel._body_holder.size.y, panel._body_scroll.size.y, "This bag is longer than the window")
		t.assert_eq(panel._body_scroll.scroll_vertical, 0, "The list opens at its top")
	)
	holder.queue_free()
	await tree.process_frame
