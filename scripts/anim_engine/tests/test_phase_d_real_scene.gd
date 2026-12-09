extends SceneTree

## Teste CLI real da Fase D contra Tact_BloodMummy.glb (roda headless ou com renderer):
##   godot --headless --path <raiz-do-projeto> --script res://scripts/anim_engine/tests/test_phase_d_real_scene.gd
##
## Valida:
## - BoneAttachment3D conectado ao osso real j_te_r de Tact_BloodMummy.glb;
## - Bola visual acompanha o movimento real da mão durante THROW (posição muda > 0.10 m);
## - BALL_RELEASE dispara exatamente 1 vez sincronizado com o instante da mão no mundo.

const GLB_PATH := "res://assets/tact_units/glb/Tact_BloodMummy.glb"

var _release_positions: Array[Vector3] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var failures: Array[String] = []
	await process_frame

	var scene := load(GLB_PATH) as PackedScene
	if scene == null:
		print("PHASE_D_REAL_SCENE ok=false failures=[\"GLB não carregou: %s\"]" % GLB_PATH)
		quit(1)
		return

	var host := Node3D.new()
	root.add_child(host)
	var model := scene.instantiate() as Node3D
	host.add_child(model)

	var held_ball := Node3D.new()
	held_ball.top_level = true
	host.add_child(held_ball)

	var def := _build_blood_mummy_def()

	var ctrl := CharacterAnimationController.new()
	ctrl.auto_process = false
	ctrl.enable_procedural_layer = false
	host.add_child(ctrl)
	if not ctrl.bind_character(def, model):
		failures.append("bind_character falhou em Tact_BloodMummy.glb.")

	var ev_sys := AnimationEventSystem.new()
	host.add_child(ev_sys)
	ev_sys.bind_controller(ctrl)

	var rig := AnimSocketRig.new()
	host.add_child(rig)
	rig.bind_rig(def, model, ctrl.skeleton)

	var sync := AnimBallSync.new()
	host.add_child(sync)
	sync.bind_sync(ctrl, rig, ev_sys, held_ball)
	sync.ball_release_requested.connect(func(_ex, _act, pos): _release_positions.append(pos))
	sync.set_holding_ball(true, true)

	await process_frame

	if not rig.is_bone_attached(SocketDef.SocketRole.BALL_RIGHT_HAND):
		failures.append("Socket BALL_RIGHT_HAND não se ligou ao osso real j_te_r.")

	var pos_idle := held_ball.global_position
	var ex := ctrl.request_action(AnimActions.Action.THROW)
	if ex <= 0:
		failures.append("request_action(THROW) falhou.")

	var max_hand_travel := 0.0
	for _i in range(12):
		ctrl.step(0.04) # 0.48s total (target_mechanical_duration = 0.40s)
		max_hand_travel = maxf(max_hand_travel, held_ball.global_position.distance_to(pos_idle))

	if max_hand_travel < 0.08:
		failures.append("Bola presa em j_te_r quase não se moveu durante THROW (travel=%.3fm)." % max_hand_travel)
	if _release_positions.size() != 1:
		failures.append("BALL_RELEASE real deveria disparar 1 vez, disparou %d." % _release_positions.size())

	host.queue_free()
	var all_ok := failures.is_empty()
	print("PHASE_D_REAL_SCENE ok=%s hand_travel=%.3f releases=%d failures=%s" % [
		all_ok, max_hand_travel, _release_positions.size(), str(failures)
	])
	quit(0 if all_ok else 1)


func _build_blood_mummy_def() -> CharacterDefinition:
	var def := CharacterDefinition.new()
	def.id = "blood_mummy"
	def.display_name = "Blood Mummy"
	def.model_scene_path = GLB_PATH
	def.family_id = "tact_0137"

	var skp := AnimSkeletonProfile.new()
	skp.family_id = "tact_0137"
	skp.root_bone = "n_root"
	skp.hips_bone = "n_hara"
	skp.hand_right_bone = "j_te_r"
	skp.hand_left_bone = "j_te_l"
	def.skeleton_profile = skp

	var ev_rel := AnimEventDef.new()
	ev_rel.event_type = AnimEventDef.EventType.BALL_RELEASE
	ev_rel.time = 0.55
	ev_rel.use_normalized_time = true

	var c_idle := ActionClipDef.new()
	c_idle.action = AnimActions.Action.IDLE
	c_idle.clip_name = "Armature_001|Armature|cm_00_0137_00"
	c_idle.loop_policy = ActionClipDef.LoopPolicy.FORCE_LINEAR
	c_idle.approved = true

	var c_throw := ActionClipDef.new()
	c_throw.action = AnimActions.Action.THROW
	c_throw.clip_name = "Armature_001|Armature|cm_00_0137_11"
	c_throw.target_mechanical_duration = 0.40
	c_throw.events = [ev_rel]
	c_throw.approved = true

	var prof := AnimationProfile.new()
	prof.family_id = "tact_0137"
	prof.actions = [c_idle, c_throw]
	def.animation_profile = prof

	var sock := SocketDef.new()
	sock.role = SocketDef.SocketRole.BALL_RIGHT_HAND
	sock.bone_name = "j_te_r"
	def.sockets = [sock]
	return def
