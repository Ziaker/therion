extends SceneTree
## Valida o Hit FX 3D extrusado (sem sprite/billboard) e a integracao no combate:
## HIT gera o volume; CATCH, PARRY e BLOCK nao geram.
## godot --headless --path game --script res://tests/hit_fx/run_hit_fx_tests.gd

const FX_SCENE: PackedScene = preload("res://vfx/hit_fx/hit_burst.tscn")

var _checks := 0
var _failures: Array[String] = []
var game: Node = null


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, name: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(name)
		printerr("HIT_FX_FAIL ", name)


func _run() -> void:
	await _test_scene_and_timeline()
	await _test_combat_integration()
	_finish()


# ---------------------------------------------------------------------------
# Cena 3D: mesh extrusado, 16 slots, sem Sprite3D/billboard, auto-free.
# ---------------------------------------------------------------------------
func _test_scene_and_timeline() -> void:
	var fx: Node3D = FX_SCENE.instantiate()
	root.add_child(fx)
	# Regressao v2/v3: visivel imediatamente no frame 0 (sem atraso call_deferred)
	var mi_f0: MeshInstance3D = fx.get_mesh_instance()
	_check(mi_f0 != null and mi_f0.visible, "visible immediately on impact frame 0")
	await process_frame
	_check(fx.has_method("get_mesh_instance"), "fx is the 3D volume script")
	var mesh_inst: MeshInstance3D = fx.get_mesh_instance()
	_check(mesh_inst != null, "has MeshInstance3D")
	_check(fx.find_children("*", "Sprite3D", true, false).is_empty(), "no Sprite3D")
	_check(fx.find_children("*", "AnimatedSprite3D", true, false).is_empty(), "no AnimatedSprite3D/billboard")
	_check(mesh_inst.mesh != null, "mesh loaded")
	if mesh_inst.mesh != null:
		_check(mesh_inst.mesh.get_surface_count() == 1, "single 3D surface")
		_check(mesh_inst.mesh.surface_get_array_len(0) > 1000, "mesh has real geometry")
		var box := mesh_inst.mesh.get_aabb()
		var big_mesh: Mesh = load("res://vfx/hit_fx/meshes/hit_07.res")
		var big_box := big_mesh.get_aabb() if big_mesh != null else box
		_check(big_box.size.x > 1.8 and big_box.size.y > 1.8, "largest frame footprint")
		_check(box.size.z > 0.20 and box.size.z < 0.50, "3D relief depth without slab")
	_check(mesh_inst.material_override is ShaderMaterial, "3D shader material")
	if mesh_inst.material_override is ShaderMaterial:
		var sm := mesh_inst.material_override as ShaderMaterial
		_check(sm.shader != null, "relief shader assigned")
		var uniform_names: Array[String] = []
		if sm.shader != null:
			for u in sm.shader.get_shader_uniform_list():
				uniform_names.append(String(u.name))
		_check(uniform_names.has("chroma_split"), "v3 chroma_split uniform present")
		_check(uniform_names.has("near_fade_dist"), "v3 near_fade_dist uniform present")
		_check(int(fx.resolve_tier(10.0, 10.0, false)) == 0, "v3 light tier resolves")
		_check(int(fx.resolve_tier(40.0, 40.0, true)) == 3, "v3 KO tier resolves")
	# Regressoes v3: anel conico 3D, faiscas 3D, luz local, 4 tiers, hitstop hold e orientacao travada
	var ring: MeshInstance3D = fx.get_shock_ring()
	_check(ring != null and ring.mesh != null and ring.material_override is ShaderMaterial, "v3 3D conical shockwave ring built")
	var sparks: MultiMeshInstance3D = fx.get_sparks_instance()
	_check(sparks != null and sparks.multimesh != null and sparks.multimesh.instance_count >= 8, "v3 3D ballistic sparks MultiMesh built")
	var light: OmniLight3D = fx.get_pulse_light()
	_check(light != null and not light.shadow_enabled and light.omni_range <= 4.5, "v3 local photosafe OmniLight3D built")
	fx.configure_tier(1) # ImpactTier.NORMAL
	var normal_sparks := sparks.multimesh.instance_count
	fx.configure_tier(3) # ImpactTier.KO
	_check(int(fx.get_impact_tier()) == 3 and float(fx.get_power_scale()) > 1.35, "v3 KO tier scales and activates")
	_check(sparks.multimesh.instance_count > normal_sparks, "v3 KO tier boosts 3D sparks")
	fx.set_hitstop_hold(0.03)
	_check(absf(float(fx.get("_hitstop_hold")) - 0.03) < 0.001, "v3 hitstop micro-hold configurable")
	fx.set_hitstop_hold(0.0)
	fx.aim_impact_3d(Vector3(0.0, 2.0, 5.0), Vector3(-1.0, 0.0, 0.0))
	_check(not bool(fx.get("_face_camera")), "v3 aim_impact_3d locks 3D orientation (not billboard)")
	_check(fx.get_unique_frame_count() == 8, "8 unique sprite frames")
	_check(fx.get_slot_count() == 16, "16 animation slots")
	_check(absf(float(fx.get_duration()) - 0.26) < 0.0001, "260 ms timeline")
	var mapping_ok := true
	for i in range(16):
		if int(fx.get_slot_frame(i)) != (i >> 1):
			mapping_ok = false
	_check(mapping_ok, "each frame appears twice in order")
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(fx) and Time.get_ticks_msec() - t0 < 1500:
		await process_frame
	_check(not is_instance_valid(fx), "auto-free after the burst")


# ---------------------------------------------------------------------------
# Combate real: o volume nasce somente quando o resultado e HIT.
# ---------------------------------------------------------------------------
func _test_combat_integration() -> void:
	var packed: PackedScene = load("res://main.tscn")
	game = packed.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	game._autoplay = false
	game.start_match()
	await physics_frame
	await physics_frame
	for p in game.players:
		if is_instance_valid(p):
			p.set_physics_process(false)
	for b in game.balls:
		if is_instance_valid(b):
			b.set_physics_process(false)

	var victim = game.inner_team[0][0]
	var attacker = game.inner_team[1][0]
	var ball = game.balls[0]
	var rt = game.character_stats.get_character(StringName(victim.name))
	_check(rt != null, "victim runtime present")
	if rt == null:
		return

	# CATCH
	_reset_duel(victim, attacker, ball)
	victim.catch_timer = 0.3
	_direct_hit(victim, ball, 20.0)
	_check(victim.has_ball, "catch resolved")
	_check(_hit_bursts(game).is_empty(), "catch has no hit burst")

	# PARRY
	_reset_duel(victim, attacker, ball)
	victim.parry_timer = 0.24
	victim.special_points = 1
	game.aim_point = attacker.global_position + Vector3(0.0, 1.0, 0.0)
	victim.aim_target = game.aim_point
	_direct_hit(victim, ball, 20.0)
	_check(ball.team == victim.team, "parry resolved")
	_check(_hit_bursts(game).is_empty(), "parry has no hit burst")

	# BLOCK
	_reset_duel(victim, attacker, ball)
	victim.catch_timer = 0.3
	_direct_hit(victim, ball, 40.0)
	_check(victim.hp < 100.0, "block resolved with chip damage")
	_check(_hit_bursts(game).is_empty(), "block has no hit burst")

	# HIT
	_reset_duel(victim, attacker, ball)
	var hit_pos: Vector3 = victim.global_position + Vector3(0.9, 1.0, 0.0)
	_direct_hit(victim, ball, 20.0, hit_pos)
	var bursts := _hit_bursts(game)
	_check(victim.hp < 100.0, "hit resolved with damage")
	_check(bursts.size() == 1, "hit spawns exactly one 3D burst")
	if bursts.size() == 1:
		var fx: Node3D = bursts[0]
		var mi: MeshInstance3D = fx.get_mesh_instance()
		_check(mi != null and mi.mesh != null, "hit burst is a 3D mesh")
		_check(fx.global_position.distance_to(hit_pos) < 1.0, "burst placed at contact")
		_check(fx.top_level, "burst lives in world space")

	# Duas boladas seguidas = dois volumes independentes.
	_reset_duel(victim, attacker, ball)
	_direct_hit(victim, ball, 20.0, hit_pos)
	_direct_hit(victim, ball, 20.0, hit_pos + Vector3(0.0, 0.2, 0.0))
	_check(_hit_bursts(game).size() == 2, "two hits spawn two bursts")
	# Regressao v3: sobreposicao espacial evita Z-fighting mantendo 2 bursts distintos
	var b_two := _hit_bursts(game)
	if b_two.size() == 2:
		_check(b_two[0].global_position.distance_to(b_two[1].global_position) > 0.04, "v3 overlapping bursts receive anti-zfight offset")
	# Regressao v3: golpe letal promove automaticamente para ImpactTier.KO (3)
	_reset_duel(victim, attacker, ball)
	victim.hp = 15.0
	_direct_hit(victim, ball, 24.0, hit_pos)
	var ko_bursts := _hit_bursts(game)
	_check(ko_bursts.size() == 1 and int(ko_bursts[0].get_impact_tier()) == 3, "v3 lethal hit auto-promotes to KO tier")
	# Regressao v3: _reset_all limpa bursts ativos (sem orfaos entre partidas)
	game._reset_all()
	await process_frame
	_check(_hit_bursts(game).is_empty(), "v3 _reset_all cleans orphaned hit bursts")


func _reset_duel(victim: Node, attacker: Node, ball: Node) -> void:
	if game.has_method("_end_hitstop"):
		game._end_hitstop()
	_clear_hit_bursts()
	victim.global_position = Vector3.ZERO
	victim.velocity = Vector3.ZERO
	victim.hp = 100.0
	victim.alive = true
	victim.has_ball = false
	victim.held_ball = null
	victim.catch_timer = 0.0
	victim.catch_cd = 0.0
	victim.parry_timer = 0.0
	victim.parry_cd = 0.0
	victim.special_points = 0
	victim._ai_timer = 999.0
	victim._ai_dir = Vector3.ZERO
	victim._ai_jump_want = false
	victim._knockback_vel = Vector3.ZERO
	victim._airborne_knockback = false
	victim._knockdown_timer = 0.0
	victim._knockback_chain = {}
	victim._knockback_damage = 0.0
	var rt = game.character_stats.get_character(StringName(victim.name))
	if rt != null:
		rt.reset()
	attacker.global_position = Vector3(8.0, 0.03, 0.0)
	if ball != null:
		ball.reset_to_spawn()
		ball.set_physics_process(false)


func _direct_hit(victim: Node, ball: Node, speed: float, hit_pos: Vector3 = Vector3.INF) -> void:
	ball.state = 1
	ball.team = 1
	ball.damage = 20.0
	ball.is_pass = false
	ball.pass_target = null
	ball.global_position = victim.global_position + Vector3(1.0, 1.0, 0.0)
	ball.linear_velocity = Vector3(-speed, 0.0, 0.0)
	if hit_pos == Vector3.INF:
		hit_pos = ball.global_position
	game.on_ball_hit(victim, ball, hit_pos)


func _hit_bursts(parent: Node) -> Array:
	var found: Array = []
	for child in parent.get_children():
		if child.is_in_group("hit_fx"):
			found.append(child)
		elif child.get_child_count() > 0:
			found.append_array(_hit_bursts(child))
	return found


func _clear_hit_bursts() -> void:
	for fx in _hit_bursts(game):
		if is_instance_valid(fx):
			fx.free()


func _finish() -> void:
	print("HIT_FX_RESULT ", JSON.stringify({
		"ok": _failures.is_empty(), "checks": _checks, "failed": _failures.size(),
		"failures": _failures,
	}))
	quit(0 if _failures.is_empty() else 1)
