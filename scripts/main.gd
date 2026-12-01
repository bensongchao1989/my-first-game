extends Node3D
## Greybox prototype under a courtside camera (prototypes/side-view/BRIEF.md): the M1 loop
## — serve → return → landing → reset — seen the way the umpire's chair sees it: a perspective
## camera at the middle of the side line, a few metres past it and a few metres up, so the two
## halves are symmetric, the court is a visible plane and the shuttle's landing point (x, z)
## reads on the plane. `two_player` picks the mode: a second athlete on the far half driven by
## the p2_* actions (score kept, point winner serves, no HUD over either half), or the M1
## "machine" that returns every shot from where it landed. In 1P the HUD carries the M1
## playtest counter (PLAYTEST_* below), so the same KEEP / KILL numbers can be read from this
## camera as from behind. Physics, the shot table and the solver are untouched; only the input
## mapping changed with the camera.

const SERVE_Z := 3.0            # m from the net: where the server (and the receiver) stand
const MACHINE_HEIGHT := 1.4     # m: the machine "catches" the shuttle at this height
const MACHINE_DELAY := 0.6      # s after a good landing before the machine returns
const RESET_DELAY := 1.2        # s after a point before the next serve
const MACHINE_QUALITY := 0.9
const MACHINE_SHOTS: Array[Shots.Shot] = [Shots.Shot.CLEAR, Shots.Shot.DROP, Shots.Shot.DRIVE]

## true: P1 (left half, move_*/swing) against P2 (right half, p2_*) on one keyboard.
## false: P1 against the machine, playtest counter on. Tests set this before add_child().
var two_player := true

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
var last_hitter := 0            # +1 P1, -1 P2 (the machine in 1P)
var last_shot := ""
var last_quality := 0.0
var last_contact := Vector3.ZERO
var last_pred := Vector3.ZERO
var last_land := Vector3.ZERO
var last_error := 0.0
var rally := 0
var score: Array[int] = [0, 0]  # [P1, opponent]
var next_server := 1            # +1 P1, -1 P2: rally scoring, the point winner serves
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

@onready var hud_debug: Label = $HUD/Debug
@onready var hud_msg: Label = $HUD/Message
@onready var hud_playtest: Label = $HUD/Playtest
@onready var hud_title: Label = $HUD/Title

var court: Court
var athlete: Athlete             # P1, left half
var athlete2: Athlete            # P2, right half; in 1P an invisible, inert stand-in
var shuttle: Shuttle


func _ready() -> void:
	_setup_environment()
	rng.seed = 20261129
	court = Court.new()
	add_child(court)
	shuttle = Shuttle.new()
	add_child(shuttle)
	shuttle.landed.connect(_on_landing)
	shuttle.hit_net.connect(func() -> void: hud_msg.text = "触网！")
	athlete = _add_athlete(1)
	athlete2 = _add_athlete(2)
	athlete2.input_enabled = two_player
	athlete2.visible = two_player
	hud_playtest.visible = not two_player
	# the debug block sits top-left, over P1's far back court: in 2P neither side gets HUD
	# over its half (the title bar still shows the score and the message the last shot)
	hud_debug.visible = not two_player
	_to_serve()


func _add_athlete(player: int) -> Athlete:
	var a := Athlete.new()
	a.player = player  # before add_child: _ready() colours the body from it
	a.side = 1.0 if player == 1 else -1.0
	add_child(a)
	a.shuttle = shuttle
	a.contacted.connect(_on_contacted.bind(a))
	a.whiffed.connect(_on_whiffed)
	if player == 1:
		a.swung.connect(_on_swung)  # the counter measures P1's returns only
	return a


func _physics_process(delta: float) -> void:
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


# --- match flow ---------------------------------------------------------------------------------

## The point winner serves (rally scoring), P1 the first point. The server stands SERVE_Z
## behind the net with the shuttle in hand; the other athlete waits at the same depth.
func _to_serve() -> void:
	phase = Phase.SERVE
	_next = ""
	rally = 0
	last_hitter = 0
	last_shot = ""
	last_error = 0.0
	last_land = Vector3.ZERO
	_pt_return_open = false  # a trial in flight is aborted, not counted
	athlete.serving = false
	athlete2.serving = false
	var server := athlete2 if two_player and next_server < 0 else athlete
	var other := athlete if server == athlete2 else athlete2
	server.place_at(Vector3(0, 0, -SERVE_Z * server.side))
	server.serving = true
	other.place_at(Vector3(0, 0, -SERVE_Z * other.side))
	shuttle.hold_at(server.hand_position())
	hud_msg.text = "%s 发球" % _athlete_name(server)


func _on_contacted(contact: Vector3, quality: float, forward: bool, back: bool, aim: int,
		serving: bool, who: Athlete) -> void:
	if who == athlete and _pt_return_open and not serving:
		_pt_resolve_return(true)
	var shot: Shots.Shot
	if serving:
		shot = Shots.select_serve(forward, back)
	else:
		shot = Shots.select(contact.y, absf(contact.z), forward, back)
	var r: Dictionary = Shots.launch(contact, shot, aim, who.side, quality, rng)
	last_hitter = int(who.side)
	last_shot = Shots.name(shot)
	last_quality = quality
	last_contact = contact
	shuttle.launch(r.vel)
	last_pred = shuttle.predicted
	rally += 1
	phase = Phase.RALLY
	hud_msg.text = "%s：%s" % [_athlete_name(who), last_shot]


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
			_point(-1, "P1 触网")
		elif pos.z <= 0.0 or not in_bounds:
			_point(-1, "P1 出界")
		elif two_player:
			_point(1, "%s 没接到" % _opponent_name())
		else:
			_wait("machine", MACHINE_DELAY)
	else:
		if net_hit:
			_point(1, "%s触网" % _opponent_name())
		elif pos.z >= 0.0 or not in_bounds:
			_point(1, "%s出界" % _opponent_name())
		else:
			_point(-1, "P1 没接到")


## `winner` is +1 P1, -1 the opponent, 0 for no score (unused for now).
func _point(winner: int, text: String) -> void:
	if winner != 0:
		score[0 if winner > 0 else 1] += 1
		next_server = winner
	hud_msg.text = "%s   P1 %d : %d %s   （落点 %+.2f, %+.2f）" % [text, score[0], score[1],
		_opponent_name(), last_land.x, last_land.z]
	_wait("serve", RESET_DELAY)


func _wait(next: String, seconds: float) -> void:
	phase = Phase.WAIT
	_next = next
	_timer = seconds


func _athlete_name(who: Athlete) -> String:
	return "P1" if who == athlete else _opponent_name()


func _opponent_name() -> String:
	return "P2" if two_player else "机器"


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
		var dist := "球落地时距落点 %.1f m" % to_ring.length()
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
## not even reaching the landing spot. The observer still makes the call: KILL also requires
## that the landing marker explained nothing, which no counter can see.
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
	var who := "P1" if last_hitter == 1 else (_opponent_name() if last_hitter == -1 else "—")
	hud_debug.text = "\n".join([
		"阶段 %s   对拍 %d   P1 (%+.2f, %+.2f)   %s (%+.2f, %+.2f)" % [phase_name, rally,
			athlete.position.x, athlete.position.z, _opponent_name(), athlete2.position.x, athlete2.position.z],
		"上一拍 %s %-10s 触球 %.2f m  时机 q=%.2f" % [who, last_shot, last_contact.y, last_quality],
		"预测落点 (%+.2f, %+.2f) %s   实际 (%+.2f, %+.2f)   误差 %.2f m   飞行 %.2f s" % [
			last_pred.x, last_pred.z, "界内" if shuttle.predicted_in else "界外",
			last_land.x, last_land.z, last_error, shuttle.flight_time],
		"球 (%+.2f, %.2f, %+.2f)  速度 %.1f m/s" % [shuttle.position.x, shuttle.position.y,
			shuttle.position.z, shuttle.vel.length()],
	])
	_update_playtest_hud()
	hud_title.text = "高点 · 场边视角原型（边线正中的透视机位，两边对称；物理与球路表不变）   P1 %d : %d %s" % [
		score[0], score[1], _opponent_name()]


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
