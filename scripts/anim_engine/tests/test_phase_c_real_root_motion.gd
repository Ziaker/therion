extends SceneTree

## Teste CLI da Fase C com ROOT MOTION REAL (Dancing Devil, A_M125_Run_F = 6,0 m em 1,0417 s).
##   godot --headless --path <projeto> --script res://scripts/anim_engine/tests/test_phase_c_real_root_motion.gd
##
## Valida no esqueleto real:
## - IGNORE_HORIZONTAL compensa a pelve no nó visual (corpo não desliza);
## - ALLOW_HORIZONTAL expõe o delta para a física consumir;
## - o crossfade de entrada não contamina o delta (supressão de 0,1 s).

const GLB_PATH := "res://assets/dqxi_units/Dancing Devil/DQXI_DancingDevil.glb"
const RUN_CLIP := "SK_M125_E001_ao|SK_M125_E001_ao|A_M125_Run_F"

var _c_run: ActionClipDef = null

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var failures: Array[String] = []

	var scene := load(GLB_PATH) as PackedScene
	if scene == null:
		print("PHASE_C_ROOT_MOTION ok=false failures=[\"GLB não carregou\"]")
		quit(1)
		return

	var host := Node3D.new()
	get_root().add_child(host)
	var model := scene.instantiate() as Node3D
	host.add_child(model)

	var def := _build_def()
	var ctrl := CharacterAnimationController.new()
	ctrl.auto_process = false
	ctrl.enable_procedural_layer = false
	host.add_child(ctrl)
	if not ctrl.bind_character(def, model):
		failures.append("bind_character falhou em DQXI_DancingDevil.glb.")
	if ctrl.root_motion_handler.get_body_bone_index() < 0:
		failures.append("Não resolveu a pelve (n_hara) no Dancing Devil.")
	elif ctrl.skeleton.get_bone_name(ctrl.root_motion_handler.get_body_bone_index()) != "n_hara":
		failures.append("Pelve resolvida incorretamente: %s" % ctrl.skeleton.get_bone_name(ctrl.root_motion_handler.get_body_bone_index()))

	# 1) IGNORE_HORIZONTAL: comp compensa o avanço do corpo no espaço do modelo.
	# O Dancing Devil corre no eixo +Z do modelo (~4,6 m em 0,5 s com a escala 1,686 do GLB).
	if ctrl.request_action(AnimActions.Action.RUN) <= 0:
		failures.append("request_action(RUN) falhou no Dancing Devil.")
	ctrl.step(0.5)
	var comp := ctrl.root_motion_handler.get_last_compensation()
	var comp_h := Vector2(comp.x, comp.z).length()
	if comp_h < 4.0:
		failures.append("IGNORE_HORIZONTAL: deslocamento horizontal compensado=%.3f (esperado >4.0)" % comp_h)
	if comp.z < 3.5 or absf(comp.x) > 0.5:
		failures.append("IGNORE_HORIZONTAL: comp fora do eixo de corrida (+Z): %s" % str(comp))
	if ctrl.consume_root_motion_delta().length() > 0.001:
		failures.append("IGNORE_HORIZONTAL não deveria acumular delta.")
	var model_pos := Vector2(model.position.x, model.position.z)
	if model_pos.length() < 4.0 or model_pos.dot(Vector2(0.0, -1.0)) < 3.5:
		failures.append("model_root.position não compensou no sentido oposto: %s" % str(model.position))

	# 2) ALLOW_HORIZONTAL: reinicia o clipe e expõe o delta medido após o crossfade (0,1 s).
	_c_run.root_motion_policy = ActionClipDef.RootMotionPolicy.ALLOW_HORIZONTAL
	if ctrl.request_action(AnimActions.Action.RUN) <= 0:
		failures.append("Reinício de RUN com ALLOW_HORIZONTAL falhou.")
	ctrl.step(0.5)
	var delta := ctrl.consume_root_motion_delta()
	var delta_h := Vector2(delta.x, delta.z).length()
	if delta_h < 3.0 or delta.z < 2.5 or absf(delta.x) > 0.5:
		failures.append("ALLOW_HORIZONTAL: delta fora do esperado (+Z, >3.0): %s" % str(delta))

	ctrl.reset_controller()
	host.free()

	var all_ok := failures.is_empty()
	print("PHASE_C_ROOT_MOTION ok=%s comp_xz=%.3f ingest_xz=%.3f failures=%s" % [all_ok, comp_h, delta_h, str(failures)])
	quit(0 if all_ok else 1)


func _build_def() -> CharacterDefinition:
	var def := CharacterDefinition.new()
	def.id = "dancing_devil"
	def.display_name = "Dancing Devil"
	def.model_scene_path = GLB_PATH
	def.family_id = "dqxi_m125"

	var skp := AnimSkeletonProfile.new()
	skp.family_id = "dqxi_m125"
	skp.root_bone = "Root"
	skp.hips_bone = "n_hara"
	skp.head_bone = "j_kao"
	skp.hand_right_bone = "j_te_r"
	skp.hand_left_bone = "j_te_l"
	def.skeleton_profile = skp

	var prof := AnimationProfile.new()
	prof.family_id = "dqxi_m125"
	_c_run = _make_clip(AnimActions.Action.RUN, RUN_CLIP)
	_c_run.loop_policy = ActionClipDef.LoopPolicy.FORCE_LINEAR
	_c_run.root_motion_policy = ActionClipDef.RootMotionPolicy.IGNORE_HORIZONTAL
	prof.actions = [
		_make_clip(AnimActions.Action.IDLE, "SK_M125_E001_ao|SK_M125_E001_ao|A_M125_Idle0"),
		_c_run,
		_make_clip(AnimActions.Action.THROW, "SK_M125_E001_ao|SK_M125_E001_ao|A_M125_Atk1"),
		_make_clip(AnimActions.Action.HIT_LIGHT, "SK_M125_E001_ao|SK_M125_E001_ao|A_M125_Dmag_S_F"),
		_make_clip(AnimActions.Action.KO, "SK_M125_E001_ao|SK_M125_E001_ao|A_M125_Dead"),
	]
	def.animation_profile = prof
	return def


func _make_clip(action_id: int, clip: String) -> ActionClipDef:
	var c := ActionClipDef.new()
	c.action = action_id
	c.clip_name = clip
	c.approved = true
	return c
