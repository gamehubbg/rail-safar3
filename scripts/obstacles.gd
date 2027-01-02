class_name Obstacles
extends Node3D
## A cow or a tractor on the line. Sound the horn; the tractor is slow, so brake as well.

const G = preload("res://scripts/geometry.gd")
const COW: int = 0
const TRACTOR: int = 1
const SLOTS: Array = [1900.0, 4450.0, 6720.0, 7900.0, 9950.0]
const PER_JOURNEY: int = 3
const COW_SECONDS: float = 4.0
const CLEAR_POINTS: int = 20
const HIT_PENALTY: int = 75

var items: Array = [] # {"at", "kind", "state": 0 waiting, 1 on the line, 2 done, "left": seconds}
var models: Array = []
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	models = [_cow(), _tractor()]

## Picks the places and kinds for a new journey; at least one of each kind.
func reset() -> void:
	var slots: Array = SLOTS.duplicate()
	while slots.size() > PER_JOURNEY:
		slots.remove_at(rng.randi() % slots.size())
	var kinds: Array = [COW, TRACTOR, rng.randi() % 2]
	var first: int = rng.randi() % 3
	items.clear()
	for i in range(slots.size()):
		items.append({"at": slots[i], "kind": kinds[(first + i) % 3], "state": 0, "left": -1.0, "clock": 0.0})
	for model in models:
		model.visible = false

func skip_before(distance: float) -> void:
	for item in items:
		if item["at"] <= distance:
			item["state"] = 2

## The obstacle now on the line, or an empty dictionary.
func current() -> Dictionary:
	for item in items:
		if item["state"] == 1:
			return item
	return {}

static func title(kind: int) -> String:
	return "GAAY" if kind == COW else "TRACTOR"

## The horn starts it moving. A tractor needs about as long as a train at line speed takes to arrive.
func horn(sight: float, line_speed: float) -> void:
	var item: Dictionary = current()
	if not item.is_empty() and item["left"] < 0.0:
		item["left"] = COW_SECONDS if item["kind"] == COW else sight / line_speed + 6.0
		item["total"] = item["left"]

## Returns "appeared", "cleared", "hit" or "".
func update(delta: float, distance: float, sight: float, branch: int) -> String:
	var item: Dictionary = current()
	if item.is_empty():
		for waiting in items:
			if waiting["state"] == 0 and waiting["at"] - distance <= sight and waiting["at"] > distance:
				waiting["state"] = 1
				_show(waiting, branch)
				return "appeared"
		return ""
	var model: Node3D = models[item["kind"]]
	if item["left"] >= 0.0:
		item["left"] = maxf(0.0, item["left"] - delta)
		# It walks or drives off to the left during the last few seconds.
		var moving: float = clampf(1.0 - item["left"] / minf(item["total"], 4.0), 0.0, 1.0)
		model.position.x = Route.lateral(item["at"], branch) - moving * 9.0
		if item["left"] == 0.0:
			item["state"] = 2
			return "cleared"
	if item["at"] - distance <= 5.0:
		item["state"] = 2
		model.visible = false
		return "hit"
	return ""

func _show(item: Dictionary, branch: int) -> void:
	for model in models:
		model.visible = false
	var node: Node3D = models[item["kind"]]
	node.position = Vector3(Route.lateral(item["at"], branch), 0.4, -item["at"] - RailWorld.FRONT)
	node.visible = true

func _cow() -> Node3D:
	var cow := Node3D.new()
	add_child(cow)
	var white := Color("e9e4d6")
	var brown := Color("8a5a36")
	G.box(cow, Vector3(0, 1.15, 0), Vector3(2.0, 0.95, 0.8), white)
	G.box(cow, Vector3(0.4, 1.3, 0), Vector3(0.7, 0.7, 0.84), brown)
	G.box(cow, Vector3(-1.2, 1.6, 0), Vector3(0.65, 0.55, 0.5), white)
	G.box(cow, Vector3(-1.55, 1.48, 0), Vector3(0.25, 0.3, 0.4), brown)
	for z in [-0.22, 0.22]:
		G.box(cow, Vector3(-1.1, 2.0, z), Vector3(0.12, 0.28, 0.1), Color("3a3028"))
	for x in [-0.7, 0.7]:
		for z in [-0.25, 0.25]:
			G.box(cow, Vector3(x, 0.35, z), Vector3(0.2, 0.75, 0.2), white)
	G.box(cow, Vector3(1.08, 1.1, 0), Vector3(0.1, 0.9, 0.1), brown)
	G.bake(cow)
	cow.scale = Vector3.ONE * 1.15
	cow.visible = false
	return cow

func _tractor() -> Node3D:
	var tractor := Node3D.new()
	add_child(tractor)
	var red := Color("d0301f")
	var tyre := Color("151515")
	G.box(tractor, Vector3(-0.5, 1.15, 0), Vector3(2.2, 0.8, 1.1), red)
	G.box(tractor, Vector3(1.0, 1.4, 0), Vector3(1.2, 0.6, 1.4), red)
	G.box(tractor, Vector3(-1.2, 2.0, 0.35), Vector3(0.14, 1.0, 0.14), tyre)
	G.box(tractor, Vector3(1.2, 2.35, 0), Vector3(0.6, 0.85, 0.6), Color("2f6fb0")) # driver
	G.box(tractor, Vector3(1.2, 2.98, 0), Vector3(0.42, 0.42, 0.42), Color("a8714e"))
	for z in [-0.9, 0.9]:
		var rear := G.cylinder(tractor, Vector3(1.1, 0.9, z), 0.9, 0.45, G.material(tyre))
		rear.rotation.x = PI / 2.0
		var front := G.cylinder(tractor, Vector3(-1.3, 0.5, z * 0.8), 0.5, 0.3, G.material(tyre))
		front.rotation.x = PI / 2.0
		var hub := G.cylinder(tractor, Vector3(1.1, 0.9, z * 1.28), 0.35, 0.05, G.material(Color("f2c230")))
		hub.rotation.x = PI / 2.0
	G.bake(tractor)
	tractor.visible = false
	return tractor
