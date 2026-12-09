extends SceneTree

## Ferramenta CLI da Fase A — Inventário real de GLBs, Skeleton3D, AnimationPlayer e Root Motion.
## Uso:
##   godot --headless --script res://scripts/anim_engine/tools/inspect_character_glbs.gd
##   godot --headless --script res://scripts/anim_engine/tools/inspect_character_glbs.gd -- --glb=res://assets/tact_units/glb/Tact_LivingStatue.glb
##
## Gera relatório JSON em res://captures/glb_inventory_report.json com nomes REAIS importados pelo Godot.

## Ossos usados como referência de deslocamento do CORPO (não do osso raiz do skin).
## O root motion que importa para o gameplay é o quanto o personagem inteiro viaja,
## independentemente de qual osso carrega a translação (n_root, hips ou osso raiz).
const BODY_BONE_CANDIDATES: Array[String] = ["n_hara", "j_kosi", "hips", "Hips", "pelvis", "Pelvis", "mixamorig:Hips"]

## Amostras por clipe para medir a trajetória do corpo (suficiente para clips de até ~6s).
const BODY_MOTION_SAMPLES: int = 48

const KNOWN_MODELS: Array[Dictionary] = [
	{"id": "living_statue", "family": "tact_0051", "path": "res://assets/tact_units/glb/Tact_LivingStatue.glb"},
	{"id": "blood_mummy", "family": "tact_0137", "path": "res://assets/tact_units/glb/Tact_BloodMummy.glb"},
	{"id": "tact_mummy", "family": "tact_0137", "path": "res://assets/tact_units/glb/Tact_Mummy.glb"},
	{"id": "mermaniac", "family": "tact_0144", "path": "res://assets/tact_units/glb/Tact_Mermaniac.glb"},
	{"id": "merman", "family": "tact_0144", "path": "res://assets/tact_units/glb/Tact_Merman.glb"},
	{"id": "geyzer_raise", "family": "tact_0144", "path": "res://assets/tact_units/glb/Tact_GeyzerRaise.glb"},
	{"id": "silvapithecus", "family": "tact_0054", "path": "res://assets/tact_units/glb/Tact_Silvapithecus.glb"},
	{"id": "batmandrill", "family": "tact_0054", "path": "res://assets/tact_units/glb/Tact_Batmandrill.glb"},
	{"id": "dancing_devil", "family": "dqxi_m125", "path": "res://assets/dqxi_units/Dancing Devil/DQXI_DancingDevil.glb"},
]

func _init() -> void:
	var targets := _parse_targets()
	var report := {
		"godot_version": Engine.get_version_info().get("string", "unknown"),
		"models": [],
		"family_skeleton_compatibility": {},
	}

	var family_bones: Dictionary = {} # family -> Array of {"id": ..., "bones": PackedStringArray}

	for item in targets:
		var path := String(item["path"])
		var entry := _inspect_glb(String(item["id"]), String(item["family"]), path)
		report["models"].append(entry)
		if entry["exists"] and entry["skeletons"].size() > 0:
			var fam := String(item["family"])
			if not family_bones.has(fam):
				family_bones[fam] = []
			family_bones[fam].append({
				"id": item["id"],
				"bones": entry["skeletons"][0]["bones"],
			})

	# Verifica compatibilidade de ossos entre variantes da mesma família
	for fam in family_bones:
		var variants: Array = family_bones[fam]
		if variants.size() <= 1:
			report["family_skeleton_compatibility"][fam] = {"variants": variants.size(), "identical_bone_lists": true}
			continue
		var ref_bones: Array = variants[0]["bones"]
		var all_match := true
		var diffs: Array = []
		for i in range(1, variants.size()):
			var b: Array = variants[i]["bones"]
			if b != ref_bones:
				all_match = false
				diffs.append({
					"ref": variants[0]["id"],
					"other": variants[i]["id"],
					"ref_count": ref_bones.size(),
					"other_count": b.size(),
				})
		report["family_skeleton_compatibility"][fam] = {
			"variants": variants.size(),
			"identical_bone_lists": all_match,
			"diffs": diffs,
		}

	var out_dir := ProjectSettings.globalize_path("res://captures")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var out_path := "res://captures/glb_inventory_report.json"
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "\t"))
		f.close()
		print("INVENTORY_OK saved=", out_path, " models=", report["models"].size())
	else:
		push_error("Falha ao gravar relatório em " + out_path)
	quit(0)

func _parse_targets() -> Array[Dictionary]:
	var custom: Array[Dictionary] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--glb="):
			var p := arg.substr(6)
			custom.append({"id": p.get_file().get_basename(), "family": "custom", "path": p})
	return custom if not custom.is_empty() else KNOWN_MODELS

func _inspect_glb(id: String, family: String, path: String) -> Dictionary:
	var result := {
		"id": id,
		"family": family,
		"path": path,
		"exists": ResourceLoader.exists(path),
		"skeletons": [],
		"meshes": [],
		"animations": [],
	}
	if not result["exists"]:
		print("MISSING ", path)
		return result

	var ps := load(path) as PackedScene
	if ps == null:
		result["error"] = "Falha ao carregar PackedScene"
		return result

	var root := ps.instantiate()
	var main_skeleton: Skeleton3D = null
	for sk_node in root.find_children("*", "Skeleton3D", true, false):
		var sk := sk_node as Skeleton3D
		if main_skeleton == null:
			main_skeleton = sk
		var bones: Array[String] = []
		for i in range(sk.get_bone_count()):
			bones.append(sk.get_bone_name(i))
		result["skeletons"].append({
			"node_name": sk.name,
			"bone_count": bones.size(),
			"bones": bones,
		})
	# O esqueleto costuma ter escala de importação (0,80 a 1,69 nestes GLBs).
	# O root motion útil para o gameplay é o deslocamento no espaço do MODELO, não no espaço local do osso.
	var skeleton_to_model := _relative_transform(main_skeleton, root as Node3D)

	for mi_node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_node as MeshInstance3D
		var aabb := mi.get_aabb()
		result["meshes"].append({
			"node_name": mi.name,
			"surfaces": mi.mesh.get_surface_count() if mi.mesh else 0,
			"has_skin": mi.skin != null,
			"aabb_size": [aabb.size.x, aabb.size.y, aabb.size.z],
		})

	for ap_node in root.find_children("*", "AnimationPlayer", true, false):
		var ap := ap_node as AnimationPlayer
		for anim_name in ap.get_animation_list():
			var anim := ap.get_animation(anim_name)
			if anim == null:
				continue
			var rm := _measure_body_motion(anim, main_skeleton, skeleton_to_model)
			result["animations"].append({
				"name": String(anim_name),
				"length": snappedf(anim.length, 0.001),
				"loop_mode": anim.loop_mode,
				"track_count": anim.get_track_count(),
				"root_motion_bone": rm["bone"],
				"root_motion_net_xz_m": snappedf(rm["net_xz"], 0.001),
				"root_motion_max_xz_m": snappedf(rm["max_xz"], 0.001),
				"root_motion_path_xz_m": snappedf(rm["path_xz"], 0.001),
				"root_motion_max_y_m": snappedf(rm["max_y"], 0.001),
			})

	print("INSPECTED ", id, " skeletons=", result["skeletons"].size(), " clips=", result["animations"].size())
	root.free()
	return result

## Mede a trajetória real do corpo (osso de referência) avaliando o clipe quadro a quadro.
## Retorna deslocamento horizontal (rede, máximo e caminho percorrido) e vertical máximo,
## no espaço do MODELO (aplica a escala/transformação do esqueleto importado).
func _measure_body_motion(anim: Animation, sk: Skeleton3D, skeleton_to_model: Transform3D) -> Dictionary:
	if sk == null:
		return {"bone": "", "net_xz": 0.0, "max_xz": 0.0, "path_xz": 0.0, "max_y": 0.0}

	var nb := sk.get_bone_count()
	var rest: Array[Transform3D] = []
	var parents: Array[int] = []
	var name_to_idx: Dictionary = {}
	for i in range(nb):
		rest.append(sk.get_bone_rest(i))
		parents.append(sk.get_bone_parent(i))
		name_to_idx[sk.get_bone_name(i)] = i

	# Osso de referência do corpo (pelve/hips). Fallback: osso raiz.
	var body_idx := -1
	for candidate in BODY_BONE_CANDIDATES:
		if name_to_idx.has(candidate):
			body_idx = int(name_to_idx[candidate])
			break
	if body_idx < 0:
		body_idx = 0

	var pos_tracks: Dictionary = {}
	var rot_tracks: Dictionary = {}
	var scl_tracks: Dictionary = {}
	for t in range(anim.get_track_count()):
		var sub := str(anim.track_get_path(t).get_concatenated_subnames())
		if not name_to_idx.has(sub):
			continue
		match anim.track_get_type(t):
			Animation.TYPE_POSITION_3D:
				pos_tracks[int(name_to_idx[sub])] = t
			Animation.TYPE_ROTATION_3D:
				rot_tracks[int(name_to_idx[sub])] = t
			Animation.TYPE_SCALE_3D:
				scl_tracks[int(name_to_idx[sub])] = t

	var samples := maxi(BODY_MOTION_SAMPLES, 2)
	var first := Vector3.ZERO
	var prev := Vector3.ZERO
	var last := Vector3.ZERO
	var path_xz := 0.0
	var max_xz := 0.0
	var max_y := 0.0

	for s in range(samples + 1):
		var time := anim.length * float(s) / float(samples)

		# Locais do quadro (rest quando o canal não é animado).
		var locals: Array[Transform3D] = []
		locals.resize(nb)
		for b in range(nb):
			var loc := rest[b]
			var pos := loc.origin
			var rot := loc.basis.get_rotation_quaternion()
			var scl := loc.basis.get_scale()
			if pos_tracks.has(b):
				pos = anim.position_track_interpolate(int(pos_tracks[b]), time)
			if rot_tracks.has(b):
				rot = anim.rotation_track_interpolate(int(rot_tracks[b]), time)
			if scl_tracks.has(b):
				scl = anim.scale_track_interpolate(int(scl_tracks[b]), time)
			locals[b] = Transform3D(Basis(rot).scaled(scl), pos)

		# Globais em ordem topológica (pai antes do filho).
		var globals: Array[Transform3D] = []
		globals.resize(nb)
		var resolved: Array[bool] = []
		resolved.resize(nb)
		var pending: Array[int] = []
		for b in range(nb):
			pending.append(b)
		var guard := 0
		while not pending.is_empty() and guard <= nb:
			var next_pending: Array[int] = []
			for b in pending:
				var par := int(parents[b])
				if par < 0:
					globals[b] = locals[b]
					resolved[b] = true
				elif resolved[par]:
					globals[b] = globals[par] * locals[b]
					resolved[b] = true
				else:
					next_pending.append(b)
			pending = next_pending
			guard += 1
		for b in pending:
			globals[b] = locals[b]

		var p := (skeleton_to_model * globals[body_idx].origin)
		if s == 0:
			first = p
			prev = p
		else:
			path_xz += Vector2(p.x - prev.x, p.z - prev.z).length()
			prev = p
		last = p
		max_xz = maxf(max_xz, Vector2(p.x - first.x, p.z - first.z).length())
		max_y = maxf(max_y, absf(p.y - first.y))

	return {
		"bone": sk.get_bone_name(body_idx),
		"net_xz": Vector2(last.x - first.x, last.z - first.z).length(),
		"max_xz": max_xz,
		"path_xz": path_xz,
		"max_y": max_y,
	}


## Transformação estática do esqueleto em relação ao nó raiz do modelo (hierarquia local).
func _relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	if node == null or ancestor == null or node == ancestor:
		return Transform3D.IDENTITY
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != ancestor:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	if n != ancestor:
		return Transform3D.IDENTITY
	return xf
