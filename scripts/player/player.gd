class_name Player
extends CharacterBody3D
## First-person player on foot.
## Keyboard + mouse: WASD move, mouse look, Space jump, Shift sprint, E use, F/LMB grab, G/RMB throw.
## Gamepad: left stick move, right stick look, A jump, L3 sprint, Y use, X grab, RB throw.

signal prompt_changed(text: String)

const WALK_SPEED := 5.0
const SPRINT_SPEED := 9.0
const SWIM_SPEED := 3.0
const JUMP_VELOCITY := 5.5
const GRAVITY := 16.0
const MOUSE_SENS := 0.0025
const PAD_LOOK_SPEED := 2.6     # radians / second at full stick
const REACH := 3.5
const THROW_SPEED := 11.0

var head: Node3D
var camera: Camera3D
var ray: RayCast3D
var held: Cargo = null
var active := true
var _prompt := ""
var _interact_target = null   # untyped: any node with interact_point()/interact()


func _ready() -> void:
	add_to_group("player")
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	add_child(col)
	head = Node3D.new()
	head.position.y = 1.6
	add_child(head)
	camera = Camera3D.new()
	camera.fov = 75
	camera.near = 0.05
	camera.far = 3000
	head.add_child(camera)
	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -REACH)
	ray.add_exception(self)
	ray.collide_with_areas = false
	camera.add_child(ray)
	camera.current = true


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(-event.relative.x * MOUSE_SENS, -event.relative.y * MOUSE_SENS)
	elif event.is_action_pressed("grab"):
		if held:
			drop(false)
		else:
			try_grab()
	elif event.is_action_pressed("throw") and held:
		drop(true)
	elif event.is_action_pressed("interact"):
		if _interact_target and _interact_target.has_method("interact"):
			# consume the press so the boat/winch we just boarded doesn't see it as "leave"
			get_viewport().set_input_as_handled()
			_interact_target.interact(self)


func _look(yaw: float, pitch: float) -> void:
	rotate_y(yaw)
	head.rotation.x = clampf(head.rotation.x + pitch, deg_to_rad(-85), deg_to_rad(85))


func _physics_process(delta: float) -> void:
	if not active:
		return
	var pad_look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if pad_look != Vector2.ZERO:
		_look(-pad_look.x * PAD_LOOK_SPEED * delta, -pad_look.y * PAD_LOOK_SPEED * 0.7 * delta)

	var in_water := global_position.y < GameState.WATER_LEVEL - 1.1
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var speed := SWIM_SPEED if in_water else (SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED)

	if in_water:
		# float up to the surface and paddle around
		velocity.y = move_toward(velocity.y, 1.8, 12.0 * delta)
		if Input.is_action_pressed("jump"):
			velocity.y = 3.0
	elif not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY

	var accel := 10.0 if is_on_floor() or in_water else 3.0
	velocity.x = lerpf(velocity.x, dir.x * speed, clampf(accel * delta, 0, 1))
	velocity.z = lerpf(velocity.z, dir.z * speed, clampf(accel * delta, 0, 1))
	move_and_slide()

	if global_position.y < -20.0:
		var spawn := get_tree().get_first_node_in_group("spawn") as Node3D
		if spawn:
			global_position = spawn.global_position
			velocity = Vector3.ZERO

	_update_held(delta)
	_update_prompt()


# ---------------------------------------------------------------- carrying
func _hold_point() -> Vector3:
	var dist := 1.8
	if held:
		dist += held.radius()
	return camera.global_position - camera.global_basis.z * dist


func try_grab() -> void:
	var c := _cargo_in_view()
	if c and not c.carried:
		held = c
		c.pick_up(self)


func drop(throw: bool) -> void:
	if not held:
		return
	var c := held
	held = null
	var v := velocity
	if throw:
		v += -camera.global_basis.z * THROW_SPEED / maxf(1.0, c.mass / 25.0)
	c.release(v)


func _update_held(delta: float) -> void:
	if not held:
		return
	if not is_instance_valid(held) or held.carried_by != self:
		held = null
		return
	var t := held.global_transform
	var yaw := Basis(Vector3.UP, rotation.y)
	t.basis = t.basis.slerp(yaw * held.carry_basis, clampf(8.0 * delta, 0, 1)).orthonormalized()
	var target := held.origin_for_center(_hold_point(), t.basis)
	t.origin = t.origin.lerp(target, clampf(18.0 * delta, 0, 1))
	held.global_transform = t


func _cargo_in_view() -> Cargo:
	ray.force_raycast_update()
	var hit := ray.get_collider()
	if hit is Cargo:
		return hit as Cargo
	return null


# ---------------------------------------------------------------- prompts
func _update_prompt() -> void:
	var text := ""
	_interact_target = null
	if held:
		text = "%s Drop   %s Throw" % [Controls.label("grab"), Controls.label("throw")]
	else:
		# nearest interactable (boat helm, winch, chest)
		var best_d := INF
		for n in get_tree().get_nodes_in_group("interactable"):
			if not n.has_method("interact_point"):
				continue
			var d: float = global_position.distance_to(n.interact_point())
			if d < n.interact_radius() and d < best_d:
				best_d = d
				_interact_target = n
		if _interact_target:
			text = "%s %s" % [Controls.label("interact"), _interact_target.interact_label()]
		var c := _cargo_in_view()
		if c and not c.carried:
			var line := "%s Pick up %s ($%d)" % [Controls.label("grab"), c.display_name(), c.value()]
			text = line if text == "" else text + "\n" + line
	if text != _prompt:
		_prompt = text
		prompt_changed.emit(text)


# ---------------------------------------------------------------- vehicles
## Called when entering a boat/winch: hide and freeze the walker.
func set_active(on: bool) -> void:
	active = on
	visible = on
	set_physics_process(on)
	for c in get_children():
		if c is CollisionShape3D:
			c.disabled = not on
	if on:
		camera.current = true
		velocity = Vector3.ZERO
	else:
		if held:
			drop(false)
		prompt_changed.emit("")
		_prompt = ""


func place_at(pos: Vector3, facing: Vector3 = Vector3.ZERO) -> void:
	global_position = pos
	if facing != Vector3.ZERO:
		var f := Vector3(facing.x, 0, facing.z).normalized()
		rotation.y = atan2(-f.x, -f.z)
	head.rotation.x = 0
