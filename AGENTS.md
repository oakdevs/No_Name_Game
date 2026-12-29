# Project Agent Guidelines

## Game Direction & Foundation
- **Genre:** Fire Emblem–style turn-based tactical RPG (SRPG) built as an expandable, moddable foundation first.
- **Engine:** Godot 4.8 (standard GDScript build, no `.NET`) — small binary size, lean runtime, strictly typed GDScript (`class_name`, explicit parameter/return types).
- **Presentation:** Rotatable 2.5D board (90° snap rotation + pan/zoom, elevated 3D tiles, lighting/shadows) with 2D billboarded `Sprite3D` placeholders so AI-generated art can drop in later without code changes. On-map combat behind a pluggable `CombatPresenter`.
- **Canonical Docs (read before editing code):**
  - Architecture & cross-layer contracts: `docs/ARCHITECTURE.md`
  - JSON data & mod pack schemas: `docs/DATA_SCHEMAS.md`
  - Orchestrator & subagent ownership workflow: `docs/SUBAGENT_WORKFLOW.md`
  - Baku headless Blender 3D prop & icon pipeline: `docs/BAKU_ART_PIPELINE.md`

## Core Rules (All Agents & Subagents)
1. **Code-first & data-driven:** Keep `.tscn` minimal (`scenes/main.tscn` bootstrap only). Never depend on GUI inspector wiring or fragile `.tscn` UIDs; define content in `data/base/*.json` loaded through `DataRegistry`.
2. **Strict layer isolation:**
   - `src/data/` & `src/core/`: Pure `RefCounted` simulation/data. **Zero `Node`, `Control`, `Node3D`, or `SceneTree` dependencies.** Must run headlessly via `godot --headless`.
   - `src/view/`: Read-only 2.5D observer of `BattleState` and `BattleEvent`s. Never mutate simulation state.
   - `src/input/` & `src/ui/`: Unified Mouse + Keyboard + Gamepad semantic actions, remappable bindings, stack-based menus. Emit intents / `BattleCommand`s only; never mutate `BattleState` directly.
3. **Key mechanics invariants:**
   - Pluggable `TurnScheduler` (default: Fire Emblem Player/Enemy/Ally phases).
   - Separate **Equipment slots** vs **Inventory Bag**: weapon swaps are free and broken weapons auto-equip the next usable weapon; unequipping an accessory/gear item into the bag ends the unit's turn.
   - Class-driven progression (active Class/Job provides core stats, movement, weapon categories, and mastery skills).
   - Every battle action routes through serializable `BattleCommand`s with seeded RNG and snapshot **rollback/undo**.
4. **Subagent discipline:** Only edit files inside your assigned directory ownership (`docs/SUBAGENT_WORKFLOW.md`). Never silently change cross-layer signatures or JSON schemas—escalate contract changes to the orchestrator.
5. **Project skills (`.agents/skills/`):**
   - `orchestrate-feature`: Multi-agent task decomposition, contract locking, parallel delegation, and integration.
   - `godot-headless-verify`: Headless Godot 4.8 parse checks, unit test execution, layer-isolation checks, and screenshot verification.
   - `author-data-pack`: Authoring and validating base/mod JSON packs and declarative skill/item hooks.
   - `baku-game-art`: Short Baku loop for 3D terrain props, unit minis, and item icons (`docs/BAKU_ART_PIPELINE.md`); load full `baku` only for advanced Blender work.

## Shell Commands for the User (`zsh` on Linux)
- Always chain multi-line commands with explicit `\` line continuations (`&& \` between chained steps and `\` when breaking flags onto indented lines, with no trailing spaces after `\`).
- Quote all paths, URLs, and `zsh`-special characters (`~`, `*`, `?`, `[...]`, `#`, `^`, `@`, `!`, spaces): single quotes (`'...'`) for literals, double quotes (`"..."`) when expanding variables like `"$HOME/.local/bin"`.
- Avoid multi-line heredocs (`<< 'EOF'`) in pasted chat commands.
