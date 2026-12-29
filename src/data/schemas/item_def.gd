class_name ItemDef
extends RefCounted
## Unified typed item definition for weapons, accessories, and consumables (items.json).

var id: String = ""
var name: String = ""
var item_type: String = ""
var category: String = ""
var weapon_category: String = ""
var damage_type: String = "physical"
var is_magical: bool = false
var might: int = 0
var hit: int = 100
var crit: int = 0
var weight: int = 0
var min_range: int = 1
var max_range: int = 1
var max_uses: int = -1
var price: int = 0
var effective_against: Array[String] = []
var stat_bonuses: Dictionary = {}
var granted_skills: Array[String] = []
var effect: Dictionary = {}
var terrain_tags: Array[String] = []
var terrain_damage_bonus: int = 0
var can_target_terrain: bool = true
var inflicts_status: Dictionary = {}


func is_weapon() -> bool:
	return item_type == "weapon"


func is_staff() -> bool:
	return category == "staff" or weapon_category == "staff"


func is_accessory() -> bool:
	return item_type == "accessory"


func is_consumable() -> bool:
	return item_type == "consumable"


func is_infinite_uses() -> bool:
	return max_uses < 0


func get_shop_price() -> int:
	if price > 0:
		return price
	var computed: int = (
		might * 40
		+ max_uses * 8
		+ (200 if is_staff() else 0)
		+ (180 if is_accessory() else 0)
	)
	return maxi(150, computed)


func get_stat_bonus(stat_name: String) -> int:
	return int(stat_bonuses.get(stat_name, 0))


func get_heal_amount(user_mag: int) -> int:
	var base_heal: int = int(effect.get("base_heal", might))
	var mag_scale: float = float(effect.get("mag_scale", 0.5))
	return maxi(1, base_heal + int(round(float(user_mag) * mag_scale)))


static func from_dict(d: Dictionary) -> ItemDef:
	var item: ItemDef = ItemDef.new()
	item.id = String(d.get("id", ""))
	item.name = String(d.get("name", item.id))
	var raw_category: String = String(d.get("category", ""))
	item.item_type = String(d.get("item_type", raw_category))
	item.category = raw_category if raw_category != "" else item.item_type
	item.weapon_category = String(d.get("weapon_category", ""))
	item.damage_type = String(d.get("damage_type", "physical"))
	item.is_magical = bool(d.get("is_magical", item.damage_type == "magical"))
	item.might = int(d.get("might", 0))
	item.hit = int(d.get("hit", 100))
	item.crit = int(d.get("crit", 0))
	item.weight = int(d.get("weight", 0))
	item.min_range = int(d.get("min_range", 1))
	item.max_range = int(d.get("max_range", 1))
	item.max_uses = int(d.get("max_uses", -1))
	item.price = int(d.get("price", 0))

	var raw_eff: Variant = d.get("effective_against", [])
	if raw_eff is Array:
		for tag: Variant in raw_eff:
			item.effective_against.append(String(tag))

	var raw_bonuses: Variant = d.get("stat_bonuses", {})
	if raw_bonuses is Dictionary:
		for stat_key: Variant in raw_bonuses.keys():
			item.stat_bonuses[String(stat_key)] = int(raw_bonuses[stat_key])

	var raw_skills: Variant = d.get("granted_skills", [])
	if raw_skills is Array:
		for s: Variant in raw_skills:
			item.granted_skills.append(String(s))

	var raw_effect: Variant = d.get("effect", {})
	if raw_effect is Dictionary:
		item.effect = raw_effect.duplicate(true)

	var raw_terrain_tags: Variant = d.get("terrain_tags", [])
	if raw_terrain_tags is Array:
		for tag: Variant in raw_terrain_tags:
			item.terrain_tags.append(String(tag))
	item.terrain_damage_bonus = int(d.get("terrain_damage_bonus", 0))
	item.can_target_terrain = bool(d.get("can_target_terrain", true))

	var raw_status: Variant = d.get("inflicts_status", {})
	if raw_status is Dictionary:
		var status_dict: Dictionary = raw_status as Dictionary
		var status_id: String = String(status_dict.get("id", ""))
		if status_id != "":
			item.inflicts_status = {
				"id": status_id,
				"turns": int(status_dict.get("turns", 0)),
				"potency": int(status_dict.get("potency", 0)),
			}

	return item
