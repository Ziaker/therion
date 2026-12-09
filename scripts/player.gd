extends CharacterBody3D

const SupportTerritory = preload("res://scripts/support_territory.gd")
const SkyCounterScript = preload("res://scripts/sky_counter/sky_counter.gd")
const StatsRules = preload("res://scripts/stats/stat_rules.gd")
const StatsOffense = preload("res://scripts/stats/offensive_resolution.gd")
const StatsDefense = preload("res://scripts/stats/defensive_resolution.gd")

enum Role { INNER, OUTER }

const BLOCK_SCENE: PackedScene = preload("res://assets/models/player_block.glb")
const BALL_SCENE: PackedScene = preload("res://assets/models/ball.glb")
const MUMMY_SCENE: PackedScene = preload("res://assets/tact_units/glb/Tact_Mummy.glb")

const INNER_LAYER := 2   # Bit 2 (colisão de hit com bola)
const OUTER_LAYER := 8   # Bit 4 (não colide com piso=1, inner=2 nem ball=4)

const INNER_HP := 100.0
const SPECIAL_MAX := 4
const INNER_SPEED := 6.4
const OUTER_SPEED := 4.8
const ACCEL := 38.0
const GRAVITY := 26.0
const JUMP_VELOCITY := 9.2
const KNOCKBACK_MAX := 24.0
const KNOCKBACK_DECEL := 14.0
const KNOCKBACK_CHAIN_TRANSFER := 0.65
const KNOCKBACK_CHAIN_MIN := 2.5
const KNOCKBACK_LIFT_RATIO := 0.22
const AIRBORNE_IMPACT_THRESHOLD := 45.0
const AIRBORNE_LIFT_RATIO := 0.5
const KNOCKDOWN_BASE := 0.25
const KNOCKDOWN_PER_IMPULSE := 0.03
const KNOCKDOWN_MAX := 1.0
const MOMENTUM_FILL_TIME := 1.2
const MOMENTUM_DECAY_TIME := 2.0
const MOMENTUM_MAX_RATIO := 0.8
const SPRINT_MULT := 1.45
const KO_FLIGHT_TIME := 1.15
const KO_FLIGHT_GRAVITY := 21.0
const CATCH_WINDOW := 0.28
const CATCH_COOLDOWN := 0.45
const PARRY_WINDOW := 0.24
const PARRY_COOLDOWN := 0.55
const PARRY_COST := 1
const PARRY_RANGE := 1.35
const VOLLEY_RANGE := 2.35
const AIR_INVASION_DEPTH := 2.8
const AIR_RETURN_SPEED := 10.5
const AREA_EPS := 0.002
const THROW_SPEED := 22.0
const PASS_SPEED := 16.0
const CHARGE_HOLD_DURATION := 0.55
const CHARGE_MAX_HOLD := 0.95
const POWER_THROW_SPEED := 50.0
const POWER_THROW_DAMAGE := 32.0

const TEAM_TEAL := Color("#62c4b5")
const TEAM_TERRA := Color("#ef9a78")
const YELLOW := Color("#ffe066")
const CATCH_GLOW := Color("#7ef9ff")
const PARRY_GLOW := Color("#ff66e0")

var game: Node
var team := 0
var role: int = Role.INNER
var index := 0
var is_human := false
var alive := true

var hp := INNER_HP
var special_points := 0

var visual: Node3D
var has_ball := false
var held_ball: Node = null

var catch_timer := 0.0
var catch_cd := 0.0
var _catch_pending := false
var parry_timer := 0.0
var parry_cd := 0.0
var throw_cd := 0.0
var air_invading := false
var ai_parry_count := 0
var ai_volley_count := 0
var ai_air_count := 0

var aim_target := Vector3.ZERO
var _spawn_pos := Vector3.ZERO
var _spawn_z := 0.0
var _facing := 0.0

var _held_mesh: Node3D
var _held_ball_mat: ShaderMaterial
var block_mesh: MeshInstance3D
var _base_color := TEAM_TEAL
var _block_mat: StandardMaterial3D
var _held_pop := 0.0
var _hit_flash_timer := 0.0
var _catch_pulse := 0.0
var _knockback_vel := Vector3.ZERO
var _knockback_chain: Dictionary = {}
var _knockback_damage := 0.0
var _airborne_knockback := false
var _knockdown_timer := 0.0
var _knockdown_recovery := 0.0
var _run_momentum := 0.0
var _ko_flight_left := 0.0
var _breath_seed := 0.0
var _prev_flat_vel := Vector3.ZERO
var _camera_airborne := false
var _camera_last_vy := 0.0
var _ko_tween: Tween = null
var _parry_ray_query: PhysicsRayQueryParameters3D = null
var _marker_top: MeshInstance3D
var _marker_floor: MeshInstance3D

var _mummy_ap: AnimationPlayer = null
var _mummy_idle := ""
var _mummy_run := ""
var _mummy_throw := ""
var _mummy_hit := ""
var _mummy_parry := ""
var _mummy_block := ""
var _mummy_dead := ""
var _mummy_victory := ""
var _mummy_anim := ""
var _mummy_hit_timer := 0.0
var _mummy_result := ""
var _mummy_final_played := false
var _mummy_audit := false
var _mummy_model: Node3D = null
var _mummy_meshes: Array = []
var dodge: DodgeController = null
## Runtime individual de atributos. Pertence ao personagem, nao ao controle.
var stats_runtime = null

var _throw_phase := 0 # 0 none, 1 windup, 2 follow
var _throw_timer := 0.0
var _throw_target := Vector3.ZERO
var _throw_hold_active := false
var _throw_charge := 0.0
var _throw_hold_time := 0.0
var _ai_dmg_override := 0.0

var _ai_timer := 0.0
var _ai_dir := Vector3.ZERO
var _ai_target: Node = null
var _ai_throw_cd := 1.0
var _ai_strafe := 1.0
## Preparacao ofensiva: corre para o alvo durante o windup para herdar
## momentum, em vez de frear para 25%.
var _ai_sprint_throw := false
## Velocidade do alvo usada para antecipar arremessos da IA.
var _throw_lead_velocity := Vector3.ZERO
var _ai_jump_want := false
var _ai_jump_cd := 0.0
var _ai_volley_cd := 0.0
var _ai_air_seen := false
var _ai_invade := false
var _ai_invade_dir := Vector3.ZERO
var _ai_invade_airborne := false
var _catch_skill := 0.55
var _outer_pass_cd := 0.8
var sprinting := false
var debug_sprint := false
var sky_counter = null
## Experimental: o checkout não possui atributo STR. 10 é o valor do HTML,
## exposto para decisão do criador — não é um atributo definitivo do personagem.
var sky_strength := 10.0
## -1 = usa o STR real (Character Stats). >=0 é override apenas de teste/captura.
var sky_strength_override := -1.0

func configure(p_game: Node, p_team: int, p_role: int, p_index: int, spawn_pos: Vector3, human: bool = false) -> void:
	game = p_game
	team = p_team
	role = p_role
	index = p_index
	is_human = human and role == Role.INNER
	_spawn_pos = spawn_pos
	_spawn_z = spawn_pos.z
	_catch_skill = randf_range(0.4, 0.72)
	_breath_seed = randf_range(0.0, TAU)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	collision_layer = INNER_LAYER if role == Role.INNER else OUTER_LAYER
	collision_mask = 1 | INNER_LAYER | OUTER_LAYER
	floor_snap_length = 0.2
	_parry_ray_query = PhysicsRayQueryParameters3D.new()
	_parry_ray_query.collision_mask = 1
	_parry_ray_query.collide_with_areas = false
	_parry_ray_query.collide_with_bodies = true
	floor_stop_on_slope = true
	_build_collision()
	_build_visual()
	if dodge == null:
		dodge = DodgeController.new()
		dodge.setup(self)
	if sky_counter == null:
		sky_counter = SkyCounterScript.new()
		sky_counter.name = "SkyCounter"
		add_child(sky_counter)
		sky_counter.setup(self)
	reset_for_match(spawn_pos)

func _build_collision() -> void:
	var shape := BoxShape3D.new()
	var col := CollisionShape3D.new()
	if role == Role.INNER:
		shape.size = Vector3(0.9, 1.6, 0.9)
		col.position.y = 0.8
	else:
		shape.size = Vector3(0.65, 1.15, 0.65)
		col.position.y = 0.575
	col.shape = shape
	add_child(col)

func _build_visual() -> void:
	visual = Node3D.new()
	visual.scale = Vector3.ONE if role == Role.INNER else Vector3(0.72, 0.72, 0.72)
	add_child(visual)

	_base_color = TEAM_TEAL if team == 0 else TEAM_TERRA
	if role == Role.OUTER:
		_base_color = _base_color.lerp(Color("#8a9aa3"), 0.42)

	# RIVAL 1 (time 1, interno 0): Mummy real, com o mapa de clipes do criador.
	var use_mummy := team == 1 and role == Role.INNER and index == 0
	if use_mummy:
		print("MUMMY_BUILD team=", team, " role=", role, " index=", index)
		var mummy := MUMMY_SCENE.instantiate()
		_mummy_model = mummy
		visual.add_child(mummy)
		for node in mummy.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(s)
				if mat is BaseMaterial3D:
					var m2 := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
					m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					mi.set_surface_override_material(s, m2)
			_mummy_meshes.append(mi)
		print("MUMMY_CHILD children=", mummy.get_child_count())
		var aps := mummy.find_children("*", "AnimationPlayer", true, false)
		var ap: AnimationPlayer = aps[0] if aps.size() > 0 else null
		print("MUMMY_AP ", ap, " anims=", ap.get_animation_list() if ap else [])
		if ap:
			_mummy_ap = ap
			_mummy_idle = _mummy_find(ap, "0137_00")      # idle
			_mummy_run = _mummy_find(ap, "0137_01")       # caminhar/corrida
			_mummy_throw = _mummy_find(ap, "0137_11")     # attack / disparo
			_mummy_hit = _mummy_find(ap, "0137_10")       # receber dano
			_mummy_parry = _mummy_find(ap, "0137_32")     # parry / tapa
			_mummy_block = _mummy_find(ap, "0137_12")     # segurar, bloquear
			_mummy_dead = _mummy_find(ap, "0137_30")      # derrotado / time out
			_mummy_victory = _mummy_find(ap, "0137_50")   # dança da vitória
			print("MUMMY_MAP idle=", _mummy_idle, " run=", _mummy_run, " throw=", _mummy_throw, " hit=", _mummy_hit, " parry=", _mummy_parry, " block=", _mummy_block, " dead=", _mummy_dead, " victory=", _mummy_victory)
			_mummy_play(_mummy_idle, 1.0, true)
	else:
		# jogador = um bloco puro
		block_mesh = MeshInstance3D.new()
		block_mesh.mesh = MeshUtils.first_mesh(BLOCK_SCENE)
		_block_mat = MeshUtils.mat(_base_color, {"unshaded": true})
		block_mesh.material_override = _block_mat
		block_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.add_child(block_mesh)

	# bola carregada (esfera) flutuando na frente do bloco
	_held_mesh = Node3D.new()
	_held_mesh.position = Vector3(0.74, 1.15, 0)
	visual.add_child(_held_mesh)
	var held := MeshInstance3D.new()
	held.mesh = MeshUtils.first_mesh(BALL_SCENE)
	_held_ball_mat = MeshUtils.ball_mat()
	held.material_override = _held_ball_mat
	held.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_held_mesh.add_child(held)
	_held_mesh.visible = false

	# marcador do jogador controlado
	if role == Role.INNER:
		_marker_top = MeshInstance3D.new()
		var mtop := BoxMesh.new()
		mtop.size = Vector3(0.46, 0.12, 0.46)
		_marker_top.mesh = mtop
		_marker_top.material_override = MeshUtils.mat(YELLOW, {"unshaded": true})
		_marker_top.position = Vector3(0, 2.02, 0)
		_marker_top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.add_child(_marker_top)

		_marker_floor = MeshInstance3D.new()
		var mfloor := BoxMesh.new()
		mfloor.size = Vector3(0.9, 0.015, 0.9)
		_marker_floor.mesh = mfloor
		_marker_floor.material_override = MeshUtils.mat(YELLOW, {"unshaded": true})
		_marker_floor.position = Vector3(0, 0.012, 0)
		_marker_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.add_child(_marker_floor)
		_set_marker_visible(false)

func is_inner() -> bool:
	return role == Role.INNER


# ============================================================
# Character Stats V1 (somente leitura; a autoridade e o runtime)
# ============================================================
func stats_effective() -> Vector4i:
	if stats_runtime != null and stats_runtime.is_valid():
		return stats_runtime.effective_values()
	return Vector4i(5, 5, 5, 5)


func stat_max_hp() -> float:
	if stats_runtime != null and stats_runtime.is_valid():
		return float(stats_runtime.max_hp())
	return INNER_HP


func stat_run_speed() -> float:
	return StatsRules.run_speed(stats_effective().z, role == Role.OUTER)


func stat_sprint_speed() -> float:
	return StatsRules.sprint_speed(stats_effective().z, role == Role.OUTER)


func stat_jump_velocity() -> float:
	return StatsRules.jump_velocity(stats_effective().z)


func stat_dodge_active() -> bool:
	return stats_runtime != null and stats_runtime.is_valid() and stats_runtime.dodge.is_active()


func stat_throw_payload(attack: int, base_speed: float, base_damage: float) -> Dictionary:
	return StatsOffense.scaled(attack, stats_effective().x, base_speed, base_damage)


func stat_parry_payload(incoming_speed: float, incoming_damage: float) -> Dictionary:
	return StatsOffense.snapshot(StatsRules.Attack.PARRY, stats_effective().x,
		false, incoming_speed, incoming_damage)


func stat_volley_payload() -> Dictionary:
	return StatsOffense.snapshot(StatsRules.Attack.VOLLEY, stats_effective().x)


func apply_stat_modifier(attribute: int, amount: int, duration: float = StatsRules.MODIFIER_DURATION) -> bool:
	if stats_runtime == null or not stats_runtime.is_valid():
		return false
	var applied: bool = stats_runtime.apply_modifier(attribute, amount, duration)
	if applied and game != null and is_instance_valid(game) and game.get("hud_controller") != null \
			and game.hud_controller.has_method("refresh_now"):
		game.hud_controller.refresh_now()
	return applied


func stat_snapshot() -> Dictionary:
	if stats_runtime == null or not stats_runtime.is_valid():
		return {}
	return stats_runtime.snapshot()


func cancel_stats_dodge() -> void:
	if stats_runtime != null and stats_runtime.is_valid():
		stats_runtime.dodge.clear()
	if dodge != null:
		dodge.cancel_all(true)


func _hud_bus() -> Node:
	if game == null or not is_instance_valid(game):
		return null
	return game.get("hud_events")

func reset_for_match(spawn: Vector3) -> void:
	if _ko_tween != null and _ko_tween.is_valid():
		_ko_tween.kill()
	_ko_tween = null

	if stats_runtime != null and stats_runtime.is_valid():
		stats_runtime.reset()
	_spawn_pos = spawn
	_spawn_z = spawn.z
	global_position = spawn
	velocity = Vector3.ZERO
	alive = true
	hp = stat_max_hp() if role == Role.INNER else 0.0
	special_points = 0
	catch_timer = 0.0
	_catch_pending = false
	catch_cd = 0.0
	parry_timer = 0.0
	parry_cd = 0.0
	throw_cd = 0.0
	air_invading = false
	_throw_phase = 0
	_throw_timer = 0.0
	_throw_hold_active = false
	_throw_charge = 0.0
	_throw_hold_time = 0.0
	_ai_dmg_override = 0.0
	_ai_sprint_throw = false
	_throw_lead_velocity = Vector3.ZERO
	_ai_timer = 0.0
	_ai_dir = Vector3.ZERO
	_ai_target = null
	_ai_throw_cd = randf_range(0.6, 2.0)
	if dodge != null:
		dodge.reset()
	if sky_counter != null:
		sky_counter.cleanup()
	if visual:
		visual.visible = true
	if _mummy_model:
		_mummy_model.visible = true
		_mummy_model.rotation = Vector3.ZERO
		_mummy_model.scale = Vector3.ONE
	_outer_pass_cd = randf_range(0.6, 1.6)
	sprinting = false
	debug_sprint = false
	_hit_flash_timer = 0.0
	_catch_pulse = 0.0
	_knockback_vel = Vector3.ZERO
	_knockback_chain = {}
	_ko_flight_left = 0.0
	_airborne_knockback = false
	_knockdown_timer = 0.0
	_knockdown_recovery = 0.0
	_run_momentum = 0.0
	visible = true
	_prev_flat_vel = Vector3.ZERO
	collision_layer = INNER_LAYER if role == Role.INNER else OUTER_LAYER
	collision_mask = 1 | INNER_LAYER | OUTER_LAYER
	has_ball = false
	if held_ball and is_instance_valid(held_ball):
		held_ball.reset_to_spawn()
	held_ball = null
	if visual:
		visual.scale = Vector3.ONE if role == Role.INNER else Vector3(0.72, 0.72, 0.72)
		visual.rotation = Vector3(0, -PI * 0.5 if team == 0 else PI * 0.5, 0)
		visual.position = Vector3.ZERO
	if _block_mat:
		_block_mat.albedo_color = _base_color
	_facing = visual.rotation.y if visual else 0.0
	_held_pop = 0.0
	if _held_mesh:
		_held_mesh.visible = false
		_held_mesh.scale = Vector3.ONE
		_held_mesh.position = Vector3(0.74, 1.15, 0)
		_held_mesh.rotation = Vector3.ZERO
	if _held_ball_mat:
		_held_ball_mat.set_shader_parameter("charge_level", 0.0)
	if _marker_top:
		_set_marker_visible(is_human)

func set_human(value: bool) -> void:
	if role != Role.INNER or not alive:
		is_human = false
	else:
		is_human = value
	_ai_dir = Vector3.ZERO
	_ai_target = null
	_ai_timer = 0.0
	if not is_human:
		_cancel_throw_charge()
		if sky_counter != null:
			sky_counter.cancel("control_changed")
	if _marker_top:
		_set_marker_visible(is_human and alive)

func _cancel_throw_charge() -> void:
	_throw_hold_active = false
	_throw_charge = 0.0
	_throw_hold_time = 0.0
	_throw_phase = 0
	_throw_timer = 0.0

func _set_marker_visible(value: bool) -> void:
	if _marker_top:
		_marker_top.visible = value
	if _marker_floor:
		_marker_floor.visible = value

func _physics_process(delta: float) -> void:
	if not alive:
		_step_ko_flight(delta)
		return
	if catch_timer > 0.0:
		var was_open := catch_timer > 0.0
		catch_timer = maxf(0.0, catch_timer - delta)
		if was_open and catch_timer <= 0.0 and _catch_pending:
			_catch_pending = false
			var bus := _hud_bus()
			if bus: bus.capture_rejected(self, "window_expired")
	if catch_cd > 0.0:
		catch_cd = maxf(0.0, catch_cd - delta)
	if parry_timer > 0.0:
		parry_timer = maxf(0.0, parry_timer - delta)
	if parry_cd > 0.0:
		parry_cd = maxf(0.0, parry_cd - delta)
	if throw_cd > 0.0:
		throw_cd = maxf(0.0, throw_cd - delta)
	if _ai_throw_cd > 0.0:
		_ai_throw_cd = maxf(0.0, _ai_throw_cd - delta)
	if dodge != null:
		dodge.tick(delta)
	if _outer_pass_cd > 0.0:
		_outer_pass_cd = maxf(0.0, _outer_pass_cd - delta)
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
	if _mummy_hit_timer > 0.0:
		_mummy_hit_timer = maxf(0.0, _mummy_hit_timer - delta)
	if _catch_pulse > 0.0:
		_catch_pulse = maxf(0.0, _catch_pulse - delta * 3.6)

	if sky_counter != null and sky_counter.controls_movement():
		_update_marker()
		return

	# IA: pulo/invasão aérea e cooldowns das novas ações.
	if not is_human and role == Role.INNER and game != null and game.is_playing():
		if _ai_jump_cd > 0.0:
			_ai_jump_cd = maxf(0.0, _ai_jump_cd - delta)
		if _ai_volley_cd > 0.0:
			_ai_volley_cd = maxf(0.0, _ai_volley_cd - delta)
		if _ai_jump_want and is_on_floor() and _ai_jump_cd <= 0.0 and not is_knocked():
			velocity.y = stat_jump_velocity()
			_ai_jump_want = false
			_ai_jump_cd = 2.6
		if _ai_invade:
			if not is_on_floor():
				_ai_invade_airborne = true
			elif _ai_invade_airborne:
				_ai_invade = false
				_ai_invade_airborne = false
		if air_invading and not _ai_air_seen:
			_ai_air_seen = true
			ai_air_count += 1
		elif not air_invading and is_on_floor():
			_ai_air_seen = false

	if _throw_phase == 1 and not has_ball:
		_throw_phase = 0
		_throw_hold_active = false
		_throw_charge = 0.0
		_throw_hold_time = 0.0
	if _throw_phase == 1:
		_throw_timer -= delta
		if is_human and game:
			var aim: Vector3 = game.aim_point
			_throw_target = Vector3(aim.x, 1.0, aim.z)
			if _throw_timer <= 0.0:
				if _throw_hold_active and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _throw_hold_time < CHARGE_MAX_HOLD:
					_throw_hold_time += delta
					_throw_charge = clampf(_throw_hold_time / CHARGE_HOLD_DURATION, 0.0, 1.0)
				else:
					_release_throw()
		elif _throw_timer <= 0.0:
			_release_throw()
	elif _throw_phase == 2:
		_throw_timer -= delta
		if _throw_timer <= 0.0:
			_throw_phase = 0

	var move_dir := Vector3.ZERO
	var speed := stat_run_speed()
	sprinting = false

	if game != null and game.is_playing():
		if is_human:
			move_dir = _human_input_dir()
			aim_target = game.aim_point
			if move_dir.length_squared() > 0.01 and (Input.is_key_pressed(KEY_SHIFT) or debug_sprint):
				speed = stat_sprint_speed()
				sprinting = true
			if dodge != null:
				var bdir := dodge.take_buffered_dir()
				if bdir != Vector3.ZERO:
					request_dodge(bdir)
				if dodge.human_active:
					move_dir = dodge.human_dir
					speed = dodge.human_speed
					sprinting = true
		else:
			_ai_update(delta)
			move_dir = _ai_dir
			if dodge != null and dodge.ai_timer > 0.0:
				move_dir = dodge.ai_dir
				speed = dodge.ai_speed if dodge.ai_speed > 0.1 else speed * 1.35
			if has_ball and _ai_target != null and is_instance_valid(_ai_target):
				var target_pos: Vector3 = _ai_target.global_position
				if global_position.distance_to(target_pos) > 8.0:
					speed *= 1.45
					sprinting = true
			if _throw_phase == 1:
				if _ai_sprint_throw:
					# mesma regra do jogador: correr acelera o arremesso
					var to_throw := Vector3(_throw_target.x - global_position.x, 0.0, _throw_target.z - global_position.z)
					if to_throw.length_squared() > 0.04:
						move_dir = to_throw.normalized()
					speed = stat_sprint_speed()
					sprinting = true
				else:
					speed *= 0.55
			if _ai_invade and not is_on_floor():
				move_dir = _ai_invade_dir
			if dodge != null and dodge.mummy_active:
				move_dir = dodge.mummy_dir
				speed = dodge.mummy_speed
		if not has_ball:
			_try_pickup()
		if role == Role.INNER:
			_try_catch_scan_ai()
	else:
		move_dir = Vector3.ZERO

	# Retorno territorial por locomoção: não altera o transform. Aplica
	# velocidade na direção da própria quadra e deixa o CharacterBody mover.
	if role == Role.INNER and is_on_floor() and _is_crossed_center() and (dodge == null or (not dodge.mummy_active and not dodge.human_active)):
		var home_x := 0.7 if team == 0 else -0.7
		move_dir = Vector3(signf(home_x - global_position.x), 0.0, 0.0)
		speed = AIR_RETURN_SPEED

	# Tapa por alcance: rebate uma bola inimiga antes de ela acertar o corpo.
	if role == Role.INNER and not has_ball and parry_timer > 0.0 and game != null and game.is_playing():
		_try_parry_scan()

	if move_dir.length_squared() > 1.0:
		move_dir = move_dir.normalized()
	# Acumulo de corrida: enche correndo a >=80% do sprint, decai parado.
	var max_run := (INNER_SPEED if role == Role.INNER else OUTER_SPEED) * SPRINT_MULT
	if sprinting and is_on_floor() and speed >= max_run * 0.8:
		_run_momentum = minf(1.0, _run_momentum + delta / MOMENTUM_FILL_TIME)
	else:
		_run_momentum = maxf(0.0, _run_momentum - delta / MOMENTUM_DECAY_TIME)
	# Pulo e combate aéreo para o jogador humano interno
	if is_human and role == Role.INNER and game != null and game.is_playing():
		if is_on_floor() and not is_knocked() and Input.is_key_pressed(KEY_SPACE) and (sky_counter == null or not sky_counter.suppresses_jump()):
			velocity.y = stat_jump_velocity()
			if game.has_method("on_camera_event"):
				game.on_camera_event("jump", 0.6)

	if _knockdown_timer > 0.0:
		# Recuperacao relativa ao impulso: corpo no chao, sem acao, ate levantar.
		_knockdown_timer = maxf(0.0, _knockdown_timer - delta)
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y -= GRAVITY * delta
		_constrain_velocity(delta)
		move_and_slide()
		_animate(delta, 0.0)
		_update_marker()
		return

	var tx := move_dir.x * speed
	var tz := move_dir.z * speed
	if _knockback_vel.length_squared() > 0.01:
		# Impulso aplicado direto, sem passar pelo ACCEL: o corpo perde o
		# controle e desliza de verdade, em vez de o amortecimento comer o golpe.
		velocity.x = _knockback_vel.x
		velocity.z = _knockback_vel.z
		_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, KNOCKBACK_DECEL * delta)
		if _knockback_vel.length_squared() <= 0.01:
			_knockback_vel = Vector3.ZERO
			_knockback_chain = {}
			_knockback_damage = 0.0
	elif dodge != null and dodge.mummy_active:
		velocity.x = dodge.mummy_dir.x * dodge.mummy_speed
		velocity.z = dodge.mummy_dir.z * dodge.mummy_speed
	elif dodge != null and dodge.human_active:
		velocity.x = dodge.human_dir.x * dodge.human_speed
		velocity.z = dodge.human_dir.z * dodge.human_speed
	elif dodge != null and dodge.ai_timer > 0.0 and dodge.ai_speed > 0.1:
		velocity.x = dodge.ai_dir.x * dodge.ai_speed
		velocity.z = dodge.ai_dir.z * dodge.ai_speed
	else:
		velocity.x = move_toward(velocity.x, tx, ACCEL * delta)
		velocity.z = move_toward(velocity.z, tz, ACCEL * delta)
	# Esquiva nao atravessa a linha territorial: freia na fronteira e retorna.
	if role == Role.INNER and not air_invading and dodge != null \
			and (dodge.human_active or dodge.mummy_active or dodge.ai_timer > 0.0):
		if team == 0 and global_position.x < 1.0:
			velocity.x = maxf(velocity.x, 0.0)
		elif team == 1 and global_position.x > -1.0:
			velocity.x = minf(velocity.x, 0.0)
	velocity.y -= GRAVITY * delta

	var fall_speed := absf(velocity.y)
	_constrain_velocity(delta)
	move_and_slide()
	if stats_runtime != null and stats_runtime.is_valid() and stats_runtime.dodge.is_active():
		var interrupted := not is_on_floor()
		if not interrupted:
			for _i in range(get_slide_collision_count()):
				var n: Vector3 = get_slide_collision(_i).get_normal()
				if absf(n.y) < 0.5:
					interrupted = true
					break
		if interrupted:
			stats_runtime.dodge.finish_active(stats_effective().w)
	_transfer_chain_contacts()
	if _airborne_knockback and is_on_floor():
		_airborne_knockback = false
		_knockdown_timer = _knockdown_recovery
		# O impacto no chao encerra o deslizamento; a recuperacao assume.
		_knockback_vel = Vector3.ZERO
		_knockback_chain = {}
		_knockback_damage = 0.0
	_update_territory()
	var grounded_now := is_on_floor()
	if is_human and _camera_airborne and grounded_now and game != null and game.has_method("on_camera_event"):
		game.on_camera_event("land", clampf(fall_speed / 9.2, 0.35, 1.2), {"position": global_position})
	_camera_airborne = not grounded_now

	# orientação
	var look_dir := Vector3.ZERO
	if dodge != null and dodge.mummy_active:
		look_dir = _aim_dir_for_face()
	elif has_ball and game and game.is_playing():
		look_dir = _aim_dir_for_face()
	elif move_dir.length_squared() > 0.0025:
		look_dir = move_dir
	elif role == Role.INNER:
		var enemy = game.get_nearest_enemy(self) if game else null
		if enemy:
			look_dir = Vector3(enemy.global_position.x - global_position.x, 0, enemy.global_position.z - global_position.z)
	if look_dir.length_squared() > 0.0001:
		var target_yaw := atan2(look_dir.x, look_dir.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, target_yaw, clampf(delta * 12.0, 0.0, 1.0))

	_animate(delta, Vector2(velocity.x, velocity.z).length())
	_update_marker()

func _human_input_dir() -> Vector3:
	var input := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): input.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): input.y += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): input.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): input.x += 1
	if input.length_squared() < 0.01:
		return Vector3.ZERO
	input = input.normalized()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector3(input.x, 0, input.y)
	var basis := cam.global_basis
	if game != null and game.has_method("get_camera_movement_basis"):
		basis = game.get_camera_movement_basis()
	var right := basis.x
	right.y = 0.0
	right = right.normalized()
	var forward := -basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var move := right * input.x + forward * (-input.y)
	return move.normalized() if move.length_squared() > 0.0001 else Vector3.ZERO

func get_move_intent() -> Vector3:
	if not is_human or game == null or not game.is_playing():
		return Vector3.ZERO
	return _human_input_dir()

func _aim_dir_for_face() -> Vector3:
	if role == Role.OUTER and _ai_target and is_instance_valid(_ai_target):
		return Vector3(_ai_target.global_position.x - global_position.x, 0, _ai_target.global_position.z - global_position.z)
	if is_human:
		return Vector3(aim_target.x - global_position.x, 0, aim_target.z - global_position.z)
	if _ai_target and is_instance_valid(_ai_target):
		return Vector3(_ai_target.global_position.x - global_position.x, 0, _ai_target.global_position.z - global_position.z)
	return Vector3.ZERO

func _is_crossed_center() -> bool:
	if game == null or role != Role.INNER:
		return false
	var home_x := 0.7 if team == 0 else -0.7
	return (team == 0 and global_position.x < home_x - AREA_EPS) or (team == 1 and global_position.x > home_x + AREA_EPS)

## Limita a VELOCIDADE antes do move_and_slide. Não escreve em global_position:
## o corpo só se move pela física, inclusive no retorno territorial e na faixa
## lateral dos externos.
func _constrain_velocity(delta: float) -> void:
	if game == null:
		return
	var hx: float = game.COURT_HX
	var hz: float = game.COURT_HZ
	if role == Role.INNER:
		var home_x := 0.7 if team == 0 else -0.7
		var crossed := _is_crossed_center()
		var min_x: float
		var max_x: float
		if not is_on_floor():
			min_x = -AIR_INVASION_DEPTH if team == 0 else -hx + 0.7
			max_x = hx - 0.7 if team == 0 else AIR_INVASION_DEPTH
		elif crossed:
			min_x = -hx + 0.7
			max_x = hx - 0.7
		elif team == 0:
			min_x = home_x
			max_x = hx - 0.7
		else:
			# Time 1 joga no lado negativo: a faixa precisa ir até -hx+0.7.
			# Usar home_x como minimo degenerava a faixa em [-0.7,-0.7] e
			# empurrava o time inteiro para o centro a AIR_RETURN_SPEED.
			min_x = -hx + 0.7
			max_x = home_x
		_keep_velocity_inside_x(min_x, max_x, delta)
		_keep_velocity_inside_z(-hz + 0.7, hz - 0.7, delta)
	else:
		velocity = SupportTerritory.constrain(global_position, velocity, delta, team, AIR_RETURN_SPEED)

func _keep_velocity_inside_x(min_x: float, max_x: float, delta: float) -> void:
	var p := global_position
	var next_x := p.x + velocity.x * delta
	if p.x < min_x:
		velocity.x = maxf(velocity.x, AIR_RETURN_SPEED)
	elif p.x > max_x:
		velocity.x = minf(velocity.x, -AIR_RETURN_SPEED)
	elif next_x < min_x:
		velocity.x = maxf(velocity.x, 0.0)
	elif next_x > max_x:
		velocity.x = minf(velocity.x, 0.0)

func _keep_velocity_inside_z(min_z: float, max_z: float, delta: float) -> void:
	var p := global_position
	var next_z := p.z + velocity.z * delta
	if p.z < min_z:
		velocity.z = maxf(velocity.z, AIR_RETURN_SPEED)
	elif p.z > max_z:
		velocity.z = minf(velocity.z, -AIR_RETURN_SPEED)
	elif next_z < min_z:
		velocity.z = maxf(velocity.z, 0.0)
	elif next_z > max_z:
		velocity.z = minf(velocity.z, 0.0)

## Atualiza os flags territoriais sem tocar no transform.
func _update_territory() -> void:
	if game == null or role != Role.INNER:
		return
	var crossed := _is_crossed_center()
	if crossed:
		air_invading = true
		if is_on_floor():
			throw_cd = maxf(throw_cd, 0.30)
	elif is_on_floor():
		if air_invading:
			throw_cd = maxf(throw_cd, 0.30)
		air_invading = false

func _animate(delta: float, speed: float) -> void:
	var moving := clampf(speed / INNER_SPEED, 0.0, 1.0)
	var phase := Time.get_ticks_msec() * 0.012
	var bob := absf(sin(phase)) * (0.045 if sprinting else 0.03) * moving
	visual.position.y = bob

	# squash/stretch de feedback para catch e hit
	var base_sc := 1.0 if role == Role.INNER else 0.72
	var breath := sin(Time.get_ticks_msec() * 0.0028 + _breath_seed) * 0.015 * (1.0 - moving)
	var target_scale := Vector3(base_sc * (1.0 - breath * 0.5), base_sc * (1.0 + breath), base_sc * (1.0 - breath * 0.5))
	if _catch_pulse > 0.0:
		target_scale = Vector3(base_sc * (1.0 + 0.14 * _catch_pulse), base_sc * (1.0 - 0.12 * _catch_pulse), base_sc * (1.0 + 0.14 * _catch_pulse))
	elif _hit_flash_timer > 0.0:
		var hf := clampf(_hit_flash_timer / 0.14, 0.0, 1.0)
		target_scale = Vector3(base_sc * (1.0 + 0.18 * hf), base_sc * (1.0 - 0.20 * hf), base_sc * (1.0 + 0.18 * hf))
	visual.scale = visual.scale.lerp(target_scale, clampf(delta * 20.0, 0.0, 1.0))

	# feedback visual de cor (hit flash / janela de catch ativa)
	if _block_mat:
		if _hit_flash_timer > 0.0:
			_block_mat.albedo_color = _base_color.lerp(Color.WHITE, clampf(_hit_flash_timer / 0.14, 0.0, 1.0))
		elif parry_timer > 0.0:
			_block_mat.albedo_color = _base_color.lerp(PARRY_GLOW, 0.70)
		elif catch_timer > 0.0:
			_block_mat.albedo_color = _base_color.lerp(CATCH_GLOW, 0.55)
		else:
			_block_mat.albedo_color = _base_color

	var lean := 0.0
	if _throw_phase == 1:
		lean = -0.18 * (1.0 - clampf(_throw_timer / 0.2, 0.0, 1.0))
	elif _throw_phase == 2:
		lean = 0.14 * (1.0 - clampf(_throw_timer / 0.2, 0.0, 1.0))
	elif sprinting:
		lean = 0.08 * moving
	visual.rotation.x = lerp_angle(visual.rotation.x, lean, clampf(delta * 14.0, 0.0, 1.0))
	# Banking lateral sutil por aceleração/curva (sem exagero)
	var cur_flat := Vector3(velocity.x, 0.0, velocity.z)
	var accel_vec := (cur_flat - _prev_flat_vel) / maxf(delta, 0.001)
	_prev_flat_vel = cur_flat
	var local_right := Vector3(cos(visual.rotation.y), 0.0, -sin(visual.rotation.y))
	var bank := clampf(-accel_vec.dot(local_right) * 0.0032, -0.10, 0.10)
	visual.rotation.z = lerp_angle(visual.rotation.z, bank, clampf(delta * 10.0, 0.0, 1.0))

	if _held_mesh:
		_held_mesh.visible = has_ball and _throw_phase != 2
		var t := Time.get_ticks_msec() * 0.001
		var pop := 1.0 + _held_pop * 0.30
		var held_scale := Vector3.ONE * pop
		# Overlapping action: bola na mão balança com atraso elástico nas curvas e corrida
		var local_vel_x := velocity.dot(Vector3(cos(visual.rotation.y), 0.0, -sin(visual.rotation.y)))
		var local_vel_z := velocity.dot(Vector3(sin(visual.rotation.y), 0.0, cos(visual.rotation.y)))
		var held_pos := Vector3(
			0.74 - clampf(local_vel_x * 0.014, -0.10, 0.10),
			1.15 + sin(t * 3.6) * 0.042 + absf(sin(phase)) * 0.025 * moving,
			-clampf(local_vel_z * 0.016, -0.12, 0.12)
		)
		var charge := 0.0
		var twist_val := 0.0
		var smear_val := 0.0
		if _throw_phase == 1:
			var wind := 1.0 - clampf(_throw_timer / 0.2, 0.0, 1.0)
			var total_c := clampf(wind * 0.45 + _throw_charge * 0.55, 0.0, 1.0)
			charge = total_c
			twist_val = wind * 1.2 + _throw_charge * 1.6
			smear_val = wind * 0.35 + _throw_charge * 0.65
			var pulse_c := 1.0 + _throw_charge * 0.14 * sin(t * 28.0)
			held_scale = Vector3((1.0 + 0.22 * wind) * pulse_c, (1.0 - 0.26 * wind) * pulse_c, (1.0 + 0.22 * wind) * pulse_c) * pop
			held_pos.z -= 0.18 * wind + 0.12 * _throw_charge
			held_pos.y += 0.08 * wind + 0.06 * _throw_charge
			if _throw_charge > 0.15:
				held_pos.x += sin(t * 42.0) * 0.025 * _throw_charge
				held_pos.y += cos(t * 36.0) * 0.022 * _throw_charge
			_held_mesh.rotation.y += delta * (3.0 + 18.0 * wind + 22.0 * _throw_charge)
			_held_mesh.rotation.x += delta * (2.0 + 10.0 * wind + 14.0 * _throw_charge)
		else:
			if special_points >= SPECIAL_MAX:
				charge = 0.72 + 0.26 * sin(t * 11.0)
				twist_val = 0.65 + 0.25 * sin(t * 8.0)
				held_pos.x += sin(t * 14.0) * 0.018
				held_pos.y += cos(t * 14.0) * 0.018
			_held_mesh.rotation.y += delta * (2.4 + moving * 3.2)
			_held_mesh.rotation.x = lerp_angle(_held_mesh.rotation.x, moving * 0.35, clampf(delta * 8.0, 0.0, 1.0))
		if _held_ball_mat:
			_held_ball_mat.set_shader_parameter("charge_level", charge)
			_held_ball_mat.set_shader_parameter("spin_twist", twist_val)
			_held_ball_mat.set_shader_parameter("smear_strength", smear_val)
			_held_ball_mat.set_shader_parameter("smear_dir_world", Vector3(sin(visual.rotation.y), 0.1, cos(visual.rotation.y)))
		_held_mesh.scale = _held_mesh.scale.lerp(held_scale, clampf(delta * 18.0, 0.0, 1.0))
		_held_mesh.position = _held_mesh.position.lerp(held_pos, clampf(delta * 15.0, 0.0, 1.0))
		_held_pop = maxf(0.0, _held_pop - delta * 3.0)

	if _marker_top:
		_marker_top.position.y = 2.02 + sin(Time.get_ticks_msec() * 0.004) * 0.04
	if _marker_floor:
		_marker_floor.rotation.y = visual.rotation.y
	_mummy_update_anim(Vector2(velocity.x, velocity.z).length())

func _mummy_find(ap: AnimationPlayer, code: String) -> String:
	for n in ap.get_animation_list():
		if code in n:
			return n
	return ""

func _mummy_play(name: String, spd: float, loop: bool) -> void:
	if _mummy_ap == null or name == "":
		return
	if _mummy_anim == name and _mummy_ap.is_playing():
		return
	_mummy_anim = name
	var a := _mummy_ap.get_animation(name)
	if a:
		a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	_mummy_ap.speed_scale = spd
	_mummy_ap.play(name)

func _mummy_update_anim(speed: float) -> void:
	if _mummy_ap == null:
		return
	if _mummy_audit:
		return
	# morto: o clipe de derrota já foi disparado e segura o último quadro
	if not alive:
		return
	if _mummy_result == "victory":
		_mummy_play(_mummy_victory, 1.0, true)
		return
	if _mummy_result == "defeat":
		if not _mummy_final_played:
			_mummy_final_played = true
			_mummy_play(_mummy_dead, 1.0, false)
		return
	if _mummy_hit_timer > 0.0:
		_mummy_play(_mummy_hit, 2.0, false)
		return
	if parry_timer > 0.0 and _mummy_parry != "":
		_mummy_play(_mummy_parry, 5.0, false)
		return
	if catch_timer > 0.0 and _mummy_block != "":
		_mummy_play(_mummy_block, 4.0, false)
		return
	if dodge != null and dodge.mummy_active:
		_mummy_play(_mummy_idle, 1.0, true)
		return
	# Esquiva não tem clipe próprio: fica no idle; o deslocamento/efeito visual faz a esquiva.
	if dodge != null and dodge.ai_timer > 0.0:
		_mummy_play(_mummy_idle, 1.0, true)
		return
	if _throw_phase != 0:
		_mummy_play(_mummy_throw, 5.0, false)
		return
	if speed > 0.25:
		_mummy_play(_mummy_run, 1.25, true)
	else:
		_mummy_play(_mummy_idle, 1.0, true)

func force_mummy_dash() -> void:
	if dodge != null and alive:
		dodge.start_mummy(Vector3(-1.0, 0.0, 0.0))

func on_match_result(winner_team: int) -> void:
	_cancel_throw_charge()
	if sky_counter != null:
		sky_counter.cancel("match_end")
	if _mummy_ap == null:
		return
	_mummy_result = "victory" if winner_team == team else "defeat"
	_mummy_anim = ""
	_mummy_final_played = false

## Auditoria visual: trava o estado e toca um clipe específico com o nome na tela.
func mummy_audit_play(code: String, loop := false, spd := 1.0) -> void:
	if _mummy_ap == null:
		return
	_mummy_audit = true
	_mummy_anim = ""
	var n := _mummy_find(_mummy_ap, code)
	if n == "":
		return
	var a := _mummy_ap.get_animation(n)
	if a:
		a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	_mummy_ap.speed_scale = spd
	_mummy_ap.play(n)
func _try_pickup() -> void:
	if is_knocked():
		return
	if game == null or not game.is_playing():
		return
	if has_ball or (held_ball != null and is_instance_valid(held_ball)):
		return
	var ball = game.get_nearest_pickable_ball(global_position, self)
	if ball == null:
		return
	if global_position.distance_to(ball.global_position) > 1.35:
		return
	if ball.pick_up(self):
		has_ball = true
		held_ball = ball
		catch_timer = 0.0
		parry_timer = 0.0
		_held_mesh.visible = true
		_held_pop = 1.0
		game.play_sfx("pickup")
		if game.has_method("on_player_ball_changed"):
			game.on_player_ball_changed(self)

func _begin_dodge_visual(p_dir: Vector3, _p_duration: float) -> void:
	if dodge != null:
		dodge.begin_block(p_dir)


func request_dodge(p_dir: Vector3 = Vector3.ZERO) -> bool:
	if is_knocked():
		return false
	if dodge == null or not is_human or not alive or game == null or not game.is_playing():
		return false
	# Dodge nao cancela um arremesso ja iniciado: a acao concorrente e rejeitada.
	if _throw_phase == 1 and not stat_dodge_active():
		return false
	var flat := Vector3(p_dir.x, 0.0, p_dir.z)
	if flat.length_squared() < 0.01:
		flat = _human_input_dir()
	if flat.length_squared() < 0.01 and visual != null:
		flat = Vector3(sin(visual.rotation.y), 0.0, cos(visual.rotation.y))
	if flat.length_squared() < 0.01:
		return false
	return dodge.request_human(flat.normalized())


func is_invulnerable() -> bool:
	# Character Stats V1: dodge nao concede i-frames. A esquiva evita por
	# deslocamento; contato real continua valendo.
	return false


## Reação da IA quando um inimigo executa uma Finta perto dela (pode morder a isca).
func on_enemy_feint(feinter: Node) -> void:
	if is_human or not alive or role != Role.INNER or is_knocked() or has_ball or feinter == null or feinter.team == team:
		return
	if catch_cd > 0.0 or dodge == null or dodge.reaction_blocked():
		return
	var dist := global_position.distance_to(feinter.global_position)
	if dist > 12.5:
		return
	var bite_chance := clampf(remap(dist, 4.0, 12.5, 0.72, 0.25), 0.25, 0.72)
	if randf() < bite_chance:
		dodge.mark_reacted(feinter)
		if randf() < 0.65:
			catch_timer = CATCH_WINDOW
			catch_cd = CATCH_COOLDOWN
			_catch_pending = true
			catch_attempt_feedback()
		else:
			var away: Vector3 = global_position - feinter.global_position
			away.y = 0.0
			var side := Vector3(-away.z, 0.0, away.x).normalized() * (1.0 if randf() < 0.5 else -1.0)
			if _mummy_ap != null:
				dodge.start_mummy(side)
			else:
				dodge.begin_block(side)


func set_dodge_vfx_style(style: int) -> void:
	if dodge != null:
		dodge.set_style(style)


func get_dodge_vfx_style() -> int:
	return dodge.get_style() if dodge != null else 0


func request_throw() -> void:
	if is_knocked() or stat_dodge_active():
		return
	if not is_human or not alive or not game or not game.is_playing():
		return
	if throw_cd > 0.0 or _throw_phase != 0:
		return
	if not has_ball:
		_try_volley()
		return
	_throw_phase = 1
	_throw_timer = 0.2
	_throw_hold_active = true
	_throw_charge = 0.0
	_throw_hold_time = 0.0
	_throw_target = Vector3(aim_target.x, 1.0, aim_target.z)
	_throw_lead_velocity = Vector3.ZERO
	var bus := _hud_bus()
	if bus: bus.throw_prepared(self, held_ball)

func release_throw_input() -> void:
	_throw_hold_active = false
	if is_human and alive and game != null and game.is_playing() and _throw_phase == 1 and _throw_timer <= 0.0:
		var aim: Vector3 = game.aim_point
		_throw_target = Vector3(aim.x, 1.0, aim.z)
		_release_throw()

## Finta / Pump Fake: cancela a preparação/carga do arremesso com RMB para enganar a IA inimiga.
func request_feint() -> bool:
	if is_knocked():
		return false
	if not is_human or not alive or not has_ball or _throw_phase != 1 or game == null or not game.is_playing():
		return false
	_throw_phase = 0
	_throw_timer = 0.0
	_throw_hold_active = false
	_throw_charge = 0.0
	_throw_hold_time = 0.0
	throw_cd = 0.14
	_held_pop = 1.0
	_catch_pulse = 0.85
	game.play_sfx("feint")
	if game.has_method("on_player_feint"):
		game.on_player_feint(self)
	return true

func get_throw_charge() -> float:
	return _throw_charge if _throw_phase == 1 else 0.0

## Calcula a aceleração lateral (efeito Magnus / Curveball) com base no strafe durante o arremesso.
func compute_throw_curve_accel(target: Vector3, charge: float) -> Vector3:
	var to_t := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	if to_t.length_squared() < 0.25:
		return Vector3.ZERO
	var fwd := to_t.normalized()
	var side := Vector3(-fwd.z, 0.0, fwd.x)
	var side_speed := velocity.dot(side)
	if absf(side_speed) < 1.5:
		return Vector3.ZERO
	var mag := clampf(side_speed * 2.15 * (1.0 + charge * 0.35), -15.5, 15.5)
	return side * mag

## Deslocamento lateral de uma aceleracao constante sob o damping da bola:
## a/d * (T - K), K = (1-exp(-d*T))/d. Substitui a aproximacao 0.5*a*T^2.
func _curve_displacement(curve: Vector3, flight_t: float) -> Vector3:
	var d := 0.25 + float(ProjectSettings.get_setting("physics/3d/default_linear_damp", 0.1))
	d = maxf(d, 0.001)
	var k := (1.0 - exp(-d * flight_t)) / d
	return curve * ((flight_t - k) / d)

## Fonte unica para o lancamento real e a previa da mira.
func get_throw_solution(target: Vector3, charge: float) -> Dictionary:
	var origin: Vector3 = _held_mesh.global_position if is_instance_valid(_held_mesh) else global_position + Vector3(0, 1.32, 0.7)
	var airborne := not is_on_floor() and global_position.y > 0.25
	var base_speed := lerpf(THROW_SPEED, POWER_THROW_SPEED, clampf(charge, 0.0, 1.0))
	var run_bonus := _run_momentum * INNER_SPEED * SPRINT_MULT * MOMENTUM_MAX_RATIO
	if airborne:
		base_speed *= 1.12
	var base_damage := 12.0
	if role == Role.INNER:
		base_damage = lerpf(20.0, POWER_THROW_DAMAGE, clampf(charge, 0.0, 1.0))
		if airborne:
			base_damage += 5.0
	var attack := StatsRules.Attack.NORMAL
	if role == Role.OUTER:
		attack = StatsRules.Attack.OUTER
	elif airborne:
		attack = StatsRules.Attack.AIR
	var payload := stat_throw_payload(attack, base_speed + run_bonus, base_damage)
	var nominal_speed: float = float(payload.get("nominal_speed", base_speed + run_bonus))
	var momentum := Vector3.ZERO  # o acumulo substitui a transferencia instantanea
	var curve := compute_throw_curve_accel(target, charge) if role == Role.INNER else Vector3.ZERO
	# Compensa a deriva lateral do Curveball para a mira continuar sendo o alvo.
	# O deslocamento cresce com T^2 e a curva desacelera ao longo do voo.
	var aim_point := target
	if curve.length_squared() > 0.01:
		var flat_dist := Vector2(target.x - origin.x, target.z - origin.z).length()
		var t_est := clampf(flat_dist / maxf(nominal_speed, 1.0), 0.12, 1.8)
		aim_point = target - _curve_displacement(curve, t_est)
		t_est = clampf(origin.distance_to(aim_point) / maxf(nominal_speed, 1.0), 0.12, 1.8)
		aim_point = target - _curve_displacement(curve, t_est)
	var launch_velocity: Vector3 = game.compute_launch_velocity_lead(origin, aim_point, nominal_speed, momentum, _throw_lead_velocity)
	return {"origin": origin, "velocity": launch_velocity, "curve_accel": curve,
		"airborne": airborne, "nominal_speed": nominal_speed,
		"damage": float(payload.get("damage", base_damage)), "attack": attack}

func _try_volley() -> bool:
	if is_knocked() or stat_dodge_active():
		return false
	if role != Role.INNER or not alive or has_ball or game == null:
		return false
	var best_ball: Node = null
	var best_d := VOLLEY_RANGE * VOLLEY_RANGE
	var center := global_position + Vector3(0.0, 1.0, 0.0)
	for b in game.balls:
		if not is_instance_valid(b) or not b.has_method("can_volley_by"):
			continue
		if not b.can_volley_by(self):
			continue
		var d_sq := center.distance_squared_to(b.global_position)
		if d_sq <= best_d:
			best_d = d_sq
			best_ball = b
	if best_ball == null:
		return false
	var origin: Vector3 = best_ball.global_position
	var target_pt: Vector3 = Vector3(aim_target.x, 1.0, aim_target.z)
	var lead_target = null
	if not is_human:
		lead_target = game.get_nearest_enemy(self)
		if lead_target != null and is_instance_valid(lead_target):
			target_pt = lead_target.global_position + Vector3(0.0, 1.0, 0.0)
	var lead_vel := Vector3.ZERO
	if lead_target != null and is_instance_valid(lead_target):
		lead_vel = lead_target.velocity
	var payload := stat_volley_payload()
	# Regra aprovada: o voleio sai sempre a 2x a velocidade da bola que chega.
	# O Sky Counter tem o proprio caminho sky_release_volley e nao passa por aqui.
	var volley_speed := maxf(best_ball.linear_velocity.length() * 2.0, 1.0)
	var launch_vel: Vector3 = game.compute_launch_velocity_lead(origin, target_pt,
		volley_speed, Vector3.ZERO, lead_vel)
	var volley_damage: float = float(payload.damage)
	best_ball.launch_volley(origin, launch_vel, self, volley_damage)
	var bus := _hud_bus()
	if bus: bus.volley_released(self, best_ball, volley_damage)
	_throw_phase = 2
	_throw_timer = 0.16
	throw_cd = 0.30
	_catch_pulse = 1.0
	game.play_sfx("volley")
	if game.has_method("on_volley_executed"):
		game.on_volley_executed(self, best_ball)
	return true

func request_sky_jump() -> bool:
	if sky_counter == null or is_knocked() or stat_dodge_active():
		return false
	return bool(sky_counter.request_jump())


func request_sky_strike() -> bool:
	if sky_counter == null or is_knocked() or stat_dodge_active():
		return false
	return bool(sky_counter.request_strike())


## Tapa / Parry (custa 1 carga de especial): inicia o Sky Counter e eleva a bola.
func request_parry() -> bool:
	if is_knocked() or stat_dodge_active():
		return false
	if not alive or role != Role.INNER or not game or not game.is_playing():
		return false
	if sky_counter != null and sky_counter.is_active():
		return false
	var charges_before := special_points
	var reason := ""
	if has_ball:
		reason = "has_ball"
	elif parry_cd > 0.0:
		reason = "cooldown"
	elif special_points < PARRY_COST:
		reason = "no_charge"
	if not reason.is_empty():
		var bus := _hud_bus()
		if bus: bus.parry_attempted(self, false, reason, charges_before, charges_before)
		return false
	special_points -= PARRY_COST
	if not is_human:
		ai_parry_count += 1
	parry_timer = PARRY_WINDOW
	parry_cd = PARRY_COOLDOWN
	_catch_pulse = 1.0
	if sky_counter != null:
		sky_counter.begin_armed()
	if game.has_method("on_player_ball_changed"):
		game.on_player_ball_changed(self)
	var bus_ok := _hud_bus()
	if bus_ok: bus_ok.parry_attempted(self, true, "", charges_before, special_points)
	return true

func execute_parry(ball: Node) -> void:
	if is_knocked() or stat_dodge_active():
		return
	if not alive or role != Role.INNER or ball == null or not is_instance_valid(ball):
		return
	if ball.get("_clash_active") == true or ball.get("_clash_pending") == true:
		return
	parry_timer = 0.0
	_catch_pulse = 1.0
	# |v_in| é registrado ANTES de qualquer alteração física e nunca recalculado.
	var in_speed: float = ball.linear_velocity.length()
	if sky_counter == null or not sky_counter.begin_lift(ball, in_speed):
		return
	game.play_sfx("parry")
	var bus := _hud_bus()
	if bus: bus.parry_contact(self, ball, ball.damage)
	if is_human and game.has_method("on_camera_event"):
		game.on_camera_event("parry", 1.0, {"position": ball.global_position})

## Tapa por alcance: procura bola inimiga dentro de PARRY_RANGE, no arco frontal,
## com linha de visão livre, e rebate antes do contato com o corpo.
func _try_parry_scan() -> void:
	if game == null or has_ball or not game.is_playing() or stat_dodge_active():
		return
	var chest := global_position + Vector3(0.0, 1.0, 0.0)
	var facing := Vector3.ZERO
	if is_human:
		facing = Vector3(aim_target.x - global_position.x, 0.0, aim_target.z - global_position.z)
	else:
		var enemy = game.get_nearest_enemy(self)
		if enemy != null:
			facing = Vector3(enemy.global_position.x - global_position.x, 0.0, enemy.global_position.z - global_position.z)
	if facing.length_squared() < 0.01:
		facing = Vector3(sin(visual.rotation.y), 0.0, cos(visual.rotation.y))
	facing = facing.normalized()
	var best: Node = null
	var best_d := PARRY_RANGE * PARRY_RANGE
	for b in game.balls:
		if not is_instance_valid(b) or not b.has_method("is_flying") or not b.is_flying():
			continue
		if b.team == team:
			continue
		if b.get("_clash_active") == true or b.get("_clash_pending") == true:
			continue
		var to_ball: Vector3 = b.global_position - chest
		if to_ball.length_squared() > best_d:
			continue
		var flat := Vector3(to_ball.x, 0.0, to_ball.z)
		if flat.length_squared() < 0.0001:
			continue
		if flat.normalized().dot(facing) < -0.1:
			continue
		if _parry_ray_query == null:
			_parry_ray_query = PhysicsRayQueryParameters3D.new()
			_parry_ray_query.collision_mask = 1
			_parry_ray_query.collide_with_areas = false
			_parry_ray_query.collide_with_bodies = true
		var world := get_world_3d()
		if world == null or world.direct_space_state == null:
			continue
		_parry_ray_query.from = chest
		_parry_ray_query.to = b.global_position
		if not world.direct_space_state.intersect_ray(_parry_ray_query).is_empty():
			continue
		best_d = to_ball.length_squared()
		best = b
	if best != null:
		execute_parry(best)

func request_catch() -> void:
	if is_knocked() or stat_dodge_active():
		return
	if not is_human or not alive or role != Role.INNER or not game or not game.is_playing():
		return
	if has_ball or catch_cd > 0.0:
		return
	catch_timer = CATCH_WINDOW
	catch_cd = CATCH_COOLDOWN
	_catch_pending = true
	catch_attempt_feedback()
	var bus := _hud_bus()
	if bus: bus.capture_attempted(self, CATCH_WINDOW)

func catch_attempt_feedback() -> void:
	_catch_pulse = 1.0

func request_pass() -> void:
	if is_knocked() or stat_dodge_active():
		return
	if not is_human or not alive or not has_ball or not game or not game.is_playing():
		return
	if _throw_phase != 0:
		return
	var target = game.get_nearest_teammate(self)
	if target == null:
		return
	_launch_pass(target)

func request_special() -> void:
	if is_knocked() or stat_dodge_active():
		return
	if not is_human or not alive or role != Role.INNER or not game or not game.is_playing():
		return
	if special_points >= SPECIAL_MAX and has_ball:
		game.try_special(self)

func _find_volley_ball() -> Node:
	if game == null:
		return null
	var center := global_position + Vector3(0.0, 1.0, 0.0)
	var best: Node = null
	var best_d := VOLLEY_RANGE * VOLLEY_RANGE
	for b in game.balls:
		if not is_instance_valid(b) or not b.has_method("can_volley_by"):
			continue
		if not b.can_volley_by(self):
			continue
		var d := center.distance_squared_to(b.global_position)
		if d <= best_d:
			best_d = d
			best = b
	return best

func _ai_update(delta: float) -> void:
	_ai_timer -= delta
	if _ai_timer > 0.0:
		return
	_ai_timer = randf_range(0.09, 0.16)
	if role == Role.INNER:
		_ai_inner_think()
	else:
		_ai_outer_think()

func _ai_inner_think() -> void:
	if not alive or not game:
		_ai_dir = Vector3.ZERO
		return
	if has_ball:
		var enemy = _pick_throw_target()
		_ai_target = enemy
		if enemy:
			var to_enemy: Vector3 = enemy.global_position - global_position
			to_enemy.y = 0.0
			var d := to_enemy.length()
			var dir := to_enemy.normalized() if d > 0.01 else Vector3.ZERO
			var side := Vector3(-dir.z, 0, dir.x)
			if d > 10.0:
				_ai_dir = dir
			elif d < 5.0:
				_ai_dir = -dir * 0.8 + side * _ai_strafe * 0.5
			else:
				_ai_dir = side * _ai_strafe * 0.8
			if randf() < 0.04:
				_ai_strafe *= -1.0
			# Passe intencional sob pressao: procura um interno livre em vez
			# de arriscar o arremesso com o inimigo colado.
			if _outer_pass_cd <= 0.0 and _throw_phase == 0 and d < 4.5 and randf() < 0.10:
				var mate = null
				var mate_d := 1e9
				for m in game.inner_team[team]:
					if m == self or not is_instance_valid(m) or not m.alive or m.has_ball:
						continue
					var md: float = global_position.distance_squared_to(m.global_position)
					if md < mate_d:
						mate_d = md
						mate = m
				if mate != null:
					_launch_pass(mate)
					_outer_pass_cd = 2.2
					return
			if special_points >= SPECIAL_MAX and has_ball:
				game.try_special(self)
			elif _ai_throw_cd <= 0.0 and _throw_phase == 0:
				_begin_ai_throw(enemy, 20.0)
		else:
			_ai_dir = Vector3.ZERO
	else:
		var ball = game.get_nearest_pickable_ball(global_position, self)
		var pursue := true
		if ball != null and game.has_method("inner_should_pursue"):
			pursue = bool(game.inner_should_pursue(self, ball))
		if ball and pursue:
			var to_ball: Vector3 = ball.global_position - global_position
			to_ball.y = 0.0
			_ai_dir = to_ball.normalized() if to_ball.length_squared() > 0.001 else Vector3.ZERO
		else:
			# Bola ja tem dono de perseguicao: cobre a propria quadra.
			_ai_dir = _patrol_dir()
			_ai_target = game.get_nearest_enemy(self)
	# separação de aliados internos
	for p in game.inner_team[team]:
		if p == self or not is_instance_valid(p) or not p.alive:
			continue
		var diff: Vector3 = global_position - p.global_position
		diff.y = 0.0
		var dist := diff.length()
		if dist > 0.01 and dist < 1.6:
			_ai_dir += diff.normalized() * (1.6 - dist)
	if _ai_dir.length_squared() > 1.0:
		_ai_dir = _ai_dir.normalized()

	# Voleio: intercepta passe aliado ou ricochete do próprio time no ar.
	if not has_ball and _ai_volley_cd <= 0.0 and throw_cd <= 0.0 and _throw_phase == 0:
		if _find_volley_ball() != null:
			var volley_enemy = game.get_nearest_enemy(self)
			if volley_enemy != null and is_instance_valid(volley_enemy) and _try_volley():
				ai_volley_count += 1
				_ai_volley_cd = 1.8
				return

	# Invasão aérea: cruza a linha central no pulo para atacar por cima.
	if is_on_floor() and _ai_jump_cd <= 0.0 and not is_knocked() and game != null:
		var near_center := (team == 0 and global_position.x < (3.0 if has_ball else 2.4)) or (team == 1 and global_position.x > (-3.0 if has_ball else -2.4))
		var enemy_near = game.get_nearest_enemy(self)
		if near_center and enemy_near != null and is_instance_valid(enemy_near):
			var chance := 0.35 if has_ball else 0.12
			if enemy_near.global_position.distance_to(global_position) < 10.0 and randf() < chance:
				_ai_jump_want = true
				var toward: Vector3 = enemy_near.global_position - global_position
				toward.y = 0.0
				if toward.length_squared() > 0.01:
					_ai_invade_dir = toward.normalized()
					_ai_dir = _ai_invade_dir
				_ai_invade = true

func _ai_outer_think() -> void:
	if not alive or not game:
		_ai_dir = Vector3.ZERO
		return
	if has_ball:
		var target = game.get_nearest_enemy(self)
		_ai_target = target
		if _outer_pass_cd <= 0.0 and target:
			var ally = game.get_nearest_teammate(self)
			if ally and randf() < 0.65:
				_launch_pass(ally)
			else:
				_begin_ai_throw(target, 12.0)
			_outer_pass_cd = randf_range(1.4, 2.6)
		_ai_dir = Vector3.ZERO
	else:
		var ball = game.get_nearest_pickable_ball(global_position, self, true)
		if ball:
			_ai_dir = SupportTerritory.direction(global_position, ball.global_position, team)
		else:
			_ai_dir = _patrol_dir() * 0.5
		_ai_target = game.get_nearest_enemy(self)
	# Avoid piling up when two supports cross the same corridor.
	for ally in game.outer_team[team]:
		if ally == self or not is_instance_valid(ally) or not ally.alive:
			continue
		var separation: Vector3 = global_position - ally.global_position
		separation.y = 0.0
		var dist := separation.length()
		if dist > 0.01 and dist < 1.1:
			_ai_dir += separation.normalized() * (1.1 - dist)
	_ai_dir = _ai_dir.limit_length(1.0)

func _patrol_dir() -> Vector3:
	if role == Role.OUTER:
		return SupportTerritory.direction(global_position, _spawn_pos, team) if global_position.distance_to(_spawn_pos) > 0.5 else Vector3.ZERO
	var half_x: float = game.COURT_HX * 0.5
	var center := Vector3(half_x if team == 0 else -half_x, 0.0, _spawn_z)
	var to_center: Vector3 = center - global_position
	to_center.y = 0.0
	return to_center.normalized() if to_center.length() >= 1.0 else Vector3.ZERO

func _has_line_to(e: Node, from: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var q := PhysicsRayQueryParameters3D.create(from, e.global_position + Vector3(0.0, 1.0, 0.0))
	q.collision_mask = 2  # INNER_LAYER
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	return hit.is_empty() or hit.get("collider") == e

func _ally_targets(e: Node) -> bool:
	if game == null:
		return false
	for ally in game.inner_team[team]:
		if ally == self or not is_instance_valid(ally) or not ally.alive:
			continue
		var phase = ally.get("_throw_phase")
		if phase == null or int(phase) != 1:
			continue
		var tt = ally.get("_throw_target")
		if tt is Vector3 and (tt as Vector3).distance_to(e.global_position) < 1.6:
			return true
	return false

## Escolhe alvo por oportunidade real: linha livre, alvo vulneravel e
## coordenacao para nao empilhar varios aliados no mesmo alvo.
func _pick_throw_target() -> Node:
	if game == null:
		return null
	var chest := global_position + Vector3(0.0, 1.0, 0.0)
	var best: Node = null
	var best_score := -INF
	for e in game.inner_team[1 - team]:
		if not is_instance_valid(e) or not e.alive:
			continue
		var ec: Vector3 = e.global_position + Vector3(0.0, 1.0, 0.0)
		var score: float = -chest.distance_to(ec)
		if _has_line_to(e, chest):
			score += 5.0
		if e.get("air_invading") == true:
			score += 3.0
		if e.get("has_ball") == true:
			score += 1.5
		if _ally_targets(e):
			score -= 7.0
		if score > best_score:
			best_score = score
			best = e
	return best if best != null else game.get_nearest_enemy(self)

func _begin_ai_throw(enemy: Node, _dmg: float) -> void:
	if is_knocked() or stat_dodge_active():
		return
	if not has_ball or enemy == null or not is_instance_valid(enemy):
		return
	_throw_hold_active = false
	_throw_charge = 0.0
	_throw_hold_time = 0.0
	var d := global_position.distance_to(enemy.global_position)
	var aim: Vector3 = enemy.global_position + Vector3(0, 1.0, 0)
	_throw_lead_velocity = enemy.velocity
	var err := randf_range(0.3, 1.2)
	aim += Vector3(randf_range(-err, err), 0, randf_range(-err, err))
	_throw_target = aim
	# Approaching the target while winding up lets the AI inherit momentum,
	# exactly like a human sprint-throw.
	_ai_sprint_throw = d > 5.0
	_throw_phase = 1
	_throw_timer = 0.35 if _ai_sprint_throw else 0.30
	_ai_throw_cd = randf_range(1.3, 2.5)
	var bus := _hud_bus()
	if bus: bus.throw_prepared(self, held_ball)

func _release_throw() -> void:
	if is_knocked():
		_throw_phase = 0
		_cancel_throw_charge()
		return
	if not has_ball or held_ball == null or not is_instance_valid(held_ball):
		_throw_phase = 0
		_throw_hold_active = false
		_throw_charge = 0.0
		_throw_hold_time = 0.0
		_ai_dmg_override = 0.0
		return
	var charge := clampf(_throw_charge, 0.0, 1.0)
	var solution := get_throw_solution(_throw_target, charge)
	var origin: Vector3 = solution.origin
	var launch_vel: Vector3 = solution.velocity
	var curve_accel: Vector3 = solution.curve_accel
	var airborne: bool = solution.airborne
	_throw_charge = 0.0
	_throw_hold_active = false
	_throw_hold_time = 0.0
	var is_power := charge >= 0.45
	# O snapshot ofensivo ja carrega STR uma unica vez (curva de carga preservada).
	var dmg: float = float(solution.damage)
	var prof_override: int = 2 if (is_power or (airborne and role == Role.INNER)) else 0 # AttackProfile: 0 NORMAL, 2 POWER
	var released_ball := held_ball
	released_ball.launch(origin, launch_vel, self, team, dmg, false, null, prof_override, curve_accel)
	_run_momentum = 0.0
	var released_profile: int = released_ball.attack_profile
	held_ball = null
	has_ball = false
	if _held_mesh:
		_held_mesh.visible = false
	_throw_phase = 2
	_throw_timer = 0.2
	throw_cd = 0.35
	game.play_sfx("power_throw" if is_power else "throw")
	if is_human and game.has_method("spawn_combat_popup"):
		if is_power:
			game.spawn_combat_popup(origin, "POWER!", Color("#ff8a3d"), 1.05)
		elif curve_accel.length_squared() > 4.0:
			game.spawn_combat_popup(origin, "CURVE!", Color("#62e8ff"), 0.90)
	var bus := _hud_bus()
	if bus: bus.throw_released(self, released_ball, released_profile, dmg, airborne)
	if game.has_method("on_camera_event"):
		game.on_camera_event("throw", clampf(launch_vel.length() / maxf(THROW_SPEED, 0.01), 0.6, 1.65), {
			"position": global_position,
			"airborne": airborne,
			"damage": dmg,
			"power": is_power,
		})
	if game.has_method("on_player_ball_changed"):
		game.on_player_ball_changed(self)
	if not is_human:
		_ai_throw_cd = randf_range(1.4, 2.6)

func _launch_pass(target: Node) -> void:
	if stat_dodge_active() or is_knocked():
		return
	if not has_ball or held_ball == null or not is_instance_valid(held_ball):
		return
	var origin: Vector3 = _held_mesh.global_position if _held_mesh else global_position + Vector3(0, 1.32, 0.7)
	var aim: Vector3 = target.global_position + Vector3(0, 1.0, 0)
	var launch_vel: Vector3 = game.compute_launch_velocity_lead(origin, aim, PASS_SPEED, Vector3.ZERO, target.velocity)
	var passed_ball := held_ball
	passed_ball.launch(origin, launch_vel, self, team, 0.0, true, target)
	held_ball = null
	has_ball = false
	# Um passe cancela o windup: sem isso, o timer antigo arremessava
	# uma segunda bola capturada depois, sem novo input.
	_throw_phase = 0
	_throw_timer = 0.0
	_ai_sprint_throw = false
	_ai_dmg_override = 0.0
	if _held_mesh:
		_held_mesh.visible = false
	throw_cd = 0.3
	game.play_sfx("pass")
	var bus := _hud_bus()
	if bus: bus.pass_launched(self, target, passed_ball)
	if game.has_method("on_player_ball_changed"):
		game.on_player_ball_changed(self)

func catch_ball(ball: Node) -> bool:
	if is_knocked():
		return false
	if not alive or role != Role.INNER or has_ball:
		return false
	if held_ball != null and is_instance_valid(held_ball):
		return false
	if ball == null or not is_instance_valid(ball) or not ball.has_method("capture"):
		return false
	var hp_before := hp
	var charges_before := special_points
	if not ball.capture(self):
		var bus_fail := _hud_bus()
		if bus_fail: bus_fail.capture_rejected(self, "clash")
		return false
	has_ball = true
	held_ball = ball
	special_points = mini(special_points + 1, SPECIAL_MAX)
	catch_timer = 0.0
	catch_cd = CATCH_COOLDOWN
	_catch_pending = false
	_catch_pulse = 1.0
	if _held_mesh:
		_held_mesh.visible = true
	_held_pop = 1.0
	var bus := _hud_bus()
	if bus: bus.capture_confirmed(self, ball, hp_before, hp, charges_before, special_points)
	game.play_sfx("catch")
	if game.has_method("on_camera_event"):
		game.on_camera_event("catch", 0.8, {"position": global_position})
	if game.has_method("on_player_ball_changed"):
		game.on_player_ball_changed(self)
	return true

func receive_pass(ball: Node) -> bool:
	if is_knocked():
		return false
	if not alive or has_ball or (held_ball != null and is_instance_valid(held_ball)):
		var bus_fail := _hud_bus()
		if bus_fail: bus_fail.pass_rejected(self, ball, "unavailable")
		return false
	if ball == null or not is_instance_valid(ball) or not ball.has_method("capture"):
		var bus_invalid := _hud_bus()
		if bus_invalid: bus_invalid.pass_rejected(self, ball, "invalid_ball")
		return false
	if not ball.capture(self):
		var bus_clash := _hud_bus()
		if bus_clash: bus_clash.pass_rejected(self, ball, "clash")
		return false
	has_ball = true
	held_ball = ball
	catch_timer = 0.0
	parry_timer = 0.0
	if _held_mesh:
		_held_mesh.visible = true
	_held_pop = 1.0
	var bus := _hud_bus()
	if bus: bus.pass_received(self, ball)
	if is_human and game and game.has_method("on_camera_event"):
		game.on_camera_event("catch", 0.5, {"position": global_position})
	if game and game.has_method("on_player_ball_changed"):
		game.on_player_ball_changed(self)
	return true

func take_damage(amount: float, source: Node = null, ball: Node = null, impact_impulse: Vector3 = Vector3.ZERO) -> void:
	if role != Role.INNER or not alive:
		return
	var hp_before := hp
	hp = maxf(0.0, hp - amount)
	_hit_flash_timer = 0.14
	if _mummy_ap != null:
		_mummy_hit_timer = 0.8
	if amount > 0.0:
		var bus := _hud_bus()
		if bus: bus.damage_applied(self, hp_before, hp, hp_before - hp, source, ball)
	if hp <= 0.0:
		knock_out(impact_impulse)

func is_knocked() -> bool:
	return _knockback_vel.length_squared() > 0.01 or _airborne_knockback or _knockdown_timer > 0.0

func apply_knockback(impulse: Vector3, chain: Dictionary = {}, damage: float = 0.0, impact_speed: float = 0.0) -> void:
	if not alive:
		return
	var horizontal := Vector3(impulse.x, 0.0, impulse.z).limit_length(KNOCKBACK_MAX)
	if horizontal.length_squared() <= 0.01:
		return
	_knockback_damage = maxf(_knockback_damage, damage)
	_run_momentum = 0.0
	# Nenhuma acao durante o atropelamento: cancela windup, defesa e captura.
	_throw_phase = 0
	_throw_timer = 0.0
	_cancel_throw_charge()
	if sky_counter != null:
		sky_counter.cancel("knockback")
	if dodge != null:
		dodge.cancel_all(true)
	_ai_jump_want = false
	_catch_pending = false
	catch_timer = 0.0
	parry_timer = 0.0
	# Um impacto direto novo nao apaga a cadeia enquanto o corpo ainda desliza:
	# isso evita reempurrar um aliado ja visitado (auditoria KNB-004).
	if chain.is_empty():
		if _knockback_vel.length_squared() <= 0.01:
			_knockback_chain = {}
	else:
		_knockback_chain = chain
	_knockback_chain[get_instance_id()] = true
	_knockback_vel = (_knockback_vel + horizontal).limit_length(KNOCKBACK_MAX)
	sprinting = false
	# O arco vertical preserva a resposta aprovada do impacto: usa a velocidade
	# real de contato, nao o impulso horizontal (que agora vem do StatsDefense).
	var arc_speed := impact_speed if impact_speed > 0.0 else horizontal.length() / 0.52
	if arc_speed >= AIRBORNE_IMPACT_THRESHOLD:
		# Bola muito rapida: arco diagonal de verdade, com colisao normal.
		velocity.y = maxf(velocity.y, clampf(arc_speed * 0.26, 8.0, 24.0))
		_airborne_knockback = true
		_knockdown_recovery = clampf(KNOCKDOWN_BASE + horizontal.length() * KNOCKDOWN_PER_IMPULSE, KNOCKDOWN_BASE, KNOCKDOWN_MAX)
	elif is_on_floor() and horizontal.length() > 3.0:
		velocity.y = maxf(velocity.y, minf(horizontal.length() * KNOCKBACK_LIFT_RATIO, 3.4))

## Corpo em knockback que colide com aliado transfere impulso (65%) usando a
## velocidade relativa dos dois. Dano de 1/4 entre aliados; energia conservada
## por padrao (o doador perde o que transfere), com modo explosivo opcional.
func _transfer_chain_contacts() -> void:
	if _knockback_chain.is_empty() or _knockback_vel.length_squared() <= 0.01:
		return
	for i in range(get_slide_collision_count()):
		var c := get_slide_collision(i)
		var other = c.get_collider()
		if not is_instance_valid(other) or not other.has_method("apply_knockback") or not other.alive:
			continue
		if other.team != team:
			continue
		var n := c.get_normal()
		n.y = 0.0
		if n.length_squared() < 0.01:
			continue
		n = n.normalized()
		var other_v := Vector3.ZERO
		if other is CharacterBody3D:
			other_v = Vector3((other as CharacterBody3D).velocity.x, 0.0, (other as CharacterBody3D).velocity.z)
		var dir := -n
		var closing := maxf(0.0, (_knockback_vel - other_v).dot(dir))
		var transferred := closing * KNOCKBACK_CHAIN_TRANSFER
		if transferred < KNOCKBACK_CHAIN_MIN:
			continue
		if _knockback_chain.has(other.get_instance_id()):
			continue
		var conserve := true
		if game != null and "knockback_energy_conservation" in game:
			conserve = bool(game.knockback_energy_conservation)
		var applied := transferred
		if conserve:
			applied = minf(transferred, maxf(0.0, _knockback_vel.dot(dir)))
		if applied < KNOCKBACK_CHAIN_MIN:
			continue
		if conserve:
			_knockback_vel -= dir * applied
		var ally_damage := _knockback_damage * 0.25
		other.apply_knockback(dir * applied, _knockback_chain, ally_damage)
		if ally_damage > 0.0 and int(other.get("role")) == 0:
			other.take_damage(ally_damage, self, null, dir * applied)
		# Um choque em cadeia tambem sacode a camera quando acontece perto do
		# humano ou quando o shake para eventos nao-humanos esta ligado.
		if game != null and game.has_method("on_camera_event") \
				and game.has_method("_is_camera_near") and bool(game._is_camera_near(other)):
			game.on_camera_event("hit", clampf(applied / 16.0, 0.35, 1.1), {"position": other.global_position})

func knock_out(impact_impulse: Vector3 = Vector3.ZERO) -> void:
	if not alive:
		return
	alive = false
	if stats_runtime != null and stats_runtime.is_valid():
		stats_runtime.mark_ko()
	_cancel_throw_charge()
	if sky_counter != null:
		sky_counter.cancel("ko")
	hp = 0.0
	if has_ball and held_ball and is_instance_valid(held_ball):
		held_ball.drop_from_player(self)
	has_ball = false
	held_ball = null
	collision_layer = 0
	_knockback_vel = Vector3.ZERO
	_knockback_chain = {}
	_run_momentum = 0.0
	# Blast KO: o corpo sai voando de verdade; sem colisao, so apresentacao.
	var flight_dir := Vector3(impact_impulse.x, 0.0, impact_impulse.z)
	if flight_dir.length_squared() > 0.01:
		var flight_speed := clampf(flight_dir.length() * 2.2, 18.0, 48.0)
		velocity = flight_dir.normalized() * flight_speed + Vector3.UP * clampf(flight_speed * 0.55, 14.0, 26.0)
		collision_mask = 0
		_ko_flight_left = KO_FLIGHT_TIME
	else:
		velocity = Vector3.ZERO
	_throw_phase = 0
	catch_timer = 0.0
	parry_timer = 0.0
	air_invading = false
	if dodge != null:
		dodge.cancel_all(true)
	if _mummy_ap != null and _mummy_dead != "":
		_mummy_result = ""
		_mummy_anim = ""
		var dead_anim := _mummy_ap.get_animation(_mummy_dead)
		if dead_anim:
			dead_anim.loop_mode = Animation.LOOP_NONE
		_mummy_ap.speed_scale = 1.0
		_mummy_ap.play(_mummy_dead)
	if _marker_top:
		_set_marker_visible(false)
	if _held_mesh:
		_held_mesh.visible = false
	if _ko_tween != null and _ko_tween.is_valid():
		_ko_tween.kill()
	if _mummy_ap == null and _ko_flight_left <= 0.0:
		_ko_tween = create_tween()
		_ko_tween.set_parallel(true)
		_ko_tween.tween_property(visual, "rotation:z", 1.5 if team == 0 else -1.5, 0.35)
		_ko_tween.tween_property(visual, "position:y", -0.2, 0.4)
	_catch_pending = false
	var bus := _hud_bus()
	if bus: bus.knockout(self)
	game.play_sfx("hit")
	game.on_inner_knocked_out(self)

func _step_ko_flight(delta: float) -> void:
	if _ko_flight_left <= 0.0:
		return
	var step := minf(delta, _ko_flight_left)
	_ko_flight_left = maxf(0.0, _ko_flight_left - step)
	velocity.y -= KO_FLIGHT_GRAVITY * step
	move_and_collide(velocity * step)
	if visual:
		visual.rotate_object_local(Vector3.RIGHT, 6.0 * step)
		visual.rotate_object_local(Vector3.BACK, 3.5 * step)
	if _ko_flight_left <= 0.0:
		velocity = Vector3.ZERO
		visible = false

func _predict_ball_pos(b: Node, t: float) -> Vector3:
	# Mesma fisica do RigidBody da bola: gravity_scale 0.5 e damp combinado.
	var d := 0.25 + float(ProjectSettings.get_setting("physics/3d/default_linear_damp", 0.1))
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * 0.5
	var k := (1.0 - exp(-d * t)) / d
	var p0: Vector3 = b.global_position
	var v0: Vector3 = b.linear_velocity
	return Vector3(
		p0.x + v0.x * k,
		p0.y + (v0.y + g / d) * k - (g / d) * t,
		p0.z + v0.z * k
	)

## Tempo ate a bola cruzar o volume do personagem, ou -1 se passar longe.
## Considera altura, gravidade, amortecimento e o movimento da bola em 3D.
func _ball_threat_time(b: Node) -> float:
	var px := global_position.x
	var pz := global_position.z
	var step := 1.0 / 60.0
	for i in range(1, 34):  # ate 0.55 s
		var t := float(i) * step
		var q := _predict_ball_pos(b, t)
		var flat := Vector2(q.x - px, q.z - pz)
		# Volume real do corpo: raio 0.45 + bola 0.28, altura 0..1.9.
		# Bola passando acima disso nao e ameaca.
		if flat.length() <= 0.72 and q.y >= -0.10 and q.y <= 1.90:
			return t
	return -1.0

func _has_los_to_point(p: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 1.0, 0.0), p)
	q.collision_mask = 1  # geometria do mundo
	q.exclude = [get_rid()]
	return space.intersect_ray(q).is_empty()

func _try_catch_scan_ai() -> void:
	if is_human or not alive or not game or not game.is_playing() or stat_dodge_active() or is_knocked():
		return
	if has_ball or dodge == null or dodge.reaction_blocked():
		return
	# O cooldown de captura nao pode bloquear tapa/esquiva: ele so vale
	# para o ramo de captura, verificado abaixo.
	# 1) Classifica todas as bolas inimigas que realmente vao acertar o corpo.
	var threat_ball: Node = null
	var threat_t := INF
	for b in game.balls:
		if not is_instance_valid(b) or not b.is_flying() or b.team == team:
			continue
		if b.get("is_pass"):
			continue
		if dodge.is_reacted_ball(b):
			continue
		var v: Vector3 = b.linear_velocity
		if v.length() < 8.0:
			continue
		# So conta bola que se aproxima do corpo; bola se afastando nao e ameaca.
		var to_body: Vector3 = (global_position + Vector3(0.0, 1.0, 0.0)) - b.global_position
		if to_body.dot(v) <= 0.0:
			continue
		var t := _ball_threat_time(b)
		# Abaixo de 0.10 s nao ha reacao plausivel; ignora e olha a proxima.
		if t >= 0.10 and t < threat_t:
			threat_t = t
			threat_ball = b
	if threat_ball == null:
		return
	var facing := Vector3.ZERO
	var nearest_enemy = game.get_nearest_enemy(self)
	if nearest_enemy != null and is_instance_valid(nearest_enemy):
		facing = nearest_enemy.global_position - global_position
		facing.y = 0.0
		if facing.length_squared() > 0.0001:
			facing = facing.normalized()
	# 2) Decide uma vez, do mais urgente para o menos urgente.
	var predicted := _predict_ball_pos(threat_ball, threat_t)
	var flat_to: Vector3 = threat_ball.global_position - global_position
	flat_to.y = 0.0
	var frontal: bool = facing.length_squared() < 0.01 or (flat_to.length_squared() > 0.0001 and flat_to.normalized().dot(facing) > -0.1)
	var has_los: bool = _has_los_to_point(predicted)
	dodge.mark_reacted(threat_ball)
	if frontal and has_los and threat_t <= PARRY_WINDOW and special_points >= PARRY_COST and parry_cd <= 0.0 and randf() < 0.55:
		if request_parry():
			return
	if threat_t <= CATCH_WINDOW and catch_cd <= 0.0 and randf() < _catch_skill:
		catch_timer = CATCH_WINDOW
		catch_cd = CATCH_COOLDOWN
		_catch_pending = true
		catch_attempt_feedback()
		var bus := _hud_bus()
		if bus: bus.capture_attempted(self, CATCH_WINDOW)
		return
	if threat_t <= 0.40 and randf() < 0.35:
		var vel: Vector3 = threat_ball.linear_velocity
		var side := Vector3(-vel.z, 0, vel.x).normalized()
		var closest := _predict_ball_pos(threat_ball, threat_t)
		if (global_position - closest).dot(side) < 0.0:
			side = -side
		var away := Vector3(global_position.x - closest.x, 0, global_position.z - closest.z)
		if away.length_squared() > 0.0001:
			away = away.normalized()
		var d_dir := (side + away * 0.4).normalized()
		if _mummy_ap != null:
			dodge.start_mummy(d_dir)
		else:
			dodge.begin_block(d_dir)

func _update_marker() -> void:
	if _marker_top:
		_marker_top.visible = is_human and alive
		_marker_top.position.y = 2.02 + sin(Time.get_ticks_msec() * 0.004) * 0.04
	if _marker_floor:
		_marker_floor.visible = is_human and alive


func _exit_tree() -> void:
	if dodge != null:
		dodge.clear()


