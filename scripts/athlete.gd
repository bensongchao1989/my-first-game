class_name Athlete
extends CharacterBody3D
## The athlete under the courtside camera (prototypes/side-view/BRIEF.md): eight-way movement
## on the court plane, confined to one half, and a three-phase swing whose contact is the first
## physics frame the shuttle is inside the reach sphere (docs/features/athlete/design.md). It
## knows nothing about shots: it reports the contact point, the timing quality and the held
## directions, and the match decides the shot. Numbers mirror the design note; change both
## together. Only the input mapping differs from the behind view: the camera now sits past the
## side line looking across the court, so screen directions map to world axes differently
## (see _move / _hit).

signal contacted(contact: Vector3, quality: float, forward: bool, back: bool, aim: int, serving: bool)
signal swung
signal whiffed

enum Swing { NONE, WINDUP, ACTIVE, RECOVERY }

const SPEED := 7.0               # m/s
const ACCEL := 40.0              # m/s^2
const DECEL := 50.0              # m/s^2
const WINDUP := 0.06             # s
const ACTIVE := 0.12             # s
const RECOVERY := 0.20           # s after a hit
const RECOVERY_WHIFF := 0.30     # s after a miss
const SWING_MOVE_FACTOR := 0.3   # speed multiplier during WINDUP + ACTIVE
const RECOVERY_MOVE_FACTOR := 0.6
const REACH_CENTER := Vector3(0, 1.5, 0.4)  # local, +Z toward the net
const REACH_RADIUS := 1.25       # m
const QUALITY_RADIUS_FULL := 0.5  # m from the reach centre: quality 1.0
const QUALITY_MIN := 0.6
const HAND := Vector3(0.3, 1.1, 0.4)  # local: where a held shuttle sits
const X_LIMIT := 3.0             # m: a little past the side lines (2.59)
const Z_NEAR_NET := 0.3          # m from the net plane
const Z_BEHIND_BASE := 7.2       # m from the net plane
const BODY_COLOR := Color(0.9, 0.22, 0.2)
const BODY_COLOR_P2 := Color(0.2, 0.4, 0.9)
const LEAN_ANGLE := 0.35         # rad, pivot pitch toward the net during a swing (visual only)

## +1 for the athlete on -Z hitting toward +Z (P1, screen left), -1 for the opponent.
@export var side := 1.0
## 1 = P1 (move_left/right/forward/back, swing), 2 = P2 (p2_left/right/forward/back, p2_swing).
@export var player := 1

var swing: Swing = Swing.NONE
var swing_timer := 0.0
var swing_hit := false
var serving := false
var input_enabled := true
var shuttle: Shuttle = null

var _pivot: Node3D
var _target_lean := 0.0


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.25
	capsule.height = 1.7
	shape.shape = capsule
	shape.position = Vector3(0, 0.85, 0)
	add_child(shape)
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	add_child(_pivot)
	var mesh := MeshInstance3D.new()
	var body := CapsuleMesh.new()
	body.radius = 0.25
	body.height = 1.7
	mesh.mesh = body
	var mat := StandardMaterial3D.new()
	mat.albedo_color = BODY_COLOR if player == 1 else BODY_COLOR_P2
	mat.roughness = 0.7
	mesh.material_override = mat
	mesh.position = Vector3(0, 0.85, 0)
	_pivot.add_child(mesh)


func _physics_process(delta: float) -> void:
	_move(delta)
	_tick_swing(delta)
	_pivot.rotation.x = lerpf(_pivot.rotation.x, _target_lean, 18.0 * delta)


func place_at(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	swing = Swing.NONE
	swing_timer = 0.0


func hand_position() -> Vector3:
	return global_position + HAND * Vector3(1, 1, side)


func is_swinging() -> bool:
	return swing != Swing.NONE


## The Input Map action for a logical control ("left", "right", "forward", "back", "swing"):
## P1 keeps the M1 names, P2 uses the p2_* set (project.godot).
func _action(logic: String) -> String:
	if player == 1:
		return "swing" if logic == "swing" else "move_" + logic
	return "p2_" + logic


## Held directions for one tick in screen space: x = -left / +right, y = -down / +up.
## Split out so the AI can drive the same body later without touching movement.
func _read_input() -> Vector2:
	if not input_enabled:
		return Vector2.ZERO
	return Input.get_vector(_action("left"), _action("right"), _action("back"), _action("forward"))


func _move(delta: float) -> void:
	var iv := _read_input()
	if serving:
		iv = Vector2.ZERO  # the serve is taken from a fixed spot (design rule 9)
	# The camera looks along +X from the side line, down at the court: screen-right is world
	# +Z and screen-up (away from the camera) is world +X, for both athletes. No side flip.
	var wish := Vector3(iv.y, 0.0, iv.x)
	var factor := 1.0
	if swing == Swing.WINDUP or swing == Swing.ACTIVE:
		factor = SWING_MOVE_FACTOR
	elif swing == Swing.RECOVERY:
		factor = RECOVERY_MOVE_FACTOR
	velocity = velocity.move_toward(wish * SPEED * factor, (ACCEL if wish.length() > 0.01 else DECEL) * delta)
	move_and_slide()
	global_position.x = clampf(global_position.x, -X_LIMIT, X_LIMIT)
	var z_min := -Z_BEHIND_BASE if side > 0.0 else Z_NEAR_NET
	var z_max := -Z_NEAR_NET if side > 0.0 else Z_BEHIND_BASE
	global_position.z = clampf(global_position.z, z_min, z_max)
	global_position.y = 0.0


func _tick_swing(delta: float) -> void:
	if input_enabled and Input.is_action_just_pressed(_action("swing")):
		start_swing()
	if swing == Swing.NONE:
		return
	swing_timer -= delta
	match swing:
		Swing.WINDUP:
			if swing_timer <= 0.0:
				_enter(Swing.ACTIVE, ACTIVE)
		Swing.ACTIVE:
			_try_contact()
			if swing == Swing.ACTIVE and swing_timer <= 0.0:
				_enter(Swing.RECOVERY, RECOVERY_WHIFF)
				_target_lean = 0.0
				whiffed.emit()
		Swing.RECOVERY:
			if swing_timer <= 0.0:
				swing = Swing.NONE


func start_swing() -> void:
	if swing != Swing.NONE:
		return
	swing_hit = false
	_enter(Swing.WINDUP, WINDUP)
	_target_lean = LEAN_ANGLE * side
	swung.emit()


func _enter(s: Swing, duration: float) -> void:
	swing = s
	swing_timer = duration


func _try_contact() -> void:
	if shuttle == null:
		return
	if serving and shuttle.state == Shuttle.State.HELD:
		_hit(hand_position(), 1.0)
		return
	if shuttle.state != Shuttle.State.FLYING:
		return
	var center := global_position + REACH_CENTER * Vector3(1, 1, side)
	var d := shuttle.global_position.distance_to(center)
	if d <= REACH_RADIUS:
		_hit(shuttle.global_position, _quality_for(d))


## Quality 1.0 inside QUALITY_RADIUS_FULL, falling linearly to QUALITY_MIN at the edge.
func _quality_for(d: float) -> float:
	if d <= QUALITY_RADIUS_FULL:
		return 1.0
	var t := (d - QUALITY_RADIUS_FULL) / (REACH_RADIUS - QUALITY_RADIUS_FULL)
	return clampf(1.0 - t * (1.0 - QUALITY_MIN), QUALITY_MIN, 1.0)


func _hit(point: Vector3, quality: float) -> void:
	var was_serve := serving
	serving = false
	swing_hit = true
	_target_lean = 0.0
	_enter(Swing.RECOVERY, RECOVERY)
	# Directions are sampled at the contact frame (design rule 2) and mean the same to the
	# hitter as in the behind view: "forward" runs at the net (screen-right for P1, screen-left
	# for P2), "back" away from it, and the depth keys aim to the hitter's left / right
	# (screen-up is P1's left, P2's right). aim is -1 for the hitter's left, as Shots expects.
	var iv := _read_input()
	var toward := iv.x * side
	var aim := 0
	if absf(iv.y) > 0.5:
		aim = -1 if iv.y * side > 0.0 else 1
	contacted.emit(point, quality, toward > 0.5, toward < -0.5, aim, was_serve)
