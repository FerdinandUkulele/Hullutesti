class_name TreasureChest
extends StaticBody3D
## The fort's treasure chest ("arkku" in the original). In the 2019 demo clicking it
## played a sound and woke the castle spirits. Here opening it also spills out a bag of
## gold that has to be carried down to the boat and sold at the harbor.

var opened := false
var _spirits: AudioStreamPlayer3D
var _chime: AudioStreamPlayer3D
var _model_scale := 1.0


func setup(model: PackedScene, full_basis: Basis, pos: Vector3) -> void:
	name = "TreasureChest"
	add_to_group("interactable")
	_model_scale = full_basis.get_scale().x
	transform = Transform3D(full_basis.orthonormalized(), pos)
	var visual: Node3D = model.instantiate()
	visual.scale = full_basis.get_scale()
	add_child(visual)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.2, 4.2, 5.0) * _model_scale
	cs.shape = box
	cs.position = Vector3(0, 2.1, 0) * _model_scale
	add_child(cs)
	_chime = AudioStreamPlayer3D.new()
	_chime.stream = load("res://assets/audio/TreasureFound.ogg")
	_chime.unit_size = 10.0
	add_child(_chime)
	_spirits = AudioStreamPlayer3D.new()
	_spirits.stream = WorldBuilder.load_loop("res://assets/audio/CastleSpirits.ogg")
	_spirits.unit_size = 25.0
	_spirits.max_distance = 200.0
	add_child(_spirits)


func interact_point() -> Vector3:
	return global_position + Vector3.UP * 1.0


func interact_radius() -> float:
	return 3.5


func interact_label() -> String:
	return "Open the chest"


func interact(_p: Player) -> void:
	if opened:
		return
	opened = true
	remove_from_group("interactable")
	_chime.play()
	_spirits.play()
	GameState.treasure_found = true
	GameState.say("The fort's gold! The spirits are stirring... get it to the harbor.")
	var gold := Cargo.new()
	get_parent().add_child(gold)
	var front := global_position - global_basis.z * 3.0 * _model_scale + Vector3.UP * 1.5
	gold.setup("gold", make_gold_model(), Basis.IDENTITY, front)
	GameState.total_cargo += 1


static func make_gold_model() -> PackedScene:
	var root := Node3D.new()
	root.name = "GoldSack"
	var sack := MeshInstance3D.new()
	sack.name = "Sack"
	var sm := SphereMesh.new()
	sm.radius = 0.45
	sm.height = 0.8
	sack.mesh = sm
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.45, 0.32, 0.18)
	cloth.roughness = 1.0
	sack.material_override = cloth
	root.add_child(sack)
	sack.owner = root
	for i in 5:
		var coin := MeshInstance3D.new()
		coin.name = "Coin%d" % i
		var cm := CylinderMesh.new()
		cm.top_radius = 0.12
		cm.bottom_radius = 0.12
		cm.height = 0.03
		coin.mesh = cm
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color(1.0, 0.78, 0.25)
		gold.metallic = 1.0
		gold.roughness = 0.25
		gold.emission_enabled = true
		gold.emission = Color(0.4, 0.28, 0.05)
		coin.material_override = gold
		coin.position = Vector3(cos(i * 1.3) * 0.25, 0.38 + i * 0.03, sin(i * 1.3) * 0.25)
		coin.rotation = Vector3(0.3 * i, 0, 0.2)
		root.add_child(coin)
		coin.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	return ps
