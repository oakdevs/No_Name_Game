extends RefCounted
## Headless regression coverage for Baku roster miniature assets.
## Validates DataRegistry roster IDs, mini GLB presence/import/magic contract,
## disk-vs-roster union, distinct class GLBs, UnitView cache/resolution for every
## character and class, fallback mappings, and cache/orphan cleanup.
## Size/magic checks stay contract-level so concurrent GLB overwrites with the
## same filenames remain valid as long as the asset contract holds.

const EXPECTED_CLASS_MIN: int = 20
const EXPECTED_CHARACTER_MIN: int = 37
const EXPECTED_UNION_MIN: int = 56
const GLB_MAGIC: Array[int] = [0x67, 0x6C, 0x54, 0x46]  # "glTF"


func run_tests(t: TestContext) -> void:
	t.run_case("baku_roster_registry_counts_and_ids", func() -> void:
		_test_registry_counts(t)
	)
	t.run_case("baku_roster_glb_disk_union_import_and_magic", func() -> void:
		_test_glb_contract_and_union(t)
	)
	t.run_case("baku_roster_class_glbs_distinct_and_regular", func() -> void:
		_test_class_glbs_distinct(t)
	)
	t.run_case("baku_roster_unit_view_cache_and_character_resolution", func() -> void:
		_test_unit_view_resolution(t)
	)
	t.run_case("model_id_gives_a_character_or_spawn_its_own_figure", func() -> void:
		_test_model_id(t)
	)
	t.run_case("baku_roster_fallback_map_and_cleanup", func() -> void:
		_test_fallback_map_and_cleanup(t)
	)


func _load_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "DataRegistry.load_all() must succeed with 0 errors")
	return reg


func _get_tree(t: TestContext) -> SceneTree:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
	if tree == null:
		return null
	t.assert_not_null(tree.root, "SceneTree.root must be available")
	return tree


func _expected_ids(class_ids: PackedStringArray, character_ids: PackedStringArray) -> Array[String]:
	var seen: Dictionary = {}
	var ids: Array[String] = []
	for cid: String in class_ids:
		if not seen.has(cid):
			seen[cid] = true
			ids.append(cid)
	for chid: String in character_ids:
		if not seen.has(chid):
			seen[chid] = true
			ids.append(chid)
	ids.sort()
	return ids


## A character may leave out its own GLB only when its starting class has a class mini to stand in.
func _uses_class_mini(reg: DataRegistry, char_id: String) -> bool:
	var char_def: CharacterDef = reg.get_character_def(char_id)
	return (
		char_def != null
		and not FileAccess.file_exists(UnitView.get_mini_glb_path(char_def.get_model_key()))
		and FileAccess.file_exists(UnitView.get_mini_glb_path(char_def.starting_class_id))
	)


## Figures named by characters (their id or model_id) and by map spawns (model_id).
func _own_mini_keys(reg: DataRegistry) -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	for char_id: String in reg.list_ids("characters"):
		if not _uses_class_mini(reg, char_id):
			ids.append(reg.get_character_def(char_id).get_model_key())
	for map_id: String in reg.list_ids("maps"):
		for spawn: Dictionary in _all_spawns(reg.get_map_def(map_id)):
			if String(spawn.get("model_id", "")) != "":
				ids.append(String(spawn["model_id"]))
	return ids


func _all_spawns(map_def: MapDef) -> Array[Dictionary]:
	var spawns: Array[Dictionary] = map_def.spawns.duplicate()
	for wave: Dictionary in map_def.reinforcements:
		for spawn: Dictionary in wave["spawns"]:
			spawns.append(spawn)
	return spawns


func _count_meshes(node: Node) -> int:
	if node == null or not is_instance_valid(node):
		return 0
	var count: int = 1 if node is MeshInstance3D else 0
	for child: Node in node.get_children():
		count += _count_meshes(child)
	return count


func _free_test_node(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var parent: Node = node.get_parent()
	if parent != null:
		parent.remove_child(node)
	node.free()


func _test_registry_counts(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	if reg == null:
		return
	var class_ids: PackedStringArray = reg.list_ids("classes")
	var character_ids: PackedStringArray = reg.list_ids("characters")
	t.assert_gte(float(class_ids.size()), float(EXPECTED_CLASS_MIN), "Expected at least 20 classes")
	t.assert_gte(float(character_ids.size()), float(EXPECTED_CHARACTER_MIN), "Expected at least 37 characters")
	var expected: Array[String] = _expected_ids(class_ids, character_ids)
	t.assert_gte(float(expected.size()), float(EXPECTED_UNION_MIN), "Expected at least 56 unique class/character mini IDs")

	var class_lookup: Dictionary = {}
	for cid: String in class_ids:
		t.assert_true(cid == cid.strip_edges().to_lower(), "Class id '%s' must be normalized lowercase" % cid)
		var cdef: ClassDef = reg.get_class_def(cid)
		t.assert_not_null(cdef, "ClassDef '%s' must load from DataRegistry" % cid)
		class_lookup[cid] = true
	for chid: String in character_ids:
		t.assert_true(chid == chid.strip_edges().to_lower(), "Character id '%s' must be normalized lowercase" % chid)
		var chdef: CharacterDef = reg.get_character_def(chid)
		t.assert_not_null(chdef, "CharacterDef '%s' must load from DataRegistry" % chid)
		if chdef != null:
			t.assert_true(
				class_lookup.has(chdef.starting_class_id),
				"Character '%s' starting class '%s' must be registered" % [chid, chdef.starting_class_id]
			)


func _test_glb_contract_and_union(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	if reg == null:
		return
	var class_ids: PackedStringArray = reg.list_ids("classes")
	var expected_ids: Array[String] = _expected_ids(class_ids, _own_mini_keys(reg))
	var expected_lookup: Dictionary = {}
	for id: String in expected_ids:
		expected_lookup[id] = true

	var dir: DirAccess = DirAccess.open(UnitView.UNIT_MODEL_DIR)
	t.assert_not_null(dir, "Unit model directory %s must open" % UnitView.UNIT_MODEL_DIR)
	if dir == null:
		return

	var disk_keys: Dictionary = {}
	var disk_glb_count: int = 0
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.to_lower().ends_with(".glb"):
			disk_glb_count += 1
			var disk_key: String = ""
			if fname.begins_with("mini_") and fname.length() > 9:
				disk_key = fname.substr(5, fname.length() - 9)
			else:
				disk_key = "__nonmini__/%s" % fname
			disk_keys[disk_key] = fname
			t.assert_false(
				dir.is_link(fname),
				"Mini GLB '%s' must be a regular file, not a symlink" % fname
			)
		fname = dir.get_next()
	dir.list_dir_end()
	t.assert_eq(disk_glb_count, disk_keys.size(), "Every .glb entry in units dir must have a unique key")

	var missing: Array[String] = []
	for id: String in expected_ids:
		if not disk_keys.has(id):
			missing.append(id)
	missing.sort()
	var extra: Array[String] = []
	for key: String in disk_keys.keys():
		if not expected_lookup.has(key):
			extra.append(key)
	extra.sort()
	t.assert_empty(missing, "Missing mini GLBs for expected roster IDs: %s" % str(missing))
	t.assert_empty(extra, "Unknown extra mini GLB files on disk: %s" % str(extra))
	t.assert_eq(
		disk_glb_count,
		expected_ids.size(),
		"Disk mini GLB count must match classes plus characters with their own mini"
	)

	for id: String in expected_ids:
		var path: String = UnitView.get_mini_glb_path(id)
		t.assert_eq(
			path,
			"res://assets/models/units/mini_%s.glb" % id,
			"Mini path contract for '%s'" % id
		)
		t.assert_true(FileAccess.file_exists(path), "Mini GLB must exist: %s" % path)
		t.assert_true(
			FileAccess.file_exists(path + ".import"),
			"Sibling .import must exist for %s" % path
		)
		t.assert_true(
			ResourceLoader.exists(path),
			"ResourceLoader.exists must be true for imported %s" % path
		)
		var imp: FileAccess = FileAccess.open(path + ".import", FileAccess.READ)
		t.assert_not_null(imp, "Sibling .import must be readable: %s.import" % path)
		if imp != null:
			t.assert_gt(float(imp.get_length()), 0.0, "Sibling .import must be non-empty: %s.import" % path)
			imp.close()

		var f: FileAccess = FileAccess.open(path, FileAccess.READ)
		t.assert_not_null(f, "Mini GLB must be readable: %s" % path)
		if f == null:
			continue
		t.assert_gt(float(f.get_length()), 0.0, "Mini GLB must be non-empty: %s" % path)
		var bytes: PackedByteArray = f.get_buffer(4)
		f.close()
		t.assert_eq(bytes.size(), 4, "Mini GLB must have at least 4 header bytes: %s" % path)
		if bytes.size() == 4:
			t.assert_eq(bytes[0], GLB_MAGIC[0], "GLB magic byte 0 ('g') for %s" % path)
			t.assert_eq(bytes[1], GLB_MAGIC[1], "GLB magic byte 1 ('l') for %s" % path)
			t.assert_eq(bytes[2], GLB_MAGIC[2], "GLB magic byte 2 ('T') for %s" % path)
			t.assert_eq(bytes[3], GLB_MAGIC[3], "GLB magic byte 3 ('F') for %s" % path)


func _test_class_glbs_distinct(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	if reg == null:
		return
	var class_ids: PackedStringArray = reg.list_ids("classes")
	var seen_paths: Dictionary = {}
	var seen_sizes: Dictionary = {}
	for cid: String in class_ids:
		var path: String = UnitView.get_mini_glb_path(cid)
		t.assert_false(
			seen_paths.has(path),
			"Class '%s' mini path duplicates '%s'" % [cid, str(seen_paths.get(path, ""))]
		)
		seen_paths[path] = cid
		var f: FileAccess = FileAccess.open(path, FileAccess.READ)
		t.assert_not_null(f, "Class minis must be readable for '%s': %s" % [cid, path])
		if f == null:
			continue
		var size: int = f.get_length()
		f.close()
		t.assert_gt(float(size), 0.0, "Class '%s' mini GLB must be non-empty" % cid)
		if seen_sizes.has(size):
			t.assert_true(
				false,
				"Class '%s' mini GLB size %d duplicates class '%s' (possible copy)" % [
					cid, size, str(seen_sizes[size])
				]
			)
		else:
			seen_sizes[size] = cid
	t.assert_eq(seen_paths.size(), class_ids.size(), "All class mini paths must be distinct")
	t.assert_eq(
		seen_sizes.size(),
		class_ids.size(),
		"All class mini GLB file sizes must be distinct to catch copied duplicates"
	)


func _test_unit_view_resolution(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	if reg == null:
		return
	var tree: SceneTree = _get_tree(t)
	if tree == null:
		return
	var class_ids: PackedStringArray = reg.list_ids("classes")
	var character_ids: PackedStringArray = reg.list_ids("characters")
	var expected_ids: Array[String] = _expected_ids(class_ids, _own_mini_keys(reg))

	UnitView.clear_mini_cache()
	t.assert_true(UnitView._mini_scene_cache.is_empty(), "Mini cache must start empty after clear")
	for id: String in expected_ids:
		t.assert_true(
			UnitView.has_mini_glb(id),
			"UnitView.has_mini_glb('%s') must be true for imported mini GLB" % id
		)
		var scene: PackedScene = UnitView._get_mini_scene(id)
		t.assert_not_null(scene, "UnitView must load PackedScene for mini '%s'" % id)
		if scene != null:
			t.assert_true(scene.can_instantiate(), "Mini PackedScene '%s' must be instantiable" % id)
		t.assert_true(
			UnitView._mini_scene_cache.get(id) is PackedScene,
			"Mini cache must hold a PackedScene hit for '%s'" % id
		)

	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var container: Node3D = Node3D.new()
	container.name = "BakuRosterCoverageContainer"
	tree.root.add_child(container)
	var uv: UnitView = UnitView.new()
	container.add_child(uv)

	# Every character resolves its own mini (or its class mini) in starting class, then
	# swaps to its active class mini when active_class_id changes.
	for i: int in range(character_ids.size()):
		var char_id: String = character_ids[i]
		var char_def: CharacterDef = reg.get_character_def(char_id)
		if char_def == null:
			continue
		var starting_class: String = char_def.starting_class_id
		t.assert_true(class_ids.has(starting_class), "Character '%s' starting class exists" % char_id)
		t.assert_true(UnitView.has_mini_glb(starting_class), "Starting class '%s' has imported mini" % starting_class)
		var expected_key: String = starting_class if _uses_class_mini(reg, char_id) else char_def.get_model_key()
		t.assert_true(UnitView.has_mini_glb(expected_key), "Character '%s' has imported mini" % char_id)

		var unit: UnitInstance = UnitInstance.create_from_spawn(
			{
				"unit_id": "baku_roster_%s" % char_id,
				"character_id": char_id,
				"faction": "player",
				"x": 0,
				"y": 0,
			},
			reg
		)
		t.assert_not_null(unit, "create_from_spawn must build '%s'" % char_id)
		if unit == null:
			continue
		uv.setup(unit, reg, Vector3.ZERO)
		t.assert_eq(
			uv.get_resolved_mini_key(),
			expected_key,
			"Starting-class character '%s' must resolve mini '%s'" % [char_id, expected_key]
		)
		t.assert_true(uv.get_has_3d_mini(), "Character '%s' must mount visible 3D mini" % char_id)
		t.assert_not_null(uv._model_node, "Character '%s' must instantiate MiniModel" % char_id)
		t.assert_gt(
			float(_count_meshes(uv._model_node)),
			0.0,
			"Character '%s' MiniModel must contain at least one mesh" % char_id
		)
		t.assert_true(uv._sprite != null and not uv._sprite.visible, "3D mini should hide 2D sprite for '%s'" % char_id)

		var start_idx: int = class_ids.find(starting_class)
		var other_class: String = ""
		for offset: int in range(1, class_ids.size()):
			var candidate: String = class_ids[(maxi(start_idx, 0) + offset) % class_ids.size()]
			if candidate != starting_class:
				other_class = candidate
				break
		t.assert_true(other_class != "", "Character '%s' must have another class to swap to" % char_id)
		if other_class == "":
			continue
		var prev_model: Node3D = uv._model_node
		unit.active_class_id = other_class
		uv.sync_from_unit(unit, reg, Vector3.ZERO, true)
		t.assert_eq(
			uv.get_resolved_mini_key(),
			other_class,
			"Class-changed character '%s' must resolve active class mini '%s'" % [char_id, other_class]
		)
		t.assert_true(uv.get_has_3d_mini(), "Class-changed '%s' must mount %s mini" % [char_id, other_class])
		t.assert_not_null(uv._model_node, "Class-changed '%s' must have MiniModel" % char_id)
		t.assert_true(uv._model_node != prev_model, "Class swap for '%s' must replace MiniModel" % char_id)
		t.assert_gt(
			float(_count_meshes(uv._model_node)),
			0.0,
			"Class-changed '%s' MiniModel must contain at least one mesh" % char_id
		)

	# Every class mini also mounts directly on a class-only synthetic unit.
	for cid: String in class_ids:
		var synth: UnitInstance = UnitInstance.create_from_spawn(
			{
				"unit_id": "baku_roster_class_%s" % cid,
				"character_id": "",
				"class_id": cid,
				"faction": "enemy",
				"x": 0,
				"y": 0,
			},
			reg
		)
		t.assert_not_null(synth, "Class-only synthetic unit must build for '%s'" % cid)
		if synth == null:
			continue
		uv.setup(synth, reg, Vector3.ZERO)
		t.assert_eq(uv.get_resolved_mini_key(), cid, "Class-only unit must resolve class mini '%s'" % cid)
		t.assert_true(uv.get_has_3d_mini(), "Class '%s' must mount visible 3D mini" % cid)
		t.assert_not_null(uv._model_node, "Class '%s' must instantiate MiniModel" % cid)
		t.assert_gt(
			float(_count_meshes(uv._model_node)),
			0.0,
			"Class '%s' MiniModel must contain at least one mesh" % cid
		)

	_free_test_node(uv)
	_free_test_node(container)
	UnitView.clear_mini_cache()
	t.assert_true(UnitView._mini_scene_cache.is_empty(), "Mini cache must be cleared after resolution test")
	t.assert_eq(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		orphan_before,
		"UnitView mini resolution/mount/swap/free must leave zero orphan nodes"
	)


func _test_model_id(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var view: UnitView = UnitView.new()
	# Character field: both Aldrics are one man and wear one figure.
	var lancer: UnitInstance = UnitInstance.create_from_spawn({"unit_id": "a", "character_id": "aldric_lancer"}, reg)
	t.assert_eq(lancer.model_id, "", "Only a spawn writes the unit's own model_id")
	t.assert_eq(view._resolve_mini_key(lancer, reg), "aldric")
	t.assert_eq(lancer.get_model_key(reg.get_character_def("aldric_lancer")), "aldric")
	lancer.active_class_id = "knight"
	t.assert_eq(view._resolve_mini_key(lancer, reg), "knight", "A class change still shows the class")
	# Spawn field: the named boss differs from other units of the same character.
	for place: Array in [["glacier_keep", "enemy_3", "glacier_castellan", "knight_boss"], ["trial_iron_gauntlet", "gauntlet_champion", "gauntlet_champion", "trial_commander"]]:
		var found: int = 0
		for spawn: Dictionary in _all_spawns(reg.get_map_def(place[0])):
			if spawn["unit_id"] != place[1]:
				continue
			found += 1
			var boss: UnitInstance = UnitInstance.create_from_spawn(spawn, reg)
			t.assert_eq(view._resolve_mini_key(boss, reg), place[2])
			var loaded: UnitInstance = UnitInstance.deserialize(boss.serialize())
			t.assert_eq(view._resolve_mini_key(loaded, reg), place[2], "The figure survives save and load")
			var old_save: Dictionary = boss.serialize()
			old_save.erase("model_id")
			t.assert_eq(view._resolve_mini_key(UnitInstance.deserialize(old_save), reg), place[3], "Older saves show the character")
			var plain: UnitInstance = UnitInstance.create_from_spawn({"unit_id": "b", "character_id": place[3]}, reg)
			t.assert_eq(view._resolve_mini_key(plain, reg), place[3], "Other units of the character keep their figure")
		t.assert_eq(found, 1, "%s has %s" % [place[0], place[1]])
	# A name without a file falls back to the class, never to an empty tile.
	var typo: UnitInstance = UnitInstance.create_from_spawn({"unit_id": "c", "character_id": "rowan", "model_id": "no_such_figure"}, reg)
	t.assert_eq(view._resolve_mini_key(typo, reg), "vanguard")
	# The duel follows the same key as far as duel models exist, and never shows the character the spawn replaced.
	t.assert_true(DuelCasting.model_key(typo, reg) != "rowan", "No Rowan in a duel with another figure on the board")
	var other: UnitInstance = UnitInstance.create_from_spawn({"unit_id": "d", "character_id": "rowan", "model_id": "brigand"}, reg)
	t.assert_eq(view._resolve_mini_key(other, reg), "brigand")
	t.assert_eq(DuelCasting.model_key(other, reg), "brigand")
	view.free()


func _test_fallback_map_and_cleanup(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	if reg == null:
		return
	t.assert_false(UnitView.MINI_CLASS_FALLBACKS.is_empty(), "MINI_CLASS_FALLBACKS must not be empty")
	var class_lookup: Dictionary = {}
	for cid: String in reg.list_ids("classes"):
		class_lookup[cid] = true
	UnitView.clear_mini_cache()

	var uv: UnitView = UnitView.new()
	for key: String in UnitView.MINI_CLASS_FALLBACKS.keys():
		var target: String = String(UnitView.MINI_CLASS_FALLBACKS.get(key, ""))
		t.assert_true(target != "", "Fallback '%s' must map to a non-empty target class" % key)
		t.assert_true(
			class_lookup.has(target),
			"Fallback target '%s' for '%s' must be a registered class" % [target, key]
		)
		var target_path: String = UnitView.get_mini_glb_path(target)
		t.assert_true(FileAccess.file_exists(target_path), "Fallback target GLB must exist: %s" % target_path)
		t.assert_true(
			FileAccess.file_exists(target_path + ".import"),
			"Fallback target sibling .import must exist: %s.import" % target_path
		)
		t.assert_true(
			ResourceLoader.exists(target_path),
			"Fallback target must be imported: %s" % target_path
		)
		t.assert_true(
			UnitView.has_mini_glb(target),
			"UnitView.has_mini_glb('%s') must load fallback target for '%s'" % [target, key]
		)

		# Force the key itself to be a cached miss so resolution must take the fallback route.
		UnitView._mini_scene_cache[key] = null
		var unit: UnitInstance = UnitInstance.new()
		unit.unit_id = "baku_fallback_%s" % key
		unit.character_id = ""
		unit.faction = "enemy"
		unit.active_class_id = key
		unit.sprite_id = ""
		unit.alive = true
		unit.hp = 10
		t.assert_eq(
			uv._resolve_mini_key(unit, reg),
			target,
			"Class '%s' with missing own mini must resolve fallback '%s'" % [key, target]
		)
	uv.free()

	UnitView.clear_mini_cache()
	t.assert_true(UnitView._mini_scene_cache.is_empty(), "Mini cache must be cleared after fallback test")
	for key: String in UnitView.MINI_CLASS_FALLBACKS.keys():
		t.assert_true(
			UnitView.has_mini_glb(String(UnitView.MINI_CLASS_FALLBACKS[key])),
			"Fallback target '%s' must reload after cache clear" % String(UnitView.MINI_CLASS_FALLBACKS[key])
		)
	UnitView.clear_mini_cache()
	t.assert_true(UnitView._mini_scene_cache.is_empty(), "Final mini cache state must be clean")
