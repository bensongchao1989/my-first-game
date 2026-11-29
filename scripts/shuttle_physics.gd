class_name ShuttlePhysics
extends RefCounted
## Shuttle flight math shared by the live shuttle, the landing marker and the shot solver
## (GDD D-005, D-006). Pure functions, no nodes, so tests/test_runner.gd proves them headlessly.
## Metres and seconds. The player's half is -Z, the opponent's +Z, the net plane is Z = 0.
## Tunables mirror docs/features/shuttle-physics/design.md; change both together.

const GRAVITY := 9.81          # m/s^2
const DRAG := 0.10             # 1/m, quadratic drag; terminal speed sqrt(g / k) = 9.9 m/s
const NET_HEIGHT := 1.55       # m
const NET_HALF_WIDTH := 3.05   # m
const NET_RESTITUTION := 0.15  # vz kept (reversed) after a net hit
const NET_TANGENT_DAMP := 0.3  # vx kept after a net hit
const NET_NUDGE := 0.01        # m: shuttle placed back on its own side after a net hit
const GROUND_Y := 0.03         # m: at or below this the shuttle has landed
const MAX_STEPS := 600         # 10 s at 60 Hz
const APEX_MIN_RISE := 0.1     # m: an apex target never sits below contact + this
const SMASH_MAX_ELEV := 0.0    # deg: a smash never goes up; lower contact = flatter or into the net


## One semi-implicit Euler step for the live shuttle. Returns
## {pos: Vector3, vel: Vector3, net_hit: bool, landed: bool}.
static func step(pos: Vector3, vel: Vector3, dt: float) -> Dictionary:
	var speed: float = vel.length()
	var k: float = DRAG * speed
	var v := Vector3(
		vel.x - k * vel.x * dt,
		vel.y - (GRAVITY + k * vel.y) * dt,
		vel.z - k * vel.z * dt
	)
	var p := pos + v * dt
	var net_hit := false
	var crossed := _crossing(pos, p)
	if crossed >= 0.0:
		var y_net: float = pos.y + (p.y - pos.y) * crossed
		var x_net: float = pos.x + (p.x - pos.x) * crossed
		if y_net < NET_HEIGHT and absf(x_net) <= NET_HALF_WIDTH:
			net_hit = true
			var side := signf(vel.z)  # direction of travel before the bounce
			v.z = -v.z * NET_RESTITUTION
			v.x *= NET_TANGENT_DAMP
			p = Vector3(x_net, y_net, -side * NET_NUDGE)
	var landed := p.y <= GROUND_Y
	if landed:
		var f := 1.0 if is_zero_approx(p.y - pos.y) else (GROUND_Y - pos.y) / (p.y - pos.y)
		p = Vector3(pos.x + (p.x - pos.x) * f, GROUND_Y, pos.z + (p.z - pos.z) * f)
	return {"pos": p, "vel": v, "net_hit": net_hit, "landed": landed}


## Fraction (0..1) along pos->p at which the step crosses Z = 0, or -1 if it does not.
static func _crossing(pos: Vector3, p: Vector3) -> float:
	var dz := p.z - pos.z
	if is_zero_approx(dz):
		return -1.0
	var f := (0.0 - pos.z) / dz
	if f < 0.0 or f > 1.0:
		return -1.0
	return f


## Integrate until the shuttle lands (or max_steps). Returns
## {pos, vel, time, apex, net_hit}. `with_net = false` flies through the net plane, which the
## solver uses so its distance search stays monotonic; it then re-runs with the net to learn
## whether the shot actually clears.
static func simulate(pos: Vector3, vel: Vector3, dt: float, max_steps: int = MAX_STEPS,
		with_net: bool = true) -> Dictionary:
	var px := pos.x
	var py := pos.y
	var pz := pos.z
	var vx := vel.x
	var vy := vel.y
	var vz := vel.z
	var apex := py
	var net_hit := false
	var t := 0.0
	var i := 0
	while i < max_steps:
		var speed: float = sqrt(vx * vx + vy * vy + vz * vz)
		var k: float = DRAG * speed
		vx -= k * vx * dt
		vy -= (GRAVITY + k * vy) * dt
		vz -= k * vz * dt
		var prev_x := px
		var prev_y := py
		var prev_z := pz
		px += vx * dt
		py += vy * dt
		pz += vz * dt
		t += dt
		if py > apex:
			apex = py
		if with_net:
			var dz := pz - prev_z
			if not is_zero_approx(dz):
				var f := (0.0 - prev_z) / dz
				if f >= 0.0 and f <= 1.0:
					var y_net: float = prev_y + (py - prev_y) * f
					var x_net: float = prev_x + (px - prev_x) * f
					if y_net < NET_HEIGHT and absf(x_net) <= NET_HALF_WIDTH:
						net_hit = true
						var side := signf(vz)
						vz = -vz * NET_RESTITUTION
						vx *= NET_TANGENT_DAMP
						px = x_net
						py = y_net
						pz = -side * NET_NUDGE
		if py <= GROUND_Y:
			var dy := py - prev_y
			var g := 1.0 if is_zero_approx(dy) else (GROUND_Y - prev_y) / dy
			px = prev_x + (px - prev_x) * g
			pz = prev_z + (pz - prev_z) * g
			py = GROUND_Y
			break
		i += 1
	return {"pos": Vector3(px, py, pz), "vel": Vector3(vx, vy, vz), "time": t, "apex": apex,
		"net_hit": net_hit}


## Where a shuttle launched now will land, with the net. Same integrator as the live shuttle,
## so the marker and the real landing agree.
static func predict_landing(pos: Vector3, vel: Vector3, dt: float = 1.0 / 60.0) -> Dictionary:
	return simulate(pos, vel, dt)


static func _launch_vel(dir: Vector3, elev: float, v0: float) -> Vector3:
	return dir * (v0 * cos(elev)) + Vector3.UP * (v0 * sin(elev))


## Bisection on v0 so the free flight (no net) covers `dist` horizontally.
static func _speed_for_distance(contact: Vector3, dir: Vector3, elev: float, dist: float,
		dt: float, v_lo: float, v_hi: float, iterations: int) -> float:
	var lo := v_lo
	var hi := v_hi
	for _i in iterations:
		var mid := 0.5 * (lo + hi)
		var r := simulate(contact, _launch_vel(dir, elev, mid), dt, MAX_STEPS, false)
		var travelled: Vector3 = r.pos - contact
		travelled.y = 0.0
		if travelled.length() < dist:
			lo = mid
		else:
			hi = mid
	return 0.5 * (lo + hi)


## Solve the launch velocity that lands on `target` with the trajectory's apex at `apex_target`.
## Outer bisection on elevation (apex), inner on speed (distance), both without the net;
## the final check flies with the net. Returns {vel, landing, apex, net_hit, ok}.
static func solve_shot(contact: Vector3, target: Vector3, apex_target: float,
		dt: float = 1.0 / 60.0) -> Dictionary:
	var flat := target - contact
	flat.y = 0.0
	var dist := flat.length()
	if dist < 0.01:
		return {"vel": Vector3.ZERO, "landing": contact, "apex": contact.y, "net_hit": false,
			"ok": false}
	var dir := flat / dist
	apex_target = maxf(apex_target, contact.y + APEX_MIN_RISE)
	var lo := deg_to_rad(-60.0)
	var hi := deg_to_rad(85.0)
	var vel := Vector3.ZERO
	for _i in 16:
		var mid := 0.5 * (lo + hi)
		var v0 := _speed_for_distance(contact, dir, mid, dist, dt, 0.5, 90.0, 14)
		vel = _launch_vel(dir, mid, v0)
		var r := simulate(contact, vel, dt, MAX_STEPS, false)
		if float(r.apex) < apex_target:
			lo = mid
		else:
			hi = mid
	var real := simulate(contact, vel, dt)
	return {"vel": vel, "landing": real.pos, "apex": real.apex, "net_hit": real.net_hit,
		"ok": not bool(real.net_hit) and (real.pos as Vector3).distance_to(target) < 0.1}


## Solve the smash: fixed speed, elevation chosen so the free flight covers the distance to
## `target`. No net constraint on purpose: if the trajectory cannot clear the net at this
## speed, the shuttle is launched anyway and hits it (GDD shot-selection rule 8).
static func solve_smash(contact: Vector3, target: Vector3, v0: float,
		dt: float = 1.0 / 60.0) -> Dictionary:
	var flat := target - contact
	flat.y = 0.0
	var dist := flat.length()
	if dist < 0.01:
		return {"vel": Vector3.ZERO, "landing": contact, "apex": contact.y, "net_hit": false,
			"ok": false}
	var dir := flat / dist
	var lo := deg_to_rad(-50.0)
	var hi := deg_to_rad(SMASH_MAX_ELEV)
	var vel := Vector3.ZERO
	for _i in 20:
		var mid := 0.5 * (lo + hi)
		vel = _launch_vel(dir, mid, v0)
		var r := simulate(contact, vel, dt, MAX_STEPS, false)
		var travelled: Vector3 = r.pos - contact
		travelled.y = 0.0
		if travelled.length() < dist:
			lo = mid
		else:
			hi = mid
	var real := simulate(contact, vel, dt)
	return {"vel": vel, "landing": real.pos, "apex": real.apex, "net_hit": real.net_hit,
		"ok": not bool(real.net_hit)}
