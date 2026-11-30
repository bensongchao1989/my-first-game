class_name Court
extends Node3D
## Greybox singles court built from primitives at real size (GDD §球场与坐标系), and the
## single home of the boundary numbers used to judge where a shuttle lands.

const HALF_LENGTH := 6.7        # m
const HALF_WIDTH := 2.59        # m, singles
const NET_HEIGHT := 1.55        # m (the physics value lives in ShuttlePhysics.NET_HEIGHT)
const NET_HALF_SPAN := 3.05     # m to the posts
const SHORT_SERVICE_Z := 1.98   # m from the net
const LINE_WIDTH := 0.04        # m

const COURT_COLOR := Color(0.18, 0.5, 0.3)
const FLOOR_COLOR := Color(0.32, 0.36, 0.34)
const LINE_COLOR := Color(0.95, 0.95, 0.92)


static func in_bounds(p: Vector3) -> bool:
	return absf(p.x) <= HALF_WIDTH and absf(p.z) <= HALF_LENGTH


## +1 for the opponent's half (z > 0), -1 for the player's.
static func side_of(p: Vector3) -> float:
	return 1.0 if p.z >= 0.0 else -1.0


func _ready() -> void:
	var floor_mesh := _box(Vector3(0, -0.05, 0), Vector3(32, 0.1, 32), FLOOR_COLOR)
	add_child(floor_mesh)
	add_child(_box(Vector3(0, 0.01, 0), Vector3(HALF_LENGTH * 2, 0.02, HALF_WIDTH * 2), COURT_COLOR))
	for sx: float in [-1.0, 1.0]:
		# side lines run the length of the court
		add_child(_line(Vector3(sx * HALF_WIDTH, 0, 0), Vector3(LINE_WIDTH, 0.01, HALF_LENGTH * 2)))
		# back boundary, short service line
		add_child(_line(Vector3(0, 0, sx * HALF_LENGTH), Vector3(HALF_WIDTH * 2 + LINE_WIDTH, 0.01, LINE_WIDTH)))
		add_child(_line(Vector3(0, 0, sx * SHORT_SERVICE_Z), Vector3(HALF_WIDTH * 2, 0.01, LINE_WIDTH)))
		# centre line from the short service line to the back boundary
		var mid_z := sx * (SHORT_SERVICE_Z + HALF_LENGTH) * 0.5
		add_child(_line(Vector3(0, 0, mid_z), Vector3(LINE_WIDTH, 0.01, HALF_LENGTH - SHORT_SERVICE_Z)))
	_add_net()


func _line(pos: Vector3, size: Vector3) -> MeshInstance3D:
	return _box(Vector3(pos.x, 0.025, pos.z), size, LINE_COLOR)


func _box(pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = _material(color)
	mesh.position = pos
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh


func _add_net() -> void:
	var net := _box(Vector3(0, NET_HEIGHT * 0.5, 0), Vector3(NET_HALF_SPAN * 2, NET_HEIGHT, 0.04),
		Color(0.95, 0.95, 0.95, 0.35))
	(net.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(net)
	# white tape along the top so the net's height reads from the camera
	add_child(_box(Vector3(0, NET_HEIGHT - 0.025, 0), Vector3(NET_HALF_SPAN * 2, 0.05, 0.06), LINE_COLOR))
	for sx: float in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.03
		cyl.bottom_radius = 0.03
		cyl.height = NET_HEIGHT
		post.mesh = cyl
		post.material_override = _material(Color(0.15, 0.15, 0.15))
		post.position = Vector3(sx * NET_HALF_SPAN, NET_HEIGHT * 0.5, 0)
		add_child(post)


static func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	return mat
