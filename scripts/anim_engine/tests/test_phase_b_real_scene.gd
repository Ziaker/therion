extends SceneTree

## Teste CLI da Fase B contra um GLB real (Blood Mummy):
##   godot --headless --path <raiz-do-projeto> --script res://scripts/anim_engine/tests/test_phase_b_real_scene.gd
##
## Cobre o que o teste estrutural não cobre:
## - AnimProfileValidator lendo Skeleton3D/AnimationPlayer reais do PackedScene;
## - nomes REAIS de ossos e clipes importados pelo Godot (com "|" e prefixos);
## - detecção de osso inexistente;
## - round-trip .tres com AnimSkeletonProfile, AnimationProfile e SocketDef reais;
## - ausência de colisão de class_name com classes embutidas do motor.

const GLB_PATH := "res://assets/tact_units/glb/Tact_BloodMummy.glb"

func _init() -> void:
	var failures: Array[String] = []

	# 0) A classe não pode colidir com uma classe embutida do motor (SkeletonProfile já existe).
	if ClassDB.class_exists("AnimSkeletonProfile"):
		failures.append("AnimSkeletonProfile colide com uma classe embutida do Godot.")

	var scene := load(GLB_PATH) as PackedScene
	if scene == null:
		print("PHASE_B_REAL_SCENE ok=false failures=[\"GLB não carregou: %s\"]" % GLB_PATH)
		quit(1)
		return

	# 1) Perfil válido com ossos/clipes reais deve passar.
	var def := _build_def(true)
	var rep: Dictionary = AnimProfileValidator.validate_character(def, scene)
	if not bool(rep["ok"]):
		failures.append("Validador rejeitou perfil real válido: %s" % str(rep["errors"]))

	# 2) Osso inexistente deve ser detectado.
	var bad := _build_def(false)
	var rep_bad: Dictionary = AnimProfileValidator.validate_character(bad, scene)
	if bool(rep_bad["ok"]):
		failures.append("Validador aceitou perfil com osso inexistente.")
	elif not str(rep_bad["errors"]).contains("n_hara_inexistente"):
		failures.append("Erro do osso inexistente não foi reportado: %s" % str(rep_bad["errors"]))

	# 3) Round-trip .tres com os Resources reais.
	var tmp_path := "user://test_character_def_real.tres"
	var err_save := ResourceSaver.save(def, tmp_path)
	if err_save != OK:
		failures.append("ResourceSaver.save falhou: err=%d" % err_save)
	else:
		var reloaded := ResourceLoader.load(tmp_path) as CharacterDefinition
		if reloaded == null:
			failures.append("Recarregamento do CharacterDefinition real falhou.")
		else:
			if reloaded.skeleton_profile == null or reloaded.skeleton_profile.family_id != "tact_0137":
				failures.append("AnimSkeletonProfile não sobreviveu ao round-trip .tres.")
			if reloaded.animation_profile == null or reloaded.animation_profile.find_direct_action(AnimActions.Action.IDLE) == null:
				failures.append("AnimationProfile/clipes não sobreviveram ao round-trip .tres.")
			if reloaded.sockets.size() != 1 or reloaded.sockets[0].bone_name != "j_te_r":
				failures.append("SocketDef não sobreviveu ao round-trip .tres.")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))

	var all_ok := failures.is_empty()
	print("PHASE_B_REAL_SCENE ok=%s failures=%s" % [all_ok, str(failures)])
	quit(0 if all_ok else 1)

func _build_def(valid_bones: bool) -> CharacterDefinition:
	var def := CharacterDefinition.new()
	def.id = "blood_mummy"
	def.display_name = "Blood Mummy"
	def.model_scene_path = GLB_PATH
	def.family_id = "tact_0137"

	var skp := AnimSkeletonProfile.new()
	skp.family_id = "tact_0137"
	skp.root_bone = "cp_00_0137_01_Mummy"
	skp.hips_bone = "n_hara" if valid_bones else "n_hara_inexistente"
	skp.spine_bone = "j_sebo_a"
	skp.chest_bone = "j_sebo_b"
	skp.head_bone = "j_kao"
	skp.hand_right_bone = "j_te_r"
	skp.hand_left_bone = "j_te_l"
	skp.foot_right_bone = "j_asi_d_r"
	skp.foot_left_bone = "j_asi_d_l"
	skp.is_humanoid_compatible = true
	skp.bone_groups = {"upper_body": PackedStringArray(["j_sebo_a", "j_sebo_b", "j_kao", "j_ude_a_r", "j_ude_a_l"])}
	def.skeleton_profile = skp

	var prof := AnimationProfile.new()
	prof.family_id = "tact_0137"
	prof.actions = [
		_make_clip(AnimActions.Action.IDLE, "Armature_001|Armature|cm_00_0137_00"),
		_make_clip(AnimActions.Action.RUN, "Armature_001|Armature|cm_00_0137_10"),
		_make_clip(AnimActions.Action.THROW, "Armature_001|Armature|cm_00_0137_11"),
		_make_clip(AnimActions.Action.HIT_LIGHT, "Armature_001|Armature|cm_00_0137_12"),
		_make_clip(AnimActions.Action.KO, "Armature_001|Armature|cm_00_0137_50"),
	]
	def.animation_profile = prof

	var sock := SocketDef.new()
	sock.role = SocketDef.SocketRole.BALL_RIGHT_HAND
	sock.bone_name = "j_te_r"
	def.sockets = [sock]
	return def

func _make_clip(action_id: int, clip: String) -> ActionClipDef:
	var c := ActionClipDef.new()
	c.action = action_id
	c.clip_name = clip
	c.approved = true
	return c
