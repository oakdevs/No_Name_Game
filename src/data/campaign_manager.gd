class_name CampaignManager
extends RefCounted
## Pure RefCounted persistence for campaign carry-over: roster snapshots, gold,
## shared convoy, shop buy/sell, and Casual vs Permadeath defeat tracking.
## Operates on serialized unit snapshot dictionaries so it stays independent of
## runtime battle simulation classes.

const DEFAULT_CAMPAIGN_PATH: String = "user://campaign.json"
const SCHEMA_VERSION: int = 1
const DEFAULT_STARTING_GOLD: int = 1200
const VALID_DEFEAT_MODES: PackedStringArray = ["casual", "permadeath"]

var enabled: bool = false
var defeat_mode: String = "casual"
var gold: int = DEFAULT_STARTING_GOLD
var convoy: Array[Dictionary] = []
var roster: Dictionary = {}
var completed_maps: Array[String] = []
var bonds: Dictionary = {}


func reset(start_enabled: bool = false, mode: String = "casual") -> void:
	enabled = start_enabled
	defeat_mode = "casual"
	set_defeat_mode(mode)
	gold = DEFAULT_STARTING_GOLD
	convoy.clear()
	roster.clear()
	completed_maps.clear()
	bonds.clear()


func set_defeat_mode(mode: String) -> void:
	var normalized: String = mode.strip_edges().to_lower()
	if normalized == "permadeath":
		defeat_mode = "permadeath"
	else:
		defeat_mode = "casual"


func save_to_disk(path: String = DEFAULT_CAMPAIGN_PATH) -> bool:
	var trimmed: String = path.strip_edges()
	if trimmed == "":
		return false

	var parent_dir: String = trimmed.get_base_dir()
	if parent_dir != "" and parent_dir != "res://":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(parent_dir))

	var file: FileAccess = FileAccess.open(trimmed, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(serialize(), "  "))
	file.close()
	return true


func load_from_disk(path: String = DEFAULT_CAMPAIGN_PATH) -> bool:
	var trimmed: String = path.strip_edges()
	if trimmed == "":
		reset()
		return false
	if not FileAccess.file_exists(trimmed):
		reset()
		return false

	var file: FileAccess = FileAccess.open(trimmed, FileAccess.READ)
	if file == null:
		reset()
		return false
	var text: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		reset()
		return false

	var root: Dictionary = json.data as Dictionary
	if not _is_valid_envelope(root):
		reset()
		return false

	reset()
	_apply_root(root)
	return true


func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"enabled": enabled,
		"defeat_mode": defeat_mode,
		"gold": maxi(0, gold),
		"convoy": convoy.duplicate(true),
		"roster": roster.duplicate(true),
		"completed_maps": completed_maps.duplicate(),
		"bonds": bonds.duplicate(true),
	}


func deserialize(data: Dictionary) -> void:
	reset()
	if not _is_valid_envelope(data):
		return
	_apply_root(data)


func add_to_convoy(item_id: String, uses: int = -1, registry: DataRegistry = null) -> bool:
	var safe_id: String = item_id.strip_edges()
	if safe_id == "":
		return false

	var resolved_uses: int = uses
	if registry != null:
		var item_def: ItemDef = registry.get_item_def(safe_id)
		if item_def == null:
			return false
		if resolved_uses < 0:
			resolved_uses = item_def.max_uses
	elif resolved_uses < -1:
		resolved_uses = -1

	convoy.append({
		"item_id": safe_id,
		"uses": resolved_uses,
	})
	return true


func remove_from_convoy(convoy_index: int) -> Dictionary:
	if convoy_index < 0 or convoy_index >= convoy.size():
		return {}
	var removed: Dictionary = convoy[convoy_index]
	convoy.remove_at(convoy_index)
	return removed.duplicate(true)


func buy_item(item_id: String, registry: DataRegistry) -> Dictionary:
	var safe_id: String = item_id.strip_edges()
	var item_def: ItemDef = null
	if registry != null and safe_id != "":
		item_def = registry.get_item_def(safe_id)
	if item_def == null:
		return {
			"ok": false,
			"error": "unknown_item",
			"price": 0,
		}

	var price: int = maxi(0, item_def.get_shop_price())
	if gold < price:
		return {
			"ok": false,
			"error": "insufficient_gold",
			"price": price,
		}

	gold -= price
	convoy.append({
		"item_id": item_def.id if item_def.id != "" else safe_id,
		"uses": item_def.max_uses,
	})
	return {
		"ok": true,
		"error": "",
		"price": price,
	}


func sell_convoy_item(convoy_index: int, registry: DataRegistry) -> Dictionary:
	if convoy_index < 0 or convoy_index >= convoy.size():
		return {
			"ok": false,
			"error": "invalid_index",
			"price": 0,
		}

	var entry: Dictionary = convoy[convoy_index]
	var item_id: String = _as_string(entry.get("item_id", ""), "").strip_edges()
	var item_def: ItemDef = null
	if registry != null and item_id != "":
		item_def = registry.get_item_def(item_id)
	if item_def == null:
		return {
			"ok": false,
			"error": "unknown_item",
			"price": 0,
		}

	var refund: int = maxi(0, int(floor(float(maxi(0, item_def.get_shop_price())) * 0.5)))
	gold += refund
	convoy.remove_at(convoy_index)
	return {
		"ok": true,
		"error": "",
		"price": refund,
	}


func get_roster_entry(character_id: String) -> Dictionary:
	var key: String = character_id.strip_edges()
	if key == "" or not roster.has(key):
		return {}
	var raw_entry: Variant = roster[key]
	if not (raw_entry is Dictionary):
		return {}
	return (raw_entry as Dictionary).duplicate(true)


func is_character_fallen(character_id: String) -> bool:
	if defeat_mode != "permadeath":
		return false
	var key: String = character_id.strip_edges()
	if key == "" or not roster.has(key):
		return false
	var raw_entry: Variant = roster[key]
	if not (raw_entry is Dictionary):
		return false
	return bool((raw_entry as Dictionary).get("fallen", false))


func ensure_roster_entry(character_id: String, registry: DataRegistry) -> Dictionary:
	var key: String = character_id.strip_edges()
	if key == "" or registry == null:
		return {}
	if roster.has(key) and roster[key] is Dictionary:
		return (roster[key] as Dictionary).duplicate(true)

	var char_def: CharacterDef = registry.get_character_def(key)
	if char_def == null:
		return {}

	var equipment: Dictionary = {}
	for slot_key: Variant in char_def.starting_equipment.keys():
		var slot_id: String = String(slot_key)
		var item_id: String = String(char_def.starting_equipment[slot_key])
		if item_id == "":
			continue
		var item_def: ItemDef = registry.get_item_def(item_id)
		if item_def != null:
			equipment[slot_id] = {
				"item_id": item_id,
				"uses": item_def.max_uses,
			}

	var bag: Array = []
	for bag_item_id: String in char_def.starting_bag:
		if bag_item_id == "":
			continue
		var bag_item_def: ItemDef = registry.get_item_def(bag_item_id)
		if bag_item_def != null:
			bag.append({
				"item_id": bag_item_id,
				"uses": bag_item_def.max_uses,
			})

	roster[key] = {
		"level": 1,
		"xp": 0,
		"active_class_id": char_def.starting_class_id,
		"job_xp": {},
		"mastered_classes": [],
		"level_bonus_stats": {},
		"equipment": equipment,
		"bag": bag,
		"fallen": false,
	}
	return (roster[key] as Dictionary).duplicate(true)


func withdraw_from_convoy(character_id: String, convoy_index: int, registry: DataRegistry) -> Dictionary:
	if convoy_index < 0 or convoy_index >= convoy.size():
		return {
			"ok": false,
			"error": "invalid_index",
			"item_id": "",
		}

	var key: String = character_id.strip_edges()
	if not roster.has(key) or not (roster[key] is Dictionary):
		if registry != null:
			ensure_roster_entry(key, registry)
	if key == "" or not roster.has(key) or not (roster[key] is Dictionary):
		return {
			"ok": false,
			"error": "unknown_character",
			"item_id": "",
		}

	if is_character_fallen(key):
		return {
			"ok": false,
			"error": "character_fallen",
			"item_id": "",
		}

	var bag_capacity: int = 6
	if registry != null and registry.get_ruleset() != null:
		bag_capacity = registry.get_ruleset().bag_capacity

	var entry: Dictionary = roster[key] as Dictionary
	var raw_bag: Variant = entry.get("bag", [])
	var bag: Array = []
	if raw_bag is Array:
		bag = raw_bag as Array
	else:
		entry["bag"] = bag

	if bag.size() >= bag_capacity:
		return {
			"ok": false,
			"error": "bag_full",
			"item_id": "",
		}

	var item_id: String = ""
	var item_uses: int = -1
	var raw_convoy_entry: Variant = convoy[convoy_index]
	if raw_convoy_entry is Dictionary:
		var convoy_entry: Dictionary = raw_convoy_entry as Dictionary
		item_id = _as_string(convoy_entry.get("item_id", ""), "").strip_edges()
		item_uses = _safe_int(convoy_entry.get("uses", -1), -1)
		if item_uses < -1:
			item_uses = -1

	bag.append({
		"item_id": item_id,
		"uses": item_uses,
	})
	entry["bag"] = bag
	roster[key] = entry
	convoy.remove_at(convoy_index)
	return {
		"ok": true,
		"error": "",
		"item_id": item_id,
	}


func deposit_to_convoy(character_id: String, bag_index: int, registry: DataRegistry = null) -> Dictionary:
	var key: String = character_id.strip_edges()
	if not roster.has(key) or not (roster[key] is Dictionary):
		if registry != null:
			ensure_roster_entry(key, registry)
	if key == "" or not roster.has(key) or not (roster[key] is Dictionary):
		return {
			"ok": false,
			"error": "unknown_character",
			"item_id": "",
		}

	if is_character_fallen(key):
		return {
			"ok": false,
			"error": "character_fallen",
			"item_id": "",
		}

	var entry: Dictionary = roster[key] as Dictionary
	var raw_bag: Variant = entry.get("bag", [])
	if not (raw_bag is Array):
		return {
			"ok": false,
			"error": "invalid_bag_index",
			"item_id": "",
		}
	var bag: Array = raw_bag as Array
	if bag_index < 0 or bag_index >= bag.size():
		return {
			"ok": false,
			"error": "invalid_bag_index",
			"item_id": "",
		}

	var item_id: String = ""
	var item_uses: int = -1
	var raw_item: Variant = bag[bag_index]
	if raw_item is Dictionary:
		var item_dict: Dictionary = raw_item as Dictionary
		item_id = _as_string(item_dict.get("item_id", ""), "").strip_edges()
		item_uses = _safe_int(item_dict.get("uses", -1), -1)
		if item_uses < -1:
			item_uses = -1

	bag.remove_at(bag_index)
	entry["bag"] = bag
	roster[key] = entry
	convoy.append({
		"item_id": item_id,
		"uses": item_uses,
	})
	return {
		"ok": true,
		"error": "",
		"item_id": item_id,
	}


func equip_roster_bag_item(character_id: String, bag_index: int, registry: DataRegistry) -> Dictionary:
	var key: String = character_id.strip_edges()
	if not roster.has(key) or not (roster[key] is Dictionary):
		ensure_roster_entry(key, registry)
	if key == "" or not roster.has(key) or not (roster[key] is Dictionary):
		return {
			"ok": false,
			"error": "unknown_character",
			"slot_id": "",
		}

	if is_character_fallen(key):
		return {
			"ok": false,
			"error": "character_fallen",
			"slot_id": "",
		}

	var entry: Dictionary = roster[key] as Dictionary
	var raw_bag: Variant = entry.get("bag", [])
	if not (raw_bag is Array):
		return {
			"ok": false,
			"error": "invalid_bag_index",
			"slot_id": "",
		}
	var bag: Array = raw_bag as Array
	if bag_index < 0 or bag_index >= bag.size():
		return {
			"ok": false,
			"error": "invalid_bag_index",
			"slot_id": "",
		}

	var raw_item: Variant = bag[bag_index]
	var item_id: String = ""
	var item_uses: int = -1
	if raw_item is Dictionary:
		var item_dict: Dictionary = raw_item as Dictionary
		item_id = _as_string(item_dict.get("item_id", ""), "").strip_edges()
		item_uses = _safe_int(item_dict.get("uses", -1), -1)
	if item_uses < -1:
		item_uses = -1

	var item_def: ItemDef = null
	if registry != null and item_id != "":
		item_def = registry.get_item_def(item_id)
	if item_def == null:
		return {
			"ok": false,
			"error": "unknown_item",
			"slot_id": "",
		}

	var slot_id: String = ""
	if item_def.is_weapon():
		slot_id = "weapon"
	elif item_def.is_accessory():
		slot_id = "accessory"
	else:
		return {
			"ok": false,
			"error": "not_equippable",
			"slot_id": "",
		}

	if slot_id == "weapon" and registry != null:
		var active_class_id: String = _as_string(entry.get("active_class_id", ""), "").strip_edges()
		var class_def: ClassDef = null
		if active_class_id != "":
			class_def = registry.get_class_def(active_class_id)
		if class_def != null and not class_def.can_use_weapon(item_def.weapon_category):
			return {
				"ok": false,
				"error": "incompatible_weapon",
				"slot_id": "",
			}

	var item_entry: Dictionary = {}
	if raw_item is Dictionary:
		item_entry = (raw_item as Dictionary).duplicate(true)
	else:
		item_entry = {
			"item_id": item_id,
			"uses": item_uses,
		}

	var raw_equipment: Variant = entry.get("equipment", {})
	var equipment: Dictionary = {}
	if raw_equipment is Dictionary:
		equipment = raw_equipment as Dictionary
	else:
		entry["equipment"] = equipment

	var raw_previous: Variant = equipment.get(slot_id, null)
	bag.remove_at(bag_index)
	if raw_previous is Dictionary and not (raw_previous as Dictionary).is_empty():
		var previous_dict: Dictionary = raw_previous as Dictionary
		var previous_id: String = _as_string(previous_dict.get("item_id", ""), "").strip_edges()
		if previous_id != "":
			bag.append(previous_dict.duplicate(true))

	equipment[slot_id] = item_entry
	entry["equipment"] = equipment
	entry["bag"] = bag
	roster[key] = entry
	return {
		"ok": true,
		"error": "",
		"slot_id": slot_id,
	}


func record_unit_snapshot(unit_snap: Dictionary) -> void:
	var character_id: String = _as_string(unit_snap.get("character_id", ""), "").strip_edges()
	if character_id == "":
		return

	var alive: bool = _parse_bool(unit_snap.get("alive", true), true)
	var fallen: bool = false
	if defeat_mode == "permadeath":
		fallen = not alive

	var level: int = maxi(1, _safe_int(unit_snap.get("level", 1), 1))
	var xp: int = maxi(0, _safe_int(unit_snap.get("xp", 0), 0))

	roster[character_id] = {
		"level": level,
		"xp": xp,
		"active_class_id": _as_string(unit_snap.get("active_class_id", ""), ""),
		"job_xp": _normalize_int_dict(unit_snap.get("job_xp", {})),
		"mastered_classes": _normalize_string_array(unit_snap.get("mastered_classes", [])),
		"level_bonus_stats": _normalize_int_dict(unit_snap.get("level_bonus_stats", {})),
		"equipment": _copy_dictionary(unit_snap.get("equipment", {})),
		"bag": _copy_array(unit_snap.get("bag", [])),
		"fallen": fallen,
	}


func record_map_clear(map_id: String, victory: bool, reward_gold: int = 400) -> void:
	var safe_id: String = map_id.strip_edges()
	if safe_id == "":
		return
	var reward: int = maxi(0, reward_gold)
	if victory:
		gold += reward
		if not completed_maps.has(safe_id):
			completed_maps.append(safe_id)
	else:
		gold += int(floor(float(reward) * 0.25))


static func make_bond_key(char_a: String, char_b: String) -> String:
	var a: String = char_a.strip_edges()
	var b: String = char_b.strip_edges()
	if a == "" or b == "" or a == b:
		return ""
	if a < b:
		return "%s|%s" % [a, b]
	return "%s|%s" % [b, a]


static func rank_for_points(points: int) -> String:
	if points >= 80:
		return "A"
	if points >= 50:
		return "B"
	if points >= 20:
		return "C"
	return ""


static func get_bonuses_for_rank(rank: String) -> Dictionary:
	match rank:
		"A":
			return { "hit": 15, "avoid": 15, "crit": 10 }
		"B":
			return { "hit": 10, "avoid": 10, "crit": 5 }
		"C":
			return { "hit": 5, "avoid": 5, "crit": 0 }
		_:
			return { "hit": 0, "avoid": 0, "crit": 0 }


func get_bond_points(char_a: String, char_b: String) -> int:
	var key: String = make_bond_key(char_a, char_b)
	if key == "" or not bonds.has(key):
		return 0
	return clampi(_safe_int(bonds[key], 0), 0, 100)


func get_bond_rank(char_a: String, char_b: String) -> String:
	return rank_for_points(get_bond_points(char_a, char_b))


func add_bond_points(char_a: String, char_b: String, delta: int) -> Dictionary:
	var key: String = make_bond_key(char_a, char_b)
	if key == "":
		return {
			"key": "",
			"old_points": 0,
			"new_points": 0,
			"old_rank": "",
			"new_rank": "",
			"ranked_up": false,
		}

	var old_points: int = get_bond_points(char_a, char_b)
	var new_points: int = clampi(old_points + delta, 0, 100)
	var old_rank: String = rank_for_points(old_points)
	var new_rank: String = rank_for_points(new_points)
	if new_points > 0:
		bonds[key] = new_points
	else:
		bonds.erase(key)
	return {
		"key": key,
		"old_points": old_points,
		"new_points": new_points,
		"old_rank": old_rank,
		"new_rank": new_rank,
		"ranked_up": _bond_rank_index(new_rank) > _bond_rank_index(old_rank),
	}


func get_character_bonds(char_id: String) -> Array[Dictionary]:
	var target: String = char_id.strip_edges()
	var result: Array[Dictionary] = []
	if target == "":
		return result

	for raw_key: Variant in bonds.keys():
		var key_text: String = _as_string(raw_key, "").strip_edges()
		var parts: PackedStringArray = key_text.split("|")
		if parts.size() != 2:
			continue
		var first: String = parts[0]
		var second: String = parts[1]
		var partner: String = ""
		if first == target:
			partner = second
		elif second == target:
			partner = first
		else:
			continue
		if partner == "":
			continue
		var points: int = clampi(_safe_int(bonds[raw_key], 0), 0, 100)
		if points <= 0:
			continue
		result.append({
			"partner_id": partner,
			"points": points,
			"rank": rank_for_points(points),
		})

	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_points: int = int(a.get("points", 0))
		var b_points: int = int(b.get("points", 0))
		if a_points != b_points:
			return a_points > b_points
		return String(a.get("partner_id", "")) < String(b.get("partner_id", ""))
	)
	return result


static func _bond_rank_index(rank: String) -> int:
	match rank:
		"C":
			return 1
		"B":
			return 2
		"A":
			return 3
		_:
			return 0


static func _is_valid_envelope(root: Dictionary) -> bool:
	var raw_version: Variant = root.get("schema_version", null)
	if raw_version is int:
		return int(raw_version) == SCHEMA_VERSION
	if raw_version is float:
		return is_equal_approx(float(raw_version), float(SCHEMA_VERSION))
	return false


func _apply_root(root: Dictionary) -> void:
	enabled = _parse_bool(root.get("enabled", false), false)

	var raw_mode: Variant = root.get("defeat_mode", "casual")
	var mode_text: String = "casual"
	if raw_mode is String:
		mode_text = raw_mode as String
	set_defeat_mode(mode_text)

	gold = _safe_nonneg_int(root.get("gold", DEFAULT_STARTING_GOLD), DEFAULT_STARTING_GOLD)

	convoy.clear()
	var raw_convoy: Variant = root.get("convoy", [])
	if raw_convoy is Array:
		for raw_entry: Variant in (raw_convoy as Array):
			if not (raw_entry is Dictionary):
				continue
			var entry: Dictionary = raw_entry as Dictionary
			var item_id: String = _as_string(entry.get("item_id", ""), "").strip_edges()
			if item_id == "":
				continue
			var uses: int = _safe_int(entry.get("uses", -1), -1)
			if uses < -1:
				uses = -1
			convoy.append({
				"item_id": item_id,
				"uses": uses,
			})

	roster.clear()
	var raw_roster: Variant = root.get("roster", {})
	if raw_roster is Dictionary:
		var roster_dict: Dictionary = raw_roster as Dictionary
		for raw_char_id: Variant in roster_dict.keys():
			var char_id: String = String(raw_char_id).strip_edges()
			if char_id == "":
				continue
			var raw_entry: Variant = roster_dict[raw_char_id]
			if not (raw_entry is Dictionary):
				continue
			roster[char_id] = _normalize_roster_entry(raw_entry as Dictionary)

	completed_maps.clear()
	var raw_completed: Variant = root.get("completed_maps", [])
	if raw_completed is Array:
		for raw_map_id: Variant in (raw_completed as Array):
			if not (raw_map_id is String):
				continue
			var map_id: String = (raw_map_id as String).strip_edges()
			if map_id != "" and not completed_maps.has(map_id):
				completed_maps.append(map_id)

	bonds.clear()
	var raw_bonds: Variant = root.get("bonds", {})
	if raw_bonds is Dictionary:
		var bonds_dict: Dictionary = raw_bonds as Dictionary
		for raw_bond_key: Variant in bonds_dict.keys():
			var key_text: String = _as_string(raw_bond_key, "").strip_edges()
			var parts: PackedStringArray = key_text.split("|")
			if parts.size() != 2:
				continue
			var canonical: String = make_bond_key(parts[0], parts[1])
			if canonical == "":
				continue
			var points: int = clampi(_safe_int(bonds_dict[raw_bond_key], 0), 0, 100)
			if points > 0:
				bonds[canonical] = points


static func _normalize_roster_entry(raw: Dictionary) -> Dictionary:
	var level: int = maxi(1, _safe_int(raw.get("level", 1), 1))
	var xp: int = maxi(0, _safe_int(raw.get("xp", 0), 0))
	return {
		"level": level,
		"xp": xp,
		"active_class_id": _as_string(raw.get("active_class_id", ""), ""),
		"job_xp": _normalize_int_dict(raw.get("job_xp", {})),
		"mastered_classes": _normalize_string_array(raw.get("mastered_classes", [])),
		"level_bonus_stats": _normalize_int_dict(raw.get("level_bonus_stats", {})),
		"equipment": _copy_dictionary(raw.get("equipment", {})),
		"bag": _copy_array(raw.get("bag", [])),
		"fallen": _parse_bool(raw.get("fallen", false), false),
	}


static func _normalize_int_dict(raw: Variant) -> Dictionary:
	var result: Dictionary = {}
	if raw is Dictionary:
		var source: Dictionary = raw as Dictionary
		for key: Variant in source.keys():
			var key_text: String = String(key).strip_edges()
			if key_text == "":
				continue
			result[key_text] = _safe_int(source[key], 0)
	return result


static func _normalize_string_array(raw: Variant) -> Array[String]:
	var result: Array[String] = []
	if raw is Array:
		for entry: Variant in (raw as Array):
			var value: String = _as_string(entry, "").strip_edges()
			if value != "" and not result.has(value):
				result.append(value)
	elif raw is PackedStringArray:
		for entry: String in (raw as PackedStringArray):
			var value: String = entry.strip_edges()
			if value != "" and not result.has(value):
				result.append(value)
	return result


static func _copy_dictionary(raw: Variant) -> Dictionary:
	if raw is Dictionary:
		return (raw as Dictionary).duplicate(true)
	return {}


static func _copy_array(raw: Variant) -> Array:
	if raw is Array:
		return (raw as Array).duplicate(true)
	return []


static func _safe_int(value: Variant, fallback: int) -> int:
	if value is int:
		return int(value)
	if value is float:
		return int(value)
	if value is String:
		var text: String = (value as String).strip_edges()
		if text.is_valid_int():
			return text.to_int()
	return fallback


static func _safe_nonneg_int(value: Variant, fallback: int) -> int:
	if value is int or value is float:
		return maxi(0, int(value))
	if value is String:
		var text: String = (value as String).strip_edges()
		if text.is_valid_int():
			return maxi(0, text.to_int())
	return maxi(0, fallback)


static func _as_string(value: Variant, fallback: String) -> String:
	if value is String:
		return String(value)
	if value is StringName:
		return String(value)
	return fallback


static func _parse_bool(raw: Variant, fallback: bool) -> bool:
	if raw is bool:
		return raw as bool
	if raw is int:
		return int(raw) != 0
	if raw is float:
		return not is_zero_approx(float(raw))
	if raw is String:
		var text: String = (raw as String).strip_edges().to_lower()
		if text == "true" or text == "1":
			return true
		if text == "false" or text == "0":
			return false
	return fallback
