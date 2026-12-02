class_name Winch
extends Node3D
## Dock crane for loading heavy cargo onto the boat.
## A/D or left stick: swing the arm.  W/S or RT/LT: raise/lower the hook.
## F/LMB or X: grab or release whatever is under the hook.  E/Q or Y/B: step off.

const SWING_SPEED := 0.7     # rad/s
const HOOK_SPEED := 3.0      # m/s
const MIN_ROPE := 1.5
const MAX_ROPE := 14.0
const GRAB_RANGE := 2.2

var swivel: Node3D
var hook: MeshInstance3D
var rope: MeshInstance3D
var anchor_local := Vector3.ZERO   # rope top (arm tip) in swivel space
var rope_len := 4.0
var operator: Player = null
var held_cargo: Cargo = null
var cam: OrbitCam
var _enter_time := 0
var _last_hook_pos := Vector3.ZERO
var _hook_vel := Vector3.ZERO
var motor: AudioStreamPlayer3D


func setup(model: PackedScene, full_basis: Basis, pos: Vector3) -> void:
	name = "DockWinch"
	add_to_group("interactable")
	position = pos
	swivel = Node3D.new()
	swivel.name = "Swivel"
	add_child(swivel)
	var visual: Node3D = model.instantiate()
	visual.transform = Transform3D(full_basis, Vector3.ZERO)
	swivel.add_child(visual)
	# Remove the original hook sphere: we draw our own.
	for mi in WorldBuilder._mesh_instances(visual):
		if mi.name == "Sphere":
			mi.visible = false

	# Arm tip: the original HookTarget sat at (0, -8.11, 5.29) in the crane's Unity space,
	# with the arm continuing up to ~9 m. Godot space mirrors Z.
	anchor_local = full_basis * Vector3(0, -8.11, -9.0)
	var hook_target := full_basis * Vector3(0, -8.11, -5.29)
	rope_len = anchor_local.y - hook_target.y

	var body := StaticBody3D.new()   # so the player can't walk through the mast
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.9
	cyl.height = 10.0
	cs.shape = cyl
	cs.position.y = 5.0
	body.add_child(cs)
	add_child(body)

	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.22, 0.22, 0.24)
	metal.metallic = 0.8
	metal.roughness = 0.4
	hook = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.7
	hook.mesh = sm
	hook.material_override = metal
	add_child(hook)
	rope = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.04
	cm.bottom_radius = 0.04
	cm.height = 1.0
	rope.mesh = cm
	var rope_mat := StandardMaterial3D.new()
	rope_mat.albedo_color = Color(0.35, 0.3, 0.22)
	rope.material_override = rope_mat
	add_child(rope)

	cam = OrbitCam.new(18.0, -0.45)
	add_child(cam)
	cam.exclude(body)

	motor = AudioStreamPlayer3D.new()
	motor.stream = WorldBuilder.load_loop("res://assets/audio/BoatLoop.ogg")
	motor.pitch_scale = 1.6
	motor.volume_db = -14.0
	motor.unit_size = 6.0
	add_child(motor)


func hook_position() -> Vector3:
	return swivel.global_transform * anchor_local - Vector3(0, rope_len, 0)


# ---------------------------------------------------------------- interaction
func interact_point() -> Vector3:
	return global_position + Vector3(0, 1.0, 0)


func interact_radius() -> float:
	return 4.0


func interact_label() -> String:
	return "Operate the winch"


func interact(p: Player) -> void:
	if operator:
		return
	operator = p
	_enter_time = Time.get_ticks_msec()
	p.set_active(false)
	remove_from_group("interactable")
	cam.global_position = global_position + Vector3.UP * 5.0
	cam.yaw_offset = 0.0
	cam.make_current()
	motor.play()
	GameState.say("%s swing   %s hook up/down   %s grab/release   %s step off" % [
		Controls.label("swing"), Controls.label("hook"), Controls.label("grab"), Controls.label("exit_vehicle")])


func leave() -> void:
	var p := operator
	operator = null
	add_to_group("interactable")
	motor.stop()
	var out := global_position + (swivel.global_basis * Vector3(0, 0, 2.5)).normalized() * 2.5 + Vector3.UP * 0.5
	p.place_at(out, hook_position() - global_position)
	p.set_active(true)


func _unhandled_input(event: InputEvent) -> void:
	if not operator or Time.get_ticks_msec() - _enter_time < 250:
		return
	if event.is_action_pressed("exit_vehicle") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		leave()
	elif event.is_action_pressed("grab"):
		if held_cargo:
			_release()
		else:
			_grab()
	else:
		cam.look_input(event)


func _grab() -> void:
	var best: Cargo = null
	var best_d := GRAB_RANGE
	var hp := hook_position()
	for c in get_tree().get_nodes_in_group("cargo"):
		if c.carried:
			continue
		var d: float = hp.distance_to(c.center()) - c.radius() * 0.6
		if d < best_d:
			best_d = d
			best = c
	if best:
		held_cargo = best
		best.pick_up(self)
	else:
		GameState.say("Nothing under the hook - lower it onto some cargo.")


func _release() -> void:
	var c := held_cargo
	held_cargo = null
	c.release(_hook_vel)


func _physics_process(delta: float) -> void:
	var moving := false
	if operator:
		var swing := Input.get_axis("move_left", "move_right")
		if swing != 0.0:
			swivel.rotate_y(-swing * SWING_SPEED * delta)
			moving = true
		var lift := Input.get_action_strength("hook_up") - Input.get_action_strength("hook_down")
		if lift != 0.0:
			rope_len = clampf(rope_len - lift * HOOK_SPEED * delta, MIN_ROPE, MAX_ROPE)
			moving = true
		motor.volume_db = lerpf(motor.volume_db, -6.0 if moving else -18.0, clampf(delta * 6.0, 0, 1))

	var hp := hook_position()
	_hook_vel = (hp - _last_hook_pos) / maxf(delta, 0.0001)
	_last_hook_pos = hp
	hook.global_position = hp
	var top := swivel.global_transform * anchor_local
	rope.global_position = (top + hp) * 0.5
	rope.global_basis = Basis.IDENTITY.scaled(Vector3(1, rope_len, 1))

	if held_cargo:
		if not is_instance_valid(held_cargo) or held_cargo.carried_by != self:
			held_cargo = null
		else:
			var t := held_cargo.global_transform
			var hang := hp - Vector3(0, held_cargo.radius() * 0.5 + 0.3, 0)
			t.origin = t.origin.lerp(held_cargo.origin_for_center(hang, t.basis), clampf(12.0 * delta, 0, 1))
			held_cargo.global_transform = t


func _process(delta: float) -> void:
	if operator:
		# stand behind the mast, looking out along the arm
		var arm := hook_position() - global_position
		arm.y = 0.0
		var heading := atan2(-arm.x, -arm.z) if arm.length() > 0.1 else 0.0
		cam.follow(global_position.lerp(hook_position(), 0.5) + Vector3.UP * 2.0, heading, delta)
