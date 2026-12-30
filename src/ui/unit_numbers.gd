class_name UnitNumbers
extends RefCounted
## What a unit brings to a fight with the weapon in its hand, for the panels that show it.
## Before terrain, skills and the opponent, which only the combat forecast knows.


## Keys: atk, hit, avo, crit, as; and weapon, the usable ItemDef or null.
static func in_battle(unit: UnitInstance, registry: DataRegistry) -> Dictionary:
	var stats: Dictionary = unit.get_effective_stats(registry)
	var weapon: ItemDef = _usable_weapon(unit, registry)
	var luck: int = int(stats.get("lck", 0))
	var skill: int = int(stats.get("dex", 0))
	var is_magical: bool = weapon != null and weapon.damage_type == "magical"
	var power: int = int(stats.get("mag" if is_magical else "str", 0))
	var speed: int = maxi(0, int(stats.get("spd", 0)) - unit.get_weight_speed_penalty(registry))
	return {
		"weapon": weapon,
		"atk": maxi(0, power + (weapon.might if weapon != null else 0)),
		"hit": maxi(0, (weapon.hit if weapon != null else 0) + skill * 2 + int(floorf(luck / 2.0))),
		"avo": maxi(0, speed * 2 + luck),
		"crit": maxi(0, (weapon.crit if weapon != null else 0) + int(floorf(skill / 2.0))),
		"as": speed,
	}


## The same after swapping in a weapon from the bag; the unit itself stays as it is.
static func with_bag_weapon(unit: UnitInstance, bag_index: int, registry: DataRegistry) -> Dictionary:
	var trial: UnitInstance = UnitInstance.deserialize(unit.serialize())
	if not bool(trial.swap_weapon_from_bag(bag_index, registry).get("ok", false)):
		return in_battle(unit, registry)
	return in_battle(trial, registry)


static func _usable_weapon(unit: UnitInstance, registry: DataRegistry) -> ItemDef:
	var item: ItemInstance = unit.get_equipped_weapon()
	if item == null or item.is_broken():
		return null
	var weapon: ItemDef = registry.get_item_def(item.item_id)
	# A staff is held like a weapon, but nobody can attack with it.
	if weapon == null or not weapon.is_weapon() or weapon.is_staff():
		return null
	if not unit.can_equip_item(weapon, "weapon", registry):
		return null
	return weapon
