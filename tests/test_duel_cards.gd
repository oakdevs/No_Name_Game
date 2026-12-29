extends RefCounted
## The unit cards of the duel: low, never moving, with room for every name, in every UI skin.

## Read by test_runner.gd: layout needs the screen inside the tree.
const NEEDS_TREE: bool = true
const VIEW_SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1720, 720), Vector2i(1280, 800)]
## The camera frames the fighters above the cards. How much of the picture's height the cards, with
## what stands below them, may take from it: alone, with XP, and with a level-up.
const ROOM: Dictionary = { "": 157.0, "xp": 194.0, "level": 244.0 }

var _registry: DataRegistry = DataRegistry.new()
var _state: BattleState = null
var _hero: UnitInstance = null
var _foe: UnitInstance = null


func run_tests(t: TestContext) -> void:
	_registry.load_all()
	_state = BattleState.new()
	_state.setup(_registry, "demo_skirmish")
	_hero = _state.get_faction_units("player", true)[0]
	_foe = _state.get_faction_units("enemy", true)[0]
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root_size: Vector2i = tree.root.size
	for view_size: Vector2i in VIEW_SIZES:
		tree.root.size = view_size
		for skin_id: String in _registry.get_ui_skin_ids():
			TacticalUiTheme.apply_skin(_registry.get_ui_skin(skin_id))
			await _check_places(t, tree, "%s_%dx%d" % [skin_id, view_size.x, view_size.y])
			if view_size == VIEW_SIZES[0]:
				await _check_names(t, tree, skin_id)
	TacticalUiTheme.apply_skin({})
	tree.root.size = root_size
	t.run_case("card_keeps_the_forecast_through_the_fight", func() -> void: _test_values(t, tree))
	t.run_case("health_has_three_colours", func() -> void:
		t.assert_eq(TacticalUiTheme.health_color(0.61), TacticalUiTheme.HEALTH_HIGH, "Above 60 %")
		t.assert_eq(TacticalUiTheme.health_color(0.60), TacticalUiTheme.HEALTH_MID, "60 %")
		t.assert_eq(TacticalUiTheme.health_color(0.30), TacticalUiTheme.HEALTH_LOW, "30 %")
	)


## The layout of the 3D duel, which nothing can draw here, with a fight that ends as named.
func _check_places(t: TestContext, tree: SceneTree, title: String) -> void:
	var tops: Dictionary = {}
	var moved: float = 0.0
	var overlaps: PackedStringArray = PackedStringArray()
	for ending: String in ROOM:
		var screen: CombatAnimationScreen = _open(tree, ending)
		screen._theatre_on = true
		screen._show_theatre_layout(true)
		for frame: int in range(4):
			await tree.process_frame
		var top: float = screen._left_card.global_position.y
		tops[ending] = screen.size.y - top
		var lowest: float = maxf(
			screen._left_card.get_global_rect().end.y,
			screen._xp_panel.get_global_rect().end.y if screen._xp_panel.visible else 0.0
		)
		if lowest > screen.size.y - TacticalUiTheme.screen_margin() + 1.0:
			overlaps.append("%s: something ends at %.0f of %.0f" % [ending, lowest, screen.size.y])
		if screen._hint_panel.get_global_rect().intersects(screen._right_card.get_global_rect()):
			overlaps.append("%s: the key hint lies on a card" % ending)
		screen._skip_requested = true
		var xp: Array[Dictionary] = _of_type(_events(ending), "xp_gained")
		var levels: Array[Dictionary] = _of_type(_events(ending), "unit_leveled_up")
		screen._play_post_duel_progression(xp, levels, _state, null)
		for frame: int in range(3):
			await tree.process_frame
		moved = maxf(moved, absf(screen._left_card.global_position.y - top))
		t.assert_eq(screen._theatre.cards, screen._left_card, "The camera minds this card")
		screen.free()
	t.run_case("cards_stay_low_%s" % title, func() -> void:
		for ending: String in ROOM:
			t.assert_true(
				float(tops[ending]) <= float(ROOM[ending]),
				"Ending '%s' takes %.0f of the picture, at most %.0f" % [ending, tops[ending], ROOM[ending]]
			)
		t.assert_true(moved < 0.5, "XP and level-up do not push the cards: %.1f" % moved)
		t.assert_eq(overlaps.size(), 0, "; ".join(overlaps))
	)


func _check_names(t: TestContext, tree: SceneTree, title: String) -> void:
	var names: Dictionary = {}
	for map_id: String in _registry.list_ids("maps"):
		_collect_names(_registry._raw_maps[map_id], names)
	for id: String in _registry.list_ids("characters"):
		names[_registry.get_character_def(id).name] = true
	var card: DuelUnitCard = DuelUnitCard.new()
	card.theme = TacticalUiTheme.build_theme()
	card.custom_minimum_size.x = CombatAnimationScreen.CARD_WIDTH
	tree.root.add_child(card)
	var cut: PackedStringArray = PackedStringArray()
	card.show_unit("Rowan", "enemy", null)
	card.show_health(100.0, 100)
	card.show_odds(99, 100, 100)
	for unit_name: String in names:
		card.name_label.text = unit_name
		await tree.process_frame
		if TacticalUiTheme.text_width(unit_name, TacticalUiTheme.TEXT_SUBHEADING) > card.name_label.size.x + 1.0:
			cut.append(unit_name)
	var weapons: int = 0
	for id: String in _registry.list_ids("items"):
		var item: ItemDef = _registry.get_item_def(id)
		if not item.is_weapon():
			continue
		weapons += 1
		for effective: bool in [false, true]:
			card.show_weapon(item, id)
			card.show_badges(-1, effective)
			await tree.process_frame
			if TacticalUiTheme.text_width(item.name) > card.weapon_label.size.x + 1.0:
				cut.append("%s%s" % [item.name, " with two badges" if effective else ""])
	var width: float = card.size.x
	card.free()
	t.run_case("card_has_room_for_all_names_%s" % title, func() -> void:
		t.assert_true(names.size() > 100 and weapons > 40, "All names are looked at: %d, %d" % [names.size(), weapons])
		t.assert_eq(cut.size(), 0, "Cut off: %s" % ", ".join(cut))
		t.assert_true(width <= CombatAnimationScreen.CARD_WIDTH + 4.0, "The numbers fit as well: %.0f wide" % width)
	)


func _test_values(t: TestContext, tree: SceneTree) -> void:
	var screen: CombatAnimationScreen = _open(tree, "")
	var card: DuelUnitCard = screen._left_card
	var shown: Callable = func() -> Array: return [card.damage_label.text, card.hit_label.text, card.critical_label.text]
	t.assert_eq(shown.call(), ["7", "88%", "12%"], "The card starts with the forecast")
	var word: Label = card.badges.get_child(0).get_child(1) as Label
	t.assert_eq(word.text, "Advantage", "In the words of the forecast")
	screen._skip_requested = true
	# A critical hit takes away three times as much; the card goes on naming a normal blow.
	var strike: Dictionary = {
		"type": "combat_strike", "attacker_id": _hero.unit_id, "defender_id": _foe.unit_id,
		"weapon_id": _hero.get_equipped_weapon().item_id, "hit": true, "crit": true, "damage": 21,
		"target_hp_before": 26, "target_hp_after": 5, "hit_chance": 88, "crit_chance": 12,
	}
	screen._play_combat_strike(strike, _state, null)
	t.assert_eq(shown.call(), ["7", "88%", "12%"], "A critical hit leaves them alone")
	strike["damage"] = 26
	screen._play_combat_strike(strike, _state, null)
	t.assert_eq(shown.call(), ["7", "88%", "12%"], "And so does one whose damage is not three normal blows")
	strike["hit"] = false
	strike["crit"] = false
	strike["damage"] = 0
	screen._play_combat_strike(strike, _state, null)
	t.assert_eq(shown.call(), ["7", "88%", "12%"], "And so does a miss")
	strike["base_damage"] = 9
	screen._play_combat_strike(strike, _state, null)
	t.assert_eq(card.damage_label.text, "9", "Another weapon has other numbers")
	t.assert_true(screen._right_card.no_counter_label.visible, "Who cannot strike back has none")
	t.assert_false(screen._right_card.odds.visible, "Not even dashes")
	screen.free()


func _open(tree: SceneTree, ending: String) -> CombatAnimationScreen:
	var screen: CombatAnimationScreen = CombatAnimationScreen.new()
	tree.root.add_child(screen)
	screen._prepare_duel_stage(_events(ending), _state)
	return screen


func _events(ending: String) -> Array[Dictionary]:
	var events: Array[Dictionary] = [{
		"type": "combat_started", "attacker_id": _hero.unit_id, "defender_id": _foe.unit_id, "distance": 1,
		"attacker_damage": 7, "attacker_hit": 88, "attacker_crit": 12, "attacker_triangle": 1,
		"defender_damage": 6, "defender_hit": 61, "defender_crit": 3, "defender_can_counter": false,
	}]
	if ending != "":
		events.append({ "type": "xp_gained", "unit_id": _hero.unit_id, "gained": 42, "xp_before": 71, "xp_after": 13 })
	if ending == "level":
		events.append({
			"type": "unit_leveled_up", "unit_id": _hero.unit_id, "old_level": 4, "new_level": 5,
			"stat_gains": { "hp": 1, "str": 1, "dex": 1, "spd": 1, "def": 1, "res": 1 },
		})
	return events


static func _of_type(events: Array[Dictionary], type: String) -> Array[Dictionary]:
	return events.filter(func(event: Dictionary) -> bool: return event["type"] == type)


static func _collect_names(value: Variant, names: Dictionary) -> void:
	if value is Array:
		for part: Variant in value:
			_collect_names(part, names)
	elif value is Dictionary:
		for key: Variant in value:
			if String(key) == "display_name" and value[key] is String:
				names[value[key]] = true
			else:
				_collect_names(value[key], names)
