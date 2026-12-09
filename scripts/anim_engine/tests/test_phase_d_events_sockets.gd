extends SceneTree

## Teste CLI sintético da Fase D (< 1s, headless):
## Valida AnimationEventSystem (fire_once, loop repeat, cancel + fire_on_cancel),
## AnimSocketRig (BoneAttachment3D + fallback sem esqueleto + per_action_offset_overrides)
## e AnimBallSync (continuidade da bola na mão + posição exata de BALL_RELEASE).
##
## Uso:
##   godot --headless --script res://scripts/anim_engine/tests/test_phase_d_events_sockets.gd

var _fired: Array[Dictionary] = []
var _releases: Array[Dictionary] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var failures: Array[String] = []
	await process_frame

	# 1) Cena sintética com Skeleton3D (root -> hand_r) + AnimationPlayer + visual de bola
	var host := Node3D.new()
	root.add_child(host)

	var model_root := Node3D.new()
	host.add_child(model_root)

	var sk := Skeleton3D.new()
	sk.name = "TestSkeleton"
	sk.add_bone("root")
	sk.add_bone("hand_r")
	sk.set_bone_parent(1, 0)
	sk.set_bone_rest(0, Transform3D.IDENTITY)
	sk.set_bone_rest(1, Transform3D(Basis.IDENTITY, Vector3(0.5, 1.0, 0.0)))
	model_root.add_child(sk)

	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	model_root.add_child(ap)

	var lib := AnimationLibrary.new()
	lib.add_animation(&"idle", _make_hand_anim(1.0, Animation.LOOP_LINEAR, Vector3(0.5, 1.0, 0.0), Vector3(0.5, 1.0, 0.0)))
	lib.add_animation(&"run", _make_hand_anim(1.0, Animation.LOOP_LINEAR, Vector3(0.5, 1.0, 0.0), Vector3(0.5, 1.2, 0.2)))
	lib.add_animation(&"throw", _make_hand_anim(1.0, Animation.LOOP_NONE, Vector3(0.5, 1.0, -0.4), Vector3(0.5, 1.4, 0.8)))
	ap.add_animation_library(&"", lib)

	var held_ball := Node3D.new()
	held_ball.name = "HeldBallVisual"
	held_ball.top_level = true
	host.add_child(held_ball)

	# 2) CharacterDefinition com eventos e sockets
	var skp := AnimSkeletonProfile.new()
	skp.family_id = "synth_d"
	skp.root_bone = "root"
	skp.hand_right_bone = "hand_r"

	var ev_step := AnimEventDef.new()
	ev_step.event_type = AnimEventDef.EventType.FOOTSTEP
	ev_step.time = 0.5
	ev_step.use_normalized_time = true
	ev_step.fire_once_per_execution = false

	var c_idle := ActionClipDef.new()
	c_idle.action = AnimActions.Action.IDLE
	c_idle.clip_name = "idle"
	c_idle.loop_policy = ActionClipDef.LoopPolicy.FORCE_LINEAR
	c_idle.blend_in = 0.0
	c_idle.approved = true

	var c_run := ActionClipDef.new()
	c_run.action = AnimActions.Action.RUN
	c_run.clip_name = "run"
	c_run.loop_policy = ActionClipDef.LoopPolicy.FORCE_LINEAR
	c_run.blend_in = 0.0
	c_run.events = [ev_step]
	c_run.approved = true

	var ev_smear_on := AnimEventDef.new()
	ev_smear_on.event_type = AnimEventDef.EventType.SMEAR_START
	ev_smear_on.time = 0.2
	ev_smear_on.use_normalized_time = true

	var ev_release := AnimEventDef.new()
	ev_release.event_type = AnimEventDef.EventType.BALL_RELEASE
	ev_release.time = 0.5
	ev_release.use_normalized_time = true

	var ev_smear_off := AnimEventDef.new()
	ev_smear_off.event_type = AnimEventDef.EventType.SMEAR_END
	ev_smear_off.time = 0.85
	ev_smear_off.use_normalized_time = true
	ev_smear_off.fire_on_cancel = true

	var c_throw := ActionClipDef.new()
	c_throw.action = AnimActions.Action.THROW
	c_throw.clip_name = "throw"
	c_throw.target_mechanical_duration = 0.40
	c_throw.blend_in = 0.0
	c_throw.events = [ev_smear_on, ev_release, ev_smear_off]
	c_throw.approved = true

	var prof := AnimationProfile.new()
	prof.family_id = "synth_d"
	prof.default_crossfade = 0.0
	prof.actions = [c_idle, c_run, c_throw]

	var sock_hand := SocketDef.new()
	sock_hand.role = SocketDef.SocketRole.BALL_RIGHT_HAND
	sock_hand.bone_name = "hand_r"
	sock_hand.local_offset = Vector3(0.0, 0.0, 0.1)
	sock_hand.per_action_offset_overrides = {"THROW": Vector3(0.0, 0.0, 0.2)}

	var def := CharacterDefinition.new()
	def.id = "synth_d_unit"
	def.display_name = "Synth D"
	def.model_scene_path = "res://synth_d.glb"
	def.skeleton_profile = skp
	def.animation_profile = prof
	def.sockets = [sock_hand]

	# 3) Conecta Controller + EventSystem + SocketRig + BallSync
	var ctrl := CharacterAnimationController.new()
	ctrl.auto_process = false
	ctrl.enable_procedural_layer = false
	host.add_child(ctrl)
	ctrl.bind_character(def, model_root, ap, sk)

	var ev_sys := AnimationEventSystem.new()
	host.add_child(ev_sys)
	ev_sys.bind_controller(ctrl)
	ev_sys.event_triggered.connect(func(et, act, ex, tag, _ed, from_c):
		_fired.append({"type": et, "act": act, "exec": ex, "tag": tag, "cancel": from_c})
	)

	var rig := AnimSocketRig.new()
	host.add_child(rig)
	rig.bind_rig(def, model_root, sk)

	var sync := AnimBallSync.new()
	host.add_child(sync)
	sync.bind_sync(ctrl, rig, ev_sys, held_ball)
	sync.ball_release_requested.connect(func(ex, act, pos):
		_releases.append({"exec": ex, "act": act, "pos": pos})
	)
	sync.set_holding_ball(true, true)

	await process_frame

	# 4) Verifica BoneAttachment3D real + THROW com BALL_RELEASE disparando EXATAMENTE 1 vez
	if not rig.is_bone_attached(SocketDef.SocketRole.BALL_RIGHT_HAND):
		failures.append("Socket BALL_RIGHT_HAND não conectou ao osso hand_r.")

	var ex_throw := ctrl.request_action(AnimActions.Action.THROW)
	if ex_throw <= 0:
		failures.append("Falha ao iniciar THROW.")

	# Avança em pequenos passos (8 × 0.06s = 0.48s > 0.40s)
	for _i in range(8):
		ctrl.step(0.06)

	var release_count := 0
	var smear_start_count := 0
	var smear_end_count := 0
	for item in _fired:
		if int(item["exec"]) != ex_throw:
			continue
		match int(item["type"]):
			AnimEventDef.EventType.BALL_RELEASE: release_count += 1
			AnimEventDef.EventType.SMEAR_START: smear_start_count += 1
			AnimEventDef.EventType.SMEAR_END: smear_end_count += 1

	if release_count != 1 or _releases.size() != 1:
		failures.append("BALL_RELEASE deveria disparar exatamente 1 vez (fired=%d, sync=%d)." % [release_count, _releases.size()])
	if smear_start_count != 1 or smear_end_count != 1:
		failures.append("SMEAR_START/END deveriam disparar 1 vez cada (%d/%d)." % [smear_start_count, smear_end_count])

	# No meio de THROW (t=0.5), hand_r está em (0.5, 1.2, 0.2) + offset(0,0,0.1) + override(0,0,0.2) => z ~ 0.5
	if _releases.size() == 1:
		var rpos: Vector3 = _releases[0]["pos"]
		if absf(rpos.x - 0.5) > 0.08 or rpos.z < 0.30:
			failures.append("Posição de BALL_RELEASE fora do esperado (mão + override): %s" % str(rpos))

	# 5) Teste de cancelamento: cancelar THROW em t=0.10s (antes de BALL_RELEASE em 0.20s)
	#    -> BALL_RELEASE NÃO deve disparar, mas SMEAR_END (fire_on_cancel=true) DEVE disparar com cancel=true.
	var ex_cancel := ctrl.request_action(AnimActions.Action.THROW)
	ctrl.step(0.10) # passa por SMEAR_START (0.08s), não chega em BALL_RELEASE (0.20s)
	ctrl.cancel_action("hit_interrupt")

	var cancel_rel := 0
	var cancel_smear_end := 0
	for item in _fired:
		if int(item["exec"]) != ex_cancel:
			continue
		if int(item["type"]) == AnimEventDef.EventType.BALL_RELEASE:
			cancel_rel += 1
		if int(item["type"]) == AnimEventDef.EventType.SMEAR_END and bool(item["cancel"]):
			cancel_smear_end += 1
	if cancel_rel != 0:
		failures.append("BALL_RELEASE disparou mesmo após cancelamento antes do instante.")
	if cancel_smear_end != 1:
		failures.append("SMEAR_END com fire_on_cancel=true não disparou no cancelamento.")

	# 6) Teste de evento repetível em loop (FOOTSTEP com fire_once_per_execution=false)
	ctrl.update_locomotion(Vector3(6.4, 0.0, 0.0), true, false, false, 0.0)
	for _j in range(12):
		ctrl.step(0.20) # 2.4s -> >= 2 ciclos de 1.0s
	var footsteps := 0
	for item in _fired:
		if int(item["type"]) == AnimEventDef.EventType.FOOTSTEP:
			footsteps += 1
	if footsteps < 2:
		failures.append("FOOTSTEP repetível em loop disparou apenas %d vez(es) em 2.4s." % footsteps)

	# 7) Fallback sem esqueleto (blockout)
	var block_root := Node3D.new()
	host.add_child(block_root)
	var rig_fb := AnimSocketRig.new()
	host.add_child(rig_fb)
	rig_fb.bind_rig(def, block_root, null)
	if rig_fb.is_bone_attached(SocketDef.SocketRole.BALL_RIGHT_HAND):
		failures.append("Fallback sem esqueleto não deveria reportar is_bone_attached=true.")
	var fb_pos := rig_fb.get_socket_global_position(SocketDef.SocketRole.BALL_RIGHT_HAND)
	if not fb_pos.is_equal_approx(Vector3(0.74, 1.15, 0.10)):
		failures.append("Fallback sem esqueleto retornou posição inesperada: %s" % str(fb_pos))

	host.queue_free()
	var all_ok := failures.is_empty()
	print("PHASE_D_TEST ok=%s fired=%d releases=%d footsteps=%d failures=%s" % [
		all_ok, _fired.size(), _releases.size(), footsteps, str(failures)
	])
	quit(0 if all_ok else 1)


func _make_hand_anim(length: float, loop_mode: int, p0: Vector3, p1: Vector3) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = loop_mode
	var t := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(t, NodePath("TestSkeleton:hand_r"))
	a.position_track_insert_key(t, 0.0, p0)
	a.position_track_insert_key(t, length, p1)
	return a
