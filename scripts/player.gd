extends CharacterBody3D

const SupportTerritory = preload("res://scripts/support_territory.gd")
const BallScript = preload("res://scripts/ball.gd")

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
const HUMAN_DODGE_DURATION := 0.2
const HUMAN_DODGE_SPEED := 8.8
const GRAVITY := 26.0
const JUMP_VELOCITY := 9.2
const MOMENTUM_TRANSFER := 0.35
const CATCH_WINDOW := 0.28
const CATCH_COOLDOWN := 0.45
const PARRY_WINDOW := 0.24
const PARRY_COOLDOWN := 0.55
const PARRY_COST := 1
const PARRY_RANGE := 1.35
const VOLLEY_RANGE := 2.35
const VOLLEY_SPEED := 27.5
const AIR_INVASION_DEPTH := 2.8
const AIR_RETURN_SPEED := 10.5
const AREA_EPS := 0.002
const THROW_SPEED := 22.0
const PASS_SPEED := 16.0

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
var _mummy_dash_active := false
var _mummy_dash_dir := Vector3.ZERO
var _mummy_dash_speed := 0.0
var _mummy_dash_elapsed := 0.0
var _mummy_dash_reappeared := false
var _mummy_dash_lean := 0.0
var _human_dodge_active := false
var _human_dodge_dir := Vector3.ZERO
var _human_dodge_timer := 0.0

var _throw_phase := 0 # 0 none, 1 windup, 2 follow
var _throw_timer := 0.0
var _throw_target := Vector3.ZERO
var _ai_dmg_override := 0.0

var _ai_timer := 0.0
var _ai_dir := Vector3.ZERO
var _ai_target: Node = null
var _ai_throw_cd := 1.0
var _ai_strafe := 1.0
## Preparacao ofensiva: corre para o alvo durante o windup para herdar
## momentum, em vez de frear para 25%.
var _ai_sprint_throw := false
var _ai_dodge_timer := 0.0
var _ai_dodge_dir := Vector3.ZERO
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


func _hud_bus() -> Node:
	if game == null or not is_instance_valid(game):
		return null
	return game.get("hud_events")

func reset_for_match(spawn: Vector3) -> void:
	if _ko_tween != null and _ko_tween.is_valid():
		_ko_tween.kill()
	_ko_tween = null

	_spawn_pos = spawn
	_spawn_z = spawn.z
	global_position = spawn
	velocity = Vector3.ZERO
	alive = true
	hp = INNER_HP if role == Role.INNER else 0.0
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
	_ai_dmg_override = 0.0
	_ai_sprint_throw = false
	_ai_timer = 0.0
	_ai_dir = Vector3.ZERO
	_ai_target = null
	_ai_throw_cd = randf_range(0.6, 2.0)
	_ai_dodge_timer = 0.0
	_mummy_dash_active = false
	_mummy_dash_speed = 0.0
	_mummy_dash_elapsed = 0.0
	_mummy_dash_reappeared = false
	_mummy_dash_lean = 0.0
	_human_dodge_active = false
	_human_dodge_dir = Vector3.ZERO
	_human_dodge_timer = 0.0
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
	if _marker_top:
		_set_marker_visible(is_human and alive)

func _set_marker_visible(value: bool) -> void:
	if _marker_top:
		_marker_top.visible = value
	if _marker_floor:
		_marker_floor.visible = value

func _physics_process(delta: float) -> void:
	if not alive:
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
	if _ai_dodge_timer > 0.0:
		_ai_dodge_timer = maxf(0.0, _ai_dodge_timer - delta)
	if _human_dodge_active:
		_human_dodge_timer -= delta
		if _human_dodge_timer <= 0.0:
			_human_dodge_active = false
	if _outer_pass_cd > 0.0:
		_outer_pass_cd = maxf(0.0, _outer_pass_cd - delta)
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
	if _mummy_hit_timer > 0.0:
		_mummy_hit_timer = maxf(0.0, _mummy_hit_timer - delta)
	if _catch_pulse > 0.0:
		_catch_pulse = maxf(0.0, _catch_pulse - delta * 3.6)

	if _mummy_dash_active:
		_update_mummy_dash(delta)

	# IA: pulo/invasão aérea e cooldowns das novas ações.
	if not is_human and role == Role.INNER and game != null and game.is_playing():
		if _ai_jump_cd > 0.0:
			_ai_jump_cd = maxf(0.0, _ai_jump_cd - delta)
		if _ai_volley_cd > 0.0:
			_ai_volley_cd = maxf(0.0, _ai_volley_cd - delta)
		if _ai_jump_want and is_on_floor() and _ai_jump_cd <= 0.0:
			velocity.y = JUMP_VELOCITY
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

	if _throw_phase == 1:
		_throw_timer -= delta
		if is_human and game:
			var aim: Vector3 = game.aim_point
			_throw_target = Vector3(aim.x, 1.0, aim.z)
		if _throw_timer <= 0.0:
			_release_throw()
	elif _throw_phase == 2:
		_throw_timer -= delta
		if _throw_timer <= 0.0:
			_throw_phase = 0

	var move_dir := Vector3.ZERO
	var speed := INNER_SPEED if role == Role.INNER else OUTER_SPEED
	sprinting = false

	if game != null and game.is_playing():
		if is_human:
			move_dir = _human_input_dir()
			aim_target = game.aim_point
			if move_dir.length_squared() > 0.01 and (Input.is_key_pressed(KEY_SHIFT) or debug_sprint):
				speed *= 1.45
				sprinting = true
			if _human_dodge_active:
				move_dir = _human_dodge_dir
				speed = HUMAN_DODGE_SPEED
				sprinting = true
		else:
			_ai_update(delta)
			move_dir = _ai_dir
			if _ai_dodge_timer > 0.0:
				move_dir = _ai_dodge_dir
				speed *= 1.25
			if _throw_phase == 1:
				if _ai_sprint_throw:
					# mesma regra do jogador: correr acelera o arremesso
					var to_throw := Vector3(_throw_target.x - global_position.x, 0.0, _throw_target.z - global_position.z)
					if to_throw.length_squared() > 0.04:
						move_dir = to_throw.normalized()
					speed = INNER_SPEED * 1.45
					sprinting = true
				else:
					speed *= 0.55
			if _ai_invade and not is_on_floor():
				move_dir = _ai_invade_dir
			if _mummy_dash_active:
				move_dir = _mummy_dash_dir
				speed = _mummy_dash_speed
		if not has_ball:
			_try_pickup()
		if role == Role.INNER:
			_try_catch_scan_ai()
	else:
		move_dir = Vector3.ZERO

	# Retorno territorial por locomoção: não altera o transform. Aplica
	# velocidade na direção da própria quadra e deixa o CharacterBody mover.
	if role == Role.INNER and is_on_floor() and _is_crossed_center() and not _mummy_dash_active and not _human_dodge_active:
		var home_x := 0.7 if team == 0 else -0.7
		move_dir = Vector3(signf(home_x - global_position.x), 0.0, 0.0)
		speed = AIR_RETURN_SPEED

	# Tapa por alcance: rebate uma bola inimiga antes de ela acertar o corpo.
	if role == Role.INNER and not has_ball and parry_timer > 0.0 and game != null and game.is_playing():
		_try_parry_scan()

	if move_dir.length_squared() > 1.0:
		move_dir = move_dir.normalized()
	# Pulo e combate aéreo para o jogador humano interno
	if is_human and role == Role.INNER and game != null and game.is_playing():
		if is_on_floor() and Input.is_key_pressed(KEY_SPACE):
			velocity.y = JUMP_VELOCITY
			if game.has_method("on_camera_event"):
				game.on_camera_event("jump", 0.6)

	var tx := move_dir.x * speed + _knockback_vel.x
	var tz := move_dir.z * speed + _knockback_vel.z
	_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, 24.0 * delta)
	if _mummy_dash_active:
		velocity.x = _mummy_dash_dir.x * _mummy_dash_speed
		velocity.z = _mummy_dash_dir.z * _mummy_dash_speed
	elif _human_dodge_active:
		velocity.x = _human_dodge_dir.x * HUMAN_DODGE_SPEED
		velocity.z = _human_dodge_dir.z * HUMAN_DODGE_SPEED
	else:
		velocity.x = move_toward(velocity.x, tx, ACCEL * delta)
		velocity.z = move_toward(velocity.z, tz, ACCEL * delta)
	velocity.y -= GRAVITY * delta

	var fall_speed := absf(velocity.y)
	_constrain_velocity(delta)
	move_and_slide()
	_update_territory()
	var grounded_now := is_on_floor()
	if is_human and _camera_airborne and grounded_now and game != null and game.has_method("on_camera_event"):
		game.on_camera_event("land", clampf(fall_speed / 9.2, 0.35, 1.2), {"position": global_position})
	_camera_airborne = not grounded_now

	# orientação
	var look_dir := Vector3.ZERO
	if _mummy_dash_active:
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
			charge = wind
			twist_val = wind * 1.4
			smear_val = wind * 0.42
			held_scale = Vector3(1.0 + 0.22 * wind, 1.0 - 0.30 * wind, 1.0 + 0.22 * wind) * pop
			held_pos.z -= 0.18 * wind
			held_pos.y += 0.08 * wind
			_held_mesh.rotation.y += delta * (3.0 + 18.0 * wind)
			_held_mesh.rotation.x += delta * (2.0 + 10.0 * wind)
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
	if _mummy_dash_active:
		_mummy_play(_mummy_idle, 1.0, true)
		return
	# Esquiva não tem clipe próprio: fica no idle; o deslocamento/efeito visual faz a esquiva.
	if _ai_dodge_timer > 0.0:
		_mummy_play(_mummy_idle, 1.0, true)
		return
	if _throw_phase != 0:
		_mummy_play(_mummy_throw, 5.0, false)
		return
	if speed > 0.25:
		_mummy_play(_mummy_run, 1.25, true)
	else:
		_mummy_play(_mummy_idle, 1.0, true)

func _start_mummy_dash() -> void:
	if _mummy_ap == null or _mummy_model == null or not alive or _mummy_dash_active:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var cam_right := Vector3.RIGHT
	if cam != null:
		cam_right = cam.global_basis.x
	cam_right.y = 0.0
	if cam_right.length_squared() < 0.001:
		cam_right = Vector3.RIGHT
	else:
		cam_right = cam_right.normalized()
	var preferred := _ai_dodge_dir
	if preferred.length_squared() < 0.001:
		preferred = -cam_right
	var dir := cam_right if preferred.dot(cam_right) >= 0.0 else -cam_right
	var test := global_position + dir * 2.1
	var home_x := 0.7 if team == 0 else -0.7
	var crossed := (team == 0 and test.x < home_x) or (team == 1 and test.x > home_x)
	if crossed:
		dir = -dir
	_ai_dodge_dir = dir
	_mummy_dash_dir = dir
	_mummy_dash_speed = 8.8
	_mummy_dash_elapsed = 0.0
	_mummy_dash_reappeared = false
	_mummy_dash_lean = 0.0
	if _mummy_model:
		_mummy_model.rotation = Vector3.ZERO
		_mummy_model.scale = Vector3.ONE
	_mummy_dash_active = true
	if _mummy_model:
		_mummy_model.visible = false
	_spawn_mummy_ghost()

func _spawn_mummy_ghost() -> void:
	if _mummy_model == null or _mummy_ap == null or game == null:
		return
	var ghost := MUMMY_SCENE.instantiate()
	game.add_child(ghost)
	ghost.global_transform = _mummy_model.global_transform
	var gap := ghost.find_children("*", "AnimationPlayer", true, false)
	if gap.size() > 0:
		var ap2 := gap[0] as AnimationPlayer
		var anim := _mummy_ap.current_animation
		if ap2 and anim != "":
			ap2.play(anim)
			ap2.seek(_mummy_ap.current_animation_position, true)
			ap2.pause()
	var mats: Array = []
	for node in ghost.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in range(mi.mesh.get_surface_count()):
			var mat := mi.get_active_material(s)
			if mat is BaseMaterial3D:
				var m2 := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m2.albedo_color = Color(m2.albedo_color.r, m2.albedo_color.g, m2.albedo_color.b, 0.62)
				mi.set_surface_override_material(s, m2)
				mats.append(m2)
	if mats.is_empty():
		ghost.queue_free()
		return
	var set_alpha := func(a: float) -> void:
		for m in mats:
			m.albedo_color.a = a
	var tw := ghost.create_tween()
	tw.tween_method(set_alpha, 0.62, 0.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(ghost.queue_free)

func _update_mummy_dash(delta: float) -> void:
	if not _mummy_dash_active:
		return
	if not alive:
		_end_mummy_dash(true)
		return
	_mummy_dash_elapsed += delta
	if _mummy_dash_elapsed < 0.20:
		_mummy_dash_speed = maxf(0.0, _mummy_dash_speed * exp(-1.5 * delta))
	else:
		if not _mummy_dash_reappeared:
			_mummy_dash_reappeared = true
			if _mummy_model:
				_mummy_model.visible = true
			for m in _mummy_meshes:
				if m is MeshInstance3D and is_instance_valid(m):
					SmearFX.apply_arrival_settle(m, _mummy_dash_dir, 0.16, 0.50, {
						"streak_up_tilt": 0.0,
						"height_shear": 0.0,
						"shard_drift": 0.18,
					})
		_mummy_dash_speed = maxf(0.0, _mummy_dash_speed * exp(-6.0 * delta) - 12.0 * delta)
	if _mummy_dash_reappeared:
		var brake_ratio := clampf(_mummy_dash_speed / 6.5, 0.0, 1.0)
		var target_lean := -0.18 * brake_ratio
		_mummy_dash_lean = lerpf(_mummy_dash_lean, target_lean, clampf(delta * 18.0, 0.0, 1.0))
		if _mummy_model:
			var visual_yaw: float = visual.rotation.y if visual else 0.0
			var local_dir := (Basis(Vector3.UP, -visual_yaw) * _mummy_dash_dir).normalized()
			_mummy_model.rotation = Vector3(local_dir.z * _mummy_dash_lean, 0.0, -local_dir.x * _mummy_dash_lean)
			var sq := 0.06 * brake_ratio
			_mummy_model.scale = Vector3(1.0 + sq * 0.5, 1.0 - sq, 1.0 + sq * 0.5)
	if _mummy_dash_elapsed >= 0.58 or (_mummy_dash_speed <= 0.05 and _mummy_dash_reappeared):
		_end_mummy_dash(false)

func _end_mummy_dash(immediate: bool) -> void:
	var was_active := _mummy_dash_active
	_mummy_dash_active = false
	_mummy_dash_speed = 0.0
	_mummy_dash_lean = 0.0
	if _mummy_model:
		_mummy_model.visible = true
		if immediate:
			_mummy_model.rotation = Vector3.ZERO
			_mummy_model.scale = Vector3.ONE
		elif was_active:
			var tw := create_tween()
			tw.set_parallel(true)
			tw.tween_property(_mummy_model, "rotation", Vector3.ZERO, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(_mummy_model, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func force_mummy_dash() -> void:
	if _mummy_ap == null or not alive or _mummy_dash_active:
		return
	_ai_dodge_dir = Vector3(-1.0, 0.0, 0.0)
	_start_mummy_dash()

func on_match_result(winner_team: int) -> void:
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
	if block_mesh == null or not is_instance_valid(block_mesh) or block_mesh.mesh == null:
		return
	var dir := p_dir.normalized() if p_dir.length_squared() > 0.0001 else Vector3.RIGHT
	# Smear da bola (preto + laranja): mesma paleta de ball.gd durante a esquiva.
	SmearFX.apply_character_smear(block_mesh, dir, 0.32, 1.6, {
		"stripe_dark": BallScript.SMEAR_BLACK,
		"stripe_light": BallScript.SMEAR_ORANGE,
		"accent_color": BallScript.SMEAR_ORANGE,
		"accent_strength": 0.55,
	})


func request_dodge(p_dir: Vector3) -> bool:
	if not is_human or not alive or game == null or not game.is_playing():
		return false
	if _human_dodge_active or _throw_phase == 1:
		return false
	var flat := Vector3(p_dir.x, 0.0, p_dir.z)
	if flat.length_squared() < 0.01:
		return false
	_human_dodge_dir = flat.normalized()
	_human_dodge_active = true
	_human_dodge_timer = HUMAN_DODGE_DURATION
	sprinting = true
	_begin_dodge_visual(_human_dodge_dir, HUMAN_DODGE_DURATION)
	return true


func request_throw() -> void:
	if not is_human or not alive or not game or not game.is_playing():
		return
	if throw_cd > 0.0 or _throw_phase != 0:
		return
	if not has_ball:
		_try_volley()
		return
	_throw_phase = 1
	_throw_timer = 0.2
	_throw_target = Vector3(aim_target.x, 1.0, aim_target.z)
	var bus := _hud_bus()
	if bus: bus.throw_prepared(self, held_ball)

func _try_volley() -> bool:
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
	if lead_target != null and is_instance_valid(lead_target):
		var flight: float = origin.distance_to(target_pt) / maxf(VOLLEY_SPEED, 1.0)
		target_pt += lead_target.velocity * flight * 0.35
	var momentum := Vector3(velocity.x, 0.0, velocity.z)
	var launch_vel: Vector3 = game.compute_launch_velocity(origin, target_pt, VOLLEY_SPEED, momentum)
	best_ball.launch_volley(origin, launch_vel, self, 26.0)
	var bus := _hud_bus()
	if bus: bus.volley_released(self, best_ball, 26.0)
	_throw_phase = 2
	_throw_timer = 0.16
	throw_cd = 0.30
	_catch_pulse = 1.0
	game.play_sfx("throw")
	if game.has_method("on_volley_executed"):
		game.on_volley_executed(self, best_ball)
	return true

## Tapa / Parry (custa 1 carga de especial): rebate a bola inimiga com velocidade amplificada.
func request_parry() -> bool:
	if not alive or role != Role.INNER or not game or not game.is_playing():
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
	if game.has_method("on_player_ball_changed"):
		game.on_player_ball_changed(self)
	var bus_ok := _hud_bus()
	if bus_ok: bus_ok.parry_attempted(self, true, "", charges_before, special_points)
	return true

func execute_parry(ball: Node) -> void:
	if not alive or role != Role.INNER or ball == null or not is_instance_valid(ball):
		return
	parry_timer = 0.0
	_catch_pulse = 1.0
	var target_pt: Vector3 = Vector3(aim_target.x, 1.0, aim_target.z)
	var enemy = game.get_nearest_enemy(self) if game else null
	var aiming_at_enemy := false
	if not is_human or target_pt.distance_squared_to(global_position) < 0.25:
		if enemy != null and is_instance_valid(enemy):
			target_pt = enemy.global_position + Vector3(0.0, 1.0, 0.0)
			aiming_at_enemy = true
		else:
			target_pt = global_position + Vector3(-8.0 if team == 0 else 8.0, 1.0, 0.0)
	var in_speed: float = ball.linear_velocity.length()
	var parry_spd := clampf(maxf(in_speed * 1.32, 26.5), 26.5, 34.0)
	# Antecipa o alvo e usa a corrida do rebatedor como momentum na direcao
	# da mira: o tapa fica explosivo sem perder a precisao.
	if aiming_at_enemy and enemy != null and is_instance_valid(enemy):
		var flight: float = ball.global_position.distance_to(target_pt) / maxf(parry_spd, 1.0)
		target_pt += enemy.velocity * flight * 0.35
	var momentum := Vector3(velocity.x, 0.0, velocity.z)
	var new_vel: Vector3 = game.compute_launch_velocity(ball.global_position, target_pt, parry_spd, momentum)
	ball.deflect_parry(self, new_vel, 8.0)
	game.play_sfx("catch")
	var bus := _hud_bus()
	if bus: bus.parry_contact(self, ball, ball.damage)
	if is_human and game.has_method("on_camera_event"):
		game.on_camera_event("parry", 1.0, {"position": ball.global_position})

## Tapa por alcance: procura bola inimiga dentro de PARRY_RANGE, no arco frontal,
## com linha de visão livre, e rebate antes do contato com o corpo.
func _try_parry_scan() -> void:
	if game == null or has_ball or not game.is_playing():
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
	if not is_human or not alive or not has_ball or not game or not game.is_playing():
		return
	var target = game.get_nearest_teammate(self)
	if target == null:
		return
	_launch_pass(target)

func request_special() -> void:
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
			if _outer_pass_cd <= 0.0 and d < 4.5 and randf() < 0.10:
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
		if ball:
			var to_ball: Vector3 = ball.global_position - global_position
			to_ball.y = 0.0
			_ai_dir = to_ball.normalized() if to_ball.length_squared() > 0.001 else Vector3.ZERO
		else:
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
	if is_on_floor() and _ai_jump_cd <= 0.0 and game != null:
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

func _begin_ai_throw(enemy: Node, dmg: float) -> void:
	if not has_ball or enemy == null or not is_instance_valid(enemy):
		return
	var d := global_position.distance_to(enemy.global_position)
	var t := d / THROW_SPEED
	var aim: Vector3 = enemy.global_position + Vector3(0, 1.0, 0)
	aim += enemy.velocity * t * 0.35
	var err := randf_range(0.3, 1.2)
	aim += Vector3(randf_range(-err, err), 0, randf_range(-err, err))
	_throw_target = aim
	# Approaching the target while winding up lets the AI inherit momentum,
	# exactly like a human sprint-throw.
	_ai_sprint_throw = d > 5.0
	_throw_phase = 1
	_throw_timer = 0.35 if _ai_sprint_throw else 0.30
	_ai_throw_cd = randf_range(1.3, 2.5)
	_ai_dmg_override = dmg
	var bus := _hud_bus()
	if bus: bus.throw_prepared(self, held_ball)

func _release_throw() -> void:
	if not has_ball or held_ball == null or not is_instance_valid(held_ball):
		_throw_phase = 0
		return
	var origin: Vector3 = _held_mesh.global_position if _held_mesh else global_position + Vector3(0, 1.32, 0.7)
	var airborne := not is_on_floor() and global_position.y > 0.25
	var throw_spd := THROW_SPEED * (1.12 if airborne else 1.0)
	# O momentum entra como componente na direcao da mira dentro do solver,
	# que recalcula o tempo de voo e a compensacao vertical. Somar o vetor
	# depois da solucao (como antes) desviava a mira e errava a altura.
	var momentum := Vector3(velocity.x, 0.0, velocity.z)
	var launch_vel: Vector3 = game.compute_launch_velocity(origin, _throw_target, throw_spd, momentum)
	var dmg := (25.0 if airborne else 20.0) if role == Role.INNER else 12.0
	if _ai_dmg_override > 0.0:
		dmg = _ai_dmg_override
		_ai_dmg_override = 0.0
	var released_ball := held_ball
	released_ball.launch(origin, launch_vel, self, team, dmg)
	var released_profile: int = released_ball.attack_profile
	held_ball = null
	has_ball = false
	if _held_mesh:
		_held_mesh.visible = false
	_throw_phase = 2
	_throw_timer = 0.2
	throw_cd = 0.35
	game.play_sfx("throw")
	var bus := _hud_bus()
	if bus: bus.throw_released(self, released_ball, released_profile, dmg, airborne)
	if game.has_method("on_camera_event"):
		game.on_camera_event("throw", clampf(throw_spd / maxf(THROW_SPEED, 0.01), 0.6, 1.5), {
			"airborne": airborne,
			"damage": dmg,
		})
	if game.has_method("on_player_ball_changed"):
		game.on_player_ball_changed(self)
	if not is_human:
		_ai_throw_cd = randf_range(1.4, 2.6)

func _launch_pass(target: Node) -> void:
	if not has_ball or held_ball == null or not is_instance_valid(held_ball):
		return
	var origin: Vector3 = _held_mesh.global_position if _held_mesh else global_position + Vector3(0, 1.32, 0.7)
	var aim: Vector3 = target.global_position + Vector3(0, 1.0, 0)
	var launch_vel: Vector3 = game.compute_launch_velocity(origin, aim, PASS_SPEED)
	var passed_ball := held_ball
	passed_ball.launch(origin, launch_vel, self, team, 0.0, true, target)
	held_ball = null
	has_ball = false
	if _held_mesh:
		_held_mesh.visible = false
	throw_cd = 0.3
	game.play_sfx("pass")
	var bus := _hud_bus()
	if bus: bus.pass_launched(self, target, passed_ball)
	if game.has_method("on_player_ball_changed"):
		game.on_player_ball_changed(self)

func catch_ball(ball: Node) -> bool:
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

func take_damage(amount: float, source: Node = null, ball: Node = null) -> void:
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
		knock_out()

func apply_knockback(impulse: Vector3) -> void:
	if role != Role.INNER or not alive:
		return
	_knockback_vel += Vector3(impulse.x, 0.0, impulse.z)

func knock_out() -> void:
	if not alive:
		return
	alive = false
	hp = 0.0
	if has_ball and held_ball and is_instance_valid(held_ball):
		held_ball.drop_from_player(self)
	has_ball = false
	held_ball = null
	collision_layer = 0
	velocity = Vector3.ZERO
	_knockback_vel = Vector3.ZERO
	_throw_phase = 0
	catch_timer = 0.0
	parry_timer = 0.0
	air_invading = false
	_end_mummy_dash(true)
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
	if _mummy_ap == null:
		_ko_tween = create_tween()
		_ko_tween.set_parallel(true)
		_ko_tween.tween_property(visual, "rotation:z", 1.5 if team == 0 else -1.5, 0.35)
		_ko_tween.tween_property(visual, "position:y", -0.2, 0.4)
	_catch_pending = false
	var bus := _hud_bus()
	if bus: bus.knockout(self)
	game.play_sfx("hit")
	game.on_inner_knocked_out(self)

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

func _try_catch_scan_ai() -> void:
	if is_human or not alive or not game or not game.is_playing():
		return
	if catch_cd > 0.0 or has_ball:
		return
	# 1) Classifica todas as bolas inimigas que realmente vao acertar o corpo.
	var threat_ball: Node = null
	var threat_t := INF
	for b in game.balls:
		if not is_instance_valid(b) or not b.is_flying() or b.team == team:
			continue
		if b.get("is_pass"):
			continue
		var t := _ball_threat_time(b)
		if t > 0.0 and t < threat_t:
			threat_t = t
			threat_ball = b
	if threat_ball == null:
		return
	# Reflexo humano tem limite: abaixo de ~0.10 s nao ha reacao plausivel.
	if threat_t < 0.10:
		return
	# 2) Decide uma vez, do mais urgente para o menos urgente.
	if threat_t <= PARRY_WINDOW and special_points >= PARRY_COST and parry_cd <= 0.0 and randf() < 0.55:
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
		_ai_dodge_dir = (side + away * 0.4).normalized()
		if _mummy_ap != null:
			_start_mummy_dash()
		else:
			_ai_dodge_timer = 0.24
			_begin_dodge_visual(_ai_dodge_dir, 0.24)

func _update_marker() -> void:
	if _marker_top:
		_marker_top.visible = is_human and alive
		_marker_top.position.y = 2.02 + sin(Time.get_ticks_msec() * 0.004) * 0.04
	if _marker_floor:
		_marker_floor.visible = is_human and alive


