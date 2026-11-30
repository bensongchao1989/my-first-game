class_name Shots
extends RefCounted
## The shot table (GDD D-002, D-004, D-005): contact height x held direction -> shot, and the
## launch velocity for each shot, solved by ShuttlePhysics from a landing target plus an apex.
## Pure functions; tests/test_runner.gd checks every cell and every landing.
## Numbers mirror docs/features/shot-selection/design.md; change both together.

const HEAD_HEIGHT := 2.0      # m: at or above this, W gives a smash
const LOW_HEIGHT := 1.2       # m: below this, only lift / net are possible
const NEAR_NET_DIST := 3.0    # m from the net: nearer than this, W at shoulder/low is push/net
const AIM_X := 1.8            # m: landing x for a held A / D
const SMASH_V0_BASE := 36.0   # m/s at HEAD_HEIGHT
const SMASH_V0_PER_M := 30.0  # m/s extra per metre above HEAD_HEIGHT
const SMASH_V0_MAX := 65.0    # m/s
const APEX_RELAX := 0.3       # m added to the apex when the first solve hits the net
const POWER_MIN := 0.75       # speed factor at quality 0 (perfect = 1.0)
const AZIMUTH_MISS_DEG := 10.0  # degrees of spread at quality 0
const ELEVATION_MISS_DEG := 4.0

enum Shot { SMASH, DROP, CLEAR, DRIVE, PUSH, NET, LIFT, SERVE_SHORT, SERVE_LONG, SERVE_FLICK }

# Indexed by Shot; keep the enum order.
const NAMES: Array[String] = ["smash", "drop", "clear", "drive", "push", "net", "lift",
	"serve_short", "serve_long", "serve_flick"]
const TARGET_Z: Array[float] = [6.0, 1.5, 6.0, 5.0, 5.5, 1.2, 6.0, 2.3, 6.0, 4.8]
const APEX: Array[float] = [0.0, 2.5, 5.0, 2.2, 1.8, 1.7, 5.0, 1.8, 4.5, 2.0]


static func name(shot: Shot) -> String:
	return NAMES[shot]


## Distance into the opponent's half the shot aims at.
static func target_z(shot: Shot) -> float:
	return TARGET_Z[shot]


static func apex(shot: Shot) -> float:
	return APEX[shot]


## The table. `forward` = W held, `back` = S held, both sampled at contact.
static func select(height: float, dist_to_net: float, forward: bool, back: bool) -> Shot:
	var near := dist_to_net < NEAR_NET_DIST
	if back:
		return Shot.CLEAR if height >= LOW_HEIGHT else Shot.LIFT
	if forward:
		if height >= HEAD_HEIGHT:
			return Shot.SMASH
		if height >= LOW_HEIGHT:
			return Shot.PUSH if near else Shot.DROP
		return Shot.NET if near else Shot.LIFT
	return Shot.DRIVE if height >= LOW_HEIGHT else Shot.LIFT


static func select_serve(forward: bool, back: bool) -> Shot:
	if back:
		return Shot.SERVE_LONG
	if forward:
		return Shot.SERVE_SHORT
	return Shot.SERVE_FLICK


## World-space landing point. `side` is +1 for the athlete on -Z hitting toward +Z, -1 for the
## opponent; `aim` is -1 (A), 0, +1 (D) in the hitter's own left/right, which is also screen
## left/right from the behind camera. The hitter's left is +X * side, hence the minus.
static func target_for(shot: Shot, aim: int, side: float) -> Vector3:
	return Vector3(-float(aim) * AIM_X * side, 0.0, side * target_z(shot))


## Quality 0.6..1.0 perturbs the solved velocity: slower, and spread in azimuth and elevation.
static func apply_quality(vel: Vector3, quality: float, rng: RandomNumberGenerator) -> Vector3:
	var miss := clampf(1.0 - quality, 0.0, 1.0)
	var azim := deg_to_rad(rng.randf_range(-AZIMUTH_MISS_DEG, AZIMUTH_MISS_DEG) * miss)
	var elev := deg_to_rad(rng.randf_range(-ELEVATION_MISS_DEG, ELEVATION_MISS_DEG) * miss)
	var v := vel.rotated(Vector3.UP, azim)
	var axis := Vector3.UP.cross(v)
	if axis.length() > 0.001:
		v = v.rotated(axis.normalized(), elev)
	return v * (POWER_MIN + (1.0 - POWER_MIN) * quality)


## Full launch for a rally shot. Returns {vel, shot, landing, net_hit, ok}.
static func launch(contact: Vector3, shot: Shot, aim: int, side: float, quality: float,
		rng: RandomNumberGenerator, dt: float = 1.0 / 60.0) -> Dictionary:
	var target := target_for(shot, aim, side)
	var solved: Dictionary
	if shot == Shot.SMASH:
		var v0 := minf(SMASH_V0_BASE + SMASH_V0_PER_M * (contact.y - HEAD_HEIGHT), SMASH_V0_MAX)
		solved = ShuttlePhysics.solve_smash(contact, target, v0, dt)
	else:
		solved = ShuttlePhysics.solve_shot(contact, target, apex(shot), dt)
		if bool(solved.net_hit):
			solved = ShuttlePhysics.solve_shot(contact, target, apex(shot) + APEX_RELAX, dt)
	var vel: Vector3 = apply_quality(solved.vel, quality, rng)
	return {"vel": vel, "shot": shot, "landing": solved.landing, "net_hit": solved.net_hit,
		"ok": solved.ok}
