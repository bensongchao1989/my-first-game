# Headless behaviour test for the athlete controller and the M1 loop (Godot 4.7).
#   godot --headless --path . --script res://tests/test_athlete.gd
# Drives real Input actions and steps physics frames: movement speed and clamping, the swing
# state machine's timings, contact quality, a whiff, then the whole M1 loop on main.tscn
# (serve -> machine returns -> whiff / hit / miss -> reset) and the playtest counter that
# tallies those returns (prototypes/m1-core-loop/BRIEF.md).
# Exit code 0 means every check passed, 1 means one failed (details on stderr). Counted, never
# a bare assert(): a failed assert would stop before quit() and the process would hang.
extends SceneTree

const SPEED := 7.0
var passed := 0
var failed := 0


func _initialize() -> void:
	await process_frame  # root is not inside the tree until the first frame
	await test_movement_and_clamp()
	await test_swing_timing_and_whiff()
	await test_contact_quality()
	await test_serve_hold_and_contact()
	await test_m1_loop()
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s" % label)


func near(actual: float, expected: float, tol: float, label: String) -> void:
	check(absf(actual - expected) <= tol, "%s: expected %s +-%s, got %s" % [label, expected, tol, actual])


func frames(n: int) -> void:
	for _i in n:
		await physics_frame


func tap(action: String) -> void:
	await physics_frame
	Input.action_press(action)
	await physics_frame
	Input.action_release(action)


# --- athlete alone ------------------------------------------------------------------------------

func _fresh_athlete(at: Vector3) -> Athlete:
	var a := Athlete.new()
	root.add_child(a)
	a.place_at(at)
	await physics_frame
	return a


func test_movement_and_clamp() -> void:
	var a := await _fresh_athlete(Vector3(0, 0, -7.0))
	await physics_frame
	Input.action_press("move_forward")
	await frames(60)
	check(a.position.z > -7.0 + 4.0, "forward input moves the athlete toward the net (z=%.2f)" % a.position.z)
	check(a.position.z < -0.3, "1 s of movement from the back line does not reach the net clamp yet")
	Input.action_release("move_forward")
	await frames(20)
	var stopped := a.position.z
	await frames(30)
	near(a.position.z, stopped, 0.01, "athlete stops when input is released")
	Input.action_press("move_forward")
	await frames(120)
	near(a.position.z, -0.3, 0.001, "athlete cannot cross the net (clamped to z = -0.3)")
	Input.action_release("move_forward")
	Input.action_press("move_back")
	await frames(180)
	near(a.position.z, -7.2, 0.001, "athlete stops 0.5 m behind the back line")
	Input.action_release("move_back")
	Input.action_press("move_right")
	await frames(180)
	# D is screen-right; the behind camera faces +Z, so screen-right is world -X
	near(a.position.x, -3.0, 0.001, "D moves to screen-right (world -X) and stops at the side limit")
	Input.action_release("move_right")
	Input.action_press("move_left")
	await frames(300)
	near(a.position.x, 3.0, 0.001, "A moves to screen-left (world +X) and stops at the side limit")
	Input.action_release("move_left")
	near(a.position.y, 0.0, 0.001, "athlete stays on the court plane")
	a.queue_free()
	await physics_frame


func test_swing_timing_and_whiff() -> void:
	var a := await _fresh_athlete(Vector3(0, 0, -3))
	var whiffs := [0]
	var count_whiff := func() -> void:
		whiffs[0] += 1
	a.whiffed.connect(count_whiff)
	a.start_swing()
	check(a.swing == Athlete.Swing.WINDUP, "swing starts in WINDUP")
	await frames(2)
	check(a.swing == Athlete.Swing.WINDUP, "still WINDUP after 2 frames")
	await frames(3)
	check(a.swing == Athlete.Swing.ACTIVE, "ACTIVE by frame 5 (WINDUP 0.06 s = 3.6 frames)")
	await frames(8)
	check(a.swing == Athlete.Swing.RECOVERY, "RECOVERY by frame 13 (ACTIVE 0.12 s = 7.2 frames)")
	check(whiffs[0] == 1, "a swing with no shuttle in reach whiffed once")
	a.start_swing()
	check(a.swing == Athlete.Swing.RECOVERY, "cannot start a second swing during RECOVERY")
	await frames(16)
	check(a.swing == Athlete.Swing.RECOVERY, "whiff recovery lasts 0.30 s (still RECOVERY at 16 frames)")
	await frames(6)
	check(a.swing == Athlete.Swing.NONE, "swing is NONE after 0.30 s of recovery")
	a.queue_free()
	await physics_frame


func test_contact_quality() -> void:
	var a := await _fresh_athlete(Vector3(0, 0, -3))
	var s := Shuttle.new()
	root.add_child(s)
	a.shuttle = s
	var got := {}
	var record := func(c: Vector3, q: float, _f: bool, _b: bool, _aim: int, serving: bool) -> void:
		got["c"] = c
		got["q"] = q
		got["serving"] = serving
	a.contacted.connect(record)
	# dead centre of the reach sphere, flying
	var centre: Vector3 = a.position + Athlete.REACH_CENTER
	s.launch_at(centre, Vector3.ZERO)
	await physics_frame
	a.start_swing()
	await frames(5)
	check(got.has("q"), "a shuttle in reach is hit during ACTIVE")
	if got.has("q"):
		near(got.q, 1.0, 0.01, "contact at the reach centre has quality 1.0")
		near(got.c.y, centre.y, 0.2, "contact point is the shuttle's position")
		check(got.serving == false, "a flying shuttle is not a serve")
	# edge of the reach sphere
	got.clear()
	a.place_at(Vector3(0, 0, -3))
	await frames(20)
	s.launch_at(a.position + Athlete.REACH_CENTER + Vector3(1.2, 0, 0), Vector3.ZERO)
	await physics_frame
	a.start_swing()
	await frames(5)
	check(got.has("q"), "a shuttle at the edge of reach is still hit")
	if got.has("q"):
		near(got.q, 0.63, 0.05, "edge contact quality ~0.6")
	# out of reach
	got.clear()
	a.place_at(Vector3(0, 0, -3))
	await frames(20)
	s.launch_at(a.position + Athlete.REACH_CENTER + Vector3(3.0, 0, 0), Vector3.ZERO)
	await physics_frame
	a.start_swing()
	await frames(5)
	check(not got.has("q"), "a shuttle 3 m away is not hit")
	a.queue_free()
	s.queue_free()
	await physics_frame


func test_serve_hold_and_contact() -> void:
	var a := await _fresh_athlete(Vector3(0, 0, -3))
	var s := Shuttle.new()
	root.add_child(s)
	a.shuttle = s
	a.serving = true
	s.hold_at(a.hand_position())
	check(s.state == Shuttle.State.HELD, "shuttle is HELD before the serve")
	var got := {}
	var record := func(c: Vector3, _q: float, _f: bool, _b: bool, _aim: int, serving: bool) -> void:
		got["serving"] = serving
		got["y"] = c.y
	a.contacted.connect(record)
	await tap("swing")
	await frames(5)
	check(got.get("serving", false) == true, "the first ACTIVE frame hits a held shuttle as a serve")
	if got.has("y"):
		near(got.y, 1.1, 0.05, "serve contact height is the hand height")
	check(a.serving == false, "serving flag clears after the serve")
	a.queue_free()
	s.queue_free()
	await physics_frame


# --- the whole M1 loop on the real scene ---------------------------------------------------------

func test_m1_loop() -> void:
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(3)
	var athlete: Athlete = main.athlete
	var shuttle: Shuttle = main.shuttle
	check(main.phase == main.Phase.SERVE, "main starts in SERVE")
	check(shuttle.state == Shuttle.State.HELD, "shuttle starts held in the hand")
	check(main.pt_returns == 0 and not main.pt_started, "playtest counter starts empty and idle")
	# serve: neutral = flick. Contact lands on the 5th frame after the press (4 WINDUP ticks
	# + the first ACTIVE tick), so look two frames later than that.
	await tap("swing")
	await frames(6)
	check(shuttle.state == Shuttle.State.FLYING, "serve launches the shuttle")
	check(main.last_shot == "serve_flick", "neutral serve is the flick (got %s)" % main.last_shot)
	check(main.pt_started, "playtest clock starts at the player's first input")
	await _until_landed(shuttle, 400)
	check(shuttle.state == Shuttle.State.LANDED, "serve lands")
	check(main.last_land.z > 0.0 and Court.in_bounds(main.last_land), "serve lands in the opponent's half in bounds (%s)" % main.last_land)
	near(main.last_error, 0.0, 0.001, "predicted landing equals the real landing")
	check(main.phase == main.Phase.WAIT and main._next == "machine", "machine is queued after a good serve")
	# machine returns; the player swings far too early (a whiff) and the shuttle lands
	await _until_flying(shuttle, 120)
	check(main.last_hitter == -1, "machine returned (%s)" % main.last_shot)
	check(main._pt_return_open, "playtest: an in-bounds machine return opens a trial")
	await tap("swing")
	await _until_landed(shuttle, 400)
	check(main.last_land.z < 0.0 and Court.in_bounds(main.last_land), "machine's shot lands in the player's half in bounds (%s)" % main.last_land)
	check(main.pt_returns == 1 and main.pt_whiff == 1 and main.pt_hit == 0,
		"playtest: an early swing that misses is a whiff (returns %d, whiff %d)" % [main.pt_returns, main.pt_whiff])
	check(main.pt_first_hit_at < 0.0, "playtest: the first-return clock keeps running after a whiff")
	await frames(int(1.3 * 60))
	check(main.phase == main.Phase.SERVE, "back to SERVE after the reset delay")
	check(shuttle.state == Shuttle.State.HELD, "shuttle is back in the hand")
	check(main.rally == 0, "rally counter reset")
	# serve short with W, and the player then hits the machine's return: swing when the
	# shuttle is near the reach centre, guided by the predicted landing. W is sampled at the
	# contact frame (design rule 2), so it stays held until after the contact.
	await physics_frame
	Input.action_press("move_forward")
	await tap("swing")
	await frames(6)
	Input.action_release("move_forward")
	check(main.last_shot == "serve_short", "W + swing serves short (got %s)" % main.last_shot)
	await _until_landed(shuttle, 400)
	await _until_flying(shuttle, 120)
	check(main.last_hitter == -1, "machine returned the short serve")
	var hit := await _run_to_and_swing(main, athlete, shuttle)
	check(hit, "player reached the machine's shot and hit it")
	if hit:
		check(main.last_hitter == 1, "player's contact launched a shot (%s)" % main.last_shot)
		check(shuttle.state == Shuttle.State.FLYING, "shuttle flying after the player's hit")
		check(main.pt_returns == 2 and main.pt_hit == 1 and main.pt_whiff == 1, "playtest: returning the machine's shot counts as a hit")
		check(main.pt_first_hit_at >= 0.0 and main.pt_first_hit_at <= main.FIRST_RETURN_LIMIT,
			"playtest: the first return hit stops the clock at %.1f s" % main.pt_first_hit_at)
		check(main.pt_log.size() == 1 and main.pt_log[0].begins_with("首发接起"), "playtest: the first return is logged")
	# the player's shot lands and the rally ends back at SERVE, whichever way it went
	await _until_phase(main, main.Phase.SERVE, 900)
	check(main.phase == main.Phase.SERVE, "back to SERVE after the rally")
	check(main.pt_hit == 1 and main.pt_whiff == 1 and not main._pt_return_open, "playtest: the tally is closed between rallies")
	# R resets the serve but keeps the tally
	await tap("restart")
	await frames(2)
	check(main.phase == main.Phase.SERVE and shuttle.state == Shuttle.State.HELD, "R goes back to SERVE")
	check(main.pt_returns >= 2 and main.pt_hit == 1, "playtest: R keeps the tally")
	# a return the player ignores is a miss
	var miss_before: int = main.pt_miss
	var returns_before: int = main.pt_returns
	await tap("swing")
	await frames(6)
	await _until_landed(shuttle, 400)
	await _until_flying(shuttle, 120)
	await _until_landed(shuttle, 400)
	check(main.pt_returns == returns_before + 1 and main.pt_miss == miss_before + 1,
		"playtest: a return the player ignores is a miss (returns %d, miss %d)" % [main.pt_returns, main.pt_miss])
	# block verdicts, driven directly: ten headless rallies would take a minute
	main.pt_block_hit = 7
	main.pt_block_whiff = 3
	main._pt_close_block()
	check(main.pt_blocks_done == 1 and main.pt_log[-1].ends_with("KEEP"), "playtest verdict: 7 hits of 10 is KEEP")
	main.pt_block_hit = 3
	main.pt_block_whiff = 0
	main._pt_close_block()
	check(main.pt_log[-1].ends_with("KILL"), "playtest verdict: 3 reached of 10 is KILL")
	main.pt_block_hit = 5
	main.pt_block_whiff = 4
	main._pt_close_block()
	check(main.pt_log[-1].ends_with("RETUNE"), "playtest verdict: reached but mistimed is RETUNE")
	check(main.pt_block_hit == 0 and main.pt_block_whiff == 0, "playtest: a closed block resets its tally")
	await frames(2)
	check("试玩采数" in main.hud_playtest.text and "KEEP" in main.hud_playtest.text, "playtest HUD shows the tally and the verdicts")
	main.queue_free()
	await physics_frame


func _until_phase(main: Node3D, p: int, max: int) -> void:
	for _i in max:
		if main.phase == p:
			return
		await physics_frame


func _until_landed(s: Shuttle, max: int) -> void:
	for _i in max:
		if s.state == Shuttle.State.LANDED:
			return
		await physics_frame


func _until_flying(s: Shuttle, max: int) -> void:
	for _i in max:
		if s.state == Shuttle.State.FLYING:
			return
		await physics_frame


## Steer the athlete toward the predicted landing spot and swing when the shuttle is
## about to enter the reach sphere. Returns true if the athlete's contact fired.
func _run_to_and_swing(main: Node3D, athlete: Athlete, shuttle: Shuttle) -> bool:
	var hit := [false]
	var cb := func(_c: Vector3, _q: float, _f: bool, _b: bool, _a: int, _s: bool) -> void: hit[0] = true
	athlete.contacted.connect(cb)
	var target: Vector3 = shuttle.predicted
	for _i in 600:
		if hit[0] or shuttle.state == Shuttle.State.LANDED:
			break
		var to := target - athlete.position
		to.y = 0.0
		if to.length() > 0.3:
			_move_toward(athlete, to)
		else:
			_release_all()
		var d := shuttle.global_position.distance_to(athlete.position + Athlete.REACH_CENTER)
		if d < 1.1 and shuttle.vel.y < 0.0 and not athlete.is_swinging():
			athlete.start_swing()
		await physics_frame
	_release_all()
	athlete.contacted.disconnect(cb)
	return hit[0]


func _move_toward(athlete: Athlete, to: Vector3) -> void:
	_release_all()
	# screen-left (A) is world +X for the player
	if to.x > 0.2:
		Input.action_press("move_left")
	elif to.x < -0.2:
		Input.action_press("move_right")
	if to.z > 0.2:
		Input.action_press("move_forward")
	elif to.z < -0.2:
		Input.action_press("move_back")


func _release_all() -> void:
	for a: String in ["move_left", "move_right", "move_forward", "move_back"]:
		Input.action_release(a)
