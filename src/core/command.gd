class_name BattleCommand
extends RefCounted
## Serializable tactical command model routed through BattleState.execute().
## Pure RefCounted simulation type for headless execution and replay.

var type: String = ""
var actor_id: String = ""
var payload: Dictionary = {}


static func move(p_actor_id: String, path: Array[Vector2i]) -> BattleCommand:
	var cmd: BattleCommand = BattleCommand.new()
	cmd.type = "move"
	cmd.actor_id = p_actor_id
	var copied_path: Array[Vector2i] = []
	for step: Vector2i in path:
		copied_path.append(step)
	cmd.payload = {
		"path": copied_path,
	}
	return cmd


static func attack(p_actor_id: String, target_id: String) -> BattleCommand:
	var cmd: BattleCommand = BattleCommand.new()
	cmd.type = "attack"
	cmd.actor_id = p_actor_id
	cmd.payload = {
		"target_id": target_id,
	}
	return cmd


static func attack_terrain(p_actor_id: String, target_pos: Vector2i) -> BattleCommand:
	var cmd: BattleCommand = BattleCommand.new()
	cmd.type = "attack_terrain"
	cmd.actor_id = p_actor_id
	cmd.payload = {
		"target_pos": target_pos,
	}
	return cmd


static func equip_weapon(p_actor_id: String, bag_index: int) -> BattleCommand:
	var cmd: BattleCommand = BattleCommand.new()
	cmd.type = "equip_weapon"
	cmd.actor_id = p_actor_id
	cmd.payload = {
		"bag_index": bag_index,
	}
	return cmd


static func unequip_gear(p_actor_id: String, slot_id: String) -> BattleCommand:
	var cmd: BattleCommand = BattleCommand.new()
	cmd.type = "unequip_gear"
	cmd.actor_id = p_actor_id
	cmd.payload = {
		"slot_id": slot_id,
	}
	return cmd


static func equip_gear(p_actor_id: String, slot_id: String, bag_index: int) -> BattleCommand:
	var cmd: BattleCommand = BattleCommand.new()
	cmd.type = "equip_gear"
	cmd.actor_id = p_actor_id
	cmd.payload = {
		"slot_id": slot_id,
		"bag_index": bag_index,
	}
	return cmd


static func use_item(p_actor_id: String, bag_index: int, target_id: String = "") -> BattleCommand:
	var cmd: BattleCommand = BattleCommand.new()
	cmd.type = "use_item"
	cmd.actor_id = p_actor_id
	cmd.payload = {
		"bag_index": bag_index,
		"target_id": target_id,
	}
	return cmd


static func heal(p_actor_id: String, target_id: String, bag_index: int = -1) -> BattleCommand:
	var cmd: BattleCommand = BattleCommand.new()
	cmd.type = "heal"
	cmd.actor_id = p_actor_id
	cmd.payload = {
		"target_id": target_id,
		"bag_index": bag_index,
	}
	return cmd


static func swap_positions(p_actor_id: String, partner_id: String) -> BattleCommand:
	var cmd: BattleCommand = BattleCommand.new()
	cmd.type = "swap_positions"
	cmd.actor_id = p_actor_id
	cmd.payload = {
		"partner_id": partner_id,
	}
	return cmd


static func trade(p_actor_id: String, partner_id: String, give_index: int, take_index: int) -> BattleCommand:
	var cmd: BattleCommand = BattleCommand.new()
	cmd.type = "trade"
	cmd.actor_id = p_actor_id
	cmd.payload = {
		"partner_id": partner_id,
		"give_index": give_index,
		"take_index": take_index,
	}
	return cmd


static func assist(p_actor_id: String, assist_id: String, target_id: String) -> BattleCommand:
	var cmd: BattleCommand = BattleCommand.new()
	cmd.type = "assist"
	cmd.actor_id = p_actor_id
	cmd.payload = {
		"assist_id": assist_id,
		"target_id": target_id,
	}
	return cmd


static func wait(p_actor_id: String) -> BattleCommand:
	var cmd: BattleCommand = BattleCommand.new()
	cmd.type = "wait"
	cmd.actor_id = p_actor_id
	cmd.payload = {}
	return cmd


static func end_phase() -> BattleCommand:
	var cmd: BattleCommand = BattleCommand.new()
	cmd.type = "end_phase"
	cmd.actor_id = ""
	cmd.payload = {}
	return cmd


static func change_class(p_actor_id: String, new_class_id: String) -> BattleCommand:
	var cmd: BattleCommand = BattleCommand.new()
	cmd.type = "change_class"
	cmd.actor_id = p_actor_id
	cmd.payload = {
		"class_id": new_class_id,
	}
	return cmd


func serialize() -> Dictionary:
	var out_payload: Dictionary = {}
	for key: Variant in payload.keys():
		var k: String = String(key)
		var val: Variant = payload[key]
		if k == "path" and val is Array:
			var serialized_path: Array = []
			for step: Variant in (val as Array):
				if step is Vector2i:
					var v: Vector2i = step as Vector2i
					serialized_path.append([v.x, v.y])
				elif step is Array and (step as Array).size() >= 2:
					var pair: Array = step as Array
					serialized_path.append([int(pair[0]), int(pair[1])])
				elif step is Dictionary:
					var d: Dictionary = step as Dictionary
					serialized_path.append([int(d.get("x", 0)), int(d.get("y", 0))])
			out_payload[k] = serialized_path
		elif val is Vector2i:
			var vec: Vector2i = val as Vector2i
			out_payload[k] = [vec.x, vec.y]
		elif val is Dictionary:
			out_payload[k] = (val as Dictionary).duplicate(true)
		elif val is Array:
			out_payload[k] = (val as Array).duplicate(true)
		else:
			out_payload[k] = val

	return {
		"type": type,
		"actor_id": actor_id,
		"payload": out_payload,
	}


static func deserialize(data: Dictionary) -> BattleCommand:
	var cmd: BattleCommand = BattleCommand.new()
	cmd.type = String(data.get("type", ""))
	cmd.actor_id = String(data.get("actor_id", ""))

	var raw_payload: Variant = data.get("payload", {})
	var parsed_payload: Dictionary = {}
	if raw_payload is Dictionary:
		var src: Dictionary = raw_payload as Dictionary
		for key: Variant in src.keys():
			var k: String = String(key)
			var val: Variant = src[key]
			if k == "path" and val is Array:
				var vec_path: Array[Vector2i] = []
				for step: Variant in (val as Array):
					if step is Vector2i:
						vec_path.append(step as Vector2i)
					elif step is Array and (step as Array).size() >= 2:
						var pair: Array = step as Array
						vec_path.append(Vector2i(int(pair[0]), int(pair[1])))
					elif step is Dictionary:
						var d: Dictionary = step as Dictionary
						vec_path.append(Vector2i(int(d.get("x", 0)), int(d.get("y", 0))))
				parsed_payload[k] = vec_path
			elif k == "target_pos":
				if val is Vector2i:
					parsed_payload[k] = val as Vector2i
				elif val is Array and (val as Array).size() >= 2:
					var pair: Array = val as Array
					parsed_payload[k] = Vector2i(int(pair[0]), int(pair[1]))
				elif val is Dictionary:
					var d: Dictionary = val as Dictionary
					parsed_payload[k] = Vector2i(int(d.get("x", 0)), int(d.get("y", 0)))
			elif k == "bag_index" or k == "give_index" or k == "take_index":
				parsed_payload[k] = int(val)
			elif k == "target_id" or k == "slot_id" or k == "partner_id" or k == "class_id" or k == "assist_id":
				parsed_payload[k] = String(val)
			elif val is Dictionary:
				parsed_payload[k] = (val as Dictionary).duplicate(true)
			elif val is Array:
				parsed_payload[k] = (val as Array).duplicate(true)
			else:
				parsed_payload[k] = val

	cmd.payload = parsed_payload
	return cmd
