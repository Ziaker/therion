class_name AnimRootMotionHandler
extends RefCounted

## Gerencia políticas de Root Motion (ActionClipDef.RootMotionPolicy) sem mutar os clipes originais.
## Compensa o deslocamento do osso de referência do corpo (pelve/hips/root) no nó visual do modelo,
## evitando deslocamento duplicado, deslizamento e separação entre malha e hitbox.

const BODY_BONE_FALLBACKS: Array[String] = ["n_hara", "j_kosi", "hips", "Hips", "pelvis", "Pelvis", "mixamorig:Hips"]

var _skeleton: Skeleton3D = null
var _model_root: Node3D = null
var _base_visual_offset: Vector3 = Vector3.ZERO
var _body_bone_idx: int = -1

var _skeleton_to_model: Transform3D = Transform3D.IDENTITY
var _body_chain: Array[int] = []
var _policy: int = ActionClipDef.RootMotionPolicy.IGNORE_HORIZONTAL
var _anchor_pos: Vector3 = Vector3.ZERO
var _prev_pos: Vector3 = Vector3.ZERO
var _has_anchor: bool = false
var _pending_delta: Vector3 = Vector3.ZERO
var _last_compensation: Vector3 = Vector3.ZERO
var _suppress_delta: bool = false


func bind(skeleton: Skeleton3D, skel_profile: AnimSkeletonProfile, model_root: Node3D, base_visual_offset: Vector3 = Vector3.ZERO) -> void:
	_skeleton = skeleton
	_model_root = model_root
	_base_visual_offset = base_visual_offset
	_skeleton_to_model = _relative_transform(skeleton, model_root)
	_body_bone_idx = _resolve_body_bone(skeleton, skel_profile)
	_body_chain.clear()
	if _skeleton != null:
		var b := _body_bone_idx
		while b >= 0:
			_body_chain.push_front(b)
			b = _skeleton.get_bone_parent(b)
	reset()


## Transformação estática do esqueleto em relação ao nó visual, calculada pela hierarquia local.
## Não usa global_transform: funciona antes de o modelo entrar na SceneTree (bind em _ready/_init).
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


func _resolve_body_bone(sk: Skeleton3D, prof: AnimSkeletonProfile) -> int:
	if sk == null or sk.get_bone_count() <= 0:
		return -1
	if prof != null:
		if prof.hips_bone != "":
			var idx := sk.find_bone(prof.hips_bone)
			if idx >= 0:
				return idx
		if prof.root_bone != "":
			var idx_r := sk.find_bone(prof.root_bone)
			if idx_r >= 0:
				return idx_r
	for candidate in BODY_BONE_FALLBACKS:
		var idx_c := sk.find_bone(candidate)
		if idx_c >= 0:
			return idx_c
	return 0


func get_body_bone_index() -> int:
	return _body_bone_idx


func set_policy(policy: int) -> void:
	_policy = policy


func on_action_started(policy: int) -> void:
	_policy = policy
	_pending_delta = Vector3.ZERO
	_capture_anchor()


## Chamado pelo controlador quando o clipe em loop voltou ao início.
## Reancora a medição no primeiro quadro do novo ciclo sem gerar salto de compensação.
func on_loop_wrapped() -> void:
	_capture_anchor()


func _capture_anchor() -> void:
	if _skeleton == null or _body_bone_idx < 0:
		_has_anchor = false
		return
	var p := _sample_body_local_pos()
	_anchor_pos = p
	_prev_pos = p
	_has_anchor = true


## Posição do osso do corpo relativa ao nó visual, composta pelas poses LOCAIS dos ossos.
## Não depende de Skeleton3D.get_bone_global_pose() (que só atualiza no process do esqueleto)
## nem de global_transform (que exige estar na SceneTree).
func _sample_body_local_pos() -> Vector3:
	if _skeleton == null or _body_bone_idx < 0:
		return Vector3.ZERO
	var xf := Transform3D.IDENTITY
	for idx in _body_chain:
		var pos := _skeleton.get_bone_pose_position(idx)
		var rot := _skeleton.get_bone_pose_rotation(idx)
		var scl := _skeleton.get_bone_pose_scale(idx)
		xf = xf * Transform3D(Basis(rot).scaled(scl), pos)
	return (_skeleton_to_model * xf).origin


## Atualiza a compensação visual e acumula o delta de root motion permitido pela política atual.
func update_after_pose() -> void:
	if _skeleton == null or _body_bone_idx < 0 or _model_root == null:
		return
	var cur := _sample_body_local_pos()
	if not _has_anchor:
		_anchor_pos = cur
		_prev_pos = cur
		_has_anchor = true
		_last_compensation = Vector3.ZERO
		_model_root.position = _base_visual_offset
		return

	var total_disp := cur - _anchor_pos
	var step_delta := cur - _prev_pos
	_prev_pos = cur

	var comp := Vector3.ZERO
	match _policy:
		ActionClipDef.RootMotionPolicy.IGNORE_HORIZONTAL:
			comp = Vector3(total_disp.x, 0.0, total_disp.z)
		ActionClipDef.RootMotionPolicy.IGNORE_ALL:
			comp = total_disp
		ActionClipDef.RootMotionPolicy.ALLOW_HORIZONTAL:
			comp = Vector3(total_disp.x, 0.0, total_disp.z)
			if not _suppress_delta:
				_pending_delta += Vector3(step_delta.x, 0.0, step_delta.z)
		ActionClipDef.RootMotionPolicy.ALLOW_ALL:
			comp = total_disp
			if not _suppress_delta:
				_pending_delta += step_delta

	_last_compensation = comp
	_model_root.position = _base_visual_offset - comp


## Retorna e zera o deslocamento de root motion acumulado (em espaço local do modelo) para a física consumir.
func consume_root_motion_delta() -> Vector3:
	var out := _pending_delta
	_pending_delta = Vector3.ZERO
	return out


func get_last_compensation() -> Vector3:
	return _last_compensation


## Suprime apenas o acúmulo de delta (usado durante o crossfade de entrada da ação),
## mantendo a compensação visual do corpo ativa.
func set_suppress_delta(value: bool) -> void:
	_suppress_delta = value


func reset() -> void:
	_has_anchor = false
	_anchor_pos = Vector3.ZERO
	_prev_pos = Vector3.ZERO
	_pending_delta = Vector3.ZERO
	_last_compensation = Vector3.ZERO
	if _model_root != null:
		_model_root.position = _base_visual_offset


