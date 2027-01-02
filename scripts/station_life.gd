class_name StationLife
extends Node3D
## Passengers getting off and on while the train stands, and the guard with a green flag.

const G = preload("res://scripts/geometry.gd")
const WALK_SECONDS: float = 2.4

var people: Array = [] # {"node", "from", "to", "delay"}
var guard: Node3D
var flag_arm: Node3D
var waving: bool = false
var wave_from: float = 0.0
var clock: float = 0.0
var vendor: Node3D
var vendor_from: float = 0.0

func _ready() -> void:
	guard = _person(Color("f2f2ee"), Color("1d2a44"))
	G.box(guard, Vector3(0, 1.72, 0), Vector3(0.34, 0.12, 0.34), Color("1d2a44")) # cap
	flag_arm = Node3D.new()
	flag_arm.position = Vector3(0.3, 1.25, 0)
	guard.add_child(flag_arm)
	G.box(flag_arm, Vector3(0.45, 0, 0), Vector3(0.9, 0.08, 0.08), Color("6b4a2e"))
	G.box(flag_arm, Vector3(0.95, 0.24, 0), Vector3(0.65, 0.48, 0.04), Color.WHITE, G.glow(Color("1fd15a")))
	guard.visible = false
	vendor = _person(Color("e8862a"), Color("d8d0c0"))
	G.box(vendor, Vector3(0.38, 0.85, 0), Vector3(0.26, 0.34, 0.26), Color("b9c0c4")) # kettle
	vendor.visible = false

## A small figure whose feet are at the node's origin.
func _person(shirt: Color, legs: Color) -> Node3D:
	var person := Node3D.new()
	add_child(person)
	G.box(person, Vector3(0, 0.35, 0), Vector3(0.3, 0.7, 0.22), legs)
	G.box(person, Vector3(0, 0.98, 0), Vector3(0.46, 0.62, 0.28), shirt)
	G.box(person, Vector3(0, 1.48, 0), Vector3(0.3, 0.34, 0.3), Color("a8714e"))
	return person

func reset() -> void:
	for p in people:
		p["node"].queue_free()
	people.clear()
	waving = false
	if guard:
		guard.visible = false
	if vendor:
		vendor.visible = false

## Places the guard on the platform just ahead of where the engine has stopped.
func post_guard(platform_x: float, train_distance: float) -> void:
	guard.position = Vector3(platform_x - 2.6, 1.08, -train_distance - RailWorld.FRONT - 7.0)
	guard.visible = true
	waving = false

func wave(train_distance: float) -> void:
	waving = true
	wave_from = train_distance

## Half the figures step out of the coaches, the other half step in.
func board(platform_x: float, train_distance: float, car_offsets: Array, passengers: bool) -> void:
	reset()
	post_guard(platform_x, train_distance)
	if not passengers:
		return
	vendor_from = -train_distance + 6.0
	vendor.position = Vector3(platform_x - 2.9, 1.08, vendor_from)
	vendor.visible = true
	var shirts: Array = [Color("c2453a"), Color("2f6fb0"), Color("e0a02c"), Color("3d8a5b"), Color("ece7da"), Color("8b4f96")]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(train_distance)
	clock = 0.0
	for i in range(1, car_offsets.size()):
		var z: float = -(train_distance - car_offsets[i])
		for k in range(4):
			var door := Vector3(platform_x - 1.7, 1.08, z + (-5.7 if k % 2 == 0 else 5.7) + rng.randf_range(-0.3, 0.3))
			var spot := Vector3(platform_x - rng.randf_range(3.6, 6.2), 1.08, door.z + rng.randf_range(-3.0, 3.0))
			var leaving: bool = k < 2
			var node := _person(shirts[rng.randi() % shirts.size()], Color("33363d"))
			node.position = door if leaving else spot
			node.visible = not leaving
			people.append({"node": node, "from": node.position, "to": spot if leaving else door,
				"delay": rng.randf_range(0.0, 0.8) if leaving else rng.randf_range(1.8, 3.2), "leaving": leaving})

func animate(delta: float, train_distance: float) -> void:
	clock += delta
	for p in people:
		var t: float = clampf((clock - p["delay"]) / WALK_SECONDS, 0.0, 1.0)
		var node: Node3D = p["node"]
		node.position = p["from"].lerp(p["to"], t)
		node.position.y += absf(sin(t * 22.0)) * 0.07 if t > 0.0 and t < 1.0 else 0.0
		if p["leaving"]:
			node.visible = clock > p["delay"]
		else:
			node.visible = t < 1.0 # gone once aboard
	if vendor.visible: # strolls along the windows
		vendor.position.z = vendor_from + minf(clock, 20.0) * 1.3
		vendor.rotation.y = -PI / 2.0
	if guard.visible:
		flag_arm.rotation.z = 0.9 + sin(clock * 7.0) * 0.45 if waving else -1.2
		if waving and train_distance > wave_from + 60.0:
			waving = false
