class_name ManifestDef
extends RefCounted
## Typed metadata definition for a base or mod data pack (manifest.json).

var id: String = ""
var name: String = ""
var version: String = "0.1.0"
var load_order: int = 0
var dependencies: Array[String] = []
var script_hooks: Dictionary = {
	"turn_schedulers": {},
	"combat_presenters": {},
	"ai_profiles": {},
}
var pack_dir: String = ""


static func from_dict(d: Dictionary) -> ManifestDef:
	var def: ManifestDef = ManifestDef.new()
	def.id = String(d.get("id", ""))
	def.name = String(d.get("name", def.id))
	def.version = String(d.get("version", "0.1.0"))
	def.load_order = int(d.get("load_order", 0))
	def.pack_dir = String(d.get("pack_dir", ""))

	var raw_deps: Variant = d.get("dependencies", [])
	if raw_deps is Array:
		for dep: Variant in raw_deps:
			def.dependencies.append(String(dep))

	var hooks: Dictionary = {
		"turn_schedulers": {},
		"combat_presenters": {},
		"ai_profiles": {},
	}
	var raw_hooks: Variant = d.get("script_hooks", {})
	if raw_hooks is Dictionary:
		for category: String in ["turn_schedulers", "combat_presenters", "ai_profiles"]:
			var cat_raw: Variant = raw_hooks.get(category, {})
			if cat_raw is Dictionary:
				var cat_map: Dictionary = {}
				for k: Variant in cat_raw.keys():
					cat_map[String(k)] = String(cat_raw[k])
				hooks[category] = cat_map
	def.script_hooks = hooks
	return def
