extends SceneTree

## Teste automatizado CLI da Fase B (Resources tipados, herança, fallbacks, validador e persistência .tres).
## Não depende de GLBs externos — roda em < 1s:
##   godot --headless --script res://scripts/anim_engine/tests/test_phase_b_resources.gd

func _init() -> void:
	var failures: Array[String] = []

	# 1) Catálogo de 25 ações universais
	if AnimActions.all_actions().size() != 25:
		failures.append("Esperava 25 ações universais, obtive %d" % AnimActions.all_actions().size())

	# 1b) Registro global: nomes do projeto não podem colidir com classes embutidas do motor.
	if ClassDB.class_exists("AnimSkeletonProfile"):
		failures.append("AnimSkeletonProfile colide com uma classe embutida do Godot.")
	var probe_profile := AnimSkeletonProfile.new()
	probe_profile.family_id = "probe"
	if probe_profile.family_id != "probe":
		failures.append("AnimSkeletonProfile.new() não produziu o Resource do projeto.")

	# 2) Herança de família + fallback semântico
	var parent_prof := AnimationProfile.new()
	parent_prof.family_id = "tact_0137"
	var idle_clip := ActionClipDef.new()
	idle_clip.action = AnimActions.Action.IDLE
	idle_clip.clip_name = "sample_idle"
	idle_clip.approved = true
	var run_clip := ActionClipDef.new()
	run_clip.action = AnimActions.Action.RUN
	run_clip.clip_name = "sample_run"
	run_clip.approved = true
	var throw_clip := ActionClipDef.new()
	throw_clip.action = AnimActions.Action.THROW
	throw_clip.clip_name = "sample_throw"
	throw_clip.target_mechanical_duration = 0.40
	throw_clip.approved = true
	var ev := AnimEventDef.new()
	ev.event_type = AnimEventDef.EventType.BALL_RELEASE
	ev.time = 0.5
	ev.use_normalized_time = true
	throw_clip.events = [ev]
	var hit_clip := ActionClipDef.new()
	hit_clip.action = AnimActions.Action.HIT_LIGHT
	hit_clip.clip_name = "sample_hit"
	hit_clip.approved = true
	var ko_clip := ActionClipDef.new()
	ko_clip.action = AnimActions.Action.KO
	ko_clip.clip_name = "sample_ko"
	ko_clip.approved = true
	parent_prof.actions = [idle_clip, run_clip, throw_clip, hit_clip, ko_clip]

	var child_prof := AnimationProfile.new()
	child_prof.family_id = "tact_0137_variant"
	child_prof.parent_profile = parent_prof
	var custom_idle := ActionClipDef.new()
	custom_idle.action = AnimActions.Action.IDLE
	custom_idle.clip_name = "variant_idle"
	custom_idle.approved = true
	child_prof.actions = [custom_idle]

	var res_idle := child_prof.resolve_action(AnimActions.Action.IDLE)
	if res_idle["clip_def"] == null or res_idle["clip_def"].clip_name != "variant_idle" or res_idle["is_fallback"]:
		failures.append("Override de herança falhou para IDLE.")

	var res_air := child_prof.resolve_action(AnimActions.Action.AIR_THROW)
	if res_air["clip_def"] == null or res_air["clip_def"].clip_name != "sample_throw" or not res_air["is_fallback"]:
		failures.append("Fallback AIR_THROW -> THROW herdado falhou.")

	if not is_equal_approx(throw_clip.get_effective_speed(2.0), 5.0):
		failures.append("Cálculo de target_mechanical_duration falhou (esperava 5.0x para clipe de 2.0s em 0.4s).")

	# 2b) Eventos e sockets: tempo normalizado e override de offset por ação.
	var ev_norm := AnimEventDef.new()
	ev_norm.time = 0.5
	ev_norm.use_normalized_time = true
	if not is_equal_approx(ev_norm.resolve_time_seconds(2.0), 1.0):
		failures.append("AnimEventDef.resolve_time_seconds falhou para tempo normalizado.")

	var socket_probe := SocketDef.new()
	socket_probe.local_offset = Vector3(1.0, 2.0, 3.0)
	socket_probe.per_action_offset_overrides = {"THROW": Vector3(0.1, 0.0, 0.0)}
	if not socket_probe.get_offset_for_action(AnimActions.Action.THROW).is_equal_approx(Vector3(1.1, 2.0, 3.0)):
		failures.append("SocketDef.get_offset_for_action não aplicou o override de THROW.")
	if not socket_probe.get_offset_for_action(AnimActions.Action.IDLE).is_equal_approx(Vector3(1.0, 2.0, 3.0)):
		failures.append("SocketDef.get_offset_for_action vazou override para IDLE.")

	# 3) Validador: perfil válido deve passar; perfil quebrado deve falhar
	var def := CharacterDefinition.new()
	def.id = "test_mummy"
	def.display_name = "Test Mummy"
	def.model_scene_path = "res://assets/tact_units/glb/Tact_BloodMummy.glb"
	def.family_id = "tact_0137"
	def.animation_profile = child_prof

	var rep_ok := AnimProfileValidator.validate_character(def, null)
	if not rep_ok["ok"]:
		failures.append("Validador rejeitou CharacterDefinition válido: %s" % str(rep_ok["errors"]))

	var bad_clip := ActionClipDef.new()
	bad_clip.action = AnimActions.Action.PASS
	bad_clip.clip_name = "sample_pass"
	bad_clip.slice_start = 1.5
	bad_clip.slice_end = 1.0
	child_prof.actions.append(bad_clip)
	var rep_bad := AnimProfileValidator.validate_character(def, null)
	if rep_bad["ok"]:
		failures.append("Validador não detectou slice_end <= slice_start.")

	# 4) Persistência real em .tres (save + reload)
	child_prof.actions.pop_back()
	var tmp_path := "user://test_character_def.tres"
	var err_save := ResourceSaver.save(def, tmp_path)
	if err_save != OK:
		failures.append("ResourceSaver.save falhou: err=%d" % err_save)
	else:
		var reloaded := ResourceLoader.load(tmp_path) as CharacterDefinition
		if reloaded == null or reloaded.id != "test_mummy" or reloaded.animation_profile == null:
			failures.append("Recarregamento de CharacterDefinition .tres falhou.")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))

	var all_ok := failures.is_empty()
	print("PHASE_B_TEST ok=%s failures=%s" % [all_ok, str(failures)])
	quit(0 if all_ok else 1)
