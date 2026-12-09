extends SceneTree

## Teste CLI da Fase C contra GLB real (Tact_BloodMummy.glb):
##   godot --headless --path <raiz-do-projeto> --script res://scripts/anim_engine/tests/test_phase_c_real_scene.gd

const GLB_PATH := "res://assets/tact_units/glb/Tact_BloodMummy.glb"

func _init() -> void:
	# Adia para o primeiro frame: o SceneTree só então está "inside tree",
	# condição para SkinReference válido (bake de pose) e transforms globais.
	_run.call_deferred()


func _run() -> void:
	var failures: Array[String] = []
	var scene := load(GLB_PATH) as PackedScene
	if scene == null:
		print("PHASE_C_REAL_SCENE ok=false failures=[\"GLB não carregou: %s\"]" % GLB_PATH)
		quit(1)
		return

	var host := Node3D.new()
	get_root().add_child(host)
	var model := scene.instantiate() as Node3D
	host.add_child(model)

	var def := _build_blood_mummy_def()
	var ctrl := CharacterAnimationController.new()
	ctrl.auto_process = false
	host.add_child(ctrl)

	if not ctrl.bind_character(def, model):
		failures.append("bind_character falhou em Tact_BloodMummy.glb.")
	if ctrl.skeleton == null or ctrl.anim_player == null:
		failures.append("Não detectou Skeleton3D/AnimationPlayer reais.")
	if ctrl.root_motion_handler.get_body_bone_index() < 0:
		failures.append("Não resolveu body_bone_index (n_hara).")
	elif ctrl.skeleton.get_bone_name(ctrl.root_motion_handler.get_body_bone_index()) != "n_hara":
		failures.append("body_bone_index não aponta para n_hara: %s" % ctrl.skeleton.get_bone_name(ctrl.root_motion_handler.get_body_bone_index()))

	# Locomoção -> RUN (loop forçado) -> THROW (target 0.35s) -> retorno -> KO -> reset
	ctrl.update_locomotion(Vector3(6.4, 0.0, 0.0), true, false, false, 0.0)
	ctrl.step(0.15)
	if ctrl.get_current_action() != AnimActions.Action.RUN:
		failures.append("Não entrou em RUN no modelo real.")

	# Loop real: 2,0s > duração do clipe (1,54s); deve continuar em RUN e tocando.
	ctrl.step(2.0)
	if ctrl.get_current_action() != AnimActions.Action.RUN:
		failures.append("RUN real saiu da locomoção após passar do fim do clipe.")
	if ctrl.anim_player == null or not ctrl.anim_player.is_playing():
		failures.append("RUN real parou de tocar após o fim do clipe (loop ausente).")

	var ex := ctrl.request_action(AnimActions.Action.THROW)
	if ex <= 0:
		failures.append("Falha ao disparar THROW real.")
	ctrl.step(0.18)
	if not ctrl.is_action_locked():
		failures.append("THROW real soltou trava antes de 0.35s.")
	ctrl.step(0.25)
	if ctrl.is_action_locked():
		failures.append("THROW real não retornou à locomoção após 0.35s.")

	# Pose snapshot para integração com SmearFX
	var snaps := ctrl.capture_pose_snapshots()
	if snaps.is_empty():
		failures.append("capture_pose_snapshots() retornou vazio em Tact_BloodMummy.glb.")

	ctrl.request_action(AnimActions.Action.KO)
	ctrl.step(0.1)
	ctrl.reset_controller()
	if ctrl.is_ko_locked() or ctrl.get_current_action() != AnimActions.Action.IDLE:
		failures.append("reset_controller() falhou no modelo real.")

	host.free()
	var all_ok := failures.is_empty()
	print("PHASE_C_REAL_SCENE ok=%s meshes=%d failures=%s" % [all_ok, snaps.size(), str(failures)])
	quit(0 if all_ok else 1)


func _build_blood_mummy_def() -> CharacterDefinition:
	var def := CharacterDefinition.new()
	def.id = "blood_mummy"
	def.display_name = "Blood Mummy"
	def.model_scene_path = GLB_PATH
	def.family_id = "tact_0137"

	var skp := AnimSkeletonProfile.new()
	skp.family_id = "tact_0137"
	skp.root_bone = "cp_00_0137_01_Mummy"
	skp.hips_bone = "n_hara"
	skp.hand_right_bone = "j_te_r"
	def.skeleton_profile = skp

	var prof := AnimationProfile.new()
	prof.family_id = "tact_0137"
	var c_idle := _make_clip(AnimActions.Action.IDLE, "Armature_001|Armature|cm_00_0137_00")
	c_idle.loop_policy = ActionClipDef.LoopPolicy.FORCE_LINEAR
	var c_run := _make_clip(AnimActions.Action.RUN, "Armature_001|Armature|cm_00_0137_10")
	c_run.loop_policy = ActionClipDef.LoopPolicy.FORCE_LINEAR
	var c_throw := _make_clip(AnimActions.Action.THROW, "Armature_001|Armature|cm_00_0137_11")
	c_throw.target_mechanical_duration = 0.35
	prof.actions = [
		c_idle,
		c_run,
		c_throw,
		_make_clip(AnimActions.Action.HIT_LIGHT, "Armature_001|Armature|cm_00_0137_12"),
		_make_clip(AnimActions.Action.KO, "Armature_001|Armature|cm_00_0137_50"),
	]
	def.animation_profile = prof
	return def


func _make_clip(action_id: int, clip: String) -> ActionClipDef:
	var c := ActionClipDef.new()
	c.action = action_id
	c.clip_name = clip
	c.approved = true
	return c
