class_name SkyCounterFX
extends RefCounted

## VFX do SKY COUNTER construídos com geometria 3D real + dust_puff.gdshader.
## Nada aqui escreve posição de bola/jogador: os efeitos são ancorados no contato
## real e se autodestroem por tween.

const DUST_SHADER: Shader = preload("res://vfx/game_vfx/dust_puff.gdshader")
const ScreenScratches = preload("res://scripts/fx/sky_screen_scratches.gd")
const WHITE := Color("#fffdf7")
const IVORY := Color("#fff4df")
const ORANGE := Color("#ff8a3d")
const BLACK := Color("#101719")
const TEAL := Color("#62c4b5")
const CYAN := Color("#8ef5ff")
const GREY := Color("#b8b1a8")

const GROUP := "sky_counter_fx"


static func _register_tween(node: Node, tw: Tween) -> void:
	var arr: Array = node.get_meta("sky_tw", [])
	arr.append(tw)
	node.set_meta("sky_tw", arr)


static func _kill_node_tweens(node: Node) -> void:
	var arr = node.get_meta("sky_tw", [])
	if arr is Array:
		for tw in arr:
			if tw is Tween and tw.is_valid():
				tw.kill()
	elif arr is Tween and arr.is_valid():
		arr.kill()
	node.remove_meta("sky_tw")


static func _host_root(host: Node, node_name: String, session: int = 0) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.add_to_group(GROUP)
	root.set_meta("sky_session", session)
	host.add_child(root)
	return root


static func clear_all(host: Node) -> void:
	if host == null or not is_instance_valid(host):
		return
	for n in host.get_tree().get_nodes_in_group(GROUP):
		if is_instance_valid(n):
			_kill_node_tweens(n)
			n.free()


## Limpa apenas os VFX de uma execução. Evita apagar a sessão de outro
## jogador quando duas execuções coexistem (ex.: humano + IA no mesmo round).
static func clear_session(host: Node, session: int) -> void:
	if host == null or not is_instance_valid(host):
		return
	for n in host.get_tree().get_nodes_in_group(GROUP):
		if not is_instance_valid(n):
			continue
		if int(n.get_meta("sky_session", -1)) != session:
			continue
		_kill_node_tweens(n)
		n.free()


static func _unshaded(alpha: float = 1.0, vertex_color: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	m.vertex_color_use_as_albedo = vertex_color
	m.albedo_color = Color(1.0, 1.0, 1.0, alpha)
	return m


static func _mesh_instance(root: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 12.0
	root.add_child(mi)
	return mi


static func _tri(mesh: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	mesh.surface_set_color(color)
	mesh.surface_add_vertex(a)
	mesh.surface_set_color(color)
	mesh.surface_add_vertex(b)
	mesh.surface_set_color(color)
	mesh.surface_add_vertex(c)


static func _quad(mesh: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_tri(mesh, a, b, c, color)
	_tri(mesh, a, c, d, color)


static func _basis_for(dir: Vector3) -> Array:
	var d := dir.normalized() if dir.length_squared() > 0.0001 else Vector3.UP
	var ref := Vector3.RIGHT if absf(d.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var u := ref.cross(d).normalized()
	if u.length_squared() < 0.0001:
		u = Vector3.BACK
	var v := d.cross(u).normalized()
	return [u, v]


static func _blade_tip(base: Vector3, origin: Vector3, radial: Vector3, tangent: Vector3, axis: Vector3, reach: float, lift: float, width: float) -> void:
	pass


static func _build_blades(mesh: ImmediateMesh, origin: Vector3, axis: Vector3, count: int, reach: float, lift: float, width: float, scale: float, palette_orange_every: int = 4) -> void:
	var basis := _basis_for(axis)
	var u: Vector3 = basis[0]
	var v: Vector3 = basis[1]
	for i in range(count):
		var ang := TAU * float(i) / float(count)
		var radial := (u * cos(ang) + v * sin(ang)).normalized()
		var tangent := (-u * sin(ang) + v * cos(ang)).normalized()
		var base := origin + radial * (0.15 * scale)
		var tip := origin + radial * ((0.45 + reach) * scale) + axis.normalized() * ((0.15 + lift) * scale)
		var mid := base.lerp(tip, 0.44)
		var w := width * scale
		var col := ORANGE if palette_orange_every > 0 and i % palette_orange_every == 0 else IVORY
		_quad(mesh, base, mid + tangent * w, tip, mid - tangent * w * 0.8, col)


static func _add_contact_flash(host: Node, pos: Vector3, color: Color, reach: float, duration: float, session: int) -> void:
	if host == null or not is_instance_valid(host):
		return
	var light := OmniLight3D.new()
	light.name = "SkyContactFlash"
	light.light_color = color
	light.light_energy = 5.5
	light.omni_range = reach
	light.shadow_enabled = false
	light.add_to_group(GROUP)
	light.set_meta("sky_session", session)
	host.add_child(light)
	light.global_position = pos
	var tw := host.create_tween()
	tw.bind_node(light)
	_register_tween(light, tw)
	tw.tween_property(light, "light_energy", 0.0, duration)
	tw.tween_callback(light.queue_free)


static func parry_crown(host: Node, pos: Vector3, up_dir: Vector3 = Vector3.UP, session: int = 0) -> void:
	if host == null or not is_instance_valid(host):
		return
	var root := _host_root(host, "SkyParryCrown", session)
	root.global_position = pos
	_add_contact_flash(host, pos + Vector3(0.0, 0.25, 0.0), Color(1.0, 0.93, 0.78), 3.2, 0.09, session)
	var mat := _unshaded(1.0)
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_build_blades(mesh, Vector3.ZERO, up_dir, 14, 1.0, 1.15, 0.11, 0.85, 4)
	mesh.surface_end()
	_mesh_instance(root, mesh, mat)
	# anel branco de pressão + acento laranja
	var ring_mat := _unshaded(0.85, false)
	ring_mat.albedo_color = Color(1.0, 0.96, 0.88, 0.85)
	var ring := _ring_mesh(0.25, 0.34, 48, 0.0, 0.0)
	var ring_node := _mesh_instance(root, ring, ring_mat)
	# lascas direcionais
	var shard_mat := _unshaded(1.0)
	var shards := ImmediateMesh.new()
	shards.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(34):
		var ang := _rand(i + 4) * TAU
		var r := 0.25 + _rand(i + 22) * 0.9
		var radial := Vector3(cos(ang), 0.0, sin(ang)) * r
		var dir := (radial.normalized() + Vector3.UP * (0.7 + _rand(i + 31))).normalized()
		var base := Vector3(radial.x, 0.35 + _rand(i + 12) * 1.0, radial.z)
		var tip := base + dir * (0.18 + _rand(i + 41) * 0.55)
		var side := Vector3(-dir.z, 0.0, dir.x).normalized() * (0.012 + _rand(i + 51) * 0.035)
		var col := ORANGE if i % 4 == 0 else (BLACK if i % 5 == 0 else IVORY)
		_tri(shards, base - side, base + side, tip, col)
	shards.surface_end()
	_mesh_instance(root, shards, shard_mat)
	root.scale = Vector3.ONE * 0.35
	var tw := host.create_tween()
	tw.bind_node(root)
	_register_tween(root, tw)
	tw.set_parallel(true)
	tw.tween_property(root, "scale", Vector3.ONE * 1.06, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "position:y", pos.y + 0.22, 0.32)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.32).set_delay(0.06)
	tw.tween_property(ring_mat, "albedo_color:a", 0.0, 0.30).set_delay(0.02)
	tw.tween_property(ring_node, "scale", Vector3.ONE * 2.1, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(shard_mat, "albedo_color:a", 0.0, 0.32).set_delay(0.04)
	tw.chain().tween_callback(root.queue_free)


static func vertical_departure(host: Node, origin: Vector3, top: Vector3, snapshots: Array, base_color: Color = IVORY, session: int = 0) -> void:
	if host == null or not is_instance_valid(host):
		return
	var root := _host_root(host, "SkyBlinkDeparture", session)
	root.global_position = origin
	# ghost da pose capturada, dissipando para cima
	for snap in snapshots:
		SmearFX.spawn_ghost_from_snapshot(snap, Vector3.UP, 0.32, 1.25, root, Vector3.ZERO, 0.14, {})
	# lascas alongadas em 4 tintas
	var shard_dir := (Vector3.UP + Vector3(0.06, 0.0, 0.04)).normalized()
	for col in [BLACK, IVORY, TEAL, CYAN]:
		for snap in snapshots:
			var m: Mesh = snap.get("mesh")
			if m != null:
				SmearFX.spawn_independent_shards(
					snap.get("transform", Transform3D.IDENTITY), m.get_aabb(),
					shard_dir, col, root, 7, 0.34, 0.25
				)
	# coluna de estrias ligando origem e chegada
	var mat := _unshaded(1.0)
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var height := maxf(top.y - origin.y, 1.4)
	for i in range(30):
		var ang := _rand(i + 12) * TAU
		var r := 0.10 + _rand(i + 51) * 0.50
		var base := Vector3(cos(ang) * r, 0.12 + _rand(i + 52) * height * 0.35, sin(ang) * r)
		var len := (0.9 + _rand(i + 25) * 2.9)
		var tip := Vector3(base.x + (_rand(i + 33) - 0.5) * 0.20, minf(height + 1.6, base.y + len), base.z)
		var side := Vector3(cos(ang + PI * 0.5), 0.0, sin(ang + PI * 0.5)) * (0.014 + _rand(i + 72) * 0.04)
		var col: Color = [BLACK, IVORY, CYAN, TEAL, ORANGE][i % 5]
		_tri(mesh, base - side, base + side, tip, col)
	for i in range(22):
		var az := i * 2.399963
		var rr := 0.13 + _rand(i + 74) * 0.29
		var base := Vector3(cos(az) * rr, 0.35 + _rand(i + 71) * height, sin(az) * rr)
		var tip := base + Vector3((_rand(i + 89) - 0.5) * 0.25, 0.8 + _rand(i + 90) * 2.2, (_rand(i + 91) - 0.5) * 0.25)
		var side := Vector3(cos(az + PI * 0.5), 0.0, sin(az + PI * 0.5)) * (0.04 + _rand(i + 81) * 0.075)
		var col2: Color = [BLACK, IVORY, TEAL, CYAN][i % 4]
		_tri(mesh, base - side, base + side, tip, col2)
	mesh.surface_end()
	_mesh_instance(root, mesh, mat)
	var tw := host.create_tween()
	tw.bind_node(root)
	_register_tween(root, tw)
	tw.set_parallel(true)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.34)
	tw.tween_property(root, "scale:y", 1.18, 0.34)
	tw.chain().tween_callback(root.queue_free)


static func vertical_arrival(host: Node, top: Vector3, meshes: Array, session: int = 0) -> void:
	if host == null or not is_instance_valid(host):
		return
	for m in meshes:
		if m is MeshInstance3D and is_instance_valid(m):
			SmearFX.apply_arrival_settle(m, Vector3.DOWN, 0.22, 0.95, {})
	var root := _host_root(host, "SkyBlinkArrival", session)
	root.global_position = top
	var mat := _unshaded(1.0)
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(28):
		var ang := _rand(i + 300) * TAU
		var r := 0.12 + _rand(i + 301) * 0.55
		var base := Vector3(cos(ang) * r, 1.6 + _rand(i + 302) * 1.6, sin(ang) * r)
		var tip := Vector3(base.x * 1.2, 0.05 + _rand(i + 303) * 0.45, base.z * 1.2)
		var side := Vector3(cos(ang + PI * 0.5), 0.0, sin(ang + PI * 0.5)) * (0.018 + _rand(i + 304) * 0.05)
		var col: Color = [CYAN, IVORY, BLACK, TEAL][i % 4]
		_tri(mesh, base - side, base + side, tip, col)
	mesh.surface_end()
	_mesh_instance(root, mesh, mat)
	var ring_mat := _unshaded(0.9, false)
	ring_mat.albedo_color = Color(0.95, 0.98, 1.0, 0.9)
	var ring := _ring_mesh(0.28, 0.40, 40, 0.0, 0.0)
	var ring_node := _mesh_instance(root, ring, ring_mat)
	ring_node.position.y = 0.05
	var tw := host.create_tween()
	tw.bind_node(root)
	_register_tween(root, tw)
	tw.set_parallel(true)
	tw.tween_property(root, "position:y", top.y - 1.4, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.24)
	tw.tween_property(ring_mat, "albedo_color:a", 0.0, 0.22)
	tw.tween_property(ring_node, "scale", Vector3.ONE * 2.2, 0.22)
	tw.chain().tween_callback(root.queue_free)


static func release_crown(host: Node, pos: Vector3, dir: Vector3, session: int = 0) -> void:
	if host == null or not is_instance_valid(host):
		return
	var root := _host_root(host, "SkyReleaseCrown", session)
	root.global_position = pos
	_add_contact_flash(host, pos, Color(1.0, 0.62, 0.30), 4.2, 0.10, session)
	var mat := _unshaded(1.0)
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_build_blades(mesh, Vector3.ZERO, dir, 14, 1.05, 0.95, 0.10, 1.15, 4)
	mesh.surface_end()
	_mesh_instance(root, mesh, mat)
	# smear traseiro, cabeça da bola preservada
	var smear_mat := _unshaded(0.62, false)
	smear_mat.albedo_color = Color(1.0, 0.55, 0.24, 0.62)
	var sphere := SphereMesh.new()
	sphere.radius = 0.22
	sphere.height = 0.44
	var smear := _mesh_instance(root, sphere, smear_mat)
	var back := -dir.normalized()
	var up := Vector3.UP if absf(back.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	smear.global_transform = Transform3D(Basis.looking_at(back, up), pos + back * 0.85)
	smear.scale = Vector3(0.8, 0.8, 2.6)
	smear.position = back * 0.85
	# speedlines pretas/brancas/laranjas
	var lines_mat := _unshaded(0.72)
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var lb := _basis_for(back)
	var lu: Vector3 = lb[0]
	var lv: Vector3 = lb[1]
	for i in range(18):
		var ang := _rand(i + 551) * TAU
		var radial := lu * cos(ang) + lv * sin(ang)
		var side := (lu * -sin(ang) + lv * cos(ang)) * (0.012 + _rand(i + 552) * 0.02)
		var start := radial * (0.35 + _rand(i + 553) * 0.35) + back * 0.25
		var end := start + back * (0.8 + _rand(i + 554) * 1.8)
		var col: Color = BLACK if i % 3 == 0 else (ORANGE if i % 3 == 1 else WHITE)
		_tri(lines, start - side, start + side, end, col)
	lines.surface_end()
	_mesh_instance(root, lines, lines_mat)
	root.scale = Vector3.ONE * 0.4
	var tw := host.create_tween()
	tw.bind_node(root)
	_register_tween(root, tw)
	tw.set_parallel(true)
	tw.tween_property(root, "scale", Vector3.ONE * 1.2, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.30).set_delay(0.035)
	tw.tween_property(lines_mat, "albedo_color:a", 0.0, 0.24)
	tw.tween_property(smear_mat, "albedo_color:a", 0.0, 0.20)
	tw.tween_property(smear, "position", back * 1.8, 0.20)
	tw.chain().tween_callback(root.queue_free)
	ScreenScratches.spawn(host, pos, 22, 0.19)


static func bounce_crown(host: Node, pos: Vector3, exit_dir: Vector3, session: int = 0) -> void:
	if host == null or not is_instance_valid(host):
		return
	var origin := Vector3(pos.x, 0.035, pos.z)
	var axis := Vector3(exit_dir.x, 0.0, exit_dir.z)
	if axis.length_squared() < 0.0001:
		axis = Vector3.RIGHT
	axis = axis.normalized()
	var root := _host_root(host, "SkyBounceCrown", session)
	root.global_position = origin
	_add_contact_flash(host, origin + Vector3(0.0, 0.18, 0.0), Color(1.0, 0.96, 0.86), 5.0, 0.12, session)
	var mat := _unshaded(1.0)
	var crown := ImmediateMesh.new()
	crown.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	# 12 lâminas radiais enviesadas pelo vetor horizontal de saída
	for i in range(12):
		var ang := TAU * float(i) / 12.0
		var radial := Vector3(cos(ang), 0.0, sin(ang))
		var tangent := Vector3(-sin(ang), 0.0, cos(ang))
		var spray := (radial * 0.84 + axis * 0.66).normalized()
		var base := radial * 0.15
		var lift := 0.10 + 0.28 + 0.22 * sin(ang * 2.0)
		var tip := spray * 1.84 + Vector3(0.0, lift, 0.0)
		var mid := base.lerp(tip, 0.42)
		var w := 0.06 + 0.08
		_quad(crown, base, mid + tangent * w, tip, mid - tangent * w * 0.75, IVORY if i % 3 else WHITE)
	# 24 segmentos serrilhados, alturas alternadas
	for i in range(24):
		var a0 := TAU * float(i) / 24.0
		var a1 := TAU * float(i + 1) / 24.0
		var r := 1.60
		var lo := 0.16
		var hi := lo + (0.18 if i % 2 == 0 else 0.52) * 1.45
		var next_hi := lo + (0.52 if i % 2 == 0 else 0.18) * 1.45
		var p0 := Vector3(cos(a0) * r, lo, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, lo, sin(a1) * r)
		var p2 := Vector3(cos(a1) * (r + 0.12), next_hi, sin(a1) * (r + 0.12))
		var p3 := Vector3(cos(a0) * (r + 0.12), hi, sin(a0) * (r + 0.12))
		_quad(crown, p0, p1, p2, p3, WHITE)
	crown.surface_end()
	var crown_node := _mesh_instance(root, crown, mat)
	crown_node.scale = Vector3.ONE * 0.25
	# anéis irregulares concêntricos + onda rente ao piso
	var ring_mat := _unshaded(0.85, false)
	ring_mat.albedo_color = Color(1.0, 0.97, 0.90, 0.85)
	var ring1 := _ring_mesh(0.28, 0.36, 56, 0.08, 0.0)
	var rn1 := _mesh_instance(root, ring1, ring_mat)
	rn1.position.y = 0.04
	var ring2 := _ring_mesh(0.20, 0.27, 56, 0.14, 0.0)
	var ring2_mat := _unshaded(0.45, false)
	ring2_mat.albedo_color = Color(0.84, 0.81, 0.76, 0.45)
	var rn2 := _mesh_instance(root, ring2, ring2_mat)
	rn2.position.y = 0.02
	var floor_ring := _ring_mesh(0.26, 0.34, 64, 0.10, 0.0)
	var floor_mat := _unshaded(0.55, false)
	floor_mat.albedo_color = Color(1.0, 0.95, 0.86, 0.55)
	var rn3 := _mesh_instance(root, floor_ring, floor_mat)
	rn3.position.y = 0.01
	# 24 fragmentos agudos + 10 riscos baixos
	var shard_mat := _unshaded(0.9)
	var shards := ImmediateMesh.new()
	shards.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(24):
		var ang := _rand(i + 411) * TAU
		var rr := 0.10 + _rand(i + 412) * 0.56
		var base := Vector3(cos(ang) * rr, 0.03, sin(ang) * rr)
		var dir := Vector3(cos(ang) * (0.65 + _rand(i + 415) * 0.55), 0.7 + _rand(i + 416) * 0.75, sin(ang) * (0.65 + _rand(i + 417) * 0.55)).normalized()
		var tip := base + dir * (0.35 + _rand(i + 414) * 0.9)
		var side := Vector3(-dir.z, 0.0, dir.x).normalized() * (0.018 + _rand(i + 418) * 0.04)
		var col: Color = [GREY, IVORY, WHITE][i % 3]
		_tri(shards, base - side, base + side, tip, col)
	for i in range(10):
		var ang := TAU * float(i) / 10.0 + 0.35
		var inner := 0.18 + 0.08 * float(i) / 10.0
		var outer := inner + 0.18 + 0.5
		var a := Vector3(cos(ang) * inner, 0.02, sin(ang) * inner)
		var b := Vector3(cos(ang) * outer, 0.10, sin(ang) * outer)
		var side2 := Vector3(-sin(ang), 0.0, cos(ang)) * 0.03
		_tri(shards, a - side2, a + side2, b, Color(0.8, 0.77, 0.72))
	shards.surface_end()
	_mesh_instance(root, shards, shard_mat)
	var dust := _build_dust(host, origin, 18, session)
	# slashBurst oblíquo do quique (0,27 s, escala 0,75)
	var slash_root := _host_root(host, "SkyBounceSlash", session)
	slash_root.global_position = origin + Vector3(0.0, 0.03, 0.0)
	var slash_mat := _unshaded(0.9)
	var slash := ImmediateMesh.new()
	slash.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_build_blades(slash, Vector3.ZERO, axis, 14, 1.15, 0.15, 0.075, 0.75, 4)
	slash.surface_end()
	_mesh_instance(slash_root, slash, slash_mat)
	var slash_tw := host.create_tween()
	slash_tw.bind_node(slash_root)
	_register_tween(slash_root, slash_tw)
	slash_tw.set_parallel(true)
	slash_tw.tween_property(slash_root, "scale", Vector3.ONE * 1.25, 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	slash_tw.tween_property(slash_mat, "albedo_color:a", 0.0, 0.27)
	slash_tw.chain().tween_callback(slash_root.queue_free)

	var tw := host.create_tween()
	tw.bind_node(root)
	_register_tween(root, tw)
	tw.set_parallel(true)
	tw.tween_property(root, "scale", Vector3(1.0, 1.0, 1.0), 0.42)
	tw.tween_property(crown_node, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.42).set_delay(0.04)
	tw.tween_property(shard_mat, "albedo_color:a", 0.0, 0.40)
	tw.tween_property(ring_mat, "albedo_color:a", 0.0, 0.42)
	tw.tween_property(ring2_mat, "albedo_color:a", 0.0, 0.42)
	tw.tween_property(floor_mat, "albedo_color:a", 0.0, 0.42)
	tw.tween_property(rn1, "scale", Vector3.ONE * 4.2, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(rn2, "scale", Vector3.ONE * 3.4, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(rn3, "scale", Vector3.ONE * 10.76, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(dust, "scale", Vector3.ONE, 0.65)
	tw.chain().tween_callback(root.queue_free)
	# a poeira é filha do host; limpa junto (até 0,65 s)
	var dust_tw := dust.create_tween()
	_register_tween(dust, dust_tw)
	dust_tw.tween_interval(0.72)
	dust_tw.tween_callback(Callable(dust, "queue_free"))


static func _build_dust(host: Node, origin: Vector3, amount: int, session: int = 0) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "SkyBounceDust"
	mmi.add_to_group(GROUP)
	mmi.set_meta("sky_session", session)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 0.72)
	mm.mesh = quad
	mm.instance_count = amount
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 8.0
	var mat := ShaderMaterial.new()
	mat.shader = DUST_SHADER
	mat.set_shader_parameter("tint", Color(0.97, 0.94, 0.88, 0.72))
	mat.set_shader_parameter("shadow_tint", Color(0.66, 0.63, 0.58, 1.0))
	mmi.material_override = mat
	host.add_child(mmi)
	mmi.global_position = origin
	var starts: Array[Vector3] = []
	var angles: Array[float] = []
	var radii: Array[float] = []
	var sizes: Array[float] = []
	for i in range(amount):
		var a := TAU * float(i) / float(amount) + _rand(i + 760) * 0.22
		angles.append(a)
		radii.append(1.05 + _rand(i + 773) * 0.92)
		sizes.append(0.30 + _rand(i + 781) * 0.22)
		starts.append(Vector3(0.0, 0.16, 0.0))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.16, 0.0)))
		mm.set_instance_custom_data(i, Color(_rand(i + 789) * 0.6, 0.0, 0.0, 1.0))
		mm.set_instance_color(i, Color(1.0, 1.0, 1.0, 1.0))
	var tw := host.create_tween()
	tw.bind_node(mmi)
	_register_tween(mmi, tw)
	var update := func(t: float) -> void:
		if not is_instance_valid(mmi) or not is_instance_valid(mm):
			return
		var k := clampf(t, 0.0, 1.0)
		var age := clampf((k - 0.02) / 0.75, 0.0, 1.0)
		for i in range(amount):
			var a: float = angles[i]
			var r: float = 0.18 + (1.0 - pow(1.0 - k, 2.0)) * radii[i]
			var y: float = 0.16 + 0.29 * sin(k * PI * 0.83)
			var s: float = sizes[i] * (1.0 + k * 0.55)
			var pos := Vector3(cos(a) * r, y, sin(a) * r)
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, s)), pos))
			mm.set_instance_custom_data(i, Color(_rand(i + 789) * 0.6, age, 0.0, 1.0))
	tw.tween_method(update, 0.0, 1.0, 0.65)
	mmi.scale = Vector3.ONE
	# fade global da poeira
	tw.parallel().tween_method(func(v: Color) -> void:
		if is_instance_valid(mat):
			mat.set_shader_parameter("tint", v)
	, Color(0.97, 0.94, 0.88, 0.72), Color(0.97, 0.94, 0.88, 0.0), 0.65)
	return mmi


static func _ring_mesh(inner: float, outer: float, segments: int, rough: float, y: float) -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segments):
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var r0 := outer * (1.0 + rough * sin(a0 * 12.0))
		var r1 := outer * (1.0 + rough * sin(a1 * 12.0))
		var p0 := Vector3(cos(a0) * inner, y, sin(a0) * inner)
		var p1 := Vector3(cos(a0) * r0, y, sin(a0) * r0)
		var p2 := Vector3(cos(a1) * r1, y, sin(a1) * r1)
		var p3 := Vector3(cos(a1) * inner, y, sin(a1) * inner)
		_quad(mesh, p0, p1, p2, p3, Color.WHITE)
	mesh.surface_end()
	return mesh


static func _rand(seed_val: int) -> float:
	var n := sin(float(seed_val) * 127.1 + 19.3) * 43758.5453
	return n - floor(n)
