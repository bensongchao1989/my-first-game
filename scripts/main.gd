extends Node3D
## M1 greybox (GDD Milestones M1): one athlete, one shuttle, and a "machine" that returns
## every shot from where it landed. No AI movement and no scoring; this exists to answer
## the brief in prototypes/m1-core-loop/BRIEF.md: can a player read the landing ring in the
## behind view, and do the shots feel like badminton? The HUD also carries the brief's
## playtest counter (PLAYTEST_* below) so a session is read off the screen, not hand-counted.

const SERVE_POS := Vector3(0, 0, -3.0)
const CAMERA_FOLLOW := 0.3      # camera x follows the athlete x by this factor
const CAMERA_LERP := 5.0        # 1/s
const MACHINE_HEIGHT := 1.4     # m: the machine "catches" the shuttle at this height
const MACHINE_DELAY := 0.6      # s after a good landing before the machine returns
const RESET_DELAY := 1.2        # s after a point before the next serve
const MACHINE_QUALITY := 0.9
const MACHINE_SHOTS: Array[Shots.Shot] = [Shots.Shot.CLEAR, Shots.Shot.DROP, Shots.Shot.DRIVE]

## Playtest counter for the BRIEF's KEEP / RETUNE / KILL numbers. Measurement only, never
## game state. The 60 s clock starts at the player's first input (not at scene load, so the
## observer's hand-over does not count) and stops at the first machine return the player
## hits. Machine returns are tallied in blocks of PLAYTEST_BLOCK. R resets the serve but
## keeps the tally: a player leaning on R cannot wipe a session.
const PLAYTEST_BLOCK := 10          # counted machine returns per block (BRIEF: 10 次)
const FIRST_RETURN_LIMIT := 60.0    # s to serve and return the machine's first shot
const PLAYTEST_KEEP := 7            # hits in a block to KEEP
const PLAYTEST_KILL_BELOW := 4      # reached (hit or whiff) below this is KILL, else RETUNE

enum Phase { SERVE, RALLY, WAIT }

var phase: Phase = Phase.SERVE
var last_hitter := 0            # +1 player, -1 machine
var last_shot := ""
var last_quality := 0.0
var last_contact := Vector3.ZERO
var last_pred := Vector3.ZERO
var last_land := Vector3.ZERO
var last_error := 0.0
var rally := 0
var rng := RandomNumberGenerator.new()

# --- playtest counter (see PLAYTEST_* above) ---
var pt_started := false              # the player has touched a control: the clock runs
var pt_clock := 0.0                  # s since the first input, frozen at the first return hit
var pt_first_hit_at := -1.0          # pt_clock at the first machine return the player hit
var pt_returns := 0                  # counted machine returns
var pt_hit := 0                      # ... the player contacted
var pt_whiff := 0                    # ... the player swung and missed
var pt_miss := 0                     # ... the player never swung
var pt_skipped := 0                  # machine shots landing out or in the net: not a trial
var pt_block_hit := 0                # hits in the current block
var pt_block_whiff := 0              # whiffs in the current block
var pt_blocks_done := 0
var pt_log: Array[String] = []       # first-return line, then one line per completed block
var pt_last := "—"                   # how the last machine return ended, for the HUD
var _pt_return_open := false         # a counted machine return is in flight
var _pt_swung := false               # the player has swung at it

var _timer := 0.0
var _next := ""                 # "serve" or "machine" when phase is WAIT

@onready var camera: Camera3D = $Camera3D
@onready var hud_debug: Label = $HUD/Debug
@onready var hud_msg: Label = $HUD/Message
@onready var hud_playtest: Label = $HUD/Playtest

var court: Court
var athlete: Athlete
var shuttle: Shuttle


func _ready() -> void:
	_setup_environment()
	rng.seed = 20261129
	court = Court.new()
	add_child(court)
	shuttle = Shuttle.new()
	add_child(shuttle)
	athlete = Athlete.new()
	add_child(athlete)
	athlete.side = 1.0
	athlete.shuttle = shuttle
	athlete.contacted.connect(_on_contacted)
	athlete.swung.connect(_on_swung)
	athlete.whiffed.connect(_on_whiffed)
	shuttle.landed.connect(_on_landing)
	shuttle.hit_net.connect(func() -> void: hud_msg.text = "触网！")
	_to_serve()


func _physics_process(delta: float) -> void:
	camera.position.x = lerpf(camera.position.x, athlete.position.x * CAMERA_FOLLOW, CAMERA_LERP * delta)
	_tick_playtest(delta)
	if Input.is_action_just_pressed("restart"):
		_to_serve()
	elif phase == Phase.WAIT:
		_timer -= delta
		if _timer <= 0.0:
			if _next == "machine":
				_machine_return(last_land)
			else:
				_to_serve()
	_update_hud()


# --- match flow (the "machine") ----------------------------------------------------------------

func _to_serve() -> void:
	phase = Phase.SERVE
	_next = ""
	rally = 0
	last_hitter = 0
	last_shot = ""
	last_error = 0.0
	last_land = Vector3.ZERO
	_pt_return_open = false  # a trial in flight is aborted, not counted
	hud_msg.text = "发球"
	athlete.place_at(SERVE_POS)
	athlete.serving = true
	shuttle.hold_at(athlete.hand_position())


func _on_contacted(contact: Vector3, quality: float, forward: bool, back: bool, aim: int,
		serving: bool) -> void:
	if _pt_return_open and not serving:
		_pt_resolve_return(true)
	var shot: Shots.Shot
	if serving:
		shot = Shots.select_serve(forward, back)
	else:
		shot = Shots.select(contact.y, absf(contact.z), forward, back)
	var r: Dictionary = Shots.launch(contact, shot, aim, athlete.side, quality, rng)
	last_hitter = 1
	last_shot = Shots.name(shot)
	last_quality = quality
	last_contact = contact
	shuttle.launch(r.vel)
	last_pred = shuttle.predicted
	rally += 1
	phase = Phase.RALLY
	hud_msg.text = "你：" + last_shot


## The machine has no body: it "catches" the shuttle where it landed, MACHINE_HEIGHT up,
## and returns a random deep or short shot toward the player.
func _machine_return(from: Vector3) -> void:
	var shot: Shots.Shot = MACHINE_SHOTS[rng.randi_range(0, MACHINE_SHOTS.size() - 1)]
	var aim := rng.randi_range(-1, 1)
	var contact := Vector3(from.x, MACHINE_HEIGHT, from.z)
	var r: Dictionary = Shots.launch(contact, shot, aim, -1.0, MACHINE_QUALITY, rng)
	last_hitter = -1
	last_shot = Shots.name(shot)
	last_quality = MACHINE_QUALITY
	last_contact = contact
	shuttle.launch_at(contact, r.vel)
	last_pred = shuttle.predicted
	rally += 1
	phase = Phase.RALLY
	hud_msg.text = "机器：" + last_shot
	_pt_open_return()


func _on_landing(pos: Vector3, net_hit: bool) -> void:
	last_land = pos
	var flat := Vector3(last_pred.x - pos.x, 0.0, last_pred.z - pos.z)
	last_error = flat.length()
	var in_bounds := Court.in_bounds(pos)
	if _pt_return_open:
		if net_hit:
			_pt_skip_return("机器触网，不计")
		else:
			_pt_resolve_return(false)
	if last_hitter == 1:
		if net_hit:
			_point("触网，失分")
		elif pos.z <= 0.0 or not in_bounds:
			_point("出界，失分")
		else:
			_wait("machine", MACHINE_DELAY)
	else:
		if net_hit:
			_point("对手触网，得分")
		elif pos.z >= 0.0 or not in_bounds:
			_point("对手出界，得分")
		else:
			_point("没接到，失分")


func _point(text: String) -> void:
	hud_msg.text = text + "   （落点 %+.2f, %+.2f）" % [last_land.x, last_land.z]
	_wait("serve", RESET_DELAY)


func _wait(next: String, seconds: float) -> void:
	phase = Phase.WAIT
	_next = next
	_timer = seconds


# --- playtest counter (BRIEF KEEP / RETUNE / KILL) -----------------------------------------------

## The clock starts at the player's first input and stops at the first return they hit.
func _tick_playtest(delta: float) -> void:
	if not pt_started:
		for action: String in ["move_left", "move_right", "move_forward", "move_back", "swing"]:
			if Input.is_action_just_pressed(action):
				pt_started = true
				break
	elif pt_first_hit_at < 0.0:
		pt_clock += delta


func _on_swung() -> void:
	if _pt_return_open:
		_pt_swung = true


func _on_whiffed() -> void:
	hud_msg.text = "挥空"


## A machine return is a trial only if it gives the player a playable ball: one that would
## land out (the player's point if left alone) is skipped, not counted.
func _pt_open_return() -> void:
	_pt_swung = false
	_pt_return_open = shuttle.predicted_in
	if _pt_return_open:
		pt_last = "…"
	else:
		pt_skipped += 1
		pt_last = "界外球，不计"


func _pt_skip_return(text: String) -> void:
	_pt_return_open = false
	pt_skipped += 1
	pt_last = text


## One trial ends: a contact, or the shuttle reached the ground. A swing that missed is a
## whiff (reached, mistimed); no swing is a miss. Every PLAYTEST_BLOCK trials closes a block.
func _pt_resolve_return(hit: bool) -> void:
	_pt_return_open = false
	pt_returns += 1
	if hit:
		pt_hit += 1
		pt_block_hit += 1
		pt_last = "命中"
		if pt_first_hit_at < 0.0:
			pt_first_hit_at = pt_clock
			_pt_record("首发接起 %.1f s（限 %.0f s）%s" % [pt_clock, FIRST_RETURN_LIMIT,
				"达标" if pt_clock <= FIRST_RETURN_LIMIT else "超时"])
	else:
		var to_ring := Vector3(athlete.position.x - last_land.x, 0.0, athlete.position.z - last_land.z)
		var dist := "球落地时距圈 %.1f m" % to_ring.length()
		if _pt_swung:
			pt_whiff += 1
			pt_block_whiff += 1
			pt_last = "挥空（%s）" % dist
		else:
			pt_miss += 1
			pt_last = "没挥（%s）" % dist
	if pt_returns % PLAYTEST_BLOCK == 0:
		_pt_close_block()


## KEEP needs the hits: a whiff is "reached but mistimed", the BRIEF's RETUNE case. KILL is
## not even reaching the ring. The observer still makes the call: KILL also requires that the
## ring explained nothing, which no counter can see.
func _pt_close_block() -> void:
	var reached := pt_block_hit + pt_block_whiff
	var verdict := "RETUNE"
	if pt_block_hit >= PLAYTEST_KEEP:
		verdict = "KEEP"
	elif reached < PLAYTEST_KILL_BELOW:
		verdict = "KILL"
	pt_blocks_done += 1
	_pt_record("第 %d 组 %d 次：命中 %d · 挥空 %d → %s" % [pt_blocks_done, PLAYTEST_BLOCK,
		pt_block_hit, pt_block_whiff, verdict])
	pt_block_hit = 0
	pt_block_whiff = 0


## The HUD shows these lines; the same goes to stdout so a session can be kept from the
## terminal (`godot --path . 2>&1 | grep PLAYTEST`).
func _pt_record(line: String) -> void:
	pt_log.append(line)
	print("PLAYTEST  " + line)


# --- presentation -------------------------------------------------------------------------------

func _update_hud() -> void:
	var phase_name := ""
	match phase:
		Phase.SERVE: phase_name = "发球"
		Phase.RALLY: phase_name = "对打"
		Phase.WAIT: phase_name = "等待"
	var who := "玩家" if last_hitter == 1 else ("机器" if last_hitter == -1 else "—")
	hud_debug.text = "\n".join([
		"阶段 %s   对拍 %d   球员 (%+.2f, %+.2f)" % [phase_name, rally, athlete.position.x, athlete.position.z],
		"上一拍 %s %-10s 触球 %.2f m  时机 q=%.2f" % [who, last_shot, last_contact.y, last_quality],
		"预测落点 (%+.2f, %+.2f) %s   实际 (%+.2f, %+.2f)   误差 %.2f m   飞行 %.2f s" % [
			last_pred.x, last_pred.z, "界内" if shuttle.predicted_in else "界外",
			last_land.x, last_land.z, last_error, shuttle.flight_time],
		"球 (%+.2f, %.2f, %+.2f)  速度 %.1f m/s" % [shuttle.position.x, shuttle.position.y,
			shuttle.position.z, shuttle.vel.length()],
	])
	_update_playtest_hud()


func _update_playtest_hud() -> void:
	var first := "等待玩家操作"
	if pt_started:
		first = "未接起，已 %.0f s" % pt_clock
	if pt_first_hit_at >= 0.0:
		first = "%.1f s 接起，%s" % [pt_first_hit_at, "达标" if pt_first_hit_at <= FIRST_RETURN_LIMIT else "超时"]
	var history := " · ".join(pt_log) if not pt_log.is_empty() else "每 %d 次机器回球判一组" % PLAYTEST_BLOCK
	hud_playtest.text = "\n".join([
		"试玩采数   首发：%s（限 %.0f s；R 不清零，重开游戏才清零）" % [first, FIRST_RETURN_LIMIT],
		"机器回球 %d 次   命中 %d · 挥空 %d · 没挥 %d   不计 %d   本组 %d/%d 命中 %d" % [pt_returns,
			pt_hit, pt_whiff, pt_miss, pt_skipped, pt_returns % PLAYTEST_BLOCK, PLAYTEST_BLOCK, pt_block_hit],
		"上次：%s   %s" % [pt_last, history],
	])


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
