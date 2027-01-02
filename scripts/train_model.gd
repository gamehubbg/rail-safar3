class_name TrainModel
extends RefCounted
## Locomotive and coaches. The loco is centred on the parent origin and faces -Z.

const G = preload("res://scripts/geometry.gd")
const COACHES: int = 6
const PITCH: float = 14.0

## Builds a train under `parent`: one node per vehicle so that each can follow the track.
## Returns [node, distance behind the locomotive origin] pairs. kind: 0 passenger, 1 express, 2 goods.
static func build(parent: Node3D, kind: int = 0) -> Array:
	var cars: Array = []
	var loco := Node3D.new()
	parent.add_child(loco)
	_locomotive(loco, kind)
	G.bake(loco)
	cars.append([loco, 0.0])
	var count: int = [6, 8, 12][kind]
	for i in range(count):
		var offset: float = 13.0 + i * 11.0 if kind == 2 else 14.2 + i * PITCH
		var car := Node3D.new()
		car.position.z = offset
		parent.add_child(car)
		if kind == 2:
			_wagon(car, i)
		else:
			_coach(car, 0.0, kind)
		G.bake(car)
		cars.append([car, offset])
	return cars

static func length(cars: Array) -> float:
	return cars[-1][1] + 8.0

static func _wagon(parent: Node3D, index: int) -> void:
	var colours: Array = [Color("7a3b24"), Color("5a4a3a"), Color("8a5a1f")]
	var body: Material = G.material(colours[index % 3], 0.75, 0.2)
	var rib: Material = G.material(colours[index % 3].darkened(0.3), 0.75, 0.2)
	var dark: Material = G.material(Color("17191b"), 0.6, 0.3)
	G.box(parent, Vector3(0, 1.35, 0), Vector3(2.8, 0.3, 10.0), Color.BLACK, dark)
	G.box(parent, Vector3(0, 2.55, 0), Vector3(2.9, 2.1, 9.6), Color.BLACK, body)
	for side in [-1.47, 1.47]:
		for i in range(7):
			G.box(parent, Vector3(side, 2.55, -4.5 + i * 1.5), Vector3(0.06, 2.1, 0.14), Color.BLACK, rib)
	G.box(parent, Vector3(0, 3.65, 0), Vector3(2.6, 0.12, 9.3), Color.BLACK, G.material(Color("22201e"), 1.0))
	G.box(parent, Vector3(0, 1.3, -5.4), Vector3(0.3, 0.2, 1.0), Color.BLACK, dark)
	_bogie(parent, -3.4, 2)
	_bogie(parent, 3.4, 2)

static func _bogie(parent: Node3D, z: float, axles: int) -> void:
	var dark: Material = G.material(Color("191c1e"), 0.6, 0.4)
	var steel: Material = G.material(Color("8b9093"), 0.35, 0.8)
	G.box(parent, Vector3(0, 0.95, z), Vector3(2.2, 0.35, 1.5 * axles + 0.6), Color.BLACK, dark)
	for i in range(axles):
		var az: float = z + (i - (axles - 1) / 2.0) * 1.55
		for x in [-0.85, 0.85]:
			var wheel := G.cylinder(parent, Vector3(x, 0.83, az), 0.47, 0.16, dark)
			wheel.rotation.z = PI / 2.0
			var hub := G.cylinder(parent, Vector3(x * 1.11, 0.83, az), 0.2, 0.06, steel)
			hub.rotation.z = PI / 2.0
		for x in [-1.12, 1.12]:
			G.box(parent, Vector3(x, 0.9, az), Vector3(0.14, 0.34, 0.5), Color.BLACK, dark)

static func _locomotive(parent: Node3D, kind: int) -> void:
	var red: Material = G.material([Color("a3231c"), Color("d9661c"), Color("1f5c46")][kind], 0.4, 0.2)
	var cream: Material = G.material(Color("eadcae"), 0.45, 0.1)
	var yellow: Material = G.material(Color("f2b81d"), 0.45, 0.1)
	var grey: Material = G.material(Color("51585c"), 0.55, 0.4)
	var dark: Material = G.material(Color("17191b"), 0.6, 0.3)
	var glass: Material = G.material(Color("17303c"), 0.08, 0.6)
	G.box(parent, Vector3(0, 1.45, 0), Vector3(3.0, 0.45, 13.6), Color.BLACK, dark)
	# Long hood with side walkways.
	G.box(parent, Vector3(0, 2.65, 1.7), Vector3(2.3, 1.95, 9.6), Color.BLACK, red)
	G.box(parent, Vector3(0, 2.65, 1.7), Vector3(2.34, 0.34, 9.62), Color.BLACK, cream)
	G.box(parent, Vector3(0, 3.7, 1.7), Vector3(2.0, 0.18, 9.5), Color.BLACK, grey)
	for i in range(9):
		for x in [-1.18, 1.18]:
			G.box(parent, Vector3(x, 2.2, -2.3 + i), Vector3(0.04, 0.8, 0.7), Color.BLACK, grey)
			G.box(parent, Vector3(x, 3.22, -2.3 + i), Vector3(0.05, 0.55, 0.04), Color.BLACK, dark)
	for z in [-0.5, 2.0, 4.5]:
		G.cylinder(parent, Vector3(0, 3.86, z), 0.75, 0.16, dark)
	for x in [-1.45, 1.45]:
		G.box(parent, Vector3(x, 2.7, 1.7), Vector3(0.05, 0.05, 9.8), Color.BLACK, yellow)
		for i in range(8):
			G.box(parent, Vector3(x, 2.2, -2.9 + i * 1.38), Vector3(0.05, 1.05, 0.05), Color.BLACK, yellow)
	# Cab with a short nose.
	G.box(parent, Vector3(0, 2.95, -4.35), Vector3(3.0, 2.55, 2.5), Color.BLACK, cream)
	G.box(parent, Vector3(0, 2.05, -4.35), Vector3(3.04, 0.7, 2.54), Color.BLACK, red)
	G.box(parent, Vector3(0, 4.33, -4.35), Vector3(3.1, 0.2, 2.75), Color.BLACK, grey)
	G.box(parent, Vector3(0, 2.25, -6.15), Vector3(2.6, 1.15, 1.15), Color.BLACK, red)
	G.box(parent, Vector3(0, 2.86, -6.15), Vector3(2.62, 0.1, 1.17), Color.BLACK, cream)
	for x in [-0.72, 0.72]:
		G.box(parent, Vector3(x, 3.55, -5.62), Vector3(1.15, 0.85, 0.06), Color.BLACK, glass)
		G.box(parent, Vector3(x * 2.1, 3.55, -4.3), Vector3(0.04, 0.85, 1.5), Color.BLACK, glass)
		G.box(parent, Vector3(x, 2.35, -6.75), Vector3(0.34, 0.22, 0.05), Color.BLACK, G.glow(Color("fff6cf")))
	G.box(parent, Vector3(0, 4.12, -5.64), Vector3(0.55, 0.22, 0.06), Color.BLACK, G.glow(Color("fffbe8")))
	G.box(parent, Vector3(0, 1.75, -6.76), Vector3(2.62, 0.5, 0.05), Color.BLACK, yellow)
	for i in range(5):
		var stripe := G.box(parent, Vector3(-1.0 + i * 0.5, 1.75, -6.8), Vector3(0.14, 0.62, 0.03), Color.BLACK, dark)
		stripe.rotation.z = 0.6
	_label(parent, "WDP 20561", Vector3(0, 2.5, -6.75), PI, 0.006)
	for side in [-1.0, 1.0]:
		_label(parent, "BHARATIYA RAIL SAFAR", Vector3(side * 1.19, 3.2, 1.7), side * PI / 2.0, 0.008)
		# Buffers and cattle guard.
		var buffer := G.cylinder(parent, Vector3(side * 0.95, 1.4, -7.1), 0.14, 0.55, grey)
		buffer.rotation.x = PI / 2.0
		var plate := G.cylinder(parent, Vector3(side * 0.95, 1.4, -7.4), 0.27, 0.08, dark)
		plate.rotation.x = PI / 2.0
	var guard := G.box(parent, Vector3(0, 0.72, -6.85), Vector3(2.7, 0.55, 0.12), Color.BLACK, dark)
	guard.rotation.x = -0.35
	G.box(parent, Vector3(0, 1.0, 0.2), Vector3(1.9, 0.75, 4.0), Color.BLACK, grey)
	_bogie(parent, -4.2, 3)
	_bogie(parent, 4.4, 3)

static func _coach(parent: Node3D, z: float, kind: int) -> void:
	var blue: Material = G.material(Color("8f1f2a") if kind == 1 else Color("1d4f8b"), 0.4, 0.2)
	var light: Material = G.material(Color("d9d5cc") if kind == 1 else Color("a9cbe3"), 0.45, 0.1)
	var roof: Material = G.material(Color("8d9598"), 0.5, 0.5)
	var dark: Material = G.material(Color("17191b"), 0.6, 0.3)
	var glass: Material = G.material(Color("16262e"), 0.08, 0.6)
	var pane: Material = G.window()
	G.box(parent, Vector3(0, 2.55, z), Vector3(3.0, 2.3, 13.2), Color.BLACK, blue)
	G.box(parent, Vector3(0, 2.95, z), Vector3(3.03, 0.95, 13.22), Color.BLACK, light)
	var top := G.cylinder(parent, Vector3(0, 3.68, z), 1.5, 13.2, roof)
	top.rotation.x = PI / 2.0
	top.scale = Vector3(1, 1, 0.38) # local Z is world up after the rotation
	G.box(parent, Vector3(0, 1.28, z), Vector3(2.7, 0.3, 12.8), Color.BLACK, dark)
	G.box(parent, Vector3(0, 0.95, z), Vector3(1.8, 0.55, 3.6), Color.BLACK, dark)
	G.box(parent, Vector3(0, 2.6, z - 7.0), Vector3(2.2, 2.5, 0.8), Color.BLACK, dark)
	for side in [-1.0, 1.0]:
		for j in range(8):
			var wz: float = z - 4.2 + j * 1.2
			G.box(parent, Vector3(side * 1.52, 2.95, wz), Vector3(0.02, 0.68, 0.86), Color.BLACK, pane)
			for bar in [-0.14, 0.14]:
				G.box(parent, Vector3(side * 1.54, 2.95 + bar, wz), Vector3(0.015, 0.025, 0.86), Color.BLACK, roof)
		for dz in [-5.7, 5.7]:
			G.box(parent, Vector3(side * 1.52, 2.45, z + dz), Vector3(0.03, 2.0, 0.95), Color.BLACK, light)
			G.box(parent, Vector3(side * 1.54, 3.0, z + dz), Vector3(0.02, 0.55, 0.5), Color.BLACK, glass)
	_bogie(parent, z - 4.4, 2)
	_bogie(parent, z + 4.4, 2)

static func _label(parent: Node3D, text: String, pos: Vector3, yaw: float, pixel: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.rotation.y = yaw
	label.font_size = 48
	label.pixel_size = pixel
	label.modulate = Color("fff3c4")
	label.double_sided = false
	parent.add_child(label)
