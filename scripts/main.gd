extends Node3D
## M1 greybox (GDD Milestones M1): one athlete, one shuttle, and a "machine" that returns
## every shot from where it landed. No AI movement and no scoring; this exists to answer
## the brief in prototypes/m1-core-loop/BRIEF.md: can a player read the landing ring in the
## behind view, and do the shots feel like badminton?

const SERVE_POS := Vector3(0, 0, -3.0)
const CAMERA_FOLLOW := 0.3      # camera x follows the athlete x by this factor
const CAMERA_LERP := 5.0        # 1/s
const MACHINE_HEIGHT := 1.4     # m: the machine "catches" the shuttle at this height
const MACHINE_DELAY := 0.6      # s after a good landing before the machine returns
const RESET_DELAY := 1.2        # s after a point before the next serve
const MACHINE_QUALITY := 0.9
const MACHINE_SHOTS: Array[Shots.Shot] = [Shots.Shot.CLEAR, Shots.Shot.DROP, Shots.Shot.DRIVE]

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

var _timer := 0.0
var _next := ""                 # "serve" or "machine" when phase is WAIT

@onready var camera: Camera3D = $Camera3D
@onready var hud_debug: Label = $HUD/Debug
@onready var hud_msg: Label = $HUD/Message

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
	athlete.whiffed.connect(func() -> void: hud_msg.text = "挥空")
	shuttle.landed.connect(_on_landing)
	shuttle.hit_net.connect(func() -> void: hud_msg.text = "触网！")
	_to_serve()


func _physics_process(delta: float) -> void:
	camera.position.x = lerpf(camera.position.x, athlete.position.x * CAMERA_FOLLOW, CAMERA_LERP * delta)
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
	hud_msg.text = "发球"
	athlete.place_at(SERVE_POS)
	athlete.serving = true
	shuttle.hold_at(athlete.hand_position())


func _on_contacted(contact: Vector3, quality: float, forward: bool, back: bool, aim: int,
		serving: bool) -> void:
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


func _on_landing(pos: Vector3, net_hit: bool) -> void:
	last_land = pos
	var flat := Vector3(last_pred.x - pos.x, 0.0, last_pred.z - pos.z)
	last_error = flat.length()
	var in_bounds := Court.in_bounds(pos)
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
