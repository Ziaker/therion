class_name MeshUtils
extends RefCounted

const BALL_SHADER := preload("res://shaders/ball_stripe.gdshader")

static var _mesh_cache: Dictionary = {}

## Retorna a primeira Mesh encontrada na PackedScene (com cache para evitar instanciações repetidas).
static func first_mesh(scene: PackedScene) -> Mesh:
	if scene == null:
		return null
	var key := scene.resource_path
	if key != "" and _mesh_cache.has(key):
		return _mesh_cache[key]
	var inst: Node = scene.instantiate()
	var found: Mesh = null
	if inst is MeshInstance3D:
		found = (inst as MeshInstance3D).mesh
	else:
		for node in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi != null and mi.mesh != null:
				found = mi.mesh
				break
	inst.free()
	if key != "" and found != null:
		_mesh_cache[key] = found
	return found

static func clear_cache() -> void:
	_mesh_cache.clear()

static func ball_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = BALL_SHADER
	return m

static func _sphere_point(radius: float, phi: float, theta: float) -> Vector3:
	return Vector3(
		radius * sin(phi) * cos(theta),
		radius * cos(phi),
		radius * sin(phi) * sin(theta)
	)

static func _add_flat_triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 0.0000001:
		return
	n = n.normalized()
	var center := (a + b + c) / 3.0
	if n.dot(center) < 0.0:
		var tmp := b
		b = c
		c = tmp
		n = -n
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_normal(n)
	st.add_vertex(c)

## Esfera facetada (low-poly) com normais planas por triângulo.
## Corrigido: gera todos os quads no equador quando upper_only == true (sem buracos)
## e pula apenas os triângulos degenerados nos polos.
static func faceted_sphere(radius: float, rings: int = 6, segments: int = 10, upper_only: bool = false) -> ArrayMesh:
	rings = maxi(rings, 2)
	segments = maxi(segments, 3)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var max_phi := PI * 0.5 if upper_only else PI
	for j in range(rings):
		var phi0 := max_phi * float(j) / float(rings)
		var phi1 := max_phi * float(j + 1) / float(rings)
		var at_north_pole := (j == 0)
		var at_south_pole := (not upper_only and j == rings - 1)
		for i in range(segments):
			var th0 := TAU * float(i) / float(segments)
			var th1 := TAU * float(i + 1) / float(segments)
			var p00 := _sphere_point(radius, phi0, th0)
			var p01 := _sphere_point(radius, phi0, th1)
			var p10 := _sphere_point(radius, phi1, th0)
			var p11 := _sphere_point(radius, phi1, th1)
			if at_north_pole:
				_add_flat_triangle(st, p00, p10, p11)
			elif at_south_pole:
				_add_flat_triangle(st, p00, p10, p01)
			else:
				_add_flat_triangle(st, p00, p10, p11)
				_add_flat_triangle(st, p00, p11, p01)
	return st.commit()

static func mat(color: Color, opts: Dictionary = {}) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = float(opts.get("roughness", 0.92))
	m.metallic = float(opts.get("metallic", 0.0))
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if opts.get("unshaded", false) else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	if opts.get("transparent", false):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if opts.get("double_sided", false):
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if opts.has("emission"):
		m.emission_enabled = true
		m.emission = opts["emission"]
		m.emission_energy_multiplier = float(opts.get("emission_energy", 1.0))
	if opts.has("texture"):
		m.albedo_texture = opts["texture"]
		m.texture_repeat = true
	if opts.has("uv_scale"):
		m.uv1_scale = opts["uv_scale"]
	return m

static func dot_texture(size: int = 64, cell: int = 8, radius: float = 1.7, ink: Color = Color(0.106, 0.126, 0.188)) -> ImageTexture:
	size = maxi(size, 4)
	cell = maxi(cell, 2)
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var half_cell := float(cell) * 0.5
	var r_sq := radius * radius
	for y in range(size):
		var ly := float(y % cell) - half_cell + 0.5
		var ly_sq := ly * ly
		for x in range(size):
			var lx := float(x % cell) - half_cell + 0.5
			if lx * lx + ly_sq <= r_sq:
				img.set_pixel(x, y, ink)
	return ImageTexture.create_from_image(img)

static func circle_mask_texture(size: int = 128, color: Color = Color(1, 1, 1, 1)) -> ImageTexture:
	size = maxi(size, 4)
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var half := float(size) * 0.5
	for y in range(size):
		var dy := (float(y) + 0.5 - half) / half
		var dy_sq := dy * dy
		for x in range(size):
			var dx := (float(x) + 0.5 - half) / half
			var d_sq := dx * dx + dy_sq
			if d_sq <= 1.0:
				var a := pow(1.0 - sqrt(d_sq), 1.6) * color.a
				img.set_pixel(x, y, Color(color.r, color.g, color.b, a))
	return ImageTexture.create_from_image(img)
