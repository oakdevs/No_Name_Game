# Orchestrator & Subagent Workflow

This project is built by an **Orchestrator** (primary agent) coordinating specialized **Subagents** across strictly separated layers so parallel work never causes merge conflicts or interface drift.

## 1. Subagent Roster & Ownership Boundaries

Define and invoke these roles with `define_subagent` / `invoke_subagent` (or pass the exact ownership block in the task prompt):

| Role Name | Type / Tools | Owned Paths (Writable) | Forbidden Paths |
| :--- | :--- | :--- | :--- |
| `orchestrator` | Primary agent | `project.godot`, `scenes/**`, `src/main.gd`, `docs/**`, `.agents/**`, `AGENTS.md` | Avoid duplicating subsystem internals |
| `data-architect` | Write-enabled subagent | `data/base/**`, `src/data/**`, `tests/test_data_registry.gd` | `src/core/**`, `src/view/**`, `src/ui/**`, `src/input/**` |
| `core-engineer` | Write-enabled subagent | `src/core/**`, `tests/test_grid_pathfinding.gd`, `tests/test_combat_and_mods.gd`, `tests/test_equipment_rules.gd`, `tests/test_rollback_and_turns.gd` | `src/view/**`, `src/ui/**`, `src/input/**`, `data/base/**` |
| `view-engineer` | Write-enabled subagent | `src/view/**` | `src/core/**`, `src/data/**`, `src/ui/**`, `src/input/**` |
| `ui-input-engineer` | Write-enabled subagent | `src/input/**`, `src/ui/**` | `src/core/**`, `src/data/**`, `src/view/**` |
| `qa-verifier` | Read-only (`research`) or test runner | Read-only audit + test/screenshot verification | Must not silently patch production code unless instructed |

## 2. Four-Phase Execution Protocol

Every milestone or feature runs in 4 strict phases:

### Phase A — Contract Lock (Orchestrator)
1. Confirm any new JSON keys, `class_name`s, command types, or method signatures in `docs/ARCHITECTURE.md` and `docs/DATA_SCHEMAS.md`.
2. Ensure the Godot bootstrap files (`project.godot`, `scenes/main.tscn`, `tests/test_runner.gd`) exist if needed by subagents.
3. Never launch parallel writers until cross-layer contracts are written down.

### Phase B — Parallel Implementation (Subagents)
1. **Disjoint ownership -> `Workspace: "inherit"`** so parallel subagents edit only their owned folders without conflicting.
2. **Overlapping or experimental edits -> `Workspace: "branch"` or `"share"`**, and the orchestrator integrates changes cleanly.
3. Dependency ordering for clean first-pass builds:
   - Wave 1 (parallel): `data-architect` (`data/base/**`, `src/data/**`) + `ui-input-engineer` (`src/input/**` + UI shell against `docs/ARCHITECTURE.md`) + `view-engineer` (camera/board/unit placeholder view against `docs/ARCHITECTURE.md`).
   - Wave 2 (after `src/data/**` lands, or in parallel if schemas are already typed): `core-engineer` (`src/core/**` + headless unit tests).
   - *Tip:* If `core-engineer` depends on typed classes from `src/data/schemas/`, finish `data-architect` first (Wave 1), then run `core-engineer`, `view-engineer`, and `ui-input-engineer` in parallel (Wave 2)!

### Phase C — Integration (Orchestrator)
1. Wire subsystems together in `src/main.gd` and `scenes/main.tscn`.
2. Register all test modules in `tests/test_runner.gd`.
3. Resolve any minor signature mismatches by aligning code to `docs/ARCHITECTURE.md` (or updating the doc first if a contract genuinely improved).

### Phase D — Verification Gate (`qa-verifier` + Orchestrator)
1. Run `godot --headless --script tests/test_runner.gd` — all suites must exit `0` with zero script errors or warnings treated as failures.
2. Verify **zero layer leaks** (e.g., `grep` confirms zero `Node`, `Control`, `Node3D`, or `SceneTree` references in `src/core/` or `src/data/`).
3. Capture and visually inspect a 2.5D screenshot (when display/Xvfb is available) to verify camera framing, board readability, and HUD layout.

## 3. Subagent Briefing & Reporting Standard

Every subagent prompt from the orchestrator MUST specify:
- **Owned files/folders** (exact paths it may create/edit) and **forbidden paths**
- **Contract docs to read first** (`docs/ARCHITECTURE.md`, `docs/DATA_SCHEMAS.md`)
- **Required skill(s)** to follow (e.g., `.agents/skills/godot-headless-verify/SKILL.md`, `.agents/skills/author-data-pack/SKILL.md`)
- **Definition of done** (exact CLI command to run before reporting back)

Every subagent reply back to the orchestrator MUST include:
1. Files created/modified (relative paths)
2. Verification command run and pass/fail output
3. Any contract gaps or assumptions (subagents must **never** silently alter a cross-layer method signature or JSON schema—flag it for the orchestrator instead).
