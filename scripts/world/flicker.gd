extends OmniLight3D
## Campfire light flicker.

var _base := 1.6
var _t := randf() * 10.0


func _ready() -> void:
	_base = light_energy


func _process(delta: float) -> void:
	_t += delta
	light_energy = _base * (0.85 + 0.15 * sin(_t * 13.0) * sin(_t * 7.3 + 1.0))
