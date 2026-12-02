class_name WorldBuilder
extends RefCounted
## Builds the bayou from the data converted out of the 2019 Unity build
## (see tools/export_level.py): terrain, static scenery, trees, water,
## lights, ambient sounds and campfires.

const DATA_PATH := "res://data/level.json"

var root: Node3D
var data: Dictionary


func _init(p_root: Node3D) -> void:
	root = p_root
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	data = JSON.parse_string(f.get_as_text())


func build_all() -> void:
	build_environment()
	build_terrain()
	build_static_level()
	build_trees()
	build_water()
	build_lights()
	build_sounds()
	build_fires()


# ---------------------------------------------------------------- environment
func build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.38, 0.52, 0.62)
	sky_mat.sky_horizon_color = Color(0.72, 0.74, 0.66)
	sky_mat.ground_horizon_color = Color(0.55, 0.58, 0.5)
	sky_mat.ground_bottom_color = Color(0.2, 0.22, 0.18)
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.4
	# bayou haze
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.66, 0.58)
	env.fog_density = 0.0016
	env.fog_aerial_perspective = 0.4
	env.fog_sky_affect = 0.3
	env.volumetric_fog_enabled = false
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08

	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)


# ---------------------------------------------------------------- terrain
func build_terrain() -> void:
	var terrain_scene: PackedScene = load("res://assets/terrain/terrain.glb")
	var vis := terrain_scene.instantiate()
	vis.name = "TerrainVisual"
	root.add_child(vis)
	for mi in _mesh_instances(vis):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var mat = mi.get_active_material(0)
		if mat is StandardMaterial3D:
			mat.roughness = 0.95
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	# Physics: one HeightMapShape3D per terrain, read from the raw float heights.
	for t in data["terrains"]:
		var res: int = t["resolution"]
		var bytes := FileAccess.get_file_as_bytes("res://assets/terrain/%s.bin" % t["name"])
		var heights := bytes.to_float32_array()
		var shape := HeightMapShape3D.new()
		shape.map_width = res
		shape.map_depth = res
		shape.map_data = heights
		var body := StaticBody3D.new()
		body.name = "TerrainCollision_" + str(t["name"])
		var cs := CollisionShape3D.new()
		cs.shape = shape
		var size: Array = t["size"]
		var origin: Array = t["origin"]
		var sx: float = size[0] / float(res - 1)
		var sz: float = size[1] / float(res - 1)
		# HeightMapShape3D is centred on its node and spaced 1 unit apart: scale to fit.
		body.position = Vector3(origin[0] + size[0] * 0.5, origin[1], origin[2] + size[1] * 0.5)
		cs.scale = Vector3(sx, 1.0, sz)
		body.add_child(cs)
		root.add_child(body)


# ---------------------------------------------------------------- static level
func build_static_level() -> void:
	var level: PackedScene = load("res://assets/level/level.glb")
	var inst := level.instantiate()
	inst.name = "Level"
	root.add_child(inst)
	for mi in _mesh_instances(inst):
		if mi.mesh == null:
			continue
		var aabb := mi.get_aabb()
		# Skip collision for tiny decorations (pebbles, bricks) so the player doesn't snag on them.
		if aabb.size.length() * mi.global_transform.basis.get_scale().x < 0.6:
			continue
		mi.create_trimesh_collision()


# ---------------------------------------------------------------- trees
func build_trees() -> void:
	var groups := {}
	for g in data["trees"]:
		var p: String = g["prototype"]
		if not groups.has(p):
			groups[p] = []
		groups[p].append_array(g["instances"])
	for proto in groups:
		var scene: PackedScene = load("res://assets/trees/%s.glb" % proto)
		var tmp := scene.instantiate()
		var meshes := _mesh_instances(tmp)
		if meshes.is_empty():
			tmp.free()
			continue
		# First mesh = most detailed LOD, last = cheapest. Draw near/far with visibility ranges.
		var lods := [[meshes[0], 0.0, 140.0], [meshes[meshes.size() - 1], 130.0, 2000.0]]
		for lod in lods:
			var mi: MeshInstance3D = lod[0]
			var local := _transform_in(mi, tmp)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mi.mesh
			var inst: Array = groups[proto]
			mm.instance_count = inst.size()
			for i in inst.size():
				var it: Array = inst[i]
				var b := Basis(Vector3.UP, it[3]).scaled(Vector3(it[4], it[5], it[4]))
				mm.set_instance_transform(i, Transform3D(b, Vector3(it[0], it[1], it[2])) * local)
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Trees_%s_%d" % [proto, lods.find(lod)]
			mmi.multimesh = mm
			mmi.visibility_range_begin = lod[1]
			mmi.visibility_range_end = lod[2]
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			mmi.visibility_range_end_margin = 10.0
			mmi.visibility_range_begin_margin = 10.0
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lod[1] == 0.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mmi)
		tmp.free()


# ---------------------------------------------------------------- water
func build_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(4000, 4000)
	plane.subdivide_width = 1
	plane.subdivide_depth = 1
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/water.gdshader")
	mat.set_shader_parameter("normal_a", _noise_normal(11, 0.012))
	mat.set_shader_parameter("normal_b", _noise_normal(37, 0.02))
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	mi.mesh = plane
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, GameState.WATER_LEVEL, 0)
	root.add_child(mi)


func _noise_normal(seed_value: int, freq: float) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = freq
	n.fractal_octaves = 3
	var t := NoiseTexture2D.new()
	t.noise = n
	t.width = 512
	t.height = 512
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = 4.0
	return t


# ---------------------------------------------------------------- lights
func build_lights() -> void:
	for l in data["lights"]:
		var c: Array = l["color"]
		var color := Color(c[0], c[1], c[2])
		var p := _v(l["pos"])
		if l["type"] == "directional":
			var sun := DirectionalLight3D.new()
			sun.name = "Sun"
			sun.light_color = color
			sun.light_energy = 1.25
			sun.shadow_enabled = true
			sun.directional_shadow_max_distance = 250.0
			var dir := _v(l["dir"]).normalized()
			sun.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), Vector3.ZERO)
			root.add_child(sun)
		else:
			var o := OmniLight3D.new()
			o.light_color = color
			o.light_energy = float(l["intensity"]) * 0.8
			o.omni_range = float(l["range"])
			o.position = p
			o.distance_fade_enabled = true
			o.distance_fade_begin = 120.0
			o.distance_fade_length = 30.0
			root.add_child(o)


# ---------------------------------------------------------------- sounds
func build_sounds() -> void:
	for s in data["sounds"]:
		if not s.has("pos"):
			continue
		var stream := load_loop("res://assets/audio/%s.ogg" % s["clip"])
		if stream == null:
			continue
		var a := AudioStreamPlayer3D.new()
		a.name = "Ambience_" + str(s["name"])
		a.stream = stream
		a.position = _v(s["pos"])
		a.max_distance = float(s["max_distance"])
		a.unit_size = maxf(5.0, float(s["max_distance"]) * 0.15)
		a.volume_db = linear_to_db(maxf(0.05, float(s["volume"])))
		a.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		a.autoplay = true
		root.add_child(a)


static func load_loop(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var st = load(path)   # untyped: .loop only exists on the Ogg subclass
	if st is AudioStreamOggVorbis:
		st = st.duplicate()
		st.loop = true
	return st


# ---------------------------------------------------------------- fires
func build_fires() -> void:
	for p in data["fires"]:
		root.add_child(make_fire(_v(p)))


static func make_fire(pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	var parts := CPUParticles3D.new()
	parts.amount = 40
	parts.lifetime = 0.9
	parts.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	parts.emission_sphere_radius = 0.25
	parts.direction = Vector3.UP
	parts.spread = 12.0
	parts.gravity = Vector3(0, 1.5, 0)
	parts.initial_velocity_min = 0.4
	parts.initial_velocity_max = 1.0
	parts.scale_amount_min = 0.25
	parts.scale_amount_max = 0.5
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1, 0.0))
	parts.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.85, 0.4, 1.0))
	grad.set_color(1, Color(0.8, 0.15, 0.02, 0.0))
	parts.color_ramp = grad
	var quad := QuadMesh.new()
	quad.size = Vector2(0.6, 0.6)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	var g := GradientTexture2D.new()
	var gg := Gradient.new()
	gg.set_color(0, Color(1, 1, 1, 1))
	gg.set_color(1, Color(1, 1, 1, 0))
	g.gradient = gg
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	mat.albedo_texture = g
	quad.material = mat
	parts.mesh = quad
	n.add_child(parts)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.25)
	light.light_energy = 1.6
	light.omni_range = 9.0
	light.position = Vector3(0, 0.6, 0)
	light.set_script(load("res://scripts/world/flicker.gd"))
	n.add_child(light)
	return n


# ---------------------------------------------------------------- helpers
static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func basis_from(a: Array) -> Basis:
	# exporter stores the 3 basis columns one after another
	return Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8]))


static func _mesh_instances(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_mesh_instances(c))
	return out


static func _transform_in(n: Node3D, ancestor: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != ancestor:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	if ancestor is Node3D:
		t = (ancestor as Node3D).transform * t
	return t
