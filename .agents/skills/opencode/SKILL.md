---
name: opencode
description: >-
  Delegates parallel implementation or audit tasks to the OpenCode CLI
  (opencode run with deepseek/deepseek-flash), using disjoint file ownership,
  archived/forked sessions, and structured JSON output. Use when you want a
  second coding agent to execute a scoped brief or verify work in this
  repository without conflicting with concurrent editors.
---

# Delegate Implementation & Audits to OpenCode CLI

Run commands from the repository root.

## 1. Write a Self-Contained Brief First
Save each task brief as a Markdown file (for example under `/tmp/opencode/<wave>_<role>.md`) and include:
- **Owned paths:** exact files/directories the agent may edit or create.
- **Forbidden paths:** everything else (`src/**`, `tests/**`, `data/**`, etc., as appropriate).
- **Contracts to read:** `docs/ARCHITECTURE.md`, `docs/DATA_SCHEMAS.md`, relevant `src/` files (read actual code before documenting or implementing).
- **Required verification:** exact `godot --headless` commands and pass criteria.
- **Report format:** files changed, test output summary, contract issues or blockers.

Ensure parallel briefs have **strictly disjoint ownership**. Reserve shared integration files (`src/main.gd`, `tests/test_runner.gd`, docs, etc.) for a single integrator or serialize those tasks.

## 2. Launch a Fresh Archived Run
```bash
opencode run \
  --model deepseek/deepseek-flash \
  --auto \
  --archived \
  --file /tmp/opencode/brief.md \
  "Execute the attached brief strictly within its owned files." \
  > /tmp/opencode/run.log 2>&1
```
- `--archived` keeps scripted sessions out of session lists.
- `--auto` approves permissions not explicitly denied; still keep briefs scoped and verify diffs yourself.
- `--file` attaches the brief; the positional message should state the goal and remind the agent of its owned paths.

For machine-readable output add `--format json`:
```bash
opencode run \
  --model deepseek/deepseek-flash \
  --auto \
  --archived \
  --format json \
  --file /tmp/opencode/brief.md \
  "Execute the attached brief strictly within its owned files." \
  > /tmp/opencode/run.json
```
Parse/read the final assistant message and session ID from the JSON stream; treat non-zero exit codes or missing verification as failure.

## 3. Continue or Fork a Session
- Continue a finished/idle session with:
  ```bash
  opencode run --model deepseek/deepseek-flash --auto --archived \
    --session "$SESSION_ID" \
    --file /tmp/opencode/followup.md \
    "Apply the follow-up brief to the same owned files."
  ```
- If the target session is busy or you want an independent follow-up without disturbing the original transcript, add `--fork`:
  ```bash
  opencode run --model deepseek/deepseek-flash --auto --archived \
    --fork --session "$SESSION_ID" \
    --file /tmp/opencode/followup.md \
    "Apply the follow-up brief to the same owned files."
  ```
- `--continue` resumes the last session; avoid it when multiple agents run in parallel—prefer explicit `--session`.

## 4. Verify Outputs Independently
Never trust a subagent report alone. After each run:
1. Inspect `git status --short` and `git diff -- docs/ data/ src/ tests/` to confirm **only owned paths changed**; flag or revert out-of-scope edits before integrating.
2. Run the repository checks (see the `godot-headless-verify` skill for full details):
   ```bash
   godot --headless --path . --import --quit
   godot --headless --path . --script res://tests/test_runner.gd
   godot --headless --path . --check-only --script res://src/main.gd
   ```
   Also confirm layer isolation: no `Node`/`SceneTree`/`Control`/`Node3D` dependencies in `src/data/` or `src/core/`.
3. Check every factual claim against the repo (field names, defaults, method signatures) before merging or documenting.

## 5. Parallelism Checklist
- Give every concurrent OpenCode writer a unique brief and disjoint editable paths.
- Do not launch two writers against the same repo file at the same time.
- Use separate log/JSON paths per delegation.
- Review and integrate each output sequentially, rerunning headless tests after integration.
