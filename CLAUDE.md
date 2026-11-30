# High Point — Godot 4.7 behind-the-back badminton (M1 greybox)

## Commands

- Run game: `godot --path .`
- Import (fresh checkout, before any test): `godot --headless --path . --import`
- Physics / shot table / scenes tests: `godot --headless --path . --script res://tests/test_runner.gd` → exit 1 on failure
- Athlete behaviour + whole M1 loop (drives real Input actions, ~40 s): `godot --headless --path . --script res://tests/test_athlete.gd`
- Compile check every script: `godot --headless --path . --script ~/.claude/plugins/cache/awesome-gamedev-agent-skills/godot/*/skills/godot/godot-gdscript/assets/check_scripts_compile.gd`
- Smoke-run the main scene and grep for errors (exit code stays 0 after runtime errors):
  `godot --headless --path . --quit-after 300 res://scenes/main.tscn > run.log 2>&1; grep -nE "SCRIPT ERROR|^ERROR:" run.log`
- See a frame without the editor (opens a window briefly): `godot --path . --rendering-driver opengl3 --write-movie /tmp/shots/f.png --quit-after 3 res://scenes/main.tscn`
- Design docs checker: `python3 ~/.claude/plugins/cache/awesome-gamedev-agent-skills/workflows/*/skills/workflows/game-docs/scripts/check_docs.py docs`

## Layout

- `docs/GDD.md` — one-page design doc: pillars, core loop, court coordinates, feature index, decisions D-001…. `docs/features/<slug>/design.md` holds each feature's numbers; `implementation.md` / `testing.md` describe the code as it is. Keep numbers in sync: a tuning constant in code has a row in `design.md`.
- `scenes/main.tscn` — the only scene: Camera3D, sun, HUD labels. Court, shuttle and athlete are built in code from their `class_name` scripts (`new()`), so tests instantiate them without a `.tscn`.
- `scripts/shuttle_physics.gd` — pure shuttle flight math (`ShuttlePhysics`): integrator, net/ground, `predict_landing`, `solve_shot`, `solve_smash`. No nodes.
- `scripts/shots.gd` — pure shot table and launch (`Shots`): height × direction → shot, target point, quality perturbation.
- `scripts/shuttle.gd` — `Shuttle` node: steps `ShuttlePhysics` each physics frame, landing ring, shadow, signals `landed` / `hit_net`.
- `scripts/athlete.gd` — `Athlete` (CharacterBody3D): movement with clamp, swing state machine, reach sphere, `contacted` signal. Knows nothing about shots.
- `scripts/court.gd` — `Court`: greybox meshes at real singles size and `in_bounds()`.
- `scripts/main.gd` — M1 loop: serve → machine returns from where the shuttle landed → reset. Debug HUD values live here.
- `tests/` — `SceneTree` runners only. `test_runner.gd` = pure logic + scene loads; `test_athlete.gd` = behaviour with real `Input.action_press`.
- `prototypes/m1-core-loop/BRIEF.md` — the question M1 answers and its keep/kill signals.

## Conventions

- Godot 4.7, GDScript with static typing, GL Compatibility, 3D (`Node3D`, `CharacterBody3D`).
- The shuttle is never a `RigidBody3D`: `ShuttlePhysics` integrates it (D-006) so the landing prediction and the flight are the same code and tests are deterministic.
- Shots are defined by landing target + apex and solved at contact (`solve_shot`), never by a fixed speed/angle table (D-005).
- Input goes through Input Map actions defined in `project.godot` (`move_left/right/forward/back`, `swing`, `restart`, `pause`), never raw key codes in scripts. The athlete samples held directions at the contact frame, not the key press.
- The camera faces +Z from behind the player, so **screen-left is world +X**: A moves to +X and `Shots.target_for()` negates `aim`. Keep both in step; `test_aim_follows_screen_left_right` and the A/D clamp check guard it.
- Pure logic (`ShuttlePhysics`, `Shots`) is `RefCounted` with static functions and no node access; node scripts only wire it to the tree.
- Godot's exit code only reflects what a runner passes to `quit()`. Tests count failures and call `quit(1)`; never use bare `assert()` in tests.
- Keep tests headless-safe: no window, no audio, `await physics_frame` to step; free nodes you create. A swing contacts on the 5th physics frame after the press (4 WINDUP ticks + first ACTIVE tick).
- `.godot/` is gitignored; commit `*.uid` files the editor creates.
- Tunables sit as named constants at the top of each script and mirror the matching `design.md` table.
