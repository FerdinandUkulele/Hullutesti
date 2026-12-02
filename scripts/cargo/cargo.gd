class_name Cargo
extends RigidBody3D
## A deliverable item (crate, barrel, driftwood, gold). Floats if it is made of wood,
## can be carried by the player or lifted by the dock winch, and is sold at the harbor.

var kind := "crate"
var carried := false
var carried_by: Node = null
var carry_basis := Basis.IDENTITY
var _radius := 0.5
var _half_height := 0.5
var _center_local := Vector3.ZERO   # model pivots aren't always at the middle of the mesh


## model: PackedScene of the prop; full_basis: rotation *and* scale from the original scene.
func setup(p_kind: String, model: PackedScene, full_basis: Basis, pos: Vector3) -> void:
	kind = p_kind
	add_to_group("cargo")
	var info: Dictionary = GameState.CARGO.get(kind, {})
	mass = info.get("mass", 20.0)
	var scale_v := full_basis.get_scale()
	# parent is the world root at the origin, so local == global (and we may not be in the tree yet)
	transform = Transform3D(full_basis.orthonormalized(), pos)
	continuous_cd = true
	linear_damp = 0.05
	angular_damp = 0.3
	can_sleep = true
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.rough = true
	physics_material_override = pm

	var visual: Node3D = model.instantiate()
	visual.name = "Visual"
	visual.scale = scale_v
	add_child(visual)

	var pts := PackedVector3Array()
	for mi in WorldBuilder._mesh_instances(visual):
		if mi.mesh == null:
			continue
		# includes the Visual node's own transform (the scale), so points end up in body space
		var t := WorldBuilder._transform_in(mi, visual)
		for s in mi.mesh.get_surface_count():
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			var step := maxi(1, verts.size() / 300)
			for i in range(0, verts.size(), step):
				pts.append(t * verts[i])
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = shape
	add_child(cs)
	var aabb := AABB()
	if pts.size() > 0:
		aabb = AABB(pts[0], Vector3.ZERO)
		for p in pts:
			aabb = aabb.expand(p)
	_radius = aabb.size.length() * 0.5
	_half_height = aabb.size.y * 0.5
	_center_local = aabb.get_center()


func display_name() -> String:
	return GameState.CARGO.get(kind, {}).get("name", kind)


func value() -> int:
	return GameState.CARGO.get(kind, {}).get("value", 0)


func radius() -> float:
	return _radius


## Where the middle of the object is, in world space.
func center() -> Vector3:
	return global_transform * _center_local


## Origin that puts the object's middle at `point` with the given rotation.
func origin_for_center(point: Vector3, b: Basis) -> Vector3:
	return point - b * _center_local


func pick_up(by: Node3D) -> void:
	carried = true
	carried_by = by
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	if by is PhysicsBody3D:
		add_collision_exception_with(by as PhysicsBody3D)
	var yaw := by.global_rotation.y
	carry_basis = Basis(Vector3.UP, -yaw) * global_basis


func release(vel: Vector3) -> void:
	var by := carried_by
	carried = false
	carried_by = null
	freeze = false
	linear_velocity = vel
	angular_velocity = Vector3.ZERO
	if by is PhysicsBody3D:
		# keep ignoring the carrier for a moment so we don't kick it on release
		await get_tree().create_timer(0.4).timeout
		if is_instance_valid(by) and is_instance_valid(self):
			remove_collision_exception_with(by as PhysicsBody3D)


func _physics_process(_delta: float) -> void:
	if carried or freeze:
		return
	var floats: float = GameState.CARGO.get(kind, {}).get("floats", 1.0)
	var mid := center()
	var bottom := mid.y - _half_height
	var submerged := clampf((GameState.WATER_LEVEL - bottom) / maxf(0.2, _half_height * 2.0), 0.0, 1.0)
	if submerged <= 0.0:
		return
	var g := 9.8
	apply_force(Vector3.UP * mass * g * floats * submerged, mid - global_position)
	# water drag
	apply_central_force(-linear_velocity * mass * 0.8 * submerged)
	apply_torque(-angular_velocity * mass * 0.5 * submerged)


## Sold at the harbor: little splash of particles and vanish.
func sell() -> void:
	set_physics_process(false)
	freeze = true
	var tw := create_tween()
	var visual: Node3D = get_node("Visual")
	for c in get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", true)
	tw.tween_property(visual, "scale", visual.scale * 0.01, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)
