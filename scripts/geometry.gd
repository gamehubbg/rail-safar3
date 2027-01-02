class_name RailGeometry
extends RefCounted
## Procedural meshes, materials and textures shared by the world and the train.

static var material_cache: Dictionary = {}
static var texture_cache: Dictionary = {}

static func material(color: Color, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	var key: String = "%s_%.2f_%.2f" % [color.to_html(), roughness, metallic]
	if material_cache.has(key):
		return material_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	material_cache[key] = m
	return m

static func glow(color: Color) -> StandardMaterial3D:
	var key: String = "glow_" + color.to_html()
	if material_cache.has(key):
		return material_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material_cache[key] = m
	return m

## Seamless noise texture tinted between two colours; world triplanar so it never stretches.
static func surface(dark: Color, light: Color, frequency: float, metres: float) -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.seed = hash(dark.to_html() + light.to_html())
	noise.frequency = frequency
	var image: Image = noise.get_seamless_image(256, 256)
	image.convert(Image.FORMAT_RGB8)
	for y in range(256):
		for x in range(256):
			image.set_pixel(x, y, dark.lerp(light, image.get_pixel(x, y).r))
	image.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(image)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / metres
	m.roughness = 0.95
	return m

## Alpha-cut clump of leaves or grass blades.
static func foliage(color: Color, blades: bool) -> StandardMaterial3D:
	var key: String = color.to_html() + str(blades)
	if texture_cache.has(key):
		return texture_cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	image.fill(Color(color, 0.0))
	if blades:
		for i in range(70):
			var x: float = rng.randf_range(10, 118)
			var lean: float = rng.randf_range(-0.35, 0.35)
			var height: int = rng.randi_range(45, 120)
			var shade: Color = color.darkened(rng.randf_range(0.0, 0.35))
			for h in range(height):
				var px: int = clampi(int(x + lean * h), 0, 125)
				image.fill_rect(Rect2i(px, 127 - h, 2 if h < height * 0.7 else 1, 1), shade)
	else:
		for i in range(260):
			var angle: float = rng.randf() * TAU
			var radius: float = sqrt(rng.randf()) * 56.0
			var centre := Vector2(64, 64) + Vector2.from_angle(angle) * radius
			var shade: Color = color.darkened(rng.randf_range(0.0, 0.4)).lightened(rng.randf_range(0.0, 0.12))
			var direction := Vector2.from_angle(rng.randf() * TAU)
			for step in range(-6, 7):
				var p: Vector2 = centre + direction * step
				var width: int = 4 - int(absi(step) / 2.0)
				if width > 0:
					image.fill_rect(Rect2i(int(p.x), int(p.y), width, width), shade)
	image.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(image)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	texture_cache[key] = m
	return m

static func instance(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	parent.add_child(node)
	return node

static func box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, mat: Material = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return instance(parent, mesh, pos, mat if mat else material(color))

static func cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, mat: Material, top: float = -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top < 0.0 else top
	mesh.height = height
	mesh.radial_segments = 14
	mesh.rings = 1
	return instance(parent, mesh, pos, mat)

static func scatter(parent: Node3D, mesh: Mesh, transforms: Array, mat: Material = null, shadows: bool = true, range_end: float = 0.0) -> void:
	if transforms.is_empty():
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for i in range(transforms.size()):
		multi.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.visibility_range_end = range_end
	if mat:
		node.material_override = mat
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

## Random leaf cards inside an ellipsoid; normals point outward for soft shading.
static func canopy(cards: int, extent: Vector3, card: float, seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(cards):
		var direction := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var centre: Vector3 = direction * extent * pow(rng.randf(), 0.35)
		var right: Vector3 = Vector3(rng.randfn(), rng.randfn() * 0.4, rng.randfn()).normalized()
		var up: Vector3 = right.cross(direction).normalized()
		if up.length() < 0.5:
			up = Vector3.UP
		var normal: Vector3 = (centre / extent + Vector3(0, 0.5, 0)).normalized()
		var corners := [centre + (-right - up) * card, centre + (right - up) * card, centre + (right + up) * card, centre + (-right + up) * card]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(normal)
			st.set_uv(uvs[k])
			st.add_vertex(corners[k])
	return st.commit()

## Two crossed upright quads (grass tuft / crop), base at y = 0.
static func tuft(width: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for angle in [0.0, PI / 2.0]:
		var r := Vector3(cos(angle), 0, sin(angle)) * width * 0.5
		var corners := [-r, r, r + Vector3(0, height, 0), -r + Vector3(0, height, 0)]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(uvs[k])
			st.add_vertex(corners[k])
	return st.commit()

## Joins every MeshInstance3D under `parent` into one mesh per material, to cut draw calls.
static func bake(parent: Node3D) -> void:
	var groups: Dictionary = {}
	var originals: Array = []
	_collect(parent, Transform3D.IDENTITY, groups, originals)
	for node in originals:
		node.free()
	for key in groups:
		var merged := MeshInstance3D.new()
		merged.mesh = groups[key][0].commit()
		merged.material_override = groups[key][1]
		merged.cast_shadow = groups[key][2]
		parent.add_child(merged)

static func _collect(node: Node3D, xform: Transform3D, groups: Dictionary, originals: Array) -> void:
	for child in node.get_children():
		if not child is Node3D:
			continue
		var local: Transform3D = xform * child.transform
		if child is MeshInstance3D:
			var key: String = "%d_%d" % [child.material_override.get_instance_id(), child.cast_shadow]
			if not groups.has(key):
				groups[key] = [SurfaceTool.new(), child.material_override, child.cast_shadow]
			groups[key][0].append_from(child.mesh, 0, local)
			originals.append(child)
		else:
			_collect(child, local, groups, originals)

## Lamp and window materials; DayNight switches their glow on after dark.
static func lamp() -> StandardMaterial3D:
	return _emitter("lamp", Color("d8d4c4"), Color("ffe7a0"))

static func window() -> StandardMaterial3D:
	return _emitter("window", Color("34586a"), Color("ffc45e"))

static func _emitter(key: String, color: Color, light: Color) -> StandardMaterial3D:
	if not material_cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.emission = light
		material_cache[key] = m
	return material_cache[key]
