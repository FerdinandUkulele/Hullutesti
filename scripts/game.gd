extends Node3D
## Game scene: builds the bayou, then places the player, the riverboat, the dock winch,
## all the cargo, the treasure chest and the harbor market.

const HARBOR_CENTER := Vector3(-312.0, 50.0, 338.0)
const HARBOR_SIZE := Vector3(40.0, 16.0, 40.0)

var builder: WorldBuilder
var player: Player
var hud: Hud


func _ready() -> void:
	GameState.reset()
	builder = WorldBuilder.new(self)
	builder.build_all()
	_spawn_props()
	_spawn_market()
	_spawn_player()
	hud = Hud.new()
	add_child(hud)
	player.prompt_changed.connect(hud.set_prompt)
	add_child(PauseMenu.new())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	GameState.say("Welcome to the bayou. The riverboat is moored just ahead.")


func _spawn_props() -> void:
	var models := {}
	var placed_logs: Array[Vector3] = []
	for p in builder.data["props"]:
		var model_id: String = p["model"]
		if not models.has(model_id):
			models[model_id] = load("res://assets/props/%s.glb" % model_id)
		var model: PackedScene = models[model_id]
		var pos := WorldBuilder._v(p["pos"])
		var b := WorldBuilder.basis_from(p["basis"])
		match p["type"]:
			"riverboat":
				var boat := Boat.new()
				add_child(boat)
				boat.setup(model, b, pos + Vector3.UP * 0.5, builder.data.get("boat", {}))
			"winch":
				var w := Winch.new()
				add_child(w)
				w.setup(model, b, pos)
			"treasure":
				var chest := TreasureChest.new()
				add_child(chest)
				chest.setup(model, b, pos)
			_:
				# the original scene stacks some driftwood exactly on top of other pieces: merge those
				if p["type"] == "log":
					var dup := false
					for q in placed_logs:
						if q.distance_to(pos) < 0.6:
							dup = true
							break
					if dup:
						continue
					placed_logs.append(pos)
				var c := Cargo.new()
				add_child(c)
				c.setup(p["type"], model, b, pos + Vector3.UP * 0.05)
				c.sleeping = pos.y > GameState.WATER_LEVEL + 0.5
				GameState.total_cargo += 1


func _spawn_market() -> void:
	var zone := DeliveryZone.new()
	add_child(zone)
	zone.setup(HARBOR_CENTER, HARBOR_SIZE)


func _spawn_player() -> void:
	var spawn := Marker3D.new()
	spawn.name = "PlayerSpawn"
	spawn.add_to_group("spawn")
	spawn.position = WorldBuilder._v(builder.data["spawns"]["player"]["pos"]) + Vector3.UP * 0.5
	add_child(spawn)
	player = Player.new()
	player.name = "Player"
	add_child(player)
	var boat := get_tree().get_first_node_in_group("boat") as Node3D
	player.place_at(spawn.position, (boat.global_position - spawn.position) if boat else Vector3.ZERO)
