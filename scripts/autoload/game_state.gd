extends Node
## Global game state: money, delivered cargo, and the cargo catalogue.

signal money_changed(total: int, delta: int, reason: String)
signal cargo_delivered(kind: String, value: int)
signal message(text: String)

const WATER_LEVEL := 50.0

## What each kind of cargo is called and what the harbor market pays for it.
## (The 2019 demo only defined the treasure's 1000 gold; the rest are new.)
const CARGO := {
	"crate": {"name": "Crate", "value": 100, "mass": 25.0, "floats": 1.4},
	"crate_small": {"name": "Supply box", "value": 60, "mass": 15.0, "floats": 1.4},
	"barrel": {"name": "Barrel", "value": 150, "mass": 40.0, "floats": 1.3},
	"log": {"name": "Driftwood", "value": 40, "mass": 60.0, "floats": 1.6},
	"gold": {"name": "Fort gold", "value": 1000, "mass": 20.0, "floats": 0.0},
}

var money := 0
var delivered := {}          # kind -> count
var total_cargo := 0         # how many deliverable items exist this run
var treasure_found := false


func reset() -> void:
	money = 0
	delivered = {}
	total_cargo = 0
	treasure_found = false


func delivered_count() -> int:
	var n := 0
	for k in delivered:
		n += delivered[k]
	return n


func deliver(kind: String) -> int:
	var info: Dictionary = CARGO.get(kind, {"name": kind, "value": 10})
	var value: int = info["value"]
	delivered[kind] = delivered.get(kind, 0) + 1
	money += value
	money_changed.emit(money, value, info["name"])
	cargo_delivered.emit(kind, value)
	return value


func say(text: String) -> void:
	message.emit(text)
