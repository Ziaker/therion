extends SceneTree

## Cobertura adicional da Fase D (headless, sintético):
## - BALL_ATTACH com tag de socket (mão esquerda)
## - BALL_RELEASE usando o socket ativo
## - CATCH_CONTACT / PARRY_CONTACT / VOLLEY_CONTACT roteados para os sockets específicos
## - troca de socket (direita <-> esquerda) refletida no visual da bola
## - disparo único por execução
##
## Uso:
##   godot --headless --path <projeto> --script res://scripts/anim_engine/tests/test_phase_d_coverage.gd

var _attaches: Array[Dictionary] = []
var _releases: Array[Dictionary] = []
var _contacts: Array[Dictionary] = []
var _events: Array[Dictionary] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var failures: Array[String] = []
	await process_frame

	# 1) Esqueleto sintético: root -> hand_r / hand_l / chest
	var host := Node3D.new()
	root.add_child(host)
	var model := Node3D.new()
	host.add_child(model)
	var sk := Skeleton3D.new()
	sk.name = "TestSkeleton"
	sk.add_bone("root")
	sk.add_bone("hand_r")
	sk.add_bone("hand_l")
	sk.add_bone("chest")
	sk.set_bone_parent(1, 0)
	sk.set_bone_parent(2, 0)
	sk.set_bone_parent(3, 0)
	sk.set_bone_rest(0, Transform3D.IDENTITY)
	sk.set_bone_rest(1, Transform3D(Basis.IDENTITY, Vector3(0.5, 1.0, 0.0)))
	sk.set_bone_rest(2, Transform3D(Basis.IDENTITY, Vector3(-0.5, 1.0, 0.0)))
	sk.set_bone_rest(3, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, 0.0)))
	sk.reset_bone_poses()
	model.add_child(sk)

	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	model.add_child(ap)
	var lib := AnimationLibrary.new()
	lib.add_animation(&"idle", _empty_anim(0.5))
	lib.add_animation(&"throw", _move_anim(1.0, "hand_l", Vector3(-0.5, 1.0, 0.0), Vector3(-0.9, 1.3, 0.5)))
	lib.add_animation(&"catch", _move_anim(1.0, "chest", Vector3(0.0, 1.2, 0.0), Vector3(0.0, 1.3, 0.4)))
	lib.add_animation(&"parry", _move_anim(1.0, "hand_r", Vector3(0.5, 1.0, 0.0), Vector3(0.7, 1.4, 0.5)))
	lib.add_animation(&"volley", _move_anim(1.0, "hand_r", Vector3(0.5, 1.0, 0.0), Vector3(0.8, 1.1, 0.7)))
	ap.add_animation_library(&"", lib)

	var held_ball := Node3D.new()
	held_ball.name = "HeldBallVisual"
	held_ball.top_level = true
	host.add_child(held_ball)

	# 2) Personagem com 5 sockets distintos
	var skp := AnimSkeletonProfile.new()
	skp.family_id = "synth_cov"
	skp.root_bone = "root"
	skp.hand_right_bone = "hand_r"
	skp.hand_left_bone = "hand_l"
	skp.chest_bone = "chest"

	var prof := AnimationProfile.new()
	prof.family_id = "synth_cov"
	prof.default_crossfade = 0.0

	var ev_none: Array[AnimEventDef] = []
	var c_idle := _clip(AnimActions.Action.IDLE, "idle", 0.0, ev_none)
	c_idle.loop_policy = ActionClipDef.LoopPolicy.FORCE_LINEAR

	var ev_attach := _event(AnimEventDef.EventType.BALL_ATTACH, 0.1, "BALL_LEFT_HAND")
	var ev_release := _event(AnimEventDef.EventType.BALL_RELEASE, 0.8, "")
	var ev_throw: Array[AnimEventDef] = [ev_attach, ev_release]
	var ev_catch: Array[AnimEventDef] = [_event(AnimEventDef.EventType.CATCH_CONTACT, 0.4, "CATCH_POINT")]
	var ev_parry: Array[AnimEventDef] = [_event(AnimEventDef.EventType.PARRY_CONTACT, 0.4, "PARRY_CONTACT")]
	var ev_volley: Array[AnimEventDef] = [_event(AnimEventDef.EventType.VOLLEY_CONTACT, 0.4, "VOLLEY_CONTACT")]

	var c_throw := _clip(AnimActions.Action.THROW, "throw", 0.4, ev_throw)
	var c_catch := _clip(AnimActions.Action.CATCH, "catch", 0.4, ev_catch)
	var c_parry := _clip(AnimActions.Action.PARRY, "parry", 0.4, ev_parry)
	var c_volley := _clip(AnimActions.Action.VOLLEY, "volley", 0.4, ev_volley)
	var actions: Array[ActionClipDef] = [c_idle, c_throw, c_catch, c_parry, c_volley]
	prof.actions = actions

	var sock_r := _socket(SocketDef.SocketRole.BALL_RIGHT_HAND, "hand_r", Vector3(0.0, 0.0, 0.1))
	var sock_l := _socket(SocketDef.SocketRole.BALL_LEFT_HAND, "hand_l", Vector3(0.0, 0.0, 0.1))
	var sock_catch := _socket(SocketDef.SocketRole.CATCH_POINT, "chest", Vector3(0.0, 0.2, 0.0))
	var sock_parry := _socket(SocketDef.SocketRole.PARRY_CONTACT, "hand_r", Vector3(0.0, 0.2, 0.0))
	var sock_volley := _socket(SocketDef.SocketRole.VOLLEY_CONTACT, "hand_r", Vector3(0.0, 0.3, 0.0))
	var sockets: Array[SocketDef] = [sock_r, sock_l, sock_catch, sock_parry, sock_volley]

	var def := CharacterDefinition.new()
	def.id = "synth_cov"
	def.display_name = "Synth Coverage"
	def.model_scene_path = "res://synth_cov.glb"
	def.skeleton_profile = skp
	def.animation_profile = prof
	def.sockets = sockets

	# 3) Controller + EventSystem + SocketRig + BallSync
	var ctrl := CharacterAnimationController.new()
	ctrl.auto_process = false
	ctrl.enable_procedural_layer = false
	host.add_child(ctrl)
	if not ctrl.bind_character(def, model, ap, sk):
		failures.append("bind_character falhou.")

	var ev_sys := AnimationEventSystem.new()
	host.add_child(ev_sys)
	ev_sys.bind_controller(ctrl)
	ev_sys.event_triggered.connect(func(et, act, ex, tag, _ed, from_c):
		_events.append({"type": et, "act": act, "exec": ex, "tag": tag, "cancel": from_c})
	)

	var rig := AnimSocketRig.new()
	host.add_child(rig)
	rig.bind_rig(def, model, sk)

	var sync := AnimBallSync.new()
	host.add_child(sync)
	sync.bind_sync(ctrl, rig, ev_sys, held_ball)

	sync.ball_attach_requested.connect(func(ex, role, pos):
		var anchor := rig.get_anchor(role)
		_attaches.append({"exec": ex, "role": role, "pos": pos, "anchor": anchor.global_position if anchor else Vector3.ZERO})
	)
	sync.ball_release_requested.connect(func(ex, act, pos):
		var role := sync.get_active_socket()
		var anchor := rig.get_anchor(role)
		_releases.append({"exec": ex, "act": act, "pos": pos, "role": role, "anchor": anchor.global_position if anchor else Vector3.ZERO})
	)
	sync.contact_event_triggered.connect(func(type, ex, pos, tag):
		var role := sync.get_active_socket()
		var anchor := rig.get_anchor(role)
		_contacts.append({"type": type, "exec": ex, "tag": tag, "pos": pos, "role": role, "anchor": anchor.global_position if anchor else Vector3.ZERO})
	)

	sync.set_holding_ball(true, true)
	await process_frame

	# 4) THROW: BALL_ATTACH (tag mão esquerda) + BALL_RELEASE (socket ativo)
	var ex_throw := ctrl.request_action(AnimActions.Action.THROW)
	if ex_throw <= 0:
		failures.append("request_action(THROW) falhou.")
	for _i in range(12):
		ctrl.step(0.05)

	var attachs_throw: Array[Dictionary] = []
	for a in _attaches:
		if int(a["exec"]) == ex_throw:
			attachs_throw.append(a)
	if attachs_throw.size() != 1:
		failures.append("BALL_ATTACH deveria disparar 1 vez (disparou %d)." % attachs_throw.size())
	else:
		if int(attachs_throw[0]["role"]) != int(SocketDef.SocketRole.BALL_LEFT_HAND):
			failures.append("BALL_ATTACH não trocou para BALL_LEFT_HAND (role=%d)." % int(attachs_throw[0]["role"]))
		if Vector3(attachs_throw[0]["pos"]).distance_to(Vector3(attachs_throw[0]["anchor"])) > 0.02:
			failures.append("BALL_ATTACH não usou a posição do socket esquerdo.")

	var releases_throw: Array[Dictionary] = []
	for r in _releases:
		if int(r["exec"]) == ex_throw:
			releases_throw.append(r)
	if releases_throw.size() != 1:
		failures.append("BALL_RELEASE deveria disparar 1 vez (disparou %d)." % releases_throw.size())
	else:
		if int(releases_throw[0]["role"]) != int(SocketDef.SocketRole.BALL_LEFT_HAND):
			failures.append("BALL_RELEASE não usou o socket esquerdo ativo.")
		if Vector3(releases_throw[0]["pos"]).distance_to(Vector3(releases_throw[0]["anchor"])) > 0.02:
			failures.append("BALL_RELEASE não usou a posição do socket ativo.")

	if sync.get_active_socket() != int(SocketDef.SocketRole.BALL_RIGHT_HAND):
		failures.append("Após THROW/IDLE o socket ativo deveria voltar para BALL_RIGHT_HAND.")

	# 5) Contatos: CATCH / PARRY / VOLLEY -> sockets específicos
	_check_contact(failures, ctrl, sync, AnimActions.Action.CATCH, AnimEventDef.EventType.CATCH_CONTACT, SocketDef.SocketRole.CATCH_POINT)
	_check_contact(failures, ctrl, sync, AnimActions.Action.PARRY, AnimEventDef.EventType.PARRY_CONTACT, SocketDef.SocketRole.PARRY_CONTACT)
	_check_contact(failures, ctrl, sync, AnimActions.Action.VOLLEY, AnimEventDef.EventType.VOLLEY_CONTACT, SocketDef.SocketRole.VOLLEY_CONTACT)

	if _contacts.size() >= 3:
		var p0: Vector3 = _contacts[0]["pos"]
		var p1: Vector3 = _contacts[1]["pos"]
		var p2: Vector3 = _contacts[2]["pos"]
		if p0.distance_to(p1) < 0.05 or p1.distance_to(p2) < 0.05:
			failures.append("Posições de CATCH/PARRY/VOLLEY não são distintas: %s / %s / %s" % [str(p0), str(p1), str(p2)])

	# 6) Troca de socket refletida no visual da bola
	ctrl.step(0.2) # garante IDLE
	if sync.get_active_socket() != int(SocketDef.SocketRole.BALL_RIGHT_HAND):
		failures.append("IDLE não restaurou o socket padrão (direita).")
	var pos_right := held_ball.global_position
	sync.set_active_socket(int(SocketDef.SocketRole.BALL_LEFT_HAND), true)
	ctrl.step(0.05)
	var pos_left := held_ball.global_position
	if pos_left.distance_to(rig.get_socket_global_position(SocketDef.SocketRole.BALL_LEFT_HAND)) > 0.02:
		failures.append("Bola não acompanhou o socket esquerdo após a troca.")
	if pos_left.distance_to(pos_right) < 0.05:
		failures.append("Bola não se moveu ao trocar de socket (direita -> esquerda).")
	sync.set_active_socket(int(SocketDef.SocketRole.BALL_RIGHT_HAND), true)
	ctrl.step(0.05)
	if held_ball.global_position.distance_to(rig.get_socket_global_position(SocketDef.SocketRole.BALL_RIGHT_HAND)) > 0.02:
		failures.append("Bola não voltou ao socket direito.")

	# 7) Cada evento de contato deve ter disparado 1 vez por execução
	for item in _contacts:
		var count := 0
		for other in _contacts:
			if int(other["exec"]) == int(item["exec"]) and int(other["type"]) == int(item["type"]):
				count += 1
		if count != 1:
			failures.append("Evento de contato tipo %d disparou %d vez(es) na execução %d." % [int(item["type"]), count, int(item["exec"])])

	host.queue_free()
	var all_ok := failures.is_empty()
	print("PHASE_D_COVERAGE ok=%s attaches=%d releases=%d contacts=%d events=%d failures=%s" % [
		all_ok, _attaches.size(), _releases.size(), _contacts.size(), _events.size(), str(failures)
	])
	quit(0 if all_ok else 1)


func _check_contact(
	failures: Array[String],
	ctrl: CharacterAnimationController,
	sync: AnimBallSync,
	action_id: int,
	event_type: int,
	expected_role: SocketDef.SocketRole
) -> void:
	var before := _contacts.size()
	var ex := ctrl.request_action(action_id)
	if ex <= 0:
		failures.append("request_action(%s) falhou." % AnimActions.action_name(action_id))
		return
	for _i in range(12):
		ctrl.step(0.05)

	if _contacts.size() != before + 1:
		failures.append("%s deveria disparar 1 contato (disparou %d)." % [AnimActions.action_name(action_id), _contacts.size() - before])
		return
	var item: Dictionary = _contacts[_contacts.size() - 1]
	if int(item["type"]) != event_type:
		failures.append("%s disparou tipo %d (esperado %d)." % [AnimActions.action_name(action_id), int(item["type"]), event_type])
	if int(item["role"]) != int(expected_role):
		failures.append("%s usou socket role=%d (esperado %d)." % [AnimActions.action_name(action_id), int(item["role"]), int(expected_role)])
	if Vector3(item["pos"]).distance_to(Vector3(item["anchor"])) > 0.02:
		failures.append("%s não usou a posição do socket esperado." % AnimActions.action_name(action_id))


func _empty_anim(length: float) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR
	return a


func _move_anim(length: float, bone: String, p0: Vector3, p1: Vector3) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_NONE
	var t := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(t, NodePath("TestSkeleton:%s" % bone))
	a.position_track_insert_key(t, 0.0, p0)
	a.position_track_insert_key(t, length, p1)
	return a


func _clip(action_id: int, clip: String, duration: float, events: Array[AnimEventDef]) -> ActionClipDef:
	var c := ActionClipDef.new()
	c.action = action_id
	c.clip_name = clip
	c.target_mechanical_duration = duration
	c.blend_in = 0.0
	c.approved = true
	c.events = events
	return c


func _event(type: int, normalized_time: float, tag: String) -> AnimEventDef:
	var e := AnimEventDef.new()
	e.event_type = type
	e.time = normalized_time
	e.use_normalized_time = true
	e.tag = tag
	return e


func _socket(role: SocketDef.SocketRole, bone: String, offset: Vector3) -> SocketDef:
	var s := SocketDef.new()
	s.role = role
	s.bone_name = bone
	s.local_offset = offset
	return s
