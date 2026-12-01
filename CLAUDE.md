# High Point — Godot 4.7 badminton, courtside camera (branch `proto-side-view`: the M1 greybox as a spectator at the side of the hall sees it)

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
- `scripts/athlete.gd` — `Athlete` (CharacterBody3D): eight-way movement on the court plane with clamps, swing state machine, reach sphere, `contacted` signal. `player` 1/2 picks the Input Map set. Knows nothing about shots.
- `scripts/court.gd` — `Court`: greybox plane court at real singles size (lines, net, posts) and `in_bounds()`. Unchanged from `main`.
- `scripts/main.gd` — the loop in two modes: `two_player` true = P1 vs P2 on one keyboard (score, point winner serves); false = the M1 machine returning from where the shuttle landed, with the playtest counter. Debug HUD values live here.
- `tests/` — `SceneTree` runners only. `test_runner.gd` = pure logic + scene loads; `test_athlete.gd` = behaviour with real `Input.action_press`, both modes, both players' key mappings.
- `prototypes/side-view/BRIEF.md` — the question this branch answers (does the courtside camera fix the learning curve?), the camera/input mapping table, keep/kill signals and the comparison playtest. `prototypes/m1-core-loop/BRIEF.md` is the behind-view original.

## Conventions

- Godot 4.7, GDScript with static typing, GL Compatibility, 3D (`Node3D`, `CharacterBody3D`).
- The shuttle is never a `RigidBody3D`: `ShuttlePhysics` integrates it (D-006) so the landing prediction and the flight are the same code and tests are deterministic.
- Shots are defined by landing target + apex and solved at contact (`solve_shot`), never by a fixed speed/angle table (D-005).
- Input goes through Input Map actions defined in `project.godot` (`move_left/right/forward/back` = WASD only, `swing`, `p2_left/right/forward/back` = arrows, `p2_swing`, `restart`, `pause`), never raw key codes in scripts. P1 does not own the arrow keys: they are P2's, so two players can share one keyboard. The athlete samples the held directions at the contact frame, not the key press.
- The camera is a perspective courtside camera on the net's centre line (11 m past the side line, 5 m up, facing the net squarely, fov 45): the two halves are exactly symmetric, which 2P fairness requires. Any yaw off that line shows the net as a plane but brings one half closer — rejected as unfair to P2. For both athletes **screen-right is roughly world +Z and screen-up (away from the camera) roughly world +X**: a direction key moves with no `side` flip. The shot table keeps its behind-view meaning relative to the hitter: "toward the net" is the key that runs at the net (D for P1, ← for P2; `toward = iv.x × side`), "away" the opposite, and the depth keys aim left / right (screen-up is P1's left, P2's right; `aim = ±1` by `iv.y × side`). `Shots.target_for()` is untouched and still negates `aim`. `test_contact_directions` guards this mapping for both players; `test_aim_follows_screen_left_right` guards the pure function.
- Camera moves are judged by rendering a frame (CLAUDE "Commands": `--write-movie`, or a throwaway SceneTree script that saves `get_viewport().get_texture().get_image()`): both baselines must stay in frame, the far-side clear apex (5 m) under the top hint, and in 2P no HUD over either half (`hud_debug` and `hud_playtest` are hidden when `two_player`). Ortho, a closer/lower position and a yawed corner position were tried and rejected (BRIEF "机位与输入映射").
- Physics, the shot table, the court, the shuttle and `test_runner.gd` are untouched by the camera change: the experiment moves one variable, the camera. Keep it that way until the BRIEF's RESULT says KEEP.
- Pure logic (`ShuttlePhysics`, `Shots`) is `RefCounted` with static functions and no node access; node scripts only wire it to the tree.
- Godot's exit code only reflects what a runner passes to `quit()`. Tests count failures and call `quit(1)`; never use bare `assert()` in tests.
- Keep tests headless-safe: no window, no audio, `await physics_frame` to step; free nodes you create. A swing contacts on the 5th physics frame after the press (4 WINDUP ticks + first ACTIVE tick).
- `.godot/` is gitignored; commit `*.uid` files the editor creates.
- Tunables sit as named constants at the top of each script and mirror the matching `design.md` table.
