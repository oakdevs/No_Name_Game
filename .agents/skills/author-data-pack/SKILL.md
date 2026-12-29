---
name: author-data-pack
description: >-
  Guides authoring, extending, or validating base game data packs and mod packs
  (JSON characters, classes, items, declarative skills, terrains, maps, and
  rulesets) in data/base/ or mods/. Use when adding game content or testing mod
  overrides.
---

# Author & Validate Data / Mod Packs

All base game content (`data/base/`) and mods (`user://mods/<mod_id>/` or `mods/<mod_id>/`) share the exact same schema and `DataRegistry` loader.

## 1. Before Editing Data
1. Read `docs/DATA_SCHEMAS.md` for required keys, types, and supported declarative triggers/conditions/effects.
2. Follow ID conventions: lowercase `snake_case`, globally unique per category (e.g., `iron_sword`, `vanguard_stance`, `demo_skirmish`).
3. Never hardcode content IDs in `src/core/` or `src/view/`—reference ruleset/data definitions dynamically.

## 2. Pack Authoring Rules
- **Manifest (`manifest.json`):** Every pack must declare `id`, `name`, `version`, `load_order`, and `dependencies`.
- **Overrides & Merging:** To patch a single field on an existing entity from a mod, include only the entity `id` and overridden fields. To replace an entity completely, include `"_replace": true`.
- **Equipment & Durability:**
  - Set `"max_uses": -1` for infinite durability (e.g., accessories or unbreakable weapons).
  - Verify `item_type` matches an entry in `ruleset.json -> slot_rules` (`weapon`, `accessory`, or `consumable`).
- **Declarative Skills (`skills.json`):**
  - Prefer declarative `trigger` + `conditions` + `effects` over custom GDScript hooks so mods remain safe and portable.
  - Only use supported triggers/conditions/ops documented in `docs/DATA_SCHEMAS.md` (or update both `docs/DATA_SCHEMAS.md` and `ModifierEngine` together via the orchestrator).
- **Maps (`maps/<id>.json`):**
  - Keep `width`/`height` accurate, ensure every referenced `terrain` ID exists in `terrains.json`, and ensure every spawn `character_id` exists in `characters.json` and sits on a passable tile for its starting class.

## 3. Validation Checklist
1. Check all JSON files parse cleanly:
   ```bash
   python3 -c 'import glob, json; [json.load(open(p)) for p in glob.glob("data/**/*.json", recursive=True)]; print("JSON syntax OK")'
   ```
2. Run the registry & mod-override tests headlessly:
   ```bash
   godot --headless --path . --script res://tests/test_runner.gd
   ```
3. Confirm zero missing cross-references (every character's `starting_class_id`, `starting_equipment`, `starting_bag`, and class `class_skills` resolve cleanly in `DataRegistry`).
