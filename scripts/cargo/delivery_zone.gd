class_name DeliveryZone
extends Area3D
## The harbor market. Any cargo left inside (on the dock, or still on the boat's deck)
## for a moment is sold. This finishes the loop the 2019 demo's ScoreManager started.

const SELL_DELAY := 1.2

var size := Vector3(36, 16, 36)
var _timers := {}
var _sound: AudioStreamPlayer3D


func setup(center: Vector3, p_size: Vector3) -> void:
	name = "HarborMarket"
	size = p_size
	position = center
	monitoring = true
	monitorable = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	add_child(cs)
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)

	# marker: a soft beam of light and a market_label you can see across the bayou
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.2
	cyl.bottom_radius = 1.2
	cyl.height = 70.0
	cyl.cap_top = false
	cyl.cap_bottom = false
	beam.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.85, 0.35, 0.18)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = Vector3(0, 35.0 - size.y * 0.5, 0)
	add_child(beam)

	var market_label := Label3D.new()
	market_label.text = "HARBOR MARKET\nbring cargo here"
	market_label.font_size = 160
	market_label.outline_size = 24
	market_label.pixel_size = 0.02
	market_label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	market_label.modulate = Color(1.0, 0.92, 0.7)
	market_label.position = Vector3(0, 10.0, 0)
	market_label.no_depth_test = false
	add_child(market_label)

	# edge outline at water level
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = size.x * 0.5 - 0.3
	tm.outer_radius = size.x * 0.5
	ring.mesh = tm
	ring.material_override = mat
	ring.position = Vector3(0, GameState.WATER_LEVEL + 0.15 - center.y, 0)
	add_child(ring)

	_sound = AudioStreamPlayer3D.new()
	_sound.stream = load("res://assets/audio/TreasureFound.ogg")
	_sound.unit_size = 30.0
	add_child(_sound)


func _on_enter(b: Node) -> void:
	if b is Cargo:
		_timers[b] = 0.0   # (sold once it has sat inside for SELL_DELAY seconds)


func _on_exit(b: Node) -> void:
	_timers.erase(b)


func _physics_process(delta: float) -> void:
	for b in _timers.keys():
		if not is_instance_valid(b):
			_timers.erase(b)
			continue
		var c: Cargo = b
		if c.carried:
			_timers[b] = 0.0
			continue
		_timers[b] += delta
		if _timers[b] >= SELL_DELAY:
			_timers.erase(b)
			var value := GameState.deliver(c.kind)
			GameState.say("Sold %s for $%d" % [c.display_name(), value])
			_sound.pitch_scale = 1.0 if c.kind == "gold" else 1.5
			_sound.volume_db = 0.0 if c.kind == "gold" else -8.0
			_sound.play()
			c.sell()
