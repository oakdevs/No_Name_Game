---
name: orchestrate-feature
description: >-
  Orchestrates multi-agent feature and milestone implementation in this Godot 4
  tactical RPG repository. Use when planning a milestone, decomposing work
  across subagents (data-architect, core-engineer, view-engineer,
  ui-input-engineer, qa-verifier), locking cross-layer contracts, or
  integrating subagent outputs.
---

# Orchestrate Feature Across Subagents

Use this runbook whenever delegating work across multiple layers of the tactical RPG codebase.

## Phase 1: Lock Contracts Before Spawning Writers
1. Read `docs/ARCHITECTURE.md`, `docs/DATA_SCHEMAS.md`, and `docs/SUBAGENT_WORKFLOW.md`.
2. If the feature adds or modifies any JSON field, `class_name`, `BattleCommand` type, `BattleEvent` payload, or cross-layer method signature, update `docs/ARCHITECTURE.md` / `docs/DATA_SCHEMAS.md` **first**.
3. Ensure shared bootstrap files (`project.godot`, `scenes/main.tscn`, `tests/test_runner.gd`) exist before subagents need to run `godot --headless`.

## Phase 2: Define & Spawn Specialized Subagents
1. Define role-specific subagents with `define_subagent` (with `EnableWriteTools: true` for engineers; read-only `research` for `qa-verifier`) or invoke already-defined roles.
2. Enforce **strictly disjoint file ownership** per wave:
   - `data-architect`: `data/base/**`, `src/data/**`, `tests/test_data_registry.gd`
   - `core-engineer`: `src/core/**`, `tests/test_grid_pathfinding.gd`, `tests/test_combat_and_mods.gd`, `tests/test_equipment_rules.gd`, `tests/test_rollback_and_turns.gd`
   - `view-engineer`: `src/view/**`
   - `ui-input-engineer`: `src/input/**`, `src/ui/**`
3. Use `Workspace: "inherit"` only when every parallel writer has zero overlapping paths. Use `Workspace: "branch"` or `"share"` if two subagents could touch the same files.
4. Sequence dependency waves cleanly:
   - **Wave 1:** `data-architect` (typed schemas + `DataRegistry` + `data/base/*.json`).
   - **Wave 2 (parallel):** `core-engineer`, `view-engineer`, and `ui-input-engineer` building against the landed `src/data/` types and `docs/ARCHITECTURE.md`.
5. Every subagent prompt MUST include:
   - Exact writable paths and forbidden paths
   - Contract docs to read (`docs/ARCHITECTURE.md`, `docs/DATA_SCHEMAS.md`)
   - Required verification command to run before reporting back
   - Required report format (files touched, test output, contract issues flagged)

## Phase 3: Integrate & Verify
1. Wire subsystems in `src/main.gd`, `scenes/main.tscn`, and `tests/test_runner.gd`.
2. Do not leave signature mismatches—either update the offending layer or update `docs/ARCHITECTURE.md` intentionally.
3. Run the `godot-headless-verify` skill (headless tests + layer-isolation audit + optional screenshot review) before reporting completion to the user.
