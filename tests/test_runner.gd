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
	"test_main_scene_loads",
	"test_player_scene_loads",
	"test_player_script_defaults",
	"test_icon_loads",
]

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


func test_main_scene_loads() -> bool:
	var scene := load("res://scenes/main.tscn") as PackedScene
	assert_eq(scene != null, true, "main.tscn loads")
	var node := scene.instantiate() if scene else null
	assert_eq(node != null, true, "main.tscn instantiates")
	assert_eq(node != null and node.get_node_or_null("Player") != null, true, "main.tscn contains a Player")
	if node:
		node.free()
	return true


func test_player_scene_loads() -> bool:
	var scene := load("res://scenes/player.tscn") as PackedScene
	var body := scene.instantiate() as CharacterBody2D if scene else null
	assert_eq(body != null, true, "player.tscn root is a CharacterBody2D")
	assert_eq(body != null and body.get_script() != null, true, "player.tscn has the controller script")
	if body:
		body.free()
	return true


func test_player_script_defaults() -> bool:
	var script := load("res://scripts/player.gd") as GDScript
	assert_eq(script != null, true, "player.gd compiles")
	var body := CharacterBody2D.new()
	body.set_script(script)
	assert_eq(body.get("speed") > 0.0, true, "player speed is positive")
	assert_eq(body.get("jump_velocity") < 0.0, true, "jump velocity points up")
	body.free()
	return true


func test_icon_loads() -> bool:
	assert_eq(load("res://icon.svg") != null, true, "icon loads")
	return true
