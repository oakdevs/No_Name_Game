class_name ItemInstance
extends RefCounted
## Runtime item instance tracking durability/uses and unique identity.
## Pure RefCounted simulation model for headless execution.

static var _next_instance_seq: int = 1

var instance_id: String = ""
var item_id: String = ""
var uses: int = -1


static func from_def(def: ItemDef, inst_id: String = "") -> ItemInstance:
	var inst: ItemInstance = ItemInstance.new()
	if def == null:
		inst.instance_id = inst_id
		return inst

	inst.item_id = def.id
	inst.uses = def.max_uses
	if inst_id != "":
		inst.instance_id = inst_id
	else:
		inst.instance_id = "%s_%d" % [def.id, _next_instance_seq]
		_next_instance_seq += 1
	return inst


func is_infinite() -> bool:
	return uses < 0


func is_broken() -> bool:
	return uses == 0


func consume_use(amount: int = 1) -> bool:
	if is_infinite() or amount <= 0 or is_broken():
		return false
	uses = maxi(0, uses - amount)
	return uses == 0


func duplicate_instance() -> ItemInstance:
	var copy: ItemInstance = ItemInstance.new()
	copy.instance_id = instance_id
	copy.item_id = item_id
	copy.uses = uses
	return copy


func serialize() -> Dictionary:
	return {
		"instance_id": instance_id,
		"item_id": item_id,
		"uses": uses,
	}


static func deserialize(data: Dictionary) -> ItemInstance:
	var inst: ItemInstance = ItemInstance.new()
	inst.instance_id = String(data.get("instance_id", ""))
	inst.item_id = String(data.get("item_id", ""))
	inst.uses = int(data.get("uses", -1))
	return inst
