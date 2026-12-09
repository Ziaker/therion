class_name AnimProfileValidator
extends RefCounted

## Validador automatizado para CharacterDefinition, AnimationProfile, AnimSkeletonProfile e SocketDef.
## Verifica integridade estrutural e, quando um PackedScene real é fornecido, valida ossos e clipes reais.

static func validate_character(def: CharacterDefinition, scene: PackedScene = null) -> Dictionary:
	var errors: Array[String] = []
	var warnings: Array[String] = []
	var missing_core: Array[String] = []
	var unapproved_actions: Array[String] = []

	if def == null:
		return {"ok": false, "errors": ["CharacterDefinition é null."], "warnings": [], "missing_core": [], "unapproved_actions": []}

	if def.id.strip_edges() == "":
		errors.append("CharacterDefinition.id está vazio.")
	if def.display_name.strip_edges() == "":
		warnings.append("CharacterDefinition.display_name está vazio.")
	if def.model_scene_path == "":
		errors.append("CharacterDefinition.model_scene_path está vazio.")
	if def.model_scale <= 0.0:
		errors.append("CharacterDefinition.model_scale deve ser > 0.")

	if def.animation_profile == null:
		errors.append("CharacterDefinition.animation_profile não atribuído.")
	if def.skeleton_profile == null:
		warnings.append("CharacterDefinition.skeleton_profile não atribuído (modo fallback sem esqueleto).")

	# Coleta ossos e clipes reais da cena se fornecida
	var real_bones: Dictionary = {}
	var real_clips: Dictionary = {} # clip_name -> length
	if scene != null:
		var inst := scene.instantiate()
		for sk_node in inst.find_children("*", "Skeleton3D", true, false):
			var sk := sk_node as Skeleton3D
			for bi in range(sk.get_bone_count()):
				real_bones[sk.get_bone_name(bi)] = true
		for ap_node in inst.find_children("*", "AnimationPlayer", true, false):
			var ap := ap_node as AnimationPlayer
			for anim_name in ap.get_animation_list():
				var anim := ap.get_animation(anim_name)
				real_clips[String(anim_name)] = anim.length if anim != null else 0.0
		inst.free()

	# Valida AnimSkeletonProfile
	if def.skeleton_profile != null and scene != null:
		for bone_name in def.skeleton_profile.get_all_referenced_bones():
			if not real_bones.has(bone_name):
				errors.append("AnimSkeletonProfile referencia osso inexistente no GLB: '%s'." % bone_name)

	# Valida Sockets
	var seen_roles: Dictionary = {}
	for s in def.sockets:
		if s == null:
			continue
		if seen_roles.has(s.role):
			warnings.append("Socket duplicado para role=%d." % int(s.role))
		seen_roles[s.role] = true
		if s.bone_name != "" and scene != null and not real_bones.has(s.bone_name):
			errors.append("Socket (role=%d) referencia osso inexistente: '%s'." % [int(s.role), s.bone_name])

	# Valida AnimationProfile
	if def.animation_profile != null:
		var eff_map := def.animation_profile.get_effective_action_map()
		for req_action in AnimActions.CORE_REQUIRED:
			var resolved := def.animation_profile.resolve_action(req_action, true)
			if resolved["clip_def"] == null:
				missing_core.append(AnimActions.action_name(req_action))
				errors.append("Ação essencial sem mapeamento nem fallback: %s." % AnimActions.action_name(req_action))

		for act_id in eff_map:
			var entry: ActionClipDef = eff_map[act_id]
			var act_name := AnimActions.action_name(int(act_id))
			if entry.clip_name == "":
				errors.append("Ação %s tem clip_name vazio." % act_name)
				continue
			if not entry.approved:
				unapproved_actions.append(act_name)
			if entry.slice_start < 0.0:
				errors.append("Ação %s tem slice_start < 0." % act_name)
			if entry.slice_end >= 0.0 and entry.slice_end <= entry.slice_start:
				errors.append("Ação %s tem slice_end (%.3f) <= slice_start (%.3f)." % [act_name, entry.slice_end, entry.slice_start])

			var clip_len := -1.0
			if scene != null:
				if not real_clips.has(entry.clip_name):
					errors.append("Ação %s aponta para clipe inexistente no GLB: '%s'." % [act_name, entry.clip_name])
				else:
					clip_len = float(real_clips[entry.clip_name])
					if entry.slice_start >= clip_len:
						errors.append("Ação %s tem slice_start (%.3f) >= duração do clipe (%.3f)." % [act_name, entry.slice_start, clip_len])

			if entry.bone_mask_group != "" and def.skeleton_profile != null:
				if not def.skeleton_profile.bone_groups.has(entry.bone_mask_group):
					errors.append("Ação %s usa bone_mask_group inexistente: '%s'." % [act_name, entry.bone_mask_group])

			var effective_len := entry.get_slice_duration(clip_len) if clip_len > 0.0 else 0.0
			for ev in entry.events:
				if ev == null:
					continue
				if ev.use_normalized_time and (ev.time < 0.0 or ev.time > 1.0):
					errors.append("Evento em %s fora do intervalo normalizado [0..1]: %.3f." % [act_name, ev.time])
				elif not ev.use_normalized_time and ev.time < 0.0:
					errors.append("Evento em %s com tempo negativo: %.3f." % [act_name, ev.time])
				elif not ev.use_normalized_time and effective_len > 0.0 and ev.time > effective_len + 0.001:
					warnings.append("Evento em %s (%.3fs) excede duração do trecho (%.3fs)." % [act_name, ev.time, effective_len])

	if not unapproved_actions.is_empty():
		warnings.append("Ações ainda marcadas como approved=false (sugestão editável): %s." % ", ".join(unapproved_actions))

	return {
		"ok": errors.is_empty(),
		"errors": errors,
		"warnings": warnings,
		"missing_core": missing_core,
		"unapproved_actions": unapproved_actions,
	}
