class_name AnimSocketRig
extends Node3D

## Gerencia todos os sockets configuráveis (SocketDef) de um personagem (Fase D).
## - Usa BoneAttachment3D nativo quando o modelo possui Skeleton3D e o osso existe.
## - Mantém fallback limpo para modelos sem esqueleto (blockout) via fallback_local_pos.
## - Aplica overrides de offset por ação universal (per_action_offset_overrides).
## - Expõe cálculo determinístico de transform global mesmo em modo MANUAL / testes headless.

var _character_def: CharacterDefinition = null
var _model_root: Node3D = null
var _skeleton: Skeleton3D = null

var _socket_defs: Dictionary = {}        # SocketRole (int) -> SocketDef
var _attachments: Dictionary = {}        # SocketRole (int) -> BoneAttachment3D
var _anchors: Dictionary = {}            # SocketRole (int) -> Node3D (filho do attachment ou do model_root)
var _bone_indices: Dictionary = {}       # SocketRole (int) -> int (-1 se fallback)
var _current_action: int = AnimActions.Action.IDLE


func bind_rig(def: CharacterDefinition, model_root: Node3D, skeleton: Skeleton3D = null) -> void:
	clear_rig()
	_character_def = def
	_model_root = model_root
	_skeleton = skeleton
	if _skeleton == null and _model_root != null:
		for n in _model_root.find_children("*", "Skeleton3D", true, false):
			_skeleton = n as Skeleton3D
			break

	if _character_def == null or _model_root == null:
		return

	for sdef in _character_def.sockets:
		if sdef == null:
			continue
		_register_socket(sdef)

	apply_action_offsets(_current_action)


func clear_rig() -> void:
	for role in _attachments:
		var att: Node = _attachments[role]
		if att != null and is_instance_valid(att):
			att.queue_free()
	for role in _anchors:
		var anc: Node = _anchors[role]
		if anc != null and is_instance_valid(anc) and not _attachments.has(role):
			anc.queue_free()
	_socket_defs.clear()
	_attachments.clear()
	_anchors.clear()
	_bone_indices.clear()


func _register_socket(sdef: SocketDef) -> void:
	var role_id := int(sdef.role)
	_socket_defs[role_id] = sdef

	var bone_idx := -1
	if _skeleton != null and sdef.bone_name != "":
		bone_idx = _skeleton.find_bone(sdef.bone_name)
	_bone_indices[role_id] = bone_idx

	var anchor := Node3D.new()
	anchor.name = "SocketAnchor_%d" % role_id

	if bone_idx >= 0 and _skeleton != null:
		var att := BoneAttachment3D.new()
		att.name = "SocketBoneAtt_%d" % role_id
		att.bone_name = sdef.bone_name
		_skeleton.add_child(att)
		att.add_child(anchor)
		_attachments[role_id] = att
		anchor.position = sdef.local_offset
		anchor.rotation_degrees = sdef.local_rotation_deg
	else:
		_model_root.add_child(anchor)
		anchor.position = sdef.fallback_local_pos + sdef.local_offset
		anchor.rotation_degrees = sdef.local_rotation_deg

	_anchors[role_id] = anchor


func has_socket(role: int) -> bool:
	return _anchors.has(role)


func is_bone_attached(role: int) -> bool:
	return int(_bone_indices.get(role, -1)) >= 0


func get_anchor(role: int) -> Node3D:
	return _anchors.get(role, null) as Node3D


func get_bone_attachment(role: int) -> BoneAttachment3D:
	return _attachments.get(role, null) as BoneAttachment3D


func apply_action_offsets(action_id: int) -> void:
	_current_action = action_id
	for role_id in _socket_defs:
		var sdef: SocketDef = _socket_defs[role_id]
		var anchor: Node3D = _anchors.get(role_id, null)
		if anchor == null or not is_instance_valid(anchor):
			continue
		var eff_offset := sdef.get_offset_for_action(action_id)
		if is_bone_attached(role_id):
			anchor.position = eff_offset
		else:
			anchor.position = sdef.fallback_local_pos + eff_offset
		anchor.rotation_degrees = sdef.local_rotation_deg


## Sincroniza imediatamente todos os BoneAttachment3D com a pose composta atual do Skeleton3D.
## Útil após AnimationPlayer.advance() em modo MANUAL para evitar 1 frame de defasagem.
func sync_attachments_now() -> void:
	if _skeleton == null:
		return
	for role_id in _attachments:
		var att: BoneAttachment3D = _attachments[role_id]
		if att != null and is_instance_valid(att):
			att.on_skeleton_update()


## Retorna o Transform3D global exato do socket (com fallback determinístico caso ainda fora da árvore).
func get_socket_global_transform(role: int, fallback_world_pos: Vector3 = Vector3.ZERO) -> Transform3D:
	var sdef: SocketDef = _socket_defs.get(role, null)
	if sdef == null:
		return Transform3D(Basis.IDENTITY, fallback_world_pos)

	var bone_idx: int = int(_bone_indices.get(role, -1))
	var eff_offset := sdef.get_offset_for_action( _current_action )
	var local_rot := Basis.from_euler(Vector3(
		deg_to_rad(sdef.local_rotation_deg.x),
		deg_to_rad(sdef.local_rotation_deg.y),
		deg_to_rad(sdef.local_rotation_deg.z)
	))
	var local_xform := Transform3D(local_rot, eff_offset)

	if bone_idx >= 0 and _skeleton != null:
		# Compõe pose local atual da cadeia de ossos (sem depender de cache defasado de global_pose)
		var bone_pose := _compose_bone_pose(bone_idx)
		if _skeleton.is_inside_tree():
			return _skeleton.global_transform * bone_pose * local_xform
		return bone_pose * local_xform

	var anchor: Node3D = _anchors.get(role, null)
	if anchor != null and is_instance_valid(anchor) and anchor.is_inside_tree():
		return anchor.global_transform
	if _model_root != null and _model_root.is_inside_tree():
		return _model_root.global_transform * Transform3D(local_rot, sdef.fallback_local_pos + eff_offset)
	return Transform3D(local_rot, fallback_world_pos + sdef.fallback_local_pos + eff_offset)


func get_socket_global_position(role: int, fallback_world_pos: Vector3 = Vector3.ZERO) -> Vector3:
	return get_socket_global_transform(role, fallback_world_pos).origin


func _compose_bone_pose(bone_idx: int) -> Transform3D:
	var chain: Array[int] = []
	var cur := bone_idx
	var guard := 0
	while cur >= 0 and guard < 128:
		chain.append(cur)
		cur = _skeleton.get_bone_parent(cur)
		guard += 1
	var acc := Transform3D.IDENTITY
	for i in range(chain.size() - 1, -1, -1):
		var b := chain[i]
		var loc := Transform3D(
			Basis(_skeleton.get_bone_pose_rotation(b)).scaled(_skeleton.get_bone_pose_scale(b)),
			_skeleton.get_bone_pose_position(b)
		)
		acc = acc * loc
	return acc
