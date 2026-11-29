extends CharacterBody2D
## Platformer controller: run with move_left / move_right, jump with jump.
## Keeps mechanics only; jump feel (coyote time, buffering, variable height) belongs to a
## platformer layer on top. tests/test_character_controller.gd proves landing, jumping and
## running headlessly, so change both together.

@export var speed := 200.0
@export var jump_velocity := -400.0


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta  # project gravity plus any Area2D override

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	var direction := Input.get_axis("move_left", "move_right")
	if direction != 0.0:
		velocity.x = direction * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed)  # stops within one tick

	move_and_slide()
