class_name OrbitCam
extends Node3D
## Third-person camera that orbits a target. Mouse or right stick to look around;
## it drifts back behind the vehicle when you stop looking.

const MOUSE_SENS := 0.003
const PAD_SPEED := 2.4

var camera: Camera3D
var arm: SpringArm3D
var yaw_offset := 0.0
var pitch := -0.25
var _idle := 0.0
var recenter := true


func _init(distance: float = 22.0, p_pitch: float = -0.25) -> void:
	top_level = true
	pitch = p_pitch
	arm = SpringArm3D.new()
	arm.spring_length = distance
	arm.margin = 0.4
	var probe := SphereShape3D.new()
	probe.radius = 0.4
	arm.shape = probe
	add_child(arm)
	camera = Camera3D.new()
	camera.fov = 70
	camera.far = 3000
	arm.add_child(camera)


func exclude(body: CollisionObject3D) -> void:
	arm.add_excluded_object(body.get_rid())


func look_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw_offset -= event.relative.x * MOUSE_SENS
		pitch = clampf(pitch - event.relative.y * MOUSE_SENS, -1.2, 0.35)
		_idle = 0.0


## Call every frame with the point to look at and the vehicle's heading (radians).
func follow(target: Vector3, heading: float, delta: float) -> void:
	var pad := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if pad != Vector2.ZERO:
		yaw_offset -= pad.x * PAD_SPEED * delta
		pitch = clampf(pitch - pad.y * PAD_SPEED * 0.6 * delta, -1.2, 0.35)
		_idle = 0.0
	_idle += delta
	if recenter and _idle > 2.5:
		yaw_offset = lerp_angle(yaw_offset, 0.0, clampf(delta * 1.2, 0, 1))
	global_position = global_position.lerp(target, clampf(delta * 8.0, 0, 1))
	global_basis = Basis.from_euler(Vector3(pitch, heading + yaw_offset, 0))


func make_current() -> void:
	camera.current = true
