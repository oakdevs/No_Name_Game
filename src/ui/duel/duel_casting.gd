class_name DuelCasting
extends RefCounted
## Turns battle data into what DuelTheatre needs: which model plays a unit, which moves suit its weapon,
## and the light of the board the duel happens on. Reads only.

## Classes that borrow another class's miniature, as on the board (UnitView.MINI_CLASS_FALLBACKS).
const CLASS_FALLBACKS: Dictionary = {
	"berserker": "brigand",
	"ironbreaker": "knight",
	"orc_chieftain": "brigand",
	"goblin_shaman": "dark_mage",
	"frost_warden": "knight",
	"cavalier": "cavalier_1",
}
## Riders have no moves in 3D yet, unless a `duel_style` says how they fight on their own feet.
const NOT_ON_FOOT: Array[String] = ["cavalry", "flier"]
const PLAIN_MOOD: Dictionary = {
	"sun_color": Color(1.0, 0.94, 0.82), "sun_energy": 0.95, "fill_color": Color(0.58, 0.76, 0.98), "fill_energy": 0.24,
	"rim_color": Color(1.0, 0.86, 0.66), "sky_top": Color(0.18, 0.42, 0.76), "sky_horizon": Color(0.56, 0.68, 0.80),
	"ground_bottom": Color(0.08, 0.09, 0.10), "ambient_color": Color(0.78, 0.86, 1.0), "ambient_energy": 0.26,
	"exposure": 0.70, "adjust_contrast": 1.04, "adjust_saturation": 1.08,
}


## A fighter for DuelTheatre.prepare(), or an empty dictionary if this unit cannot be played in 3D yet.
static func fighter(unit: UnitInstance, registry: DataRegistry, category: String, terrain_id: String) -> Dictionary:
	var model: String = model_key(unit, registry)
	var wish: String = _wished_style(unit, registry)
	var style: String = DuelStyles.named(category, wish)
	var now: ClassDef = registry.get_class_def(unit.active_class_id) if registry != null else null
	var rides: bool = now != null and NOT_ON_FOOT.has(now.movement_type) and not DuelStyles.TABLE.has(wish) and not _stands_in(unit, registry, model)
	if style != "" and DuelMount.beast_of(model) != "":
		style = DuelStyles.RIDER
		if category == "sword" and DuelRig.has_model(model + DuelMount.WITH_SWORD):
			model += DuelMount.WITH_SWORD
			style = DuelStyles.RIDER_SWORD
		rides = false
	if model == "" or style == "" or rides:
		return {}
	return {"model": model, "faction": unit.faction, "style": style, "terrain": terrain_id}


## `duel_style` of the character while it has its first class, else of the class it has now.
static func _wished_style(unit: UnitInstance, registry: DataRegistry) -> String:
	if registry == null:
		return ""
	var character: CharacterDef = registry.get_character_def(unit.character_id)
	if character != null and character.duel_style != "" and unit.active_class_id in ["", character.starting_class_id]:
		return character.duel_style
	var now: ClassDef = registry.get_class_def(unit.active_class_id)
	return now.duel_style if now != null else ""


## The class was changed to one without a figure, so the unit's own one plays on, on its own feet.
static func _stands_in(unit: UnitInstance, registry: DataRegistry, model: String) -> bool:
	return _has_changed(unit, registry) and model == unit.get_model_key(registry.get_character_def(unit.character_id))


static func _has_changed(unit: UnitInstance, registry: DataRegistry) -> bool:
	var character: CharacterDef = registry.get_character_def(unit.character_id) if registry != null else null
	return character != null and character.starting_class_id != "" and unit.active_class_id != "" and unit.active_class_id != character.starting_class_id


## The board's rule: the unit's own model (UnitInstance.get_model_key) unless the class was changed, then the class, then a
## stand-in. If the new class has no figure at all, the unit keeps its own.
static func model_key(unit: UnitInstance, registry: DataRegistry) -> String:
	var active: String = unit.active_class_id.strip_edges().to_lower()
	var character: CharacterDef = registry.get_character_def(unit.character_id) if registry != null else null
	var changed: bool = _has_changed(unit, registry)
	var wanted: Array[String] = []
	if not changed:
		wanted.append(unit.get_model_key(character))
	wanted.append(active)
	wanted.append(String(CLASS_FALLBACKS.get(active, "")))
	if changed:
		wanted.append(unit.get_model_key(character))
	for key: String in wanted:
		if key != "" and DuelRig.has_model(key):
			return key
	return ""


## Lets the figures of these units be read in the background, for a duel that may come.
static func expect(units: Array[UnitInstance], registry: DataRegistry) -> void:
	for unit: UnitInstance in units:
		if unit != null:
			DuelModels.expect(model_key(unit, registry))


## The light and sky the board is shown in right now, so the duel looks like the same place and time.
static func mood_of(board_viewport: Viewport) -> Dictionary:
	var mood: Dictionary = PLAIN_MOOD.duplicate()
	if board_viewport != null:
		for board: Node in board_viewport.find_children("*", "BoardView", true, false):
			if (board as BoardView).get_biome() != "":
				mood["biome"] = (board as BoardView).get_biome()
	var world: World3D = board_viewport.find_world_3d() if board_viewport != null else null
	var env: Environment = world.environment if world != null else null
	if env == null:
		return mood
	mood["ambient_color"] = env.ambient_light_color
	mood["ambient_energy"] = env.ambient_light_energy
	mood["exposure"] = env.tonemap_exposure
	if env.adjustment_enabled:
		mood["adjust_contrast"] = env.adjustment_contrast
		mood["adjust_saturation"] = env.adjustment_saturation
	var sky: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial if env.sky != null else null
	if sky != null:
		mood["sky_top"] = sky.sky_top_color
		mood["sky_horizon"] = sky.sky_horizon_color
		mood["ground_bottom"] = sky.ground_bottom_color
	var others: Array[DirectionalLight3D] = []
	for node: Node in board_viewport.find_children("*", "DirectionalLight3D", true, false):
		var light: DirectionalLight3D = node as DirectionalLight3D
		if light.shadow_enabled:
			mood["sun_color"] = light.light_color
			mood["sun_energy"] = light.light_energy
		else:
			others.append(light)
	if others.size() > 0:
		mood["fill_color"] = others[0].light_color
		mood["fill_energy"] = others[0].light_energy
	if others.size() > 1:
		mood["rim_color"] = others[1].light_color
	return mood
