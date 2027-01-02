class_name Lineside
extends Node3D
## Colour-light signals and level crossings (visuals only; the rules are in main.gd).

const G = preload("res://scripts/geometry.gd")
const RED: int = 0
const YELLOW: int = 1
const GREEN: int = 2

var lamps: Array = [] # per signal: three MeshInstance3D
var halos: Array = []
var aspects: Array = []
var materials: Dictionary = {}
var arms: Array = [] # per crossing: two pivots
var lowered: Array = []

func _ready() -> void:
	for signal_info in Route.SIGNALS:
		aspects.append(-1)
		_signal(-signal_info["at"] - RailWorld.FRONT)
	for d in Route.CROSSINGS:
		_crossing(-d - RailWorld.FRONT)

func _signal(z: float) -> void:
	var post := Node3D.new()
	post.position = Vector3(2.9, 0, z)
	add_child(post)
	for i in range(6): # black and white banded mast
		G.box(post, Vector3(0, 0.4 + i * 0.75, 0), Vector3(0.22, 0.75, 0.22), Color("e8e8e4") if i % 2 == 0 else Color("1c1e20"))
	G.box(post, Vector3(0, 6.1, 0), Vector3(1.05, 2.9, 0.3), Color("0b0d0e"))
	var set_of: Array = []
	for i in range(3):
		var ball := SphereMesh.new()
		ball.radius = 0.38
		ball.height = 0.76
		set_of.append(G.instance(post, ball, Vector3(0, 7.0 - i * 0.9, 0.17), _lamp_material(Color("24282a"))))
	lamps.append(set_of)
	# A soft halo round the lit lamp, so the colour can be read from far away.
	var quad := QuadMesh.new()
	quad.size = Vector2(1.8, 1.8)
	halos.append(G.instance(post, quad, Vector3(0, 7.0, 0.5), null))

func set_aspect(index: int, aspect: int) -> void:
	if aspects[index] == aspect:
		return
	aspects[index] = aspect
	var colours: Array = [Color("ff2a1f"), Color("ffc21a"), Color("2dff62")]
	for i in range(3):
		lamps[index][i].material_override = _lamp_material(colours[i] if i == aspect else Color("24282a"))
	halos[index].material_override = _halo_material(colours[aspect])
	halos[index].position.y = 7.0 - aspect * 0.9

## Unshaded and fog free: a signal must stay bright in haze and at night.
func _lamp_material(color: Color) -> StandardMaterial3D:
	var key: String = "lamp" + color.to_html()
	if not materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.disable_fog = true
		materials[key] = m
	return materials[key]

func _halo_material(color: Color) -> StandardMaterial3D:
	var key: String = "halo" + color.to_html()
	if not materials.has(key):
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
		fade.colors = PackedColorArray([Color(color, 1.0), Color(color, 0.7), Color(color, 0.0)])
		var texture := GradientTexture2D.new()
		texture.gradient = fade
		texture.width = 64
		texture.height = 64
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		var m: StandardMaterial3D = _lamp_material(Color.WHITE).duplicate()
		m.albedo_texture = texture
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		materials[key] = m
	return materials[key]

## The further the camera, the bigger the halo, so it keeps a readable size on screen.
func scale_halos(eye: Vector3) -> void:
	for halo in halos:
		var distance: float = eye.distance_to(halo.global_position)
		halo.scale = Vector3.ONE * clampf(distance / 45.0, 0.9, 10.0)

func _crossing(z: float) -> void:
	var road := Node3D.new()
	road.position.z = z
	add_child(road)
	var tar: Material = G.material(Color("34363a"), 0.95)
	for side in [-1.0, 1.0]:
		G.box(road, Vector3(side * 31.2, -0.22, 0), Vector3(57.6, 0.2, 7.0), Color.BLACK, tar)
	# Planking between the other lines.
	for x in [Route.UP_LINE_X, Route.LOCAL_LINE_X]:
		G.box(road, Vector3(x, -0.1, 0), Vector3(1.4, 0.1, 7.0), Color.BLACK, tar)
	G.box(road, Vector3(0, 0.17, 0), Vector3(4.8, 0.2, 7.0), Color.BLACK, tar)
	# Waiting traffic on both sides: car, truck, tractor-sized blocks.
	var paint: Array = [Color("d8432f"), Color("f0ece0"), Color("2b7a4b"), Color("2d62b3")]
	for side in [-1.0, 1.0]:
		for i in range(3):
			var x: float = side * ((8.5 if side < 0.0 else 19.5) + i * 5.2)
			var lane: float = -1.7 * side
			var height: float = 2.0 if i == 1 else 1.0
			G.box(road, Vector3(x, 0.35 + height / 2.0, lane), Vector3(3.8, height, 1.8), paint[(i + int(side) + 1) % 4])
			G.box(road, Vector3(x - side * 0.5, 0.65 + height, lane), Vector3(1.6, 0.7, 1.7), Color.WHITE, G.window())
			for wx in [-1.2, 1.2]:
				G.box(road, Vector3(x + wx, 0.25, lane), Vector3(0.7, 0.7, 2.0), Color("151515"))
		G.box(road, Vector3(-5.0 if side < 0.0 else 16.0, 0.7, -3.9), Vector3(0.45, 1.6, 0.45), Color("e8e4d8"))
	G.bake(road)
	var pair: Array = []
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(-5.0 if side < 0.0 else 16.0, 1.35, z - 3.9)
		add_child(pivot)
		for i in range(8):
			G.box(pivot, Vector3(0, 0, 0.5 + i), Vector3(0.16, 0.2, 1.0), Color("e0291e") if i % 2 == 0 else Color("f5f2ea"))
		G.bake(pivot)
		pivot.rotation.x = -PI / 2.0 * 0.92
		pair.append(pivot)
	arms.append(pair)
	lowered.append(false)
	# Whistle board on the driver's side.
	var board: float = z + Route.HORN_ZONE
	G.box(self, Vector3(3.1, 1.0, board), Vector3(0.1, 2.0, 0.1), Color("202020"))
	G.box(self, Vector3(3.1, 2.4, board), Vector3(1.0, 1.0, 0.08), Color("f4c623"))
	var label := Label3D.new()
	label.text = "SEETI\nW/L"
	label.position = Vector3(3.1, 2.4, board + 0.06)
	label.font_size = 56
	label.pixel_size = 0.005
	label.modulate = Color("141414")
	label.outline_size = 0
	label.double_sided = false
	add_child(label)

func animate(delta: float) -> void:
	for i in range(arms.size()):
		var target: float = 0.0 if lowered[i] else -PI / 2.0 * 0.92
		for pivot in arms[i]:
			pivot.rotation.x = move_toward(pivot.rotation.x, target, delta * 0.7)
