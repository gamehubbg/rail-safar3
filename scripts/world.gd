class_name RailWorld
extends RefCounted
## Track, countryside, river bridge and stations. Distance d maps to z = -d.

const G = preload("res://scripts/geometry.gd")
const FRONT: float = 7.4 # loco origin to front buffer
const BEHIND: float = 300.0
const AHEAD: float = 800.0

static var rng := RandomNumberGenerator.new()

static var env_ref: Environment
static var sky_ref: ShaderMaterial
static var sun_ref: DirectionalLight3D

static func build(root: Node3D) -> void:
	rng.seed = 2026
	_sky(root)
	_ground(root)
	_track(root)
	_overhead_wires(root)
	_vegetation(root)
	_villages(root)
	_hills(root)
	for x in [0.0, Route.UP_LINE_X]:
		var bridge := Node3D.new()
		bridge.position.x = x
		root.add_child(bridge)
		_bridge(bridge, x == 0.0)
		G.bake(bridge)
	for i in range(Route.ALL_STATIONS.size()):
		var station: Dictionary = Route.ALL_STATIONS[i]
		var node := Node3D.new()
		node.position.x = Route.lateral(station["at"], station["branch"])
		root.add_child(node)
		_station(node, station)
		G.bake(node)
	_junction(root)
	_hill_line(root)
	_tunnel(root)

static func _end() -> float:
	return Route.length() + AHEAD

static func _river_z() -> float:
	return -(Route.BRIDGE_START + Route.BRIDGE_END) / 2.0 - FRONT

static func _clear_of_river(z: float, margin: float = 8.0) -> bool:
	return absf(z - _river_z()) > (Route.BRIDGE_END - Route.BRIDGE_START) / 2.0 + margin

static func _clear_of_station(x: float, z: float) -> bool:
	for d in Route.CROSSINGS: # keep the roads clear too
		if absf(z - (-d - FRONT)) < 7.0:
			return false
	for station in Route.ALL_STATIONS:
		var front: float = -station["at"] - FRONT
		var at_x: float = Route.lateral(station["at"], station["branch"])
		if x < at_x + 2.0 and x > at_x - 34.0 and z > front - 40.0 and z < front + 130.0:
			return false
	return true

## False where a tree or tuft would stand on one of the lines.
static func _clear_of_lines(x: float, z: float, margin: float) -> bool:
	var d: float = -z - FRONT
	# Nothing grows inside the ridge over the tunnel.
	if d > Route.TUNNEL_FROM - 10.0 and d < Route.TUNNEL_TO + 10.0 and absf(x - Route.lateral(d, 1)) < 17.0:
		return false
	if absf(x - Route.UP_LINE_X) < margin:
		return false
	if d > Route.LOCAL_FROM - 150.0 and d < Route.LOCAL_TO + 100.0 and absf(x - Route.LOCAL_LINE_X) < margin:
		return false
	return not (d > Route.JUNCTION and d < Route.MERGED and absf(x - Route.lateral(d, 1)) < margin)

static func _sky(root: Node3D) -> void:
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	var sky := Sky.new()
	var shader := Shader.new()
	shader.code = """
shader_type sky;
uniform vec3 top_color : source_color = vec3(0.27, 0.53, 0.80);
uniform vec3 horizon_color : source_color = vec3(0.82, 0.85, 0.84);
uniform vec3 cloud_color : source_color = vec3(0.97, 0.96, 0.94);
uniform float stars = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 col = mix(horizon_color, top_color, pow(h, 0.55));
	if (EYEDIR.y > 0.02) {
		vec2 p = EYEDIR.xz / (EYEDIR.y + 0.12) * 1.6;
		float n = noise(p) * 0.55 + noise(p * 2.3) * 0.28 + noise(p * 5.1) * 0.17;
		col = mix(col, cloud_color, smoothstep(0.52, 0.80, n) * smoothstep(0.02, 0.18, EYEDIR.y));
	}
	float sun = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	col += vec3(1.0, 0.86, 0.6) * (pow(sun, 900.0) * 2.0 + pow(sun, 8.0) * 0.12);
	if (EYEDIR.y > 0.05) {
		col += vec3(stars * step(0.9965, hash(floor(EYEDIR.xz / (EYEDIR.y + 0.3) * 260.0))));
	}
	COLOR = col;
}
"""
	var sky_material := ShaderMaterial.new()
	sky_material.shader = shader
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("c3d0de")
	environment.ambient_light_energy = 0.45
	environment.fog_enabled = true
	environment.fog_light_color = Color("cfd8d4")
	environment.fog_density = 0.0021
	environment.fog_sky_affect = 0.15
	env.environment = environment
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-36, 52, 0)
	sun.light_color = Color("ffedc4")
	sun.light_energy = 0.85
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110
	root.add_child(sun)
	env_ref = environment
	sky_ref = sky_material
	sun_ref = sun

static func _slab(root: Node3D, from_z: float, to_z: float, x: float, y: float, width: float, height: float, mat: Material) -> void:
	# Long surfaces are cut into pieces so that culling and lighting stay accurate.
	var z: float = from_z
	while z > to_z:
		var piece: float = minf(200.0, z - to_z)
		G.box(root, Vector3(x, y, z - piece / 2.0), Vector3(width, height, piece), Color.WHITE, mat)
		z -= piece

static func _ground(root: Node3D) -> void:
	var soil: Material = G.surface(Color("4c6128"), Color("8f8448"), 0.025, 40.0)
	var river_half: float = (Route.BRIDGE_END - Route.BRIDGE_START) / 2.0 - 8.0
	for span in [[BEHIND, _river_z() + river_half], [_river_z() - river_half, -_end()]]:
		_slab(root, span[0], span[1], 0.0, -0.55, 900.0, 0.5, soil)

static func _track(root: Node3D) -> void:
	_straight(root, 0.0, BEHIND, -_end())
	_straight(root, Route.UP_LINE_X, BEHIND, -_end())
	_straight(root, Route.LOCAL_LINE_X, -Route.LOCAL_FROM + 150.0, -Route.LOCAL_TO - 60.0)

static func _straight(root: Node3D, at_x: float, from_z: float, to_z: float) -> void:
	var ballast: Material = G.surface(Color("4f4a43"), Color("a49d90"), 0.22, 3.0)
	_slab(root, from_z, to_z, at_x, -0.1, 4.6, 0.45, ballast)
	for x in [-0.85, 0.85]:
		_slab(root, from_z, to_z, at_x + x, 0.29, 0.09, 0.14, G.material(Color("55463c"), 0.6, 0.5))
		_slab(root, from_z, to_z, at_x + x, 0.37, 0.13, 0.04, G.material(Color("d3d8da"), 0.22, 0.9))
	var tie := BoxMesh.new()
	tie.size = Vector3(2.75, 0.13, 0.28)
	var z: float = from_z
	while z > to_z:
		var batch: Array = []
		var count: int = mini(320, ceili((z - to_z) / 0.65))
		for i in range(count):
			batch.append(Transform3D(Basis.IDENTITY, Vector3(at_x, 0.16, z - i * 0.65)))
		G.scatter(root, tie, batch, G.material(Color("8a847a")), false)
		z -= 320 * 0.65

## The hill line, laid in short straight pieces along its curve.
static func _junction(root: Node3D) -> void:
	var ballast: Material = G.surface(Color("4f4a43"), Color("a49d90"), 0.22, 3.0)
	var tie := BoxMesh.new()
	tie.size = Vector3(2.75, 0.13, 0.28)
	var d: float = Route.JUNCTION
	while d < Route.MERGED:
		var block := Node3D.new()
		root.add_child(block)
		var ties: Array = []
		for i in range(20):
			if d >= Route.MERGED:
				break
			var from := Vector3(Route.lateral(d, 1), 0, -d - FRONT)
			var to := Vector3(Route.lateral(d + 10.0, 1), 0, -d - 10.0 - FRONT)
			var piece := Node3D.new()
			piece.position = (from + to) / 2.0
			piece.rotation.y = atan2(from.x - to.x, from.z - to.z)
			block.add_child(piece)
			var run: float = from.distance_to(to) + 0.05
			# Fractionally higher than the main line so the shared turnout does not flicker.
			G.box(piece, Vector3(0, -0.095, 0), Vector3(4.6, 0.45, run), Color.WHITE, ballast)
			for x in [-0.85, 0.85]:
				G.box(piece, Vector3(x, 0.295, 0), Vector3(0.09, 0.14, run), Color.WHITE, G.material(Color("55463c"), 0.6, 0.5))
				G.box(piece, Vector3(x, 0.375, 0), Vector3(0.13, 0.04, run), Color.WHITE, G.material(Color("d3d8da"), 0.22, 0.9))
			for k in range(15):
				var p: Vector3 = from.lerp(to, k / 15.0) + Vector3(0, 0.165, 0)
				ties.append(Transform3D(Basis(Vector3.UP, piece.rotation.y), p))
			d += 10.0
		G.bake(block)
		G.scatter(root, tie, ties, G.material(Color("8a847a")), false)
	var board: float = -Route.JUNCTION - FRONT + 250.0
	var post := Node3D.new()
	root.add_child(post)
	_board(post, Vector3(-5.0, 3.0, board), "KISHANPUR JN", 0.3)
	_board(post, Vector3(-5.0, 1.8, board), "PAHADI < | > MAIN", 0.3)

## A tunnel through a ridge, following the bend in 10 m pieces.
static func _tunnel(root: Node3D) -> void:
	var lining: Material = G.material(Color("3a342e"), 1.0)
	var earth: Material = G.material(Color("5f7350"), 1.0)
	var stone: Material = G.surface(Color("6d675f"), Color("a49c90"), 0.1, 4.0)
	var block: Node3D = null
	var d: float = Route.TUNNEL_FROM
	var count: int = 0
	while d < Route.TUNNEL_TO:
		if count % 8 == 0:
			if block:
				G.bake(block)
			block = Node3D.new()
			root.add_child(block)
		var from := Vector3(Route.lateral(d, 1), 0, -d - FRONT)
		var to := Vector3(Route.lateral(d + 10.0, 1), 0, -d - 10.0 - FRONT)
		var piece := Node3D.new()
		piece.position = (from + to) / 2.0
		piece.rotation.y = atan2(from.x - to.x, from.z - to.z)
		block.add_child(piece)
		var run: float = from.distance_to(to) + 0.6
		for side in [-1.0, 1.0]:
			G.box(piece, Vector3(side * 4.4, 3.7, 0), Vector3(1.0, 8.0, run), Color.WHITE, lining)
			G.box(piece, Vector3(side * 8.9, 3.7, 0), Vector3(8.0, 8.0, run), Color.WHITE, earth)
		G.box(piece, Vector3(0, 8.0, 0), Vector3(9.8, 0.8, run), Color.WHITE, lining)
		var ridge := PrismMesh.new()
		ridge.size = Vector3(26.0, 9.0, run)
		G.instance(piece, ridge, Vector3(0, 12.8, 0), earth)
		if count % 2 == 0:
			G.box(piece, Vector3(-3.85, 4.6, 0), Vector3(0.1, 0.35, 0.9), Color.WHITE, G.glow(Color("ffd27a")))
		# Stone faces round both mouths.
		if count == 0 or d + 10.0 >= Route.TUNNEL_TO:
			var face: float = run / 2.0 * (1.0 if count == 0 else -1.0)
			for side in [-1.0, 1.0]:
				G.box(piece, Vector3(side * 6.0, 4.2, face), Vector3(4.2, 9.0, 0.8), Color.WHITE, stone)
			G.box(piece, Vector3(0, 9.0, face), Vector3(16.2, 2.6, 0.9), Color.WHITE, stone)
		d += 10.0
		count += 1
	G.bake(block)
	# Rounded summits over the ridge, kept clear of the bore so that it reads as a mountain.
	var mound := SphereMesh.new()
	mound.radius = 1.0
	mound.height = 2.0
	mound.radial_segments = 11
	mound.rings = 6
	var peaks: Array = []
	var at: float = Route.TUNNEL_FROM + 45.0
	while at < Route.TUNNEL_TO - 30.0:
		var bx: float = Route.lateral(at, 1)
		var z: float = -at - FRONT
		peaks.append(Transform3D(Basis.IDENTITY.scaled(Vector3(15, 12, 34)), Vector3(bx, 21.0 + rng.randf_range(0.0, 5.0), z)))
		for side in [-1.0, 1.0]:
			peaks.append(Transform3D(Basis.IDENTITY.scaled(Vector3(14, rng.randf_range(15, 22), 34)), Vector3(bx + side * 20.0, 0, z)))
		at += 55.0
	G.scatter(root, mound, peaks, G.material(Color("55694a"), 1.0))

## Rocky hillsides along the hill line.
static func _hill_line(root: Node3D) -> void:
	var rock := SphereMesh.new()
	rock.radius = 1.0
	rock.height = 2.0
	rock.radial_segments = 9
	rock.rings = 5
	var big: Array = []
	var small: Array = []
	var d: float = Route.DIVERGED
	while d < Route.CONVERGE:
		var z: float = -d - FRONT
		var bx: float = Route.lateral(d, 1)
		if d > Route.TUNNEL_FROM - 60.0 and d < Route.TUNNEL_TO + 60.0:
			d += 45.0
			continue
		var size := Vector3(rng.randf_range(12, 22), rng.randf_range(9, 20), rng.randf_range(20, 34))
		big.append(Transform3D(Basis.IDENTITY.scaled(size), Vector3(bx - size.x - rng.randf_range(16, 30), -2, z)))
		for i in range(4):
			var s: float = rng.randf_range(0.4, 1.4)
			var x: float = Route.lateral(d + i * 9.0, 1) + (rng.randf_range(5, 10) if i % 2 == 0 else -rng.randf_range(5, 14))
			if _clear_of_station(x, z - i * 9.0):
				small.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * 1.4, s, s)), Vector3(x, 0, z - i * 9.0)))
		d += 45.0
	G.scatter(root, rock, big, G.material(Color("5f7350"), 1.0))
	G.scatter(root, rock, small, G.material(Color("85807a"), 1.0))

static func _overhead_wires(root: Node3D) -> void:
	var steel: Material = G.material(Color("9aa0a0"), 0.5, 0.6)
	var mast := BoxMesh.new()
	mast.size = Vector3(0.22, 7.6, 0.22)
	var arm := BoxMesh.new()
	arm.size = Vector3(3.6, 0.09, 0.09)
	var masts: Array = []
	var arms: Array = []
	var z: float = BEHIND
	while z > -_end():
		var river: bool = not _clear_of_river(z, 0.0)
		if not river:
			masts.append(Transform3D(Basis.IDENTITY, Vector3(3.6, 3.5, z)))
			arms.append(Transform3D(Basis.IDENTITY, Vector3(1.8, 6.9, z)))
			arms.append(Transform3D(Basis(Vector3.BACK, -0.45), Vector3(2.0, 6.15, z)))
			arms.append(Transform3D(Basis.IDENTITY, Vector3(5.4, 6.9, z)))
		var d: float = -z - FRONT
		if d > Route.JUNCTION + 100.0 and d < Route.MERGED - 100.0 and not Route.in_tunnel(d, 1):
			var bx: float = Route.lateral(d, 1)
			masts.append(Transform3D(Basis.IDENTITY, Vector3(bx + 3.6, 3.5, z)))
			arms.append(Transform3D(Basis.IDENTITY, Vector3(bx + 1.8, 6.9, z)))
		z -= 50.0
	G.scatter(root, mast, masts, steel)
	G.scatter(root, arm, arms, steel, false)
	for y in [5.75, 6.85]:
		_slab(root, BEHIND, -_end(), Route.UP_LINE_X, y, 0.025, 0.025, G.material(Color("3b3430"), 0.4, 0.7))
		_slab(root, BEHIND, -_end(), 0.0, y, 0.025, 0.025, G.material(Color("3b3430"), 0.4, 0.7))

static func _vegetation(root: Node3D) -> void:
	var trunk := CylinderMesh.new()
	trunk.bottom_radius = 0.3
	trunk.top_radius = 0.18
	trunk.height = 3.4
	trunk.radial_segments = 7
	trunk.rings = 1
	var crowns: Array = [
		[G.canopy(70, Vector3(2.9, 2.1, 2.9), 0.95, 1), G.foliage(Color("4f7d2b"), false)],
		[G.canopy(60, Vector3(2.2, 2.6, 2.2), 0.9, 2), G.foliage(Color("2f6531"), false)],
		[G.canopy(55, Vector3(3.3, 1.5, 3.3), 0.9, 3), G.foliage(Color("78912f"), false)],
	]
	var grass := G.tuft(1.3, 0.75)
	var mustard := G.tuft(1.8, 0.85)
	# Built in 200 m blocks so off-screen blocks are culled.
	var z: float = BEHIND
	while z > -_end():
		var trunks: Array = []
		var leaves: Array = [[], [], []]
		for i in range(52):
			var side: float = -1.0 if rng.randf() < 0.5 else 1.0
			var x: float = side * ((15.0 if side < 0.0 else 19.0) + pow(rng.randf(), 1.7) * 90.0)
			var tz: float = z - rng.randf() * 200.0
			if not _clear_of_river(tz) or not _clear_of_station(x, tz) or not _clear_of_lines(x, tz, 7.0):
				continue
			var s: float = rng.randf_range(0.7, 1.35)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
			trunks.append(Transform3D(basis, Vector3(x, 1.4 * s, tz)))
			leaves[rng.randi() % 3].append(Transform3D(basis, Vector3(x, 4.3 * s, tz)))
		G.scatter(root, trunk, trunks, G.material(Color("5b4330")), true, 650.0)
		for k in range(3):
			G.scatter(root, crowns[k][0], leaves[k], crowns[k][1], true, 650.0)
		var tufts: Array = []
		for i in range(420):
			var side: float = -1.0 if rng.randf() < 0.5 else 1.0
			var x: float = side * (2.6 + pow(rng.randf(), 2.0) * 22.0)
			var gz: float = z - rng.randf() * 200.0
			if _clear_of_river(gz, 0.0) and _clear_of_station(x, gz) and _clear_of_lines(x, gz, 2.8):
				tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.5, 1.2)), Vector3(x, -0.3, gz)))
		G.scatter(root, grass, tufts, G.foliage(Color("8a9a3c"), true), false, 330.0)
		# A flowering mustard field on alternating sides.
		var field: Array = []
		var field_side: float = 1.0 if int(absf(z) / 200.0) % 2 == 0 else -1.0
		for row in range(12):
			for column in range(42):
				var p := Vector3(field_side * ((14.0 if field_side < 0.0 else 18.0) + row * 1.7), -0.32, z - 20.0 - column * 1.7)
				if _clear_of_river(p.z) and _clear_of_station(p.x, p.z) and _clear_of_lines(p.x, p.z, 6.0):
					field.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p))
		G.scatter(root, mustard, field, G.foliage(Color("d9b81f"), true), false, 420.0)
		z -= 200.0

static func _house(root: Node3D, pos: Vector3, yaw: float) -> void:
	var house := Node3D.new()
	house.position = pos
	house.rotation.y = yaw
	root.add_child(house)
	var walls: Array = [Color("e8c58f"), Color("d98f6a"), Color("9fc4cf"), Color("e9e2cf"), Color("c9d19a")]
	var width: float = rng.randf_range(4.5, 7.5)
	var height: float = rng.randf_range(2.6, 3.4)
	G.box(house, Vector3(0, height / 2.0 - 0.3, 0), Vector3(width, height, 4.5), walls[rng.randi() % walls.size()])
	if rng.randf() < 0.6:
		var roof := PrismMesh.new()
		roof.size = Vector3(width + 0.6, 1.5, 5.1)
		G.instance(house, roof, Vector3(0, height + 0.45, 0), G.material(Color("9c4a32")))
	else:
		G.box(house, Vector3(0, height - 0.15, 0), Vector3(width + 0.3, 0.3, 4.8), Color("b9ab95"))
	G.box(house, Vector3(0, 0.75, 2.27), Vector3(0.9, 2.1, 0.05), Color("5c3b25"))
	for x in [-width * 0.3, width * 0.3]:
		G.box(house, Vector3(x, 1.4, 2.27), Vector3(0.8, 0.8, 0.05), Color.WHITE, G.window())

static func _villages(root: Node3D) -> void:
	for d in [300.0, 1120.0, 1800.0, 2750.0, 3650.0, 4350.0, 5200.0, 7500.0, 9100.0, 10100.0]:
		var village := Node3D.new()
		root.add_child(village)
		var side: float = -1.0 if int(d / 100.0) % 2 == 0 else 1.0
		for i in range(9):
			var p := Vector3(side * rng.randf_range(40, 75), 0, -d - (i / 3) * 14.0 - rng.randf() * 6.0)
			p.x += side * (i % 3) * 9.0
			_house(village, p, -side * PI / 2.0 + rng.randf_range(-0.3, 0.3))
		G.bake(village)

static func _hills(root: Node3D) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 24
	mesh.rings = 10
	var hills: Array = []
	var z: float = BEHIND
	while z > -_end() - 200.0:
		for side in [-1.0, 1.0]:
			var size := Vector3(rng.randf_range(80, 150), rng.randf_range(22, 55), rng.randf_range(90, 180))
			hills.append(Transform3D(Basis.IDENTITY.scaled(size), Vector3(side * rng.randf_range(230, 330), -5, z + rng.randf_range(-60, 60))))
		z -= 190.0
	G.scatter(root, mesh, hills, G.material(Color("6d8069"), 1.0), false)

static func _bridge(root: Node3D, with_water: bool) -> void:
	var z0: float = _river_z()
	var length: float = Route.BRIDGE_END - Route.BRIDGE_START
	var water: Material = G.material(Color("3f7f8e"), 0.12, 0.35)
	if with_water:
		G.box(root, Vector3(0, -3.2, z0), Vector3(900, 0.2, length), Color.BLUE, water)
	var steel: Material = G.material(Color("8d3b2b"), 0.55, 0.4)
	var stone: Material = G.surface(Color("77726a"), Color("b5aea0"), 0.08, 5.0)
	var bay: float = length / 15.0
	for side in [-2.55, 2.55]:
		G.box(root, Vector3(side, 0.05, z0), Vector3(0.35, 0.55, length), Color.WHITE, steel)
		G.box(root, Vector3(side * 1.02, 7.6, z0), Vector3(0.3, 0.3, length - bay * 2.0), Color.WHITE, steel)
		for i in range(16):
			var z: float = z0 - length / 2.0 + i * bay
			if i > 0 and i < 15:
				G.box(root, Vector3(side * 1.02, 3.8, z), Vector3(0.24, 7.6, 0.24), Color.WHITE, steel)
			if i < 15:
				var rise: float = 7.6
				var diagonal := G.box(root, Vector3(side * 1.02, 3.8, z + bay / 2.0), Vector3(0.18, sqrt(bay * bay + rise * rise), 0.18), Color.WHITE, steel)
				diagonal.rotation.x = atan2(bay, rise) * (1.0 if i < 8 else -1.0)
	for i in range(2, 14, 2):
		G.box(root, Vector3(0, 7.7, z0 - length / 2.0 + i * bay), Vector3(5.5, 0.2, 0.2), Color.WHITE, steel)
	for i in range(5):
		var z: float = z0 - length / 2.0 + 10.0 + i * (length - 20.0) / 4.0
		G.box(root, Vector3(0, -2.1, z), Vector3(6.5, 3.6, 3.0), Color.WHITE, stone)

static func _board(parent: Node3D, pos: Vector3, text: String, yaw: float) -> void:
	var board := Node3D.new()
	board.position = pos
	board.rotation.y = yaw
	parent.add_child(board)
	var width: float = maxf(3.4, text.length() * 0.42)
	G.box(board, Vector3.ZERO, Vector3(width, 1.0, 0.12), Color("f4c623"))
	for x in [-width / 2.0 + 0.2, width / 2.0 - 0.2]:
		G.box(board, Vector3(x, -1.0, 0), Vector3(0.14, 1.2, 0.14), Color("2b2b2b"))
	for face in [1.0, -1.0]:
		var label := Label3D.new()
		label.text = text
		label.font_size = 96
		label.pixel_size = 0.0058
		label.modulate = Color("141414")
		label.outline_size = 0
		label.double_sided = false
		label.position = Vector3(0, 0, face * 0.08)
		label.rotation.y = 0.0 if face > 0 else PI
		board.add_child(label)

static func _people(root: Node3D, front: float) -> void:
	var body := CapsuleMesh.new()
	body.radius = 0.24
	body.height = 1.25
	body.radial_segments = 8
	body.rings = 3
	var head := SphereMesh.new()
	head.radius = 0.17
	head.height = 0.34
	head.radial_segments = 8
	head.rings = 4
	var clothes: Array = [Color("c2453a"), Color("2f6fb0"), Color("e0a02c"), Color("3d8a5b"), Color("ece7da"), Color("8b4f96")]
	var groups: Array = []
	for c in clothes:
		groups.append([])
	var heads: Array = []
	for i in range(42):
		var p := Vector3(rng.randf_range(-6.3, -2.9), 1.72, front + rng.randf_range(4, 92))
		groups[rng.randi() % clothes.size()].append(Transform3D(Basis.IDENTITY, p))
		heads.append(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.78, 0)))
	for k in range(clothes.size()):
		G.scatter(root, body, groups[k], G.material(clothes[k]))
	G.scatter(root, head, heads, G.material(Color("a8714e")))

static func _station(root: Node3D, station: Dictionary) -> void:
	var front: float = -station["at"] - FRONT # where the loco buffer should stop
	var mid: float = front + 48.0
	var paving: Material = G.surface(Color("8f857a"), Color("c4b9a8"), 0.12, 4.0)
	G.box(root, Vector3(-4.85, 0.35, mid), Vector3(5.6, 1.45, 124), Color.WHITE, paving)
	G.box(root, Vector3(-2.12, 1.09, mid), Vector3(0.3, 0.05, 124), Color("f1c531"))
	# Shelter.
	for i in range(8):
		var z: float = front + 14.0 + i * 11.0
		G.box(root, Vector3(-6.2, 2.9, z), Vector3(0.22, 3.7, 0.22), Color("2f5d50"))
		G.box(root, Vector3(-6.0, 1.45, z + 4.0), Vector3(0.6, 0.12, 2.2), Color("6b4a2e"))
		G.box(root, Vector3(-6.32, 1.8, z + 4.0), Vector3(0.1, 0.55, 2.2), Color("6b4a2e"))
	var roof := G.box(root, Vector3(-5.5, 4.85, front + 52.5), Vector3(4.6, 0.14, 81), Color("a24a37"))
	roof.rotation.z = -0.09
	# Station building.
	G.box(root, Vector3(-13.0, 2.6, mid), Vector3(8, 5.8, 30), Color("e7b85c"))
	G.box(root, Vector3(-13.0, 5.65, mid), Vector3(8.8, 0.4, 31), Color("9c3f2e"))
	G.box(root, Vector3(-13.0, 6.5, mid), Vector3(5, 1.4, 9), Color("e7b85c"))
	G.box(root, Vector3(-13.0, 7.35, mid), Vector3(5.6, 0.35, 9.6), Color("9c3f2e"))
	for i in range(7):
		var z: float = mid - 12.0 + i * 4.0
		G.box(root, Vector3(-8.96, 1.9 if i == 3 else 2.4, z), Vector3(0.1, 2.9 if i == 3 else 1.7, 1.8), Color.WHITE, G.window())
		G.box(root, Vector3(-8.9, 3.45, z), Vector3(0.3, 0.16, 2.2), Color("f4ead2"))
	var clock := Label3D.new()
	clock.text = station["name"] + " JUNCTION" if station["name"] == "DEVGARH" else station["name"]
	clock.font_size = 90
	clock.pixel_size = 0.01
	clock.modulate = Color("4a1d12")
	clock.position = Vector3(-8.9, 4.6, mid)
	clock.rotation.y = PI / 2.0
	root.add_child(clock)
	_board(root, Vector3(-5.2, 3.0, front + 3.0), station["name"], 0.45)
	_board(root, Vector3(-5.2, 3.0, front + 100.0), station["name"], -0.45)
	for i in range(6):
		var z: float = front + 8.0 + i * 20.0
		G.box(root, Vector3(-3.4, 2.6, z), Vector3(0.1, 3.1, 0.1), Color("2b2b2b"))
		G.box(root, Vector3(-3.4, 4.2, z), Vector3(0.45, 0.22, 0.45), Color.WHITE, G.lamp())
	_people(root, front)
	if station["at"] == 0.0:
		return
	# Stop board and distance warnings on the driver's side.
	G.box(root, Vector3(2.7, 1.6, front), Vector3(0.12, 3.2, 0.12), Color("202020"))
	G.box(root, Vector3(2.7, 3.3, front), Vector3(1.1, 1.1, 0.08), Color("e8372b"))
	_sign(root, Vector3(2.7, 3.3, front + 0.06), "STOP", Color.WHITE)
	for metres in [500, 250, 100]:
		var z: float = front + metres
		if not _clear_of_river(z, 0.0):
			continue
		G.box(root, Vector3(3.1, 1.0, z), Vector3(0.1, 2.0, 0.1), Color("202020"))
		G.box(root, Vector3(3.1, 2.3, z), Vector3(1.3, 0.8, 0.08), Color("f4c623"))
		_sign(root, Vector3(3.1, 2.3, z + 0.06), "%d m" % metres, Color("141414"))

static func _sign(root: Node3D, pos: Vector3, text: String, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.font_size = 72
	label.pixel_size = 0.005
	label.modulate = color
	label.outline_size = 0
	label.double_sided = false
	root.add_child(label)
