---
name: godot-headless-verify
description: >-
  Verifies Godot 4.8 GDScript syntax, strict layer isolation, headless unit
  tests, and optional 2.5D screenshot captures in this repository. Use before
  completing any implementation task, subagent handoff, or QA audit.
---

# Godot 4.8 Headless & Visual Verification

Run these checks from the repository root.

## 1. Confirm Godot 4.8 Binary & Project Import
Ensure `godot` is available and class cache (`class_name`) is refreshed whenever new scripts are added:
```bash
godot --version
godot --headless --path . --import --quit
```
*(If `project.godot` does not exist yet, skip `--import`.)*

## 2. Layer-Isolation Audit (Zero Engine Leaks in `src/data` & `src/core`)
Verify that pure simulation/data scripts never reference Godot scene-tree nodes:
```bash
grep -rnE '\b(extends\s+(Node|Node2D|Node3D|Control|CanvasItem|Sprite3D|Camera3D)|SceneTree|get_tree\(|add_child\()' src/data src/core || echo "Layer isolation OK"
```
Any match in `src/data/` or `src/core/` is a **blocking defect**.

## 3. Run Headless Test Suite
Execute the automated headless tests (or a single suite during iteration):
```bash
godot --headless --path . --script res://tests/test_runner.gd
```
Requirements to pass:
- Exit code `0`
- Zero `SCRIPT ERROR` or `Parse Error` lines in stderr/stdout
- Every registered test suite reports `PASS`

## 4. Check GDScript Strict Parsing Across All Scripts
When validating `src/view/`, `src/ui/`, `src/input/`, or `src/main.gd` headlessly (which may not be instantiated in pure core unit tests), verify they load cleanly without parse/type errors:
```bash
godot --headless --path . --check-only --script res://src/main.gd
```
Repeat `--check-only` for any new entry scripts if not directly referenced by `src/main.gd`.

## 5. Visual Screenshot Smoke Check (When Display / `xvfb-run` Is Available)
If `src/main.gd` supports `--screenshot <path>` (e.g. `godot --path . -- --screenshot /tmp/tactics_preview.png`), run it (under `xvfb-run -a` if headless Linux has no active display) and inspect the PNG using `read_file` to verify:
- 3D tile grid elevation and lighting are crisp and legible
- Unit billboard sprites, facing/faction colors, and HP bars are readable
- HUD panels do not overlap or clip off-screen
