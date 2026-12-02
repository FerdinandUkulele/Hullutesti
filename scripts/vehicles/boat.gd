class_name Boat
extends RigidBody3D
## The paddle steamer. Floats on a ring of buoyancy points, driven with
## W/S (or RT/LT, left stick) and steered with A/D (or left stick).
## The 2019 demo used one twin-stick axis per paddle wheel; this is the simpler
## throttle + rudder scheme the remake uses instead.

const ENGINE_ACCEL := 3.2        # m/s^2 at full throttle
const REVERSE_FACTOR := 0.5
const TOP_SPEED := 13.0          # m/s
const TURN_ACCEL := 0.6          # rad/s^2 (before angular damping)
const DRAFT := 0.45              # how deep the hull sits at rest

var driver: Player = null
var model_scale := 1.0
var float_points: Array[Vector3] = []
var paddles: Array[Node3D] = []
var paddle_angle := 0.0
var throttle := 0.0
var steer := 0.0
var helm_local := Vector3.ZERO
var deck_local := Vector3.ZERO
var wheelhouse_cam: Camera3D
var chase_cam: OrbitCam
var use_chase := true
var engine: AudioStreamPlayer3D
var _enter_time := 0.0


func setup(model: PackedScene, full_basis: Basis, pos: Vector3, info: Dictionary) -> void:
	name = "Riverboat"
	add_to_group("interactable")
	add_to_group("boat")
	model_scale = full_basis.get_scale().x
	var s := model_scale
	transform = Transform3D(full_basis.orthonormalized(), pos)
	mass = 4000.0
	can_sleep = false
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.05
	angular_damp = 1.4
	# explicit inertia about the body X (pitch), Y (yaw) and Z (roll) axes, so handling
	# doesn't depend on the collider boxes. The hull is long along Z: pitch is hard, roll easy.
	inertia = Vector3(mass * 65.0, mass * 70.0, mass * 25.0)

	var visual: Node3D = model.instantiate()
	visual.name = "Visual"
	visual.scale = Vector3.ONE * s
	add_child(visual)

	# colliders captured from the original Unity boat (deck, cabin, paddle boxes)
	for c in info.get("colliders", []):
		var box := BoxShape3D.new()
		var sz: Array = c["size"]
		box.size = Vector3(sz[0], sz[1], sz[2]) * s
		var cs := CollisionShape3D.new()
		cs.shape = box
		var ce: Array = c["center"]
		cs.position = Vector3(ce[0], ce[1], ce[2]) * s
		add_child(cs)

	# hull extents from the main mesh
	var hull := AABB(Vector3(-3.27, -0.29, -10.55), Vector3(6.54, 7.2, 20.0))
	for mi in WorldBuilder._mesh_instances(visual):
		if mi.name.begins_with("Riverboat_Main"):
			hull = mi.get_aabb()
	var lo := hull.position * s
	var hi := hull.end * s
	var bottom := lo.y + 0.15
	for i in 4:
		var z := lerpf(lo.z + 1.5, hi.z - 1.5, i / 3.0)
		float_points.append(Vector3(lo.x * 0.7, bottom, z))
		float_points.append(Vector3(hi.x * 0.7, bottom, z))
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, bottom + 0.4, (lo.z + hi.z) * 0.5)
	deck_local = Vector3(0, 0.72 * s + 0.3, hi.z - 3.0)   # top of the deck collider, near the stern

	var children: Dictionary = info.get("children", {})
	var cam_pos: Array = children.get("Camera", [0.067, 4.355, -0.818])
	helm_local = Vector3(cam_pos[0], cam_pos[1] - 1.6, cam_pos[2]) * s

	_setup_paddles(visual)

	wheelhouse_cam = Camera3D.new()
	wheelhouse_cam.fov = 75
	wheelhouse_cam.far = 3000
	wheelhouse_cam.position = Vector3(cam_pos[0], cam_pos[1], cam_pos[2]) * s
	wheelhouse_cam.rotation.x = deg_to_rad(-8)
	add_child(wheelhouse_cam)

	chase_cam = OrbitCam.new(26.0, -0.28)
	add_child(chase_cam)
	chase_cam.exclude(self)

	engine = AudioStreamPlayer3D.new()
	engine.stream = WorldBuilder.load_loop("res://assets/audio/BoatLoop.ogg")
	engine.unit_size = 12.0
	engine.max_distance = 150.0
	engine.position = Vector3(0, 1.2, -0.6) * s
	add_child(engine)


func _setup_paddles(visual: Node3D) -> void:
	for mi in WorldBuilder._mesh_instances(visual):
		if not mi.name.begins_with("Riverboat_Paddle"):
			continue
		# The wheel's pivot in the model is the boat origin: re-pivot it on its own centre.
		var centre := mi.transform * mi.get_aabb().get_center()
		var pivot := Node3D.new()
		pivot.name = mi.name + "_Pivot"
		pivot.position = centre
		var parent := mi.get_parent()
		parent.add_child(pivot)
		var t := mi.transform
		parent.remove_child(mi)
		pivot.add_child(mi)
		mi.transform = Transform3D(Basis.IDENTITY, -centre) * t
		paddles.append(pivot)


# ---------------------------------------------------------------- interaction
func interact_point() -> Vector3:
	return to_global(helm_local)


func interact_radius() -> float:
	return 4.0 * model_scale


func interact_label() -> String:
	return "Take the helm"


func interact(p: Player) -> void:
	if driver:
		return
	driver = p
	_enter_time = Time.get_ticks_msec()
	p.set_active(false)
	remove_from_group("interactable")
	chase_cam.global_position = global_position + Vector3.UP * 4.0
	chase_cam.yaw_offset = 0.0
	_apply_camera()
	engine.play()
	GameState.say("%s throttle   %s steer   %s camera   %s leave the helm" % [
		Controls.label("throttle"), Controls.label("steer"), Controls.label("camera_toggle"), Controls.label("exit_vehicle")])


func leave() -> void:
	if not driver:
		return
	var p := driver
	driver = null
	throttle = 0.0
	steer = 0.0
	add_to_group("interactable")
	p.place_at(to_global(deck_local), -global_basis.z)
	p.set_active(true)
	engine.stop()


func _apply_camera() -> void:
	if use_chase:
		chase_cam.make_current()
	else:
		wheelhouse_cam.current = true


func _unhandled_input(event: InputEvent) -> void:
	if not driver:
		return
	if Time.get_ticks_msec() - _enter_time < 250:
		return
	if event.is_action_pressed("exit_vehicle") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		leave()
	elif event.is_action_pressed("camera_toggle"):
		use_chase = not use_chase
		_apply_camera()
	elif use_chase:
		chase_cam.look_input(event)
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		wheelhouse_cam.rotation.y = clampf(wheelhouse_cam.rotation.y - event.relative.x * 0.003, -2.4, 2.4)
		wheelhouse_cam.rotation.x = clampf(wheelhouse_cam.rotation.x - event.relative.y * 0.003, -1.0, 0.6)


# ---------------------------------------------------------------- physics
func _physics_process(delta: float) -> void:
	if driver:
		var target_throttle := Input.get_action_strength("throttle") - Input.get_action_strength("reverse")
		throttle = move_toward(throttle, target_throttle, delta * 1.5)
		steer = move_toward(steer, Input.get_axis("move_left", "move_right"), delta * 3.0)
	else:
		throttle = move_toward(throttle, 0.0, delta)
		steer = 0.0

	var g := 9.8
	var k := mass * g / (float_points.size() * DRAFT)
	var c := 2.0 * sqrt(k * mass / float_points.size()) * 0.35
	var submerged_points := 0
	for p in float_points:
		var wp := to_global(p)
		var depth := GameState.WATER_LEVEL - wp.y
		if depth <= 0.0:
			continue
		submerged_points += 1
		var offset := wp - global_position
		var pv := linear_velocity + angular_velocity.cross(offset)
		var f := Vector3.UP * (k * minf(depth, 1.5) - c * pv.y)
		apply_force(f, offset)

	if submerged_points == 0:
		return
	var wet := float(submerged_points) / float_points.size()
	var fwd := -global_basis.z
	var right := global_basis.x
	var v_fwd := linear_velocity.dot(fwd)
	var v_side := linear_velocity.dot(right)

	# engine
	var push := ENGINE_ACCEL * (throttle if throttle > 0 else throttle * REVERSE_FACTOR)
	apply_central_force(fwd * push * mass * wet)
	# hull drag: quadratic forward drag sets the top speed; sideways drag acts as a keel
	var drag_k := ENGINE_ACCEL / (TOP_SPEED * TOP_SPEED)
	apply_central_force(-fwd * v_fwd * absf(v_fwd) * drag_k * mass * wet)
	apply_central_force(-right * v_side * 1.6 * mass * wet)
	# rudder: turning works best with water flowing past, but the wheels can pivot slowly at rest
	var turn_auth := 0.35 + 0.65 * clampf(absf(v_fwd) / 6.0, 0.0, 1.0)
	var dir_sign := -1.0 if v_fwd < -0.5 else 1.0
	apply_torque(Vector3.UP * -steer * TURN_ACCEL * turn_auth * dir_sign * inertia.y * wet)


func _process(delta: float) -> void:
	# paddle wheels turn with speed and throttle
	var v_fwd := linear_velocity.dot(-global_basis.z)
	paddle_angle += (v_fwd * 0.35 + throttle * 2.5) * delta
	for p in paddles:
		p.rotation.x = -paddle_angle
	if engine.playing:
		engine.pitch_scale = 0.8 + absf(throttle) * 0.45
		engine.volume_db = lerpf(-8.0, 0.0, absf(throttle))
	if driver and use_chase:
		chase_cam.follow(global_position + Vector3.UP * 5.0, global_rotation.y, delta)
