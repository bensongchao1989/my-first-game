# My First Game — Godot 4.7 platformer starter

## Commands

- Run game: `godot --path .`
- Import (fresh checkout, before any test): `godot --headless --path . --import`
- Scene/script tests: `godot --headless --path . --script res://tests/test_runner.gd` → exit 1 on failure
- Controller behaviour test: `godot --headless --path . --script res://tests/test_character_controller.gd -- res://scenes/player.tscn`
- Smoke-run a scene and grep for errors (exit code stays 0 after runtime errors):
  `godot --headless --path . --quit-after 300 res://scenes/main.tscn > run.log 2>&1; grep -nE "SCRIPT ERROR|^ERROR:" run.log`
- Project checker (broken `res://` paths, uids) from the `godot-nodes-scenes` skill:
  `python3 ~/.claude/plugins/cache/awesome-gamedev-agent-skills/godot/*/skills/godot/godot-nodes-scenes/scripts/check_godot_project.py .`

## Layout

- `scenes/` — `.tscn` files. `player.tscn` is a standalone CharacterBody2D scene instanced by `main.tscn`.
- `scripts/` — GDScript, one class per file.
- `tests/` — `SceneTree` runners only (no `.tscn`). `test_character_controller.gd` is copied from the
  `godot-2d-movement` skill; keep its action names (`jump`, `move_left`, `move_right`) in sync with `[input]` in `project.godot`.
- `.github/workflows/ci.yml` — runs the two test commands on ubuntu with the 4.7.2 Linux binary.

## Conventions

- Godot 4.7, GDScript with static typing, GL Compatibility renderer.
- Input goes through Input Map actions defined in `project.godot`, never raw key codes in scripts.
- Godot's exit code only reflects what a runner passes to `quit()`. Tests count failures and call `quit(1)`; never use bare `assert()` in tests (a debug assert aborts before `quit()` and the process hangs).
- Keep tests headless-safe: no window, no audio, no `await` on signals from nodes that may be freed.
- `.godot/` is gitignored; commit `*.uid` files if the editor creates them.
- `scripts/player.gd` keeps mechanics only (run, jump, stop). Jump feel (coyote time, buffering, variable height) belongs in a separate layer so the controller test keeps passing unchanged.
