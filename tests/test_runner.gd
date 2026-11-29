# Project-level headless tests (Godot 4.7). Run from the project folder:
#   godot --headless --path . --script res://tests/test_runner.gd
# Exit code is 1 if any check fails, 0 otherwise. Godot's exit code only reflects what this
# runner passes to quit(), so never fail a test with a bare assert(): count it and let the
# loop call quit(1).
#
# Add a test as `func test_<name>() -> bool`, return `true` on its last line (a runtime error
# returns null instead, which the loop counts as a failure), and list it in TESTS.
# Tests may `await` (the loop uses `await call(t)`).
extends SceneTree

const TESTS: Array[String] = [
	"test_icon_loads",
	"test_step_matches_simulate",
	"test_terminal_velocity",
	"test_predict_landing_matches_actual",
	"test_net_hit_stays_on_hitter_side",
	"test_clean_pass_over_net",
	"test_shot_table",
	"test_serve_table",
	"test_aim_follows_screen_left_right",
	"test_quality_scales_speed",
	"test_every_shot_lands_in_target",
	"test_smash_needs_height",
	"test_solver_cost",
]

const DT := 1.0 / 60.0

var passed := 0
var failed := 0


func _initialize() -> void:
	await process_frame  # root is not inside the tree until the first frame
	for t: String in TESTS:
		if await call(t) != true:
			failed += 1
			push_error("FAIL %s: did not finish (runtime error?)" % t)
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s: expected %s, got %s" % [label, expected, actual])


func assert_near(actual: float, expected: float, tol: float, label: String) -> void:
	if absf(actual - expected) <= tol:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s: expected %s +-%s, got %s" % [label, expected, tol, actual])


func assert_true(cond: bool, label: String) -> void:
	assert_eq(cond, true, label)


func test_icon_loads() -> bool:
	assert_eq(load("res://icon.svg") != null, true, "icon loads")
	return true


func test_step_matches_simulate() -> bool:
	var start := Vector3(0, 2.3, -5.5)
	var vel := Vector3(0, 9.9, 13.4)
	var sim: Dictionary = ShuttlePhysics.simulate(start, vel, DT)
	var pos := start
	var v := vel
	var steps := 0
	var net_hits := 0
	while steps < 600:
		var r: Dictionary = ShuttlePhysics.step(pos, v, DT)
		pos = r.pos
		v = r.vel
		net_hits += 1 if r.net_hit else 0
		steps += 1
		if r.landed:
			break
	assert_near(steps * DT, float(sim.time), DT * 1.01, "step count matches simulate time")
	assert_near(pos.distance_to(sim.pos), 0.0, 1e-4, "stepped landing equals simulated landing")
	assert_eq(net_hits > 0, bool(sim.net_hit), "net flag agrees between step and simulate")
	return true


func test_terminal_velocity() -> bool:
	var r: Dictionary = ShuttlePhysics.simulate(Vector3(0, 40, 0), Vector3.ZERO, DT)
	var v: Vector3 = r.vel
	# the last step's downward speed approaches sqrt(g / k) = 9.9 m/s
	assert_near(-v.y, 9.9, 0.15, "falling shuttle reaches terminal speed")
	return true


func test_predict_landing_matches_actual() -> bool:
	var start := Vector3(0.5, 2.3, -5.0)
	var vel := Vector3(-1.0, 11.0, 14.0)
	var actual: Dictionary = ShuttlePhysics.simulate(start, vel, DT)
	var same: Dictionary = ShuttlePhysics.predict_landing(start, vel, DT)
	assert_near((same.pos as Vector3).distance_to(actual.pos), 0.0, 1e-4,
		"prediction at the physics step is exact")
	# 1/30 s diverges from the 60 Hz flight by ~0.3 m over a clear, so prediction runs at the
	# physics step (design.md History, 2026-11-29). Printed for the record, not asserted.
	var coarse: Dictionary = ShuttlePhysics.predict_landing(start, vel, 1.0 / 30.0)
	print("  predict at 1/30 s would err %.3f m (not used)" % (coarse.pos as Vector3).distance_to(actual.pos))
	return true


func test_net_hit_stays_on_hitter_side() -> bool:
	var r: Dictionary = ShuttlePhysics.simulate(Vector3(0, 1.2, -3.0), Vector3(0, 0.5, 15.0), DT)
	assert_eq(bool(r.net_hit), true, "flat shot from 1.2 m hits the net")
	assert_true(r.pos.z < 0.0, "shuttle that hit the net lands on the hitter's side")
	return true


func test_clean_pass_over_net() -> bool:
	var r: Dictionary = ShuttlePhysics.simulate(Vector3(0, 2.3, -5.5), Vector3(0, 10.0, 12.0), DT)
	assert_eq(bool(r.net_hit), false, "high clear clears the net")
	assert_true(r.pos.z > 0.0, "clear lands in the opponent's half")
	return true


func test_shot_table() -> bool:
	var cells: Array = [
		# height, dist_to_net, forward, back, expected
		[2.4, 5.5, true, false, Shots.Shot.SMASH],
		[2.4, 5.5, false, true, Shots.Shot.CLEAR],
		[2.4, 5.5, false, false, Shots.Shot.DRIVE],
		[1.8, 5.5, true, false, Shots.Shot.DROP],
		[1.8, 2.0, true, false, Shots.Shot.PUSH],
		[1.8, 5.5, false, true, Shots.Shot.CLEAR],
		[1.8, 5.5, false, false, Shots.Shot.DRIVE],
		[0.8, 2.0, true, false, Shots.Shot.NET],
		[0.8, 5.5, true, false, Shots.Shot.LIFT],
		[0.8, 5.5, false, true, Shots.Shot.LIFT],
		[0.8, 5.5, false, false, Shots.Shot.LIFT],
		[2.0, 5.5, true, false, Shots.Shot.SMASH],
		[1.99, 5.5, true, false, Shots.Shot.DROP],
		[1.2, 2.9, true, false, Shots.Shot.PUSH],
		[1.19, 2.9, true, false, Shots.Shot.NET],
	]
	for c: Array in cells:
		var got: Shots.Shot = Shots.select(c[0], c[1], c[2], c[3])
		assert_eq(got, c[4], "select(h=%s d=%s W=%s S=%s)" % [c[0], c[1], c[2], c[3]])
	return true


func test_serve_table() -> bool:
	assert_eq(Shots.select_serve(true, false), Shots.Shot.SERVE_SHORT, "W serves short")
	assert_eq(Shots.select_serve(false, true), Shots.Shot.SERVE_LONG, "S serves long")
	assert_eq(Shots.select_serve(false, false), Shots.Shot.SERVE_FLICK, "neutral serves flick")
	return true


## The behind camera faces the same way as the athlete, so screen-left is the athlete's left,
## which is world +X for the player (side +1) and world -X for the opponent (side -1).
func test_aim_follows_screen_left_right() -> bool:
	near_vec_x(Shots.target_for(Shots.Shot.CLEAR, -1, 1.0), 1.8, "player: A aims screen-left (+X)")
	near_vec_x(Shots.target_for(Shots.Shot.CLEAR, 1, 1.0), -1.8, "player: D aims screen-right (-X)")
	near_vec_x(Shots.target_for(Shots.Shot.CLEAR, 0, 1.0), 0.0, "player: no aim is centre")
	near_vec_x(Shots.target_for(Shots.Shot.CLEAR, -1, -1.0), -1.8, "opponent: their left is world -X")
	near_vec_x(Shots.target_for(Shots.Shot.CLEAR, 1, -1.0), 1.8, "opponent: their right is world +X")
	return true


func near_vec_x(v: Vector3, expected: float, label: String) -> void:
	assert_near(v.x, expected, 1e-4, label)


func test_quality_scales_speed() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var v := Vector3(0, 10, 12)
	var perfect: Vector3 = Shots.apply_quality(v, 1.0, rng)
	assert_near(perfect.length(), v.length(), 1e-4, "quality 1.0 keeps the speed")
	assert_near(perfect.angle_to(v), 0.0, 1e-4, "quality 1.0 adds no spread")
	var poor: Vector3 = Shots.apply_quality(v, 0.6, rng)
	assert_near(poor.length(), v.length() * 0.9, 1e-4, "quality 0.6 keeps 90% of the speed")
	return true


# Reference contact points from docs/features/shot-selection/design.md.
const CASES: Array = [
	# shot, contact, aim
	[Shots.Shot.SMASH, Vector3(0, 2.4, -5.5), 0],
	[Shots.Shot.DROP, Vector3(0, 1.6, -5.5), 0],
	[Shots.Shot.CLEAR, Vector3(0, 2.3, -5.5), 0],
	[Shots.Shot.DRIVE, Vector3(0, 2.2, -4.0), 0],
	[Shots.Shot.PUSH, Vector3(0, 1.5, -1.8), 0],
	[Shots.Shot.NET, Vector3(0, 0.6, -1.0), 0],
	[Shots.Shot.LIFT, Vector3(0, 0.5, -5.5), 0],
	[Shots.Shot.SERVE_SHORT, Vector3(0, 1.1, -3.0), 0],
	[Shots.Shot.SERVE_LONG, Vector3(0, 1.1, -3.0), 0],
	[Shots.Shot.SERVE_FLICK, Vector3(0, 1.1, -3.0), 0],
	[Shots.Shot.CLEAR, Vector3(1.0, 2.3, -5.5), 1],
	[Shots.Shot.DROP, Vector3(-1.0, 1.6, -4.0), -1],
]


func test_every_shot_lands_in_target() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for c: Array in CASES:
		var shot: Shots.Shot = c[0]
		var contact: Vector3 = c[1]
		var aim: int = c[2]
		var r: Dictionary = Shots.launch(contact, shot, aim, 1.0, 1.0, rng, DT)
		var target: Vector3 = Shots.target_for(shot, aim, 1.0)
		var landing: Vector3 = r.landing
		var flat := landing - target
		flat.y = 0.0
		var err := flat.length()
		var label := "%s from %s aim %+d" % [Shots.name(shot), contact, aim]
		assert_eq(bool(r.net_hit), false, "%s clears the net" % label)
		assert_true(err < 0.05, "%s lands within 0.05 m of target (err %.3f)" % [label, err])
		var vel: Vector3 = r.vel
		var sim: Dictionary = ShuttlePhysics.simulate(contact, vel, DT)
		if shot != Shots.Shot.SMASH:
			var want: float = maxf(Shots.apex(shot), contact.y + ShuttlePhysics.APEX_MIN_RISE)
			assert_near(float(sim.apex), want, 0.08, "%s apex" % label)
		print("  %-12s v0=%5.1f m/s elev=%+5.1f deg  lands (%+.2f, %.2f)  t=%.2fs  apex=%.2f  err=%.3f" % [
			Shots.name(shot), vel.length(), rad_to_deg(asin(vel.y / vel.length())),
			landing.x, landing.z, float(sim.time), float(sim.apex), err])
	return true


func test_smash_needs_height() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var low: Dictionary = Shots.launch(Vector3(0, 1.6, -5.5), Shots.Shot.SMASH, 0, 1.0, 1.0, rng, DT)
	assert_eq(bool(low.net_hit), true, "smash from 1.6 m in the rear court hits the net")
	var high: Dictionary = Shots.launch(Vector3(0, 2.8, -5.5), Shots.Shot.SMASH, 0, 1.0, 1.0, rng, DT)
	assert_eq(bool(high.net_hit), false, "smash from 2.8 m clears the net")
	assert_true((high.vel as Vector3).length() > (low.vel as Vector3).length(),
		"higher contact smashes faster")
	return true


func test_solver_cost() -> bool:
	var t0 := Time.get_ticks_msec()
	for _i in 5:
		Shots.launch(Vector3(0, 2.3, -5.5), Shots.Shot.CLEAR, 0, 1.0, 1.0,
			RandomNumberGenerator.new(), DT)
	var per := float(Time.get_ticks_msec() - t0) / 5.0
	print("  solve_shot: %.1f ms per call" % per)
	assert_true(per < 40.0, "one clear solve under 40 ms (got %.1f)" % per)
	return true
