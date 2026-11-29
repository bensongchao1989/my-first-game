class_name Shuttle
extends Node3D
## The live shuttle: a Node3D moved by ShuttlePhysics every physics frame (GDD D-006), plus
## its two readability aids (GDD pillar 3): a ring on the predicted landing spot and a shadow
## on the ground directly under the shuttle. Numbers mirror
## docs/features/shuttle-physics/design.md.

signal hit_net
signal landed(landing: Vector3, net_hit: bool)

enum State { IDLE, HELD, FLYING, LANDED }

const VISUAL_SCALE := 4.0     # x real shuttle, so it reads from the behind camera
const RING_IN := Color(0.25, 0.95, 0.35, 0.85)
const RING_OUT := Color(0.98, 0.25, 0.2, 0.85)
const PIN_HEIGHT := 0.8       # m: a post on the landing spot so it reads over the net
const GUIDE_COLOR := Color(1, 1, 1, 0.55)  # vertical line from the shuttle to its shadow
const SHADOW_MIN_ALPHA := 0.4   # at SHADOW_FULL_HEIGHT and above
const SHADOW_MAX_ALPHA := 0.75  # on the ground
const SHADOW_FULL_HEIGHT := 5.0

var state: State = State.IDLE
var vel := Vector3.ZERO
var net_hit_this_flight := false
var predicted := Vector3.ZERO
var predicted_in := false
var flight_time := 0.0

var _body: Node3D
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _pin: MeshInstance3D
var _pin_mat: StandardMaterial3D
var _guide: MeshInstance3D
var _guide_mat: StandardMaterial3D
var _shadow: MeshInstance3D
var _shadow_mat: StandardMaterial3D


func _ready() -> void:
	_build_body()
	_build_ring()
	_build_shadow()
	_build_guide()
	reset()


func reset() -> void:
	state = State.IDLE
	vel = Vector3.ZERO
	visible = false
	_ring.visible = false
	_pin.visible = false
	_guide.visible = false
	_shadow.visible = false


## Held in a hand: nose down, no flight.
func hold_at(pos: Vector3) -> void:
	global_position = pos
	vel = Vector3.ZERO
	state = State.HELD
	visible = true
	_ring.visible = false
	_pin.visible = false
	_guide.visible = false
	_shadow.visible = true
	_body.quaternion = Quaternion(Vector3.UP, Vector3.DOWN)
	_place_shadow()


## Launch from a point other than where the shuttle sits (the machine catches it in the air).
func launch_at(pos: Vector3, v: Vector3) -> void:
	global_position = pos
	launch(v)


func launch(v: Vector3) -> void:
	vel = v
	state = State.FLYING
	net_hit_this_flight = false
	flight_time = 0.0
	visible = true
	_guide.visible = true
	_update_prediction()
	_orient(true)
	_place_shadow()
	_place_guide()


func _physics_process(delta: float) -> void:
	if state != State.FLYING:
		return
	var r: Dictionary = ShuttlePhysics.step(global_position, vel, delta)
	global_position = r.pos
	vel = r.vel
	flight_time += delta
	if r.net_hit:
		net_hit_this_flight = true
		_update_prediction()  # the bounce changes where it will land
		hit_net.emit()
	_orient(false)
	_place_shadow()
	_place_guide()
	if r.landed:
		state = State.LANDED
		_ring.visible = false
		_pin.visible = false
		_guide.visible = false
		_shadow.visible = false
		landed.emit(global_position, net_hit_this_flight)


## Predict with the same integrator and step the flight uses, so ring and landing agree.
func _update_prediction() -> void:
	var p: Dictionary = ShuttlePhysics.predict_landing(global_position, vel)
	predicted = p.pos
	predicted_in = Court.in_bounds(predicted)
	var color := RING_IN if predicted_in else RING_OUT
	_ring.global_position = Vector3(predicted.x, 0.03, predicted.z)
	_ring_mat.albedo_color = color
	_ring.visible = true
	_pin.global_position = Vector3(predicted.x, PIN_HEIGHT * 0.5, predicted.z)
	_pin_mat.albedo_color = color
	_pin.visible = true


func _orient(snap: bool) -> void:
	if vel.length_squared() < 0.25:
		return
	var target := Quaternion(Vector3.UP, vel.normalized())
	_body.quaternion = target if snap else _body.quaternion.slerp(target, 0.35)


func _place_shadow() -> void:
	_shadow.global_position = Vector3(global_position.x, 0.028, global_position.z)
	var t := clampf(global_position.y / SHADOW_FULL_HEIGHT, 0.0, 1.0)
	_shadow_mat.albedo_color.a = lerpf(SHADOW_MAX_ALPHA, SHADOW_MIN_ALPHA, t)


## A thin vertical line from the ground up to the shuttle: its shadow becomes the foot of a
## post, so the shuttle's ground position reads at any height.
func _place_guide() -> void:
	var h := maxf(global_position.y, 0.05)
	_guide.global_position = Vector3(global_position.x, h * 0.5, global_position.z)
	_guide.scale = Vector3(1.0, h, 1.0)


# --- greybox meshes ---------------------------------------------------------------------------

func _build_body() -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	var cork := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.025 * VISUAL_SCALE
	ball.height = ball.radius * 2.0
	cork.mesh = ball
	cork.material_override = _mat(Color(0.95, 0.9, 0.7))
	_body.add_child(cork)
	var skirt := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.012 * VISUAL_SCALE
	cone.bottom_radius = 0.034 * VISUAL_SCALE
	cone.height = 0.085 * VISUAL_SCALE
	skirt.mesh = cone
	var mat := _mat(Color(1, 1, 1, 0.9))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	skirt.material_override = mat
	skirt.position = Vector3(0, -(0.085 * VISUAL_SCALE) * 0.5 - 0.02, 0)
	skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(skirt)


func _build_ring() -> void:
	_ring = MeshInstance3D.new()
	_ring.name = "Ring"
	_ring.top_level = true
	var torus := TorusMesh.new()
	torus.inner_radius = 0.3
	torus.outer_radius = 0.38
	torus.rings = 32
	_ring.mesh = torus
	_ring_mat = _mat(RING_IN)
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.no_depth_test = true
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	# a post on the same spot, so the landing point stands up over the net from far away
	_pin = MeshInstance3D.new()
	_pin.name = "Pin"
	_pin.top_level = true
	var post := CylinderMesh.new()
	post.top_radius = 0.03
	post.bottom_radius = 0.03
	post.height = PIN_HEIGHT
	_pin.mesh = post
	_pin_mat = _mat(RING_IN)
	_pin_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pin_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pin_mat.no_depth_test = true
	_pin.material_override = _pin_mat
	_pin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pin)


func _build_shadow() -> void:
	_shadow = MeshInstance3D.new()
	_shadow.name = "Shadow"
	_shadow.top_level = true
	var disc := CylinderMesh.new()
	disc.top_radius = 0.2
	disc.bottom_radius = 0.2
	disc.height = 0.004
	_shadow.mesh = disc
	_shadow_mat = _mat(Color(0, 0, 0, SHADOW_MAX_ALPHA))
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow.material_override = _shadow_mat
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)


## Unit-height thin cylinder, scaled to the shuttle's height every frame (see _place_guide).
func _build_guide() -> void:
	_guide = MeshInstance3D.new()
	_guide.name = "Guide"
	_guide.top_level = true
	var line := CylinderMesh.new()
	line.top_radius = 0.015
	line.bottom_radius = 0.015
	line.height = 1.0
	_guide.mesh = line
	_guide_mat = _mat(GUIDE_COLOR)
	_guide_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_guide_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_guide_mat.no_depth_test = true
	_guide.material_override = _guide_mat
	_guide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_guide)


static func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.6
	return m
