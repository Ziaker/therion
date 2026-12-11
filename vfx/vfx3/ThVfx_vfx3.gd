@tool
class_name ThVfx_vfx3
extends Node3D
## Efeito "vfx3" exportado do THERION VFX STUDIO. Coloque este node numa cena 3D.
## Controle por 'progress' (0..1) ou chame play(). Todos os parametros GLSL ficam em shaders .gdshader.

@export var base_dir: String = "res://vfx/vfx3/"
@export_range(0.0, 1.0, 0.001) var progress: float = 0.0: set = set_progress
@export var frames: int = 24
@export var duration: float = 0.8
@export var stepped: bool = true
@export var time_curve: float = 1.0
@export var time_delay: float = 0.0
@export var loop: bool = false
@export var autoplay: bool = false

@export_group("Opacidade")
@export_range(0.0, 1.0, 0.01) var opacity: float = 1.0
@export_range(0.0, 0.5, 0.01) var fade_in: float = 0.0
@export_range(0.0, 1.0, 0.01) var fade_out_start: float = 1.0
@export_range(0.0, 1.0, 0.01) var fade_out_end: float = 1.0
@export_range(0.0, 1.0, 0.01) var opacity_end: float = 0.0
@export_range(0.3, 3.0, 0.05) var fade_curve: float = 1.0
@export_group("")

var playing: bool = false
var _t: float = 0.0
var _mats: Array = []
var _dual: Array = []
var _built: bool = false
var _scene: Dictionary = {}
var _meshes: Dictionary = {}
var _shaders: Dictionary = {}


func _ready() -> void:
	_build()
	set_progress(progress)
	if autoplay and not Engine.is_editor_hint():
		play()


func play() -> void:
	_t = 0.0
	playing = true


func _process(delta: float) -> void:
	if not playing:
		return
	_t += delta / maxf(duration, 0.001)
	if _t >= 1.0:
		if loop:
			_t = fmod(_t, 1.0)
		else:
			_t = 1.0
			playing = false
	set_progress(_t)


func set_progress(p: float) -> void:
	progress = p
	if not _built:
		return
	var raw := clampf(p, 0.0, 1.0)
	var fi := mini(frames - 1, int(floor(raw * float(frames))))
	var e := (float(fi) / float(maxi(frames - 1, 1))) if stepped else raw
	var td := minf(0.95, time_delay)
	e = pow(clampf((e - td) / (1.0 - td), 0.0, 1.0), time_curve)
	set_param("uProgress", e)
	var o := opacity
	if fade_in > 0.0:
		o *= pow(clampf(e / fade_in, 0.0, 1.0), fade_curve)
	if fade_out_start < 1.0 or fade_out_end < 1.0:
		var k := clampf((e - fade_out_start) / maxf(fade_out_end - fade_out_start, 0.0001), 0.0, 1.0)
		o *= lerpf(1.0, opacity_end, pow(k, fade_curve))
	set_param("uOpacityF", o)
	for dd in _dual:
		(dd[0] as GeometryInstance3D).material_override = dd[2] if o >= 0.999 else dd[1]


## Altera um uniform em todos os materiais do efeito (cores: nomes col0..col3, passe Color).
func set_param(param: String, value) -> void:
	for m in _mats:
		(m as ShaderMaterial).set_shader_parameter(param, value)


func _build() -> void:
	if _built:
		return
	_scene = JSON.parse_string(FileAccess.get_file_as_string(base_dir.path_join("scene.json")))
	frames = int(_scene["frames"])
	duration = float(_scene["duration"])
	var op: Dictionary = _scene.get("opacity", {})
	opacity = float(op.get("base", 1.0))
	fade_in = float(op.get("fi", 0.0))
	fade_out_start = float(op.get("fo0", 1.0))
	fade_out_end = float(op.get("fo1", 1.0))
	opacity_end = float(op.get("end", 0.0))
	fade_curve = float(op.get("curve", 1.0))
	_node_from(_scene["tree"], self)
	_built = true


func _xf(d: Dictionary) -> Transform3D:
	var r: Array = d["rot"]
	var s: Array = d["scl"]
	var p: Array = d["pos"]
	var b := Basis.from_euler(Vector3(r[0], r[1], r[2]), EULER_ORDER_XYZ) * Basis.from_scale(Vector3(s[0], s[1], s[2]))
	return Transform3D(b, Vector3(p[0], p[1], p[2]))


func _node_from(d: Dictionary, parent: Node3D) -> void:
	var n: Node3D = _make_mesh(d) if d.get("type", "") == "mesh" else Node3D.new()
	n.name = d["name"]
	n.transform = _xf(d)
	n.visible = bool(d.get("visible", true))
	parent.add_child(n)
	for c in d.get("children", []):
		_node_from(c, n)


func _f32(file: String) -> PackedFloat32Array:
	return FileAccess.get_file_as_bytes(base_dir.path_join(file)).to_float32_array()


func _geo_mesh(key: String) -> ArrayMesh:
	if _meshes.has(key):
		return _meshes[key]
	var g: Dictionary = _scene["geos"][key]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var pos := _f32(g["pos"])
	var verts := PackedVector3Array()
	verts.resize(pos.size() / 3)
	for i in verts.size():
		verts[i] = Vector3(pos[i * 3], pos[i * 3 + 1], pos[i * 3 + 2])
	arrays[Mesh.ARRAY_VERTEX] = verts
	if g.has("nrm"):
		var nr := _f32(g["nrm"])
		var norms := PackedVector3Array()
		norms.resize(nr.size() / 3)
		for i in norms.size():
			norms[i] = Vector3(nr[i * 3], nr[i * 3 + 1], nr[i * 3 + 2])
		arrays[Mesh.ARRAY_NORMAL] = norms
	if g.has("uv"):
		var uv := _f32(g["uv"])
		var uvs := PackedVector2Array()
		uvs.resize(uv.size() / 2)
		for i in uvs.size():
			uvs[i] = Vector2(uv[i * 2], uv[i * 2 + 1])
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	if g.has("col"):
		var cc := _f32(g["col"])
		var cols := PackedColorArray()
		cols.resize(cc.size())
		for i in cols.size():
			cols[i] = Color(cc[i], 0.0, 0.0, 1.0)
		arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = FileAccess.get_file_as_bytes(base_dir.path_join(g["idx"])).to_int32_array()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_meshes[key] = mesh
	return mesh


func _make_material(d: Dictionary, field: String = "shader") -> ShaderMaterial:
	var key: String = d[field]
	if not _shaders.has(key):
		_shaders[key] = load(base_dir.path_join(key + ".gdshader"))
	var m := ShaderMaterial.new()
	m.shader = _shaders[key]
	m.render_priority = int(d.get("order", 0))
	var prm: Dictionary = d["params"]
	for k in prm:
		var v = prm[k]
		if v is Array:
			m.set_shader_parameter(k, Color(v[0], v[1], v[2]))
		else:
			m.set_shader_parameter(k, float(v))
	if d.has("inst"):
		var inst: Dictionary = d["inst"]
		var bytes := FileAccess.get_file_as_bytes(base_dir.path_join(inst["file"]))
		var img := Image.create_from_data(int(inst["w"]), 1, false, Image.FORMAT_RGBAF, bytes)
		m.set_shader_parameter("uInst", ImageTexture.create_from_image(img))
	_mats.append(m)
	return m


func _make_mesh(d: Dictionary) -> Node3D:
	var mesh := _geo_mesh(d["geo"])
	var mat := _make_material(d)
	if d.has("inst"):
		var inst: Dictionary = d["inst"]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = int(inst["n"])
		mm.mesh = mesh
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.visible_instance_count = int(inst["count"])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.extra_cull_margin = 64.0
		_register_dual(d, mmi, mat)
		return mmi
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.extra_cull_margin = 64.0
	_register_dual(d, mi, mat)
	return mi


## Materiais originalmente opacos: com opacidade = 1 usa a variante opaca (igual ao estudio); abaixo disso, a transparente.
func _register_dual(d: Dictionary, node: GeometryInstance3D, mat: ShaderMaterial) -> void:
	if d.has("shader2"):
		_dual.append([node, mat, _make_material(d, "shader2")])
