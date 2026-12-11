extends RigidBody3D
const _ST = preload("res://scripts/support_territory.gd")

signal bounced(pos: Vector3, speed: float, is_floor: bool)
signal hit_player(pos: Vector3, speed: float)
signal captured(pos: Vector3)
signal picked_up(player: Node)

enum BallState { GROUND, FLYING, HELD }
enum AttackProfile { NORMAL, PASS, POWER, PARRY, VOLLEY, RICOCHET }

const BALL_SCENE: PackedScene = preload("res://assets/models/ball.glb")
const TRAIL_SHADER: Shader = preload("res://shaders/ball_trail_ribbon.gdshader")
const SONIC_RING_SHADER: Shader = preload("res://shaders/ball_sonic_ring.gdshader")
const SPARK_DISC_SHADER: Shader = preload("res://vfx/shaders/soft_disc.gdshader")
const BALL_CONTACT_SHADOW_SCRIPT = preload("res://scripts/ball_contact_shadow.gd")
const BALL_IMPACT_FX_SCRIPT = preload("res://scripts/ball_impact_fx.gd")
const FXC = preload("res://scripts/fx/ball_fx_config.gd")
## Damping linear da bola (modo COMBINE: soma com o default do projeto). Lido tambem pela mira.
const LINEAR_DAMP := 0.25
const LANDING_SHADER: Shader = preload("res://shaders/landing_marker.gdshader")

## Bola 20% maior (pedido do criador, 2026-12-10): fisica, visual e mao seguem este fator.
const SIZE_MULT := 1.2 ## 1,2 (2026-12-10) x 1,2 (2026-12-11, "aumenta 20%" de novo)
const RADIUS := 0.28 * SIZE_MULT
const HIT_LAYER := 2
const BALL_LAYER := 4
const ACTIVE_MASK := 1 | BALL_LAYER
const OUTER_LAYER := 8
const DEAD_BALL_RECOVERY_TIME := 1.5
const DEAD_BALL_NUDGE_SPEED := 3.0
## Fração da velocidade horizontal perdida por segundo com a bola rolando no chão.
const CLASH_HOLD_SECONDS := 1.0

const TRAIL_LIFETIME := 0.28
const TRAIL_SAMPLE_DIST := 0.14
const TRAIL_MAX_POINTS := 110
const MAX_RICOCHETS := 2
const VICTIM_IMMUNITY_TIME := 0.26
const RICOCHET_RESTITUTION := 0.45
## Atrito do ricochete (criador, 2026-12-11): 60% da velocidade tangencial se perde ao bater em
## personagem e ao quicar na parede.
const RICOCHET_FRICTION := 0.6
const RICOCHET_TANGENT_KEEP := 1.0 - RICOCHET_FRICTION
const RICOCHET_MOMENTUM_TRANSFER := 0.18
const RICOCHET_MIN_SPEED := 6.5
const SWEEP_STEP := 0.25
const SWEEP_MAX_STEPS := 10
const STATE_NAMES := ["GROUND", "FLYING", "HELD"]

## Paleta do smear/trail da bola: preto + o laranja da bola (substitui o branco/cinza).
const SMEAR_ORANGE := Color(1.0, 0.541, 0.239)
const SMEAR_BLACK := Color(0.02, 0.018, 0.016)

var game: Node = null
var state: int = BallState.GROUND
var attack_profile: int = AttackProfile.NORMAL
var custom_skin := false
var skin_base := Color.WHITE
var team := -1
var thrown_by: Node = null
var damage := 20.0
var is_pass := false
var pass_target: Node = null
var spawn_point := Vector3.ZERO
var pickable := true
var ricochet_count := 0
var curve_accel := Vector3.ZERO

var _pickup_delay := 0.0
var _life := 0.0
var _last_pos := Vector3.ZERO
var _impact_vfx_cd := 0.0
var _hit_history: Dictionary = {} # instance_id -> remaining_immunity_sec

# consultas de física pré-alocadas (sem create() no caminho por frame)
var _hit_sphere: SphereShape3D
var _hit_shape_query: PhysicsShapeQueryParameters3D
var _ray_query: PhysicsRayQueryParameters3D

# Hierarquia visual separada:
# - visual (Node3D): orientação do eixo de voo + escala de squash & stretch / wobble
# - _mesh_instance (filho): rotação pura da superfície (rolamento no chão / giro aéreo)
var visual: Node3D
var _mesh_instance: MeshInstance3D
var _ball_mat: ShaderMaterial
var _squash := 0.0
var _squash_vel := 0.0
var _wobble := 0.0
var _wobble_vel := 0.0
var _twist := 0.0
var _pitch_spin := 0.0
var _roll_quat := Quaternion.IDENTITY
var _hit_flash := 0.0
var _impact_frame_timer := 0.0
var _smear_current := 0.0
var _ghost_cd := 0.0
## Eco da bola: camadas PRESAS a ela (nunca deixam copias para tras). _echo_pulse reforca no lancamento/ricochete.
var _echo_layers: Array[MeshInstance3D] = []
var _echo_mats: Array[ShaderMaterial] = []
var _echo_pulse := 0.0
const ECHO_LAYERS := 2

## Fita helicoidal do disparo (pedido do criador): so em bola a 30 m/s ou mais, e a fita acompanha
## a bola apenas nos primeiros 0,20 s. Depois a ponta para e o rastro some. Os demais numeros
## (raio, passo, largura, tempo de sumico, cor) sao ponto de partida e podem ser ajustados.
const HELIX_MIN_SPEED := 30.0
const HELIX_FOLLOW_TIME := 0.20
const HELIX_FADE_TIME := 0.30
const HELIX_RADIUS := 0.66 ## 0,55 x 1,2 (efeitos +20%)
const HELIX_PITCH := 0.66 ## metros por volta (0,55 x 1,2)
const HELIX_WIDTH := 0.336 ## largura da fita ao longo do eixo (0,28 x 1,2)
const HELIX_SPIN := 14.0 ## rad/s: a hélice gira (animada)
const HELIX_COLOR := Color(0.93, 1.0, 0.97)
const HELIX_SHADER: Shader = preload("res://shaders/ball_helix_ribbon.gdshader")
var _helix_mat: ShaderMaterial
var _helix_node: MeshInstance3D
var _helix_mesh: ImmediateMesh
var _helix_origin := Vector3.ZERO
var _helix_head := Vector3.ZERO
var _helix_dir := Vector3.RIGHT
var _helix_age := 999.0
var _helix_phase0 := 0.0
var _idle_seed := 0.0
var _rng := RandomNumberGenerator.new()

# feedback e robustez
var _fx = null
var _transient_rings: Array[Node] = []
var _squash_axis := Vector3.UP
var _frame_velocity := Vector3.ZERO
var _visual_pos := Vector3.ZERO
var _visual_snap := true
var _interp_enabled := false
var _bounces := 0
var _last_impact_speed := 0.0
var _idle_time := 0.0
var _unreachable_timer := 0.0

# --- SKY COUNTER ---
var sky_prep_active := false
var sky_prep_session := 0
var sky_prep_owner: Node = null
var sky_bounce_authorized := false
var sky_bounce_consumed := false
var sky_bounce_session := 0
var sky_bounce_owner: Node = null
var sky_second_floor := false
var sky_first_bounce_pos := Vector3.ZERO
var sky_first_bounce_speed := 0.0
var sky_first_bounce_profile := -1
var sky_first_bounce_team := -1
var sky_first_bounce_owner: Node = null
var sky_first_bounce_life := -1.0
var sky_second_bounce_pos := Vector3.ZERO
var _sky_physics_saved := false
var _sky_saved_gravity_scale := 0.5
var _sky_saved_linear_damp := 0.25
var _sky_saved_linear_damp_mode := 0
var _clash_active := false
var _clash_pending := false
var _clash_timer := 0.0
var _clash_partner: Node = null
var _clash_velocity := Vector3.ZERO
var _clash_angular := Vector3.ZERO
var _clash_cooldown := 0.0
var _clash_session = null
var _clash_visual_time := 0.0
var _clash_prev_freeze := false
var _clash_saved_velocity := Vector3.ZERO
var _clash_saved_angular := Vector3.ZERO
var _clash_phase := 0
var _clash_up := Vector3.UP
var _clash_side := Vector3.RIGHT
var _clash_axis := Vector3.RIGHT

# Rastro 3D reutilizável com ImmediateMesh (sem alocar SurfaceTool a cada frame)
var _trail_node: MeshInstance3D
var _trail_mesh := ImmediateMesh.new()
var _trail_mat: ShaderMaterial
var _trail_points: Array[Dictionary] = []
var _trail_time := 0.0
var _trail_cum_dist := 0.0
var _trail_last_pos := Vector3.ZERO
var _trail_has_last := false

var _sparks: GPUParticles3D
var _sparks_mat: ShaderMaterial
var _shadow_node = null
var _afterimage_nodes: Array[Node] = []
var _trail_life := TRAIL_LIFETIME
var _sparks_ppm: ParticleProcessMaterial
var _landing_node: MeshInstance3D
var _landing_mat: ShaderMaterial
var _threat := 0.0

func _ready() -> void:
	_idle_seed = _rng.randf_range(0.0, TAU)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_interp_enabled = bool(ProjectSettings.get_setting("physics/common/physics_interpolation", false))
	collision_layer = BALL_LAYER
	collision_mask = ACTIVE_MASK
	gravity_scale = FXC.n("gravity_scale")
	linear_damp = LINEAR_DAMP
	angular_damp = 0.6
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	can_sleep = true
	body_entered.connect(_on_body_entered)

	_hit_sphere = SphereShape3D.new()
	_hit_sphere.radius = RADIUS
	_hit_shape_query = PhysicsShapeQueryParameters3D.new()
	_hit_shape_query.shape = _hit_sphere
	_hit_shape_query.collision_mask = HIT_LAYER
	_hit_shape_query.collide_with_areas = true  # area de acerto (hurtbox) dos jogadores

	_ray_query = PhysicsRayQueryParameters3D.new()
	_ray_query.collision_mask = HIT_LAYER
	_ray_query.collide_with_bodies = true
	_ray_query.collide_with_areas = false
	_ray_query.hit_from_inside = false

	visual = Node3D.new()
	visual.top_level = true
	add_child(visual)

	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.mesh = MeshUtils.first_mesh(BALL_SCENE)
	_ball_mat = MeshUtils.ball_mat()
	_mesh_instance.material_override = _ball_mat
	_mesh_instance.scale = Vector3.ONE * SIZE_MULT
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.add_child(_mesh_instance)
	_build_echo_layers()
	_build_helix()

	var shape := SphereShape3D.new()
	shape.radius = RADIUS
	var col := CollisionShape3D.new()
	col.shape = shape
	add_child(col)

	var phys := PhysicsMaterial.new()
	phys.bounce = 0.32
	phys.friction = FXC.n("friction")
	physics_material_override = phys

	_build_trail()
	_build_sparks()
	_build_shadow()
	_build_landing_marker()
	_visual_pos = global_position

func _build_trail() -> void:
	_trail_mat = ShaderMaterial.new()
	_trail_mat.shader = TRAIL_SHADER
	_trail_mat.set_shader_parameter("core_color", Color(SMEAR_ORANGE.r, SMEAR_ORANGE.g, SMEAR_ORANGE.b, 0.72))
	_trail_mat.set_shader_parameter("edge_color", Color(SMEAR_BLACK.r, SMEAR_BLACK.g, SMEAR_BLACK.b, 0.20))
	_trail_node = MeshInstance3D.new()
	_trail_node.name = "BallTrail3D"
	_trail_node.top_level = true
	_trail_node.mesh = _trail_mesh
	_trail_node.material_override = _trail_mat
	_trail_node.extra_cull_margin = 64.0
	_trail_node.custom_aabb = AABB(Vector3(-30.0, -4.0, -20.0), Vector3(60.0, 20.0, 40.0))
	_trail_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail_node)
	_trail_node.global_transform = Transform3D.IDENTITY

func _build_sparks() -> void:
	_sparks = GPUParticles3D.new()
	_sparks.name = "BallFlightSparks"
	_sparks.top_level = true
	_sparks.amount = 22
	_sparks.lifetime = 0.28
	_sparks.emitting = false
	_sparks.local_coords = false
	_sparks.visibility_aabb = AABB(Vector3(-24.0, -4.0, -14.0), Vector3(48.0, 12.0, 28.0))
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_sparks_mat = ShaderMaterial.new()
	_sparks_mat.shader = SPARK_DISC_SHADER
	_sparks_mat.set_shader_parameter("tint", Color(SMEAR_ORANGE.r, SMEAR_ORANGE.g, SMEAR_ORANGE.b, 0.85))
	var quad := QuadMesh.new()
	quad.size = Vector2(0.11, 0.11)
	quad.material = _sparks_mat
	_sparks.draw_pass_1 = quad

	var ppm := ParticleProcessMaterial.new()
	_sparks_ppm = ppm
	ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	ppm.emission_sphere_radius = RADIUS * 0.75
	ppm.direction = Vector3(0.0, 0.2, 0.0)
	ppm.spread = 45.0
	ppm.initial_velocity_min = 0.8
	ppm.initial_velocity_max = 2.4
	ppm.gravity = Vector3(0.0, -1.5, 0.0)
	ppm.damping_min = 2.0
	ppm.damping_max = 3.5
	ppm.scale_min = 0.45
	ppm.scale_max = 1.15
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.18, 1.0])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	ppm.color_ramp = gtex
	_sparks.process_material = ppm
	add_child(_sparks)
	_sparks.global_transform = Transform3D.IDENTITY

func _build_shadow() -> void:
	_shadow_node = BALL_CONTACT_SHADOW_SCRIPT.new()
	_shadow_node.name = "BallContactShadow"
	add_child(_shadow_node)

func _clear_trail() -> void:
	_trail_points.clear()
	_trail_has_last = false
	_trail_mesh.clear_surfaces()
	if _sparks:
		_sparks.emitting = false

func setup(p_game: Node, p_spawn: Vector3) -> void:
	game = p_game
	spawn_point = p_spawn
	var gs := 0
	if p_game != null and p_game.get("_seed_value") != null:
		gs = int(p_game._seed_value)
	if gs != 0:
		_rng.seed = gs * 2000003 + int(get_index()) * 7919 + hash(name)
	else:
		_rng.randomize()
	_idle_seed = _rng.randf_range(0.0, TAU)
	reset_to_spawn()

## Cor base da superficie. Usada para a bola unica que difere das demais.
func set_ball_skin(base: Color) -> void:
	custom_skin = true
	skin_base = base
	apply_skin_override(_ball_mat)

## Reaplica a cor propria por cima da paleta global das opcoes.
func apply_skin_override(mat: ShaderMaterial) -> void:
	if custom_skin and mat != null:
		mat.set_shader_parameter("base_color", skin_base)

func reset_to_spawn() -> void:
	_end_clash_for_operation("reset")
	_restore_sky_physics()
	sky_prep_active = false
	sky_prep_session = 0
	sky_prep_owner = null
	_clear_sky_bounce()
	sky_first_bounce_pos = Vector3.ZERO
	sky_first_bounce_speed = 0.0
	sky_first_bounce_profile = -1
	sky_first_bounce_team = -1
	sky_first_bounce_owner = null
	sky_first_bounce_life = -1.0
	sky_second_bounce_pos = Vector3.ZERO
	_clash_cooldown = 0.0
	_clash_session = null
	_clash_active = false
	_clash_pending = false
	_clash_partner = null
	_clear_fx()
	state = BallState.GROUND
	attack_profile = AttackProfile.NORMAL
	team = -1
	thrown_by = null
	damage = 20.0
	is_pass = false
	pass_target = null
	pickable = true
	ricochet_count = 0
	curve_accel = Vector3.ZERO
	_hit_history.clear()
	_pickup_delay = 0.0
	_life = 0.0
	_impact_vfx_cd = 0.0
	_hit_flash = 0.0
	_impact_frame_timer = 0.0
	_smear_current = 0.0
	_ghost_cd = 0.0
	freeze = false
	visible = true
	collision_layer = BALL_LAYER
	collision_mask = ACTIVE_MASK
	var spawn_pos: Vector3 = spawn_point
	if game != null and game.has_method("find_free_ball_spawn"):
		spawn_pos = game.find_free_ball_spawn(spawn_point)
	global_position = spawn_pos + Vector3(0, RADIUS + 0.02, 0)
	reset_physics_interpolation()
	global_rotation = Vector3.ZERO
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = false
	can_sleep = true
	_last_pos = global_position
	_frame_velocity = Vector3.ZERO
	_squash = 0.0
	_squash_vel = 0.0
	_wobble = 0.0
	_wobble_vel = 0.0
	_twist = 0.0
	_pitch_spin = 0.0
	_roll_quat = Quaternion.IDENTITY
	_squash_axis = Vector3.UP
	_bounces = 0
	_last_impact_speed = 0.0
	_unreachable_timer = 0.0
	_clear_trail()
	if visual:
		visual.visible = true
	if _mesh_instance:
		_mesh_instance.basis = Basis.IDENTITY
	_sync_visual()

func launch(
	origin: Vector3,
	launch_vel: Vector3,
	thrower: Node,
	owner_team: int,
	dmg: float,
	as_pass: bool = false,
	target: Node = null,
	profile_override: int = -1,
	p_curve_accel: Vector3 = Vector3.ZERO
) -> void:
	_end_clash_for_operation("launch")
	_clear_sky_bounce()
	sky_first_bounce_pos = Vector3.ZERO
	sky_first_bounce_speed = 0.0
	sky_first_bounce_profile = -1
	sky_first_bounce_team = -1
	sky_first_bounce_owner = null
	sky_first_bounce_life = -1.0
	sky_second_bounce_pos = Vector3.ZERO
	if sky_prep_active:
		sky_clear_prep()
	_clear_fx()
	state = BallState.FLYING
	team = owner_team
	thrown_by = thrower
	damage = dmg
	is_pass = as_pass
	pass_target = target
	pickable = false
	ricochet_count = 0
	curve_accel = p_curve_accel if not as_pass else Vector3.ZERO
	_hit_history.clear()
	_pickup_delay = 0.0
	_life = 0.0
	_unreachable_timer = 0.0
	_impact_vfx_cd = 0.0
	_hit_flash = 0.45 if not as_pass else 0.15
	_impact_frame_timer = 0.0
	_ghost_cd = 0.08
	freeze = false
	visible = true
	collision_layer = BALL_LAYER
	collision_mask = ACTIVE_MASK
	global_position = origin
	reset_physics_interpolation()
	linear_velocity = launch_vel
	angular_velocity = Vector3(_rng.randf_range(-9, 9), _rng.randf_range(-9, 9), _rng.randf_range(-9, 9))
	sleeping = false
	can_sleep = false
	_last_pos = origin
	_frame_velocity = launch_vel
	_bounces = 0
	_last_impact_speed = 0.0
	_roll_quat = Quaternion.IDENTITY

	var sp := launch_vel.length()
	if profile_override >= 0:
		attack_profile = profile_override
	elif as_pass:
		attack_profile = AttackProfile.PASS
	elif dmg >= 24.0 or sp >= 23.5:
		attack_profile = AttackProfile.POWER
	else:
		attack_profile = AttackProfile.NORMAL

	_squash = -0.22 if not as_pass else -0.10
	_squash_vel = -1.6 if not as_pass else -0.5
	_wobble = 0.14 if not as_pass else 0.05
	_wobble_vel = 0.0
	_twist = _rng.randf_range(0.0, TAU)
	_pitch_spin = 0.0
	_squash_axis = launch_vel.normalized() if launch_vel.length_squared() > 0.0001 else Vector3.UP
	_configure_trail_theme()
	if visual:
		visual.visible = true
	_sync_visual()

	if not as_pass and sp > (FXC.n("sonic_speed") if FXC.enabled(9) else 14.0):
		var dir := launch_vel / sp
		var ring_edge := _profile_accent_color()
		var scale_m := 1.2 if attack_profile in [AttackProfile.POWER, AttackProfile.VOLLEY, AttackProfile.PARRY] else 0.85
		_spawn_sonic_ring(origin, dir, scale_m, ring_edge)
		pulse_echo(1.0)
	if FXC.helix_on and not as_pass and sp >= HELIX_MIN_SPEED:
		_start_helix(origin, launch_vel / sp)

## Tapa / Parry: inverte dono, direção e amplifica velocidade mantendo a bola letal.
func deflect_parry(parrier: Node, new_vel: Vector3, bonus_damage: float = 8.0) -> void:
	if _clash_active or _clash_pending:
		return
	_end_clash_for_operation("parry")
	_clear_sky_bounce()
	if sky_prep_active:
		sky_clear_prep()
	_clear_fx()
	state = BallState.FLYING
	attack_profile = AttackProfile.PARRY
	team = parrier.team
	thrown_by = parrier
	is_pass = false
	pass_target = null
	pickable = false
	ricochet_count = 0
	curve_accel = Vector3.ZERO
	_hit_history.clear()
	_hit_history[parrier.get_instance_id()] = VICTIM_IMMUNITY_TIME
	damage = clampf(damage + bonus_damage, 24.0, 42.0)
	_life = 0.0
	_pickup_delay = 0.0
	_impact_vfx_cd = 0.0
	freeze = false
	visible = true
	collision_layer = BALL_LAYER
	collision_mask = ACTIVE_MASK
	linear_velocity = new_vel
	sleeping = false
	can_sleep = false
	_last_pos = global_position
	_frame_velocity = new_vel
	_bounces = 0
	_last_impact_speed = 0.0
	_squash_axis = new_vel.normalized() if new_vel.length_squared() > 0.0001 else Vector3.UP
	_impact(0.42, _squash_axis)
	_wobble = 0.24
	_impact_frame_timer = 0.055
	_configure_trail_theme()
	if visual:
		visual.visible = true
	_sync_visual()
	if new_vel.length() > 1.0:
		var d := new_vel.normalized()
		_spawn_sonic_ring(global_position, d, 1.35, Color(0.98, 0.98, 0.97, 0.85))
		pulse_echo(1.0)

## SKY COUNTER — eleva a MESMA bola, sem possui-la e sem dano de lift.
## O chamador já registrou |v_in| antes de qualquer mudança física.
func sky_lift(owner: Node, session: int, in_speed: float, lift_speed: float, sky_gravity: float, drift_dir: Vector3) -> bool:
	if state == BallState.HELD or _clash_active or _clash_pending:
		return false
	if owner == null or not is_instance_valid(owner):
		return false
	_clear_sky_bounce()
	_save_sky_physics()
	var project_g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	gravity_scale = sky_gravity / maxf(project_g, 0.001)
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	state = BallState.FLYING
	attack_profile = AttackProfile.PARRY
	team = int(owner.get("team"))
	thrown_by = owner
	is_pass = false
	pass_target = null
	pickable = false
	ricochet_count = 0
	curve_accel = Vector3.ZERO
	_hit_history.clear()
	_hit_history[owner.get_instance_id()] = 0.32
	freeze = false
	visible = true
	collision_layer = BALL_LAYER
	collision_mask = ACTIVE_MASK
	var drift := Vector3(drift_dir.x, 0.0, drift_dir.z)
	drift = drift.normalized() if drift.length_squared() > 0.0001 else Vector3(-1.0 if int(owner.get("team")) == 0 else 1.0, 0.0, 0.0)
	linear_velocity = drift * 0.42 + Vector3(0.0, lift_speed, 0.0)
	angular_velocity = Vector3(randf_range(-4.0, 4.0), randf_range(-4.0, 4.0), randf_range(-4.0, 4.0))
	sleeping = false
	can_sleep = false
	_life = 0.0
	_pickup_delay = 0.0
	_unreachable_timer = 0.0
	_last_pos = global_position
	_frame_velocity = linear_velocity
	_bounces = 0
	_last_impact_speed = in_speed
	_squash_axis = Vector3.UP
	sky_prep_active = true
	sky_prep_session = session
	sky_prep_owner = owner
	sky_second_floor = false
	_configure_trail_theme()
	_sync_visual()
	return true


## Remove a preparação sem teleportar: a bola continua a física normal.
func sky_clear_prep() -> void:
	sky_prep_active = false
	sky_prep_session = 0
	sky_prep_owner = null
	_restore_sky_physics()


func _save_sky_physics() -> void:
	if _sky_physics_saved:
		return
	_sky_saved_gravity_scale = gravity_scale
	_sky_saved_linear_damp = linear_damp
	_sky_saved_linear_damp_mode = linear_damp_mode
	_sky_physics_saved = true


func _restore_sky_physics() -> void:
	if not _sky_physics_saved:
		return
	gravity_scale = _sky_saved_gravity_scale
	linear_damp = _sky_saved_linear_damp
	linear_damp_mode = _sky_saved_linear_damp_mode
	_sky_physics_saved = false


func _clear_sky_bounce() -> void:
	if sky_bounce_session != 0 and game != null and is_instance_valid(game) and game.has_method("release_sky_shot_boost"):
		game.call("release_sky_shot_boost", null, sky_bounce_session)
	sky_bounce_authorized = false
	sky_bounce_consumed = false
	sky_second_floor = false
	sky_bounce_session = 0
	sky_bounce_owner = null


func arm_sky_bounce(striker: Node, session: int) -> void:
	sky_bounce_authorized = true
	sky_bounce_consumed = false
	sky_second_floor = false
	sky_bounce_session = session
	sky_bounce_owner = striker


## SKY COUNTER — dispara a bola vinculada e transfere a permissão de 1 quique.
func sky_release_volley(release_plan, striker: Node, session: int, dmg: float = 26.0) -> bool:
	if release_plan == null or not sky_prep_active or sky_prep_session != session:
		return false
	if state != BallState.FLYING or striker == null or not is_instance_valid(striker):
		return false
	var origin: Vector3 = release_plan.origin
	var vel: Vector3 = release_plan.launch_velocity()
	sky_prep_active = false
	sky_prep_session = 0
	sky_prep_owner = null
	_restore_sky_physics()
	launch_volley(origin, vel, striker, dmg)
	arm_sky_bounce(striker, session)
	_hit_history[striker.get_instance_id()] = VICTIM_IMMUNITY_TIME
	return true


## Voleio rápido: intercepta bola no ar sem windup e redireciona com aceleração explosiva.
func launch_volley(origin: Vector3, new_vel: Vector3, striker: Node, dmg: float = 26.0) -> void:
	launch(origin, new_vel, striker, striker.team, dmg, false, null, AttackProfile.VOLLEY)
	_impact_frame_timer = 0.04
	_hit_history[striker.get_instance_id()] = VICTIM_IMMUNITY_TIME

func _profile_accent_color() -> Color:
	# paleta preto + laranja da bola (substitui o branco/cinza anterior)
	match attack_profile:
		AttackProfile.PASS:
			return Color(SMEAR_ORANGE.r, SMEAR_ORANGE.g, SMEAR_ORANGE.b, 0.70)
		AttackProfile.POWER:
			return Color(SMEAR_ORANGE.r, SMEAR_ORANGE.g, SMEAR_ORANGE.b, 0.92)
		AttackProfile.PARRY:
			return Color(SMEAR_ORANGE.r, SMEAR_ORANGE.g, SMEAR_ORANGE.b, 0.86)
		AttackProfile.VOLLEY:
			return Color(SMEAR_ORANGE.r, SMEAR_ORANGE.g, SMEAR_ORANGE.b, 0.86)
		AttackProfile.RICOCHET:
			return Color(SMEAR_ORANGE.r, SMEAR_ORANGE.g, SMEAR_ORANGE.b, 0.82)
		_:
			return Color(SMEAR_ORANGE.r, SMEAR_ORANGE.g, SMEAR_ORANGE.b, 0.72)

func _configure_trail_theme() -> void:
	if _trail_mat == null:
		return
	var accent := _profile_accent_color()
	match attack_profile:
		AttackProfile.PASS:
			_trail_mat.set_shader_parameter("core_color", Color(SMEAR_ORANGE.r, SMEAR_ORANGE.g, SMEAR_ORANGE.b, 0.34))
			_trail_mat.set_shader_parameter("edge_color", Color(SMEAR_BLACK.r, SMEAR_BLACK.g, SMEAR_BLACK.b, 0.10))
		AttackProfile.POWER:
			_trail_mat.set_shader_parameter("core_color", Color(SMEAR_ORANGE.r, SMEAR_ORANGE.g, SMEAR_ORANGE.b, 0.88))
			_trail_mat.set_shader_parameter("edge_color", Color(SMEAR_BLACK.r, SMEAR_BLACK.g, SMEAR_BLACK.b, 0.32))
		AttackProfile.PARRY:
			_trail_mat.set_shader_parameter("core_color", Color(SMEAR_ORANGE.r, SMEAR_ORANGE.g, SMEAR_ORANGE.b, 0.84))
			_trail_mat.set_shader_parameter("edge_color", Color(SMEAR_BLACK.r, SMEAR_BLACK.g, SMEAR_BLACK.b, 0.26))
		AttackProfile.VOLLEY:
			_trail_mat.set_shader_parameter("core_color", Color(SMEAR_ORANGE.r, SMEAR_ORANGE.g, SMEAR_ORANGE.b, 0.82))
			_trail_mat.set_shader_parameter("edge_color", Color(SMEAR_BLACK.r, SMEAR_BLACK.g, SMEAR_BLACK.b, 0.24))
		AttackProfile.RICOCHET:
			_trail_mat.set_shader_parameter("core_color", Color(SMEAR_ORANGE.r, SMEAR_ORANGE.g, SMEAR_ORANGE.b, 0.80))
			_trail_mat.set_shader_parameter("edge_color", Color(SMEAR_BLACK.r, SMEAR_BLACK.g, SMEAR_BLACK.b, 0.22))
		_:
			_trail_mat.set_shader_parameter("core_color", Color(SMEAR_ORANGE.r, SMEAR_ORANGE.g, SMEAR_ORANGE.b, 0.78))
			_trail_mat.set_shader_parameter("edge_color", Color(SMEAR_BLACK.r, SMEAR_BLACK.g, SMEAR_BLACK.b, 0.20))

	var spark_tint := accent
	if FXC.enabled(1) and team >= 0:
		var tc: Color = FXC.team_color(team)
		var ec: Color = _trail_mat.get_shader_parameter("edge_color")
		_trail_mat.set_shader_parameter("edge_color", Color(tc.r, tc.g, tc.b, clampf(ec.a * 2.4, 0.18, 0.6)))
		spark_tint = accent.lerp(tc, 0.4)
	if _ball_mat:
		_ball_mat.set_shader_parameter("smear_accent_color", SMEAR_ORANGE)
		_ball_mat.set_shader_parameter("charge_color", Color(1.0, 0.98, 0.92))
		_ball_mat.set_shader_parameter("charge_core_color", Color(1.0, 1.0, 0.98))
	# accent mantém perfis legíveis sem matiz (apenas intensidade)
	if _sparks_mat:
		_sparks_mat.set_shader_parameter("tint", Color(spark_tint.r, spark_tint.g, spark_tint.b, 0.88))

func _spawn_sonic_ring(pos: Vector3, dir: Vector3, scale_mult: float, edge_col: Color) -> void:
	var host := get_parent()
	if host == null:
		return
	if _camera_distance_sq() < 25.0:
		return
	var ring := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.15 * scale_mult, 1.15 * scale_mult) * FXC.FX_SCALE
	ring.mesh = q
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = SONIC_RING_SHADER
	mat.set_shader_parameter("core_color", Color(SMEAR_ORANGE.r, SMEAR_ORANGE.g, SMEAR_ORANGE.b, 0.90))
	mat.set_shader_parameter("edge_color", edge_col)
	mat.set_shader_parameter("progress", 0.0)
	ring.material_override = mat
	host.add_child(ring)
	_transient_rings.append(ring)

	var d := dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD
	var up := Vector3.UP if absf(d.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	ring.global_transform = Transform3D(Basis.looking_at(d, up), pos)

	var start_pos := pos
	var tw := ring.create_tween()
	tw.bind_node(ring)
	var anim := func(t: float) -> void:
		if not is_instance_valid(ring):
			return
		var e := ease(t, 0.35)
		mat.set_shader_parameter("progress", e)
		var sc := lerpf(0.45, 1.65, e)
		ring.scale = Vector3(sc, sc, sc)
		ring.global_position = start_pos + d * (e * 0.45)
	tw.tween_method(anim, 0.0, 1.0, 0.22)
	tw.tween_callback(func() -> void:
		_transient_rings.erase(ring)
		if is_instance_valid(ring):
			ring.queue_free()
	)

func pick_up(player: Node) -> bool:
	if not can_pickup():
		return false
	_enter_held_state(player)
	picked_up.emit(player)
	return true

func capture(player: Node) -> bool:
	if _clash_active or _clash_pending:
		# Uma tentativa de captura durante o clash encerra a sessao: nenhuma
		# bola pode continuar congelada depois de uma captura recusada.
		_end_clash_for_operation("capture_rejected")
		return false
	var pos := global_position
	_enter_held_state(player)
	_ensure_fx()
	if _fx != null and is_instance_valid(_fx):
		_fx.capture_pop(pos)
	captured.emit(pos)
	return true

func _enter_held_state(player: Node) -> void:
	_end_clash_for_operation("held")
	if sky_prep_active:
		sky_clear_prep()
	_clear_sky_bounce()
	state = BallState.HELD
	attack_profile = AttackProfile.NORMAL
	team = player.team
	thrown_by = player
	is_pass = false
	pass_target = null
	pickable = false
	ricochet_count = 0
	curve_accel = Vector3.ZERO
	_hit_history.clear()
	freeze = true
	reset_physics_interpolation()
	visible = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = false
	can_sleep = false
	_smear_current = 0.0
	_clear_fx()
	if visual:
		visual.visible = false
	if _shadow_node != null and is_instance_valid(_shadow_node):
		_shadow_node.visible = false
	collision_layer = 0
	collision_mask = 0

func drop_from_player(player: Node) -> void:
	_end_clash_for_operation("drop")
	if sky_prep_active:
		sky_clear_prep()
	_clear_sky_bounce()
	_clear_fx()
	state = BallState.GROUND
	attack_profile = AttackProfile.NORMAL
	team = player.team
	thrown_by = null
	is_pass = false
	pass_target = null
	pickable = false
	ricochet_count = 0
	curve_accel = Vector3.ZERO
	_hit_history.clear()
	freeze = false
	visible = true
	collision_layer = BALL_LAYER
	collision_mask = ACTIVE_MASK
	var yaw: float = player.visual.rotation.y if player.visual else 0.0
	var forward := Vector3(sin(yaw), 0, cos(yaw))
	global_position = player.global_position + forward * 0.5 + Vector3(0, 1.2, 0)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_pickup_delay = 0.5
	_life = 0.0
	_unreachable_timer = 0.0
	_last_pos = global_position
	_frame_velocity = Vector3.ZERO
	_squash_axis = Vector3.UP
	sleeping = false
	can_sleep = false
	if visual:
		visual.visible = true
	_sync_visual()
	_ensure_fx()
	if _fx != null and is_instance_valid(_fx):
		_fx.drop(global_position)

## Ricochete ofensivo físico (P0):
## Reflete a velocidade pela normal real do corpo atingido, com restituição e
## atrito tangencial, transferência do momentum da vítima e perda de energia.
## Mantém BallState.FLYING (ativo para acertar outro rival ou ser rebatido em
## voleio) até MAX_RICOCHETS, até a velocidade cair abaixo do limiar ou até
## tocar o chão. Não usa direção aleatória nem "homing" na resolução do rebote.
func bounce_off_hit(pos: Vector3, incoming_vel: Vector3, victim: Node = null) -> void:
	_end_clash_for_operation("ricochet")
	_clear_sky_bounce()
	if sky_prep_active:
		sky_clear_prep()
	curve_accel = Vector3.ZERO
	_clear_fx()
	if victim != null and is_instance_valid(victim):
		_hit_history[victim.get_instance_id()] = VICTIM_IMMUNITY_TIME

	var in_speed := incoming_vel.length()

	# Normal de contato: do centro do corpo da vítima para a bola.
	var n := Vector3.ZERO
	if victim != null and is_instance_valid(victim):
		n = global_position - (victim.global_position + Vector3(0.0, 0.9, 0.0))
		n.y = 0.0
	if n.length_squared() < 0.0001:
		n = -incoming_vel
		n.y = 0.0
	if n.length_squared() < 0.0001:
		n = Vector3.RIGHT
	n = n.normalized()

	# Reflexão: componente normal invertida com restituição, tangencial com atrito.
	var vn := incoming_vel.dot(n)
	var tangent := incoming_vel - n * vn
	var reflected := tangent * RICOCHET_TANGENT_KEEP + n * (absf(vn) * RICOCHET_RESTITUTION)
	# Momentum horizontal do corpo atingido (a gravidade continua por conta do RigidBody).
	if victim is CharacterBody3D:
		var victim_vel: Vector3 = (victim as CharacterBody3D).velocity
		reflected += Vector3(victim_vel.x, 0.0, victim_vel.z) * RICOCHET_MOMENTUM_TRANSFER

	var out_speed := reflected.length()
	var keep_offensive := ricochet_count < MAX_RICOCHETS and in_speed > 7.5 and out_speed >= RICOCHET_MIN_SPEED

	is_pass = false
	pass_target = null
	freeze = false
	visible = true
	collision_layer = BALL_LAYER
	collision_mask = ACTIVE_MASK
	# Correção de contato mínima ao longo da normal (sem teleporte espacial).
	global_position = Vector3(pos.x, pos.y, pos.z) + n * 0.02
	global_position.y = maxf(global_position.y, RADIUS + 0.02)
	_life = 0.0
	_last_pos = global_position
	_squash_axis = incoming_vel.normalized() if incoming_vel.length_squared() > 0.0001 else Vector3.UP
	_bounces += 1
	_last_impact_speed = in_speed
	sleeping = false
	can_sleep = false
	_impact(0.38, _squash_axis)
	_wobble = 0.22
	_impact_frame_timer = 0.045

	if keep_offensive:
		state = BallState.FLYING
		attack_profile = AttackProfile.RICOCHET
		ricochet_count += 1
		pickable = false
		damage = maxf(10.0, damage * 0.72)
		linear_velocity = reflected
		angular_velocity = Vector3(_rng.randf_range(-12.0, 12.0), _rng.randf_range(-12.0, 12.0), _rng.randf_range(-12.0, 12.0))
		_frame_velocity = reflected
		_configure_trail_theme()
	else:
		state = BallState.GROUND
		attack_profile = AttackProfile.NORMAL
		thrown_by = null
		ricochet_count = 0
		pickable = false
		_pickup_delay = 0.25
		linear_velocity = reflected * 0.45
		angular_velocity = Vector3(_rng.randf_range(-10.0, 10.0), _rng.randf_range(-10.0, 10.0), _rng.randf_range(-10.0, 10.0))
		_frame_velocity = linear_velocity

	if visual:
		visual.visible = true
	_sync_visual()

	_ensure_fx()
	if _fx != null and is_instance_valid(_fx) and _camera_distance_sq() > 25.0:
		_fx.ricochet(global_position, incoming_vel, in_speed)
	if in_speed > 8.0:
		pulse_echo(0.9)
	bounced.emit(global_position, in_speed, false)

## Bloqueio fisico: neutraliza o ataque e repele a bola do corpo, sem ricochete
## ofensivo. O dano/knockback sao resolvidos pelo chamador (StatsDefense).
func block_off_hit(pos: Vector3, incoming_vel: Vector3, victim: Node = null) -> void:
	_end_clash_for_operation("block")
	curve_accel = Vector3.ZERO
	_clear_fx()
	if victim != null and is_instance_valid(victim):
		_hit_history[victim.get_instance_id()] = VICTIM_IMMUNITY_TIME
	var in_speed := incoming_vel.length()
	var n := Vector3.ZERO
	if victim != null and is_instance_valid(victim):
		n = global_position - (victim.global_position + Vector3(0.0, 0.9, 0.0))
		n.y = 0.0
	if n.length_squared() < 0.0001:
		n = -incoming_vel
		n.y = 0.0
	if n.length_squared() < 0.0001:
		n = Vector3.RIGHT
	n = n.normalized()
	var vn := incoming_vel.dot(n)
	var tangent := incoming_vel - n * vn
	var reflected := tangent * 0.60 + n * (absf(vn) * 0.35)
	state = BallState.GROUND
	attack_profile = AttackProfile.NORMAL
	team = -1
	thrown_by = null
	is_pass = false
	pass_target = null
	damage = 20.0
	ricochet_count = 0
	pickable = false
	_pickup_delay = 0.25
	freeze = false
	visible = true
	collision_layer = BALL_LAYER
	collision_mask = ACTIVE_MASK
	global_position = Vector3(pos.x, pos.y, pos.z) + n * 0.02
	global_position.y = maxf(global_position.y, RADIUS + 0.02)
	_life = 0.0
	_last_pos = global_position
	_squash_axis = incoming_vel.normalized() if incoming_vel.length_squared() > 0.0001 else Vector3.UP
	_bounces += 1
	_last_impact_speed = in_speed
	sleeping = false
	can_sleep = false
	_impact(0.30, _squash_axis)
	_wobble = 0.18
	_impact_frame_timer = 0.04
	linear_velocity = reflected * 0.45
	angular_velocity = Vector3(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0), randf_range(-8.0, 8.0))
	_frame_velocity = linear_velocity
	_configure_trail_theme()
	if visual:
		visual.visible = true
	_sync_visual()
	_ensure_fx()
	if _fx != null and is_instance_valid(_fx) and _camera_distance_sq() > 25.0:
		_fx.ricochet(global_position, incoming_vel, in_speed)
	bounced.emit(global_position, in_speed, false)


func drop_at(pos: Vector3) -> void:
	_end_clash_for_operation("drop")
	if sky_prep_active:
		sky_clear_prep()
	_clear_sky_bounce()
	_clear_fx()
	state = BallState.GROUND
	attack_profile = AttackProfile.NORMAL
	thrown_by = null
	is_pass = false
	pass_target = null
	pickable = false
	ricochet_count = 0
	curve_accel = Vector3.ZERO
	_hit_history.clear()
	freeze = false
	visible = true
	collision_layer = BALL_LAYER
	collision_mask = ACTIVE_MASK
	global_position = Vector3(pos.x, maxf(pos.y, RADIUS + 0.02), pos.z)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_pickup_delay = 0.45
	_life = 0.0
	_unreachable_timer = 0.0
	_last_pos = global_position
	_frame_velocity = Vector3.ZERO
	_squash_axis = Vector3.UP
	sleeping = false
	can_sleep = false
	if visual:
		visual.visible = true
	_sync_visual()
	_ensure_fx()
	if _fx != null and is_instance_valid(_fx):
		_fx.drop(global_position)

func consume() -> void:
	_end_clash_for_operation("consume")
	if sky_prep_active:
		sky_clear_prep()
	_clear_sky_bounce()
	_clear_fx()
	state = BallState.HELD
	attack_profile = AttackProfile.NORMAL
	thrown_by = null
	is_pass = false
	pass_target = null
	ricochet_count = 0
	curve_accel = Vector3.ZERO
	_hit_history.clear()
	visible = false
	if visual:
		visual.visible = false
	if _shadow_node != null and is_instance_valid(_shadow_node):
		_shadow_node.visible = false
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = false
	can_sleep = false
	collision_layer = 0
	collision_mask = 0
	pickable = false
	_unreachable_timer = 0.0

func can_pickup() -> bool:
	if _clash_active or _clash_pending:
		return false
	if not is_inside_tree():
		return false
	return state == BallState.GROUND and pickable and visible and global_position.y < 1.4

func can_volley_by(player: Node, session_ball: Node = null) -> bool:
	if _clash_active or _clash_pending:
		return false
	if state != BallState.FLYING or not visible or global_position.y < 0.30:
		return false
	if player == null or not is_instance_valid(player):
		return false
	# A bola vinculada ao Air Lock é aceita para o seu executor, mesmo sem passe.
	if session_ball == self and sky_prep_active and sky_prep_owner == player:
		return true
	# Permite voleio em passes aliados OU bolas ricocheteadas do próprio time
	if is_pass and team == player.team and player != thrown_by:
		return true
	if ricochet_count > 0 and team == player.team:
		return true
	return false

func is_flying() -> bool:
	return state == BallState.FLYING

## Estado resumido para depuração/telemetria (não altera gameplay).
func get_debug_state() -> Dictionary:
	return {
		"state": state,
		"state_name": STATE_NAMES[clampi(state, 0, STATE_NAMES.size() - 1)],
		"speed": linear_velocity.length(),
		"bounces": _bounces,
		"last_impact_speed": _last_impact_speed,
		"trail_active": _trail_points.size() >= 2 and _trail_mesh.get_surface_count() > 0,
		"sleeping": sleeping,
		"position": global_position,
	}

func _process(delta: float) -> void:
	_update_helix(delta)
	if state == BallState.HELD or visual == null or not visual.visible:
		return
	_idle_time += delta
	if _clash_active or _clash_pending:
		var pulse := 0.5 + 0.5 * sin(_clash_visual_time * 38.0)
		_hit_flash = maxf(_hit_flash, 0.10 + 0.16 * pulse)
		_wobble = maxf(_wobble, 0.07 + 0.08 * pulse)
	_trail_time += delta
	if _ghost_cd > 0.0:
		_ghost_cd = maxf(0.0, _ghost_cd - delta)
	_update_visual(delta)
	_update_trail()
	_update_shadow(delta)

func _on_body_entered(body: Node) -> void:
	if body == null or not is_instance_valid(body):
		return
	if state == BallState.HELD:
		return
	# jogadores são tratados em _check_hits (varredura + sinal hit_player)
	if body.has_method("is_inner"):
		return
	# Colisão física bola × bola: o RigidBody já resolve o momentum; aqui só
	# geramos o feedback de impacto, sem alterar dono, dano, estado ou posse.
	if body.has_method("is_flying"):
		_handle_ball_clash(body)
		return
	var speed := maxf(linear_velocity.length(), _frame_velocity.length())
	if speed < 1.8:
		return
	var normal := _contact_normal()
	var is_floor := normal.y > 0.55
	# Piso e muralha sao corpos separados: contato com a face da muralha nunca e piso, mesmo
	# quando o CCD de uma bola rapida devolve uma normal vertical.
	# A extensao invisivel cobre o topo da muralha ate o teto: todo contato com o grupo e face de parede.
	var is_wall: bool = body is StaticBody3D and body.is_in_group(&"arena_wall")
	if is_wall:
		is_floor = false
		normal = _arena_wall_normal(normal)
	# A 90 m/s o CCD pode devolver normal lateral no piso; a altura do centro é
	# o discriminante confiável entre piso e parede.
	if not is_floor and not is_wall and state == BallState.FLYING and body is StaticBody3D \
			and global_position.y <= RADIUS + 0.22 and _frame_velocity.y < -0.5:
		is_floor = true
		normal = Vector3.UP

	if state == BallState.FLYING and is_floor:
		if sky_second_floor:
			# Segundo piso: volta à regra normal de GROUND, sem depender de _life.
			sky_second_bounce_pos = Vector3(global_position.x, RADIUS + 0.01, global_position.z)
			sky_second_floor = false
			_clear_sky_bounce()
			state = BallState.GROUND
			attack_profile = AttackProfile.NORMAL
			ricochet_count = 0
			curve_accel = Vector3.ZERO
			pickable = true
			is_pass = false
			pass_target = null
		elif sky_bounce_authorized and not sky_bounce_consumed and _frame_velocity.y < -0.5:
			# Primeiro quique ofensivo autorizado: preserva FLYING/perfil/dono.
			sky_bounce_consumed = true
			sky_bounce_authorized = false
			sky_second_floor = true
			# Contato real do piso: usa o ponto de contato do RigidBody; a
			# pegada atual é o fallback quando o estado direto não o expõe.
			var contact_sky := Vector3(global_position.x, RADIUS + 0.01, global_position.z)
			var st := PhysicsServer3D.body_get_direct_state(get_rid())
			if st != null and st.get_contact_count() > 0:
				var raw := st.get_contact_local_position(0)
				if raw.is_finite() and raw.distance_to(global_position) < 1.5:
					contact_sky = Vector3(raw.x, RADIUS + 0.01, raw.z)
			sky_first_bounce_pos = contact_sky
			sky_first_bounce_speed = speed
			sky_first_bounce_profile = attack_profile
			sky_first_bounce_team = team
			sky_first_bounce_owner = thrown_by
			sky_first_bounce_life = _life
			if game != null and is_instance_valid(game) and game.has_method("release_sky_shot_boost"):
				game.call("release_sky_shot_boost", null, sky_bounce_session)
			_bounces += 1
			_last_impact_speed = speed
			_impact(0.35, Vector3.UP)
			_impact_vfx_cd = 0.12
			var contact_sky_fx := Vector3(contact_sky.x, RADIUS + 0.01, contact_sky.z)
			_ensure_fx()
			if _fx != null and is_instance_valid(_fx) and _fx.has_method("sky_bounce"):
				_fx.call("sky_bounce", contact_sky_fx, normal, speed, Vector3(linear_velocity.x, 0.0, linear_velocity.z), sky_bounce_session)
			bounced.emit(contact_sky_fx, speed, true)
			return
	elif state == BallState.FLYING and not is_floor and sky_bounce_authorized and not body.has_method("is_flying"):
		# Contato real anterior ao quique (parede/obstáculo) invalida a promessa.
		if speed > 2.0:
			_clear_sky_bounce()

	# Se uma bola em voo (incluindo ricochete) tocar o piso, perde estado ofensivo
	if state == BallState.FLYING and _life > 0.12 and is_floor:
		state = BallState.GROUND
		attack_profile = AttackProfile.NORMAL
		ricochet_count = 0
		curve_accel = Vector3.ZERO
		pickable = true
		is_pass = false
		pass_target = null

	if is_wall:
		# Quique na parede (voando ou rolando): atrito remove RICOCHET_FRICTION da componente tangencial.
		var wall_n := normal
		var vn_w := linear_velocity.dot(wall_n)
		var vt_w := linear_velocity - wall_n * vn_w
		linear_velocity = wall_n * vn_w + vt_w * (1.0 - RICOCHET_FRICTION)
		_frame_velocity = linear_velocity
	if _impact_vfx_cd > 0.0:
		return
	_impact_vfx_cd = 0.12
	var pwr := clampf(0.08 + speed / 48.0, 0.08, 0.34)
	if FXC.enabled(10):
		pwr *= maxf(0.40, pow(FXC.n("bounce_decay"), float(_bounces)))
	_impact(pwr, normal)
	_wobble = maxf(_wobble, pwr * 0.45)
	_bounces += 1
	_last_impact_speed = speed
	var contact_pos := _contact_position(is_floor)
	_ensure_fx()
	if _fx != null and is_instance_valid(_fx) and _camera_distance_sq() > 25.0:
		if is_floor:
			_fx.bounce_floor(contact_pos, normal, speed)
		else:
			_fx.bounce_wall(contact_pos, normal, speed)
	bounced.emit(contact_pos, speed, is_floor)
	if game != null and game.has_method("spawn_impact_vfx") and _camera_distance_sq() > 25.0:
		game.spawn_impact_vfx(contact_pos, speed)

func _handle_ball_clash(other: Node) -> void:
	if other == null or not is_instance_valid(other) or not (other is RigidBody3D):
		return
	_clear_sky_bounce()
	var d = _clash_director()
	if d != null:
		d.report_contact(self, other)
		return
	# Fallback when the director is not present (tool scenes / ball-only tests):
	# feedback only. The authoritative lock never lives here.
	if _impact_vfx_cd > 0.0:
		return
	var other_vel: Vector3 = (other as RigidBody3D).linear_velocity
	var relative_speed: float = (linear_velocity - other_vel).length()
	if relative_speed < 1.8:
		return
	_impact_vfx_cd = 0.10
	var normal := _contact_normal()
	var pwr := clampf(0.10 + relative_speed / 50.0, 0.10, 0.34)
	_impact(pwr, normal)
	_wobble = maxf(_wobble, pwr * 0.45)
	_bounces += 1
	_last_impact_speed = relative_speed
	var contact_pos := _contact_position(false)
	_ensure_fx()
	if _fx != null and is_instance_valid(_fx) and _camera_distance_sq() > 25.0:
		_fx.bounce_wall(contact_pos, normal, relative_speed)
	bounced.emit(contact_pos, relative_speed, false)
	if game != null and game.has_method("spawn_impact_vfx") and _camera_distance_sq() > 25.0:
		game.spawn_impact_vfx(contact_pos, relative_speed)


# ---------------------------------------------------------------------------
# Power Clash hold API. The director/session owns time and physics; the ball
# only stores its own hold state so collisions, pickup and damage stay guarded
# from the first tick.
# ---------------------------------------------------------------------------
func _clash_director():
	if game != null and is_instance_valid(game) and game.has_method("get_power_clash_director"):
		return game.call("get_power_clash_director")
	return null


func clash_provisional_begin(partner: Node) -> bool:
	if _clash_active or _clash_pending:
		return false
	_clash_prev_freeze = freeze
	_clash_saved_velocity = linear_velocity
	_clash_saved_angular = angular_velocity
	_clash_pending = true
	_clash_active = false
	_clash_partner = partner
	_clash_visual_time = 0.0
	_clash_timer = 0.0
	_clear_trail()
	_clear_afterimages()
	_smear_current = 0.0
	_ghost_cd = 0.35
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	return true


func clash_provisional_abort(restore_velocity := true) -> void:
	if not _clash_pending:
		return
	_clash_pending = false
	_clash_active = false
	freeze = _clash_prev_freeze
	if restore_velocity:
		linear_velocity = _clash_saved_velocity
		angular_velocity = _clash_saved_angular
	else:
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
	_clash_partner = null
	_clash_timer = 0.0
	_clash_visual_time = 0.0
	_frame_velocity = linear_velocity
	_last_pos = global_position


func clash_hold_begin(session) -> void:
	if not _clash_pending:
		_clash_prev_freeze = freeze
		_clash_saved_velocity = linear_velocity
		_clash_saved_angular = angular_velocity
		_clear_trail()
		_clear_afterimages()
		_smear_current = 0.0
		_ghost_cd = 0.35
	_clash_pending = false
	_clash_active = true
	_clash_session = session
	_clash_timer = CLASH_HOLD_SECONDS
	_clash_visual_time = 0.0
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


func clash_promote(session) -> void:
	if _clash_active and _clash_session == session:
		return
	_clash_pending = false
	_clash_active = true
	_clash_session = session
	if _clash_timer <= 0.0:
		_clash_timer = CLASH_HOLD_SECONDS


func clash_set_basis(phase: int, up: Vector3, side: Vector3, axis: Vector3) -> void:
	_clash_phase = phase
	_clash_up = up.normalized() if up.length_squared() > 0.000001 else Vector3.UP
	_clash_side = side.normalized() if side.length_squared() > 0.000001 else Vector3.RIGHT
	_clash_axis = axis.normalized() if axis.length_squared() > 0.000001 else Vector3.RIGHT


func clash_hold_end(release_velocity: Vector3, release_angular: Vector3, apply := true) -> void:
	_clash_active = false
	_clash_pending = false
	_clash_session = null
	freeze = _clash_prev_freeze
	if apply:
		linear_velocity = release_velocity if release_velocity.is_finite() else Vector3.ZERO
		angular_velocity = release_angular if release_angular.is_finite() else Vector3.ZERO
	else:
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
	_clash_partner = null
	_clash_timer = 0.0
	_clash_visual_time = 0.0
	_clash_velocity = linear_velocity
	_clash_angular = angular_velocity
	_last_pos = global_position
	_frame_velocity = linear_velocity
	sleeping = false
	can_sleep = false
	_configure_trail_theme()
	_sync_visual()


func _end_clash_for_operation(reason: String) -> void:
	_clear_sky_bounce()
	if sky_prep_active:
		sky_clear_prep()
	if not _clash_active and not _clash_pending:
		return
	var d = _clash_director()
	if d != null and d.has_method("end_for_ball"):
		d.call("end_for_ball", self, reason)
		return
	clash_provisional_abort(true)
	_clash_active = false
	_clash_pending = false
	_clash_session = null
	_clash_partner = null
	freeze = false
	_clash_cooldown = 0.35

## Limpa um estado de clash orfao (sem sessao no director). Garante que
## nenhuma bola fique congelada apos captura recusada ou reset parcial.
func clash_force_clear() -> void:
	var was_pending := _clash_pending
	_clash_active = false
	_clash_pending = false
	_clash_session = null
	_clash_partner = null
	if was_pending:
		# O provisional zerou a velocidade ao congelar; devolve o estado fisico.
		linear_velocity = _clash_saved_velocity
		angular_velocity = _clash_saved_angular
		_frame_velocity = linear_velocity
	freeze = _clash_prev_freeze
	_clash_cooldown = 0.35

## Normal da muralha do perimetro: o eixo da face mais proxima (o sinal de contato nem sempre a expoe).
func _arena_wall_normal(fallback: Vector3) -> Vector3:
	var dx: float = _ST.FLOOR_HX - absf(global_position.x)
	var dz: float = _ST.FLOOR_HZ - absf(global_position.z)
	if minf(dx, dz) > 1.5:
		return fallback
	return Vector3(-signf(global_position.x), 0.0, 0.0) if dx < dz else Vector3(0.0, 0.0, -signf(global_position.z))

func _contact_normal() -> Vector3:
	var st := PhysicsServer3D.body_get_direct_state(get_rid())
	var count := st.get_contact_count() if st != null else 0
	if count <= 0:
		if global_position.y <= RADIUS + 0.12:
			return Vector3.UP
		var flat := Vector3(_frame_velocity.x, 0.0, _frame_velocity.z)
		if flat.length_squared() > 0.001:
			return -flat.normalized()
		return Vector3.UP
	var best := -INF
	var normal := Vector3.UP
	var body_basis := global_transform.basis.orthonormalized()
	var incoming := -_frame_velocity.normalized() if _frame_velocity.length_squared() > 0.01 else Vector3.ZERO
	for i in range(count):
		var n: Vector3 = (body_basis * st.get_contact_local_normal(i)).normalized()
		if n.length_squared() < 0.5:
			continue
		var score := n.dot(incoming) if incoming != Vector3.ZERO else absf(n.y)
		if score > best:
			best = score
			normal = n
	if absf(normal.y) > 0.55 and global_position.y <= RADIUS + 0.25:
		normal = Vector3.UP
	return normal

func _contact_position(is_floor: bool) -> Vector3:
	if is_floor:
		# No piso, o contato confiável é a pegada do centro da bola; o estado
		# direto do corpo pode trazer posição local ambígua após o CCD.
		return Vector3(global_position.x, RADIUS * 0.2, global_position.z)
	var pos := global_position
	var st := PhysicsServer3D.body_get_direct_state(get_rid())
	if st != null and st.get_contact_count() > 0:
		pos = global_transform * st.get_contact_local_position(0)
	return pos

func _impact(power: float, axis: Vector3 = Vector3.UP) -> void:
	_squash = maxf(_squash, power)
	_squash_vel = 0.0
	_hit_flash = maxf(_hit_flash, clampf(power * 2.1, 0.25, 0.85))
	if axis.length_squared() > 0.0001:
		_squash_axis = axis.normalized()

func _sync_visual() -> void:
	_visual_snap = true
	if visual:
		_update_visual(0.0)
	_update_shadow(0.0)

func _update_visual(delta: float) -> void:
	if visual == null:
		return
	# 1) Molas de squash & stretch + wobble
	_squash_vel += (-210.0 * _squash - 13.5 * _squash_vel) * delta
	_squash = clampf(_squash + _squash_vel * delta, -0.34, 0.46)

	_wobble_vel += (-145.0 * _wobble - 9.0 * _wobble_vel) * delta
	_wobble = clampf(_wobble + _wobble_vel * delta, -0.25, 0.25)

	_hit_flash = maxf(0.0, _hit_flash - delta * 6.5)
	_impact_frame_timer = maxf(0.0, _impact_frame_timer - delta)

	# 1b) posição visual interpolada/suavizada (remove jitter de física em alta velocidade)
	var body_gt := get_global_transform_interpolated() if is_inside_tree() else global_transform
	if _visual_snap:
		_visual_pos = body_gt.origin
		_visual_snap = false
	elif _interp_enabled:
		_visual_pos = body_gt.origin
	else:
		var smooth := 1.0 - exp(-delta * 55.0)
		_visual_pos = _visual_pos.lerp(body_gt.origin, smooth)

	var speed := linear_velocity.length()
	var flight := smoothstep(2.4, 14.5, speed) if state == BallState.FLYING else smoothstep(4.5, 16.0, speed) * 0.55
	var squash_pos := maxf(_squash, 0.0)
	var stretch := flight * (1.0 - clampf(squash_pos * 2.1, 0.0, 0.9))

	var is_idle_pickable := can_pickup() and speed < 0.35
	var t_idle := Time.get_ticks_msec() * 0.0042 + _idle_seed
	var idle_bob := 0.0
	var idle_sc := 0.0
	if is_idle_pickable:
		idle_bob = absf(sin(t_idle)) * 0.025
		idle_sc = sin(t_idle * 2.0) * 0.03

	var sy := clampf((1.0 + 0.38 * stretch + idle_sc) * (1.0 - _squash), 0.52, 1.65)
	var sxz := (1.0 - 0.16 * stretch - idle_sc * 0.5) * (1.0 + _squash * 0.58)
	var sx := clampf(sxz * (1.0 + _wobble * 0.55), 0.58, 1.24)
	var sz := clampf(sxz * (1.0 - _wobble * 0.55), 0.58, 1.24)

	# 2) orientação do eixo de deformação no nó pai 'visual'
	var deform_basis := Basis.IDENTITY
	if speed > 0.25 and flight > 0.01:
		var dir := linear_velocity / speed
		var ref := Vector3.FORWARD if absf(dir.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
		var bx := ref.cross(dir).normalized()
		var bz := bx.cross(dir).normalized()
		var flight_align := Basis(bx, dir, bz)
		var q_align := Quaternion.IDENTITY.slerp(flight_align.get_rotation_quaternion(), flight)
		deform_basis = Basis(q_align)
	var basis := deform_basis * Basis.from_scale(Vector3(sx, sy, sz))

	# 2b) squash direcional no eixo do impacto (chão/objeto/jogador), com clamps duros
	var axis := Vector3.UP
	if _squash_axis.length_squared() > 0.0001:
		axis = _squash_axis.normalized()
	var sd := clampf(_squash, -0.30, 0.42)
	var along := clampf(1.0 - sd * 0.45, 0.74, 1.18)
	var across := clampf(1.0 + sd * 0.24, 0.88, 1.14)
	if absf(along - across) > 0.0001:
		var w := along - across
		var outer := Basis(axis * axis.x, axis * axis.y, axis * axis.z)
		var tensor := Basis(
			Vector3(across, 0.0, 0.0) + outer.x * w,
			Vector3(0.0, across, 0.0) + outer.y * w,
			Vector3(0.0, 0.0, across) + outer.z * w
		)
		basis = tensor * basis
	basis = Basis(basis.x.limit_length(1.65), basis.y.limit_length(1.65), basis.z.limit_length(1.65))
	visual.global_transform = Transform3D(basis, _visual_pos + Vector3(0.0, idle_bob, 0.0))
	if _clash_active:
		var ct := _clash_visual_time
		var cp := float(_clash_phase) * PI
		var cosmetic := _clash_up * (sin(ct * 35.0 + cp) * 0.018) \
			+ _clash_side * (cos(ct * 28.0 + cp) * 0.017)
		visual.global_position += cosmetic

	# 3) rotação PURA da superfície no filho '_mesh_instance' (rolamento/giro)
	var flat_vel := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var flat_speed := flat_vel.length()
	if flat_speed > 0.05 and delta > 0.0:
		var roll_axis := Vector3.UP.cross(flat_vel / flat_speed)
		if roll_axis.length_squared() > 0.0001:
			var roll_angle := (flat_speed * delta) / RADIUS
			_roll_quat = (Quaternion(roll_axis.normalized(), roll_angle) * _roll_quat).normalized()

	if speed > 0.25 and delta > 0.0:
		_twist += delta * (4.5 + speed * 0.85)
		_pitch_spin += delta * (3.0 + speed * 0.45)

	if _mesh_instance:
		var air_spin_q := (Basis(Vector3.UP, _twist) * Basis(Vector3.RIGHT, _pitch_spin * 0.45)).get_rotation_quaternion()
		_mesh_instance.basis = Basis(_roll_quat.slerp(air_spin_q, flight))

	# 4) smear nativo no shader + afterimage periódico em super arremessos
	var target_smear := 0.0
	if state == BallState.FLYING and speed > 11.5:
		target_smear = clampf((speed - 11.5) * 0.085, 0.0, 1.35)
		if is_pass:
			target_smear *= 0.40
		elif attack_profile in [AttackProfile.POWER, AttackProfile.PARRY, AttackProfile.VOLLEY]:
			target_smear = minf(target_smear * 1.25, 1.65)
	_smear_current = lerpf(_smear_current, target_smear, clampf(delta * 20.0, 0.0, 1.0))

	if _ball_mat:
		_ball_mat.set_shader_parameter("hit_flash", _hit_flash)
		_ball_mat.set_shader_parameter("impact_frame", 1.0 if _impact_frame_timer > 0.0 else 0.0)
		_ball_mat.set_shader_parameter("pickable_pulse", 1.0 if is_idle_pickable else 0.0)
		var curve_twist := clampf(curve_accel.length() * 0.08, 0.0, 1.2)
		_ball_mat.set_shader_parameter("spin_twist", clampf(speed * 0.06 + curve_twist, 0.0, 2.2) if state == BallState.FLYING else 0.0)
		_ball_mat.set_shader_parameter("smear_strength", _smear_current)
		_ball_mat.set_shader_parameter("velocity_world", linear_velocity)
		if speed > 0.1:
			_ball_mat.set_shader_parameter("smear_dir_world", linear_velocity / speed)
		var pickup_glow := 0.0
		if is_idle_pickable:
			pickup_glow = 0.16 + 0.10 * (0.5 + 0.5 * sin(t_idle * 3.2))
		_ball_mat.set_shader_parameter("pickup_glow", pickup_glow)
		var charge := clampf((speed - 13.0) / 11.0, 0.0, 0.85) if state == BallState.FLYING and not is_pass else 0.0
		if attack_profile in [AttackProfile.PARRY, AttackProfile.VOLLEY]:
			charge = maxf(charge, 0.85)
		if FXC.enabled(13) and state == BallState.HELD and thrown_by != null and is_instance_valid(thrown_by):
			if int(thrown_by.get("special_points")) >= 4:
				charge = maxf(charge, 0.62 + 0.23 * sin(t_idle * 2.6))
		if _threat > 0.0:
			charge = maxf(charge, 0.45 * _threat * (0.65 + 0.35 * sin(t_idle * 3.4)))
		_ball_mat.set_shader_parameter("charge_level", charge)

	_update_echo_layers(speed, delta)
	_update_landing_marker()

func _build_helix() -> void:
	_helix_mesh = ImmediateMesh.new()
	_helix_node = MeshInstance3D.new()
	_helix_node.mesh = _helix_mesh
	_helix_node.top_level = true
	_helix_node.visible = false
	_helix_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_helix_node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_helix_mat = ShaderMaterial.new()
	_helix_mat.shader = HELIX_SHADER
	_helix_mat.set_shader_parameter("tint", HELIX_COLOR)
	_helix_node.material_override = _helix_mat
	add_child(_helix_node)
	_helix_node.global_transform = Transform3D.IDENTITY


## Inicia a fita helicoidal no disparo (so chamada com HELIX_MIN_SPEED ou mais).
func _start_helix(origin: Vector3, dir: Vector3) -> void:
	if _helix_node == null:
		return
	_helix_origin = origin
	_helix_head = origin
	_helix_dir = dir.normalized()
	_helix_age = 0.0
	_helix_phase0 = randf() * TAU
	var skin = _ball_mat.get_shader_parameter("base_color") if _ball_mat != null else null
	if skin is Color:
		_helix_mat.set_shader_parameter("edge_color", skin)
	_helix_node.visible = true


## A ponta da fita acompanha a bola por HELIX_FOLLOW_TIME; depois ela para e o rastro some.
func _update_helix(delta: float) -> void:
	if _helix_node == null or not _helix_node.visible:
		return
	if state == BallState.HELD or _helix_age > HELIX_FOLLOW_TIME + HELIX_FADE_TIME:
		_helix_node.visible = false
		_helix_mesh.clear_surfaces()
		_helix_age = 999.0
		return
	_helix_age += delta
	if _helix_age <= HELIX_FOLLOW_TIME:
		_helix_head = _visual_pos
	var seg := _helix_head - _helix_origin
	var length := seg.length()
	_helix_mesh.clear_surfaces()
	if length < 0.12:
		return
	var dir := seg / length
	var u := dir.cross(Vector3.UP)
	if u.length() < 0.1:
		u = dir.cross(Vector3.RIGHT)
	u = u.normalized()
	var v := dir.cross(u)
	var past := maxf(0.0, _helix_age - HELIX_FOLLOW_TIME) / HELIX_FADE_TIME
	var fade := 1.0 - smoothstep(0.0, 1.0, past)
	var grow := 1.0 + 0.6 * past
	var n := clampi(int(length / 0.06), 4, 120)
	var spin := _helix_phase0 + HELIX_SPIN * _helix_age
	_helix_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(n + 1):
		var f := float(i) / float(n)
		var s := f * length
		# Assimetria (pedido do criador): passo, raio, achatamento, centro e largura variam ao longo da fita,
		# com sementes sorteadas a cada disparo, para nao ficar uma helice perfeita.
		var sd := _helix_phase0
		var ang := TAU * (s / HELIX_PITCH + 0.16 * sin(s * 1.3 + sd) + 0.07 * sin(s * 3.1 + sd * 2.0)) + spin
		var rad := HELIX_RADIUS * (1.0 + 0.30 * sin(s * 1.9 + sd * 1.7) + 0.14 * sin(s * 4.3 + sd * 0.6))
		var ru := 1.0
		var rv := 0.72 + 0.2 * sin(s * 0.8 + sd)
		var tilt := 0.6 * sin(s * 0.7 + sd * 3.0)
		var ca := cos(ang)
		var sa := sin(ang)
		var radial := u * (ca * ru * cos(tilt) - sa * rv * sin(tilt)) + v * (ca * ru * sin(tilt) + sa * rv * cos(tilt))
		var drift := (u * sin(s * 0.9 + sd * 2.3) + v * cos(s * 1.1 + sd)) * 0.10
		# Comeca GRANDE junto da bola (f = 1) e vai ficando menor ate a ponta (f = 0), que some em opacidade.
		var taper := 0.10 + 0.90 * pow(f, 0.85)
		var c := _helix_origin + dir * s + radial * rad * taper * grow + drift * taper
		var a := fade * smoothstep(0.0, 0.55, f)
		var w := HELIX_WIDTH * taper * (0.72 + 0.5 * (0.5 + 0.5 * sin(s * 5.3 + sd * 4.1)))
		var col := Color(1.0, 1.0, 1.0, a)
		_helix_mesh.surface_set_color(col)
		_helix_mesh.surface_set_uv(Vector2(f, 0.0))
		_helix_mesh.surface_add_vertex(c - dir * w * 0.5)
		_helix_mesh.surface_set_color(col)
		_helix_mesh.surface_set_uv(Vector2(f, 1.0))
		_helix_mesh.surface_add_vertex(c + dir * w * 0.5)
	_helix_mesh.surface_end()


func _build_echo_layers() -> void:
	if _mesh_instance == null or _mesh_instance.mesh == null:
		return
	var col := Color(1.0, 0.541, 0.239)
	var aabb := _mesh_instance.mesh.get_aabb()
	for i in range(ECHO_LAYERS):
		var layer := MeshInstance3D.new()
		layer.mesh = _mesh_instance.mesh
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.top_level = true
		layer.visible = false
		layer.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var mat := SmearFX.make_ball_echo_material(_ball_mat, aabb, col, 0.6 / float(i + 1), 17.3 * float(i + 1))
		layer.material_override = mat
		visual.add_child(layer)
		_echo_layers.append(layer)
		_echo_mats.append(mat)


## Reforca momentanea do eco (lancamento, ricochete, tapa, botao do lab).
func pulse_echo(amount: float = 1.0) -> void:
	_echo_pulse = maxf(_echo_pulse, amount)


## As camadas seguem a bola a cada quadro, atras dela: a forca vem da velocidade (e do pulso).
func _update_echo_layers(spd: float, delta: float) -> void:
	if _echo_layers.is_empty() or _mesh_instance == null:
		return
	_echo_pulse = maxf(0.0, _echo_pulse - delta * 3.0)
	var thr: float = FXC.n("ghost_speed") if FXC.enabled(3) else 21.5
	var flying := state == BallState.FLYING and not is_pass and spd > 1.0
	var k := clampf((spd - thr * 0.75) / 14.0, 0.0, 1.0) if flying else 0.0
	k = maxf(k, _echo_pulse * 0.8)
	var show_it := k > 0.03 and _camera_distance_sq() > 25.0
	var back := -(linear_velocity / spd) if spd > 0.5 else Vector3.ZERO
	if back == Vector3.ZERO:
		back = -Vector3.RIGHT
	# comprimento da bola no sentido do voo (diametro x o esticamento do squash & stretch)
	var stretch := clampf(visual.global_transform.basis.get_scale().y, 1.0, 1.8) if visual != null else 1.0
	var extent := RADIUS * 2.0 * stretch
	var skin = _ball_mat.get_shader_parameter("base_color") if _ball_mat != null else null
	for i in range(_echo_layers.size()):
		var layer := _echo_layers[i]
		layer.visible = show_it
		if not show_it:
			continue
		if skin is Color:
			_echo_mats[i].set_shader_parameter("base_albedo", skin)
		var xf := _mesh_instance.global_transform
		# Cada camada nasce no fim da bola e segue para tras: nunca cobre o modelo (fica ATRAS dele).
		xf.origin += back * extent * (0.95 + 0.85 * float(i))
		layer.global_transform = xf
		var m := _echo_mats[i]
		m.set_shader_parameter("dissipate_dir_world", back)
		m.set_shader_parameter("layer_alpha", (0.65 / float(i + 1)) * clampf(k * 1.3, 0.0, 1.0))
		m.set_shader_parameter("echo_progress", 0.30 + 0.12 * float(i))


func _camera_distance_sq() -> float:
	if not is_inside_tree():
		return 1e12
	var vp := get_viewport()
	if vp == null:
		return 1e12
	var cam := vp.get_camera_3d()
	if cam == null:
		return 1e12
	return cam.global_position.distance_squared_to(_visual_pos)

func _update_trail() -> void:
	if _trail_node == null:
		return
	var speed := linear_velocity.length()
	var active_flight := state == BallState.FLYING and speed > 5.0

	# Perto da câmera a fita vira uma parede branca; esconde em vez de cobrir a tela.
	if _camera_distance_sq() < 5.06:
		_trail_points.clear()
		_trail_has_last = false
		_trail_mesh.clear_surfaces()
		_trail_node.visible = false
		if _sparks:
			_sparks.emitting = false
		return
	if not _trail_node.visible:
		_trail_node.visible = true

	if _sparks:
		_sparks.global_position = _visual_pos
		var spark_ratio := clampf(remap(speed, 10.0, 26.0, 0.0, 1.0), 0.0, 1.0) if active_flight else 0.0
		_sparks.amount_ratio = spark_ratio * (0.40 if is_pass else 1.0)
		_sparks.emitting = spark_ratio > 0.08
		if _sparks_ppm != null:
			if FXC.enabled(6) and speed > 1.0:
				_sparks_ppm.direction = -linear_velocity / speed
				_sparks_ppm.spread = 22.0
				_sparks_ppm.initial_velocity_min = 1.8
				_sparks_ppm.initial_velocity_max = 4.6
			else:
				_sparks_ppm.direction = Vector3(0.0, 0.2, 0.0)
				_sparks_ppm.spread = 45.0
				_sparks_ppm.initial_velocity_min = 0.8
				_sparks_ppm.initial_velocity_max = 2.4

	if active_flight:
		var cur := _visual_pos
		if _trail_has_last and cur.distance_squared_to(_trail_last_pos) > 4.0:
			_trail_points.clear()
			_trail_has_last = false
		if not _trail_has_last:
			_trail_last_pos = cur
			_trail_has_last = true
			_trail_points.append({"pos": cur, "time": _trail_time, "dist": _trail_cum_dist})
		else:
			var d := cur.distance_to(_trail_last_pos)
			if d >= TRAIL_SAMPLE_DIST:
				_trail_cum_dist += d
				_trail_points.append({"pos": cur, "time": _trail_time, "dist": _trail_cum_dist})
				_trail_last_pos = cur
				while _trail_points.size() > TRAIL_MAX_POINTS:
					_trail_points.pop_front()

	if active_flight:
		_trail_life = TRAIL_LIFETIME
		if FXC.enabled(4) and not is_pass:
			var ch := clampf((speed - 13.0) / 11.0, 0.0, 1.0)
			var prof := 0.35 if attack_profile in [AttackProfile.POWER, AttackProfile.PARRY, AttackProfile.VOLLEY] else 0.0
			_trail_life = TRAIL_LIFETIME * (1.0 + FXC.n("trail_gain") * ch + prof)
	var new_threat := _compute_threat()
	if _threat > 0.0 and new_threat <= 0.0:
		_configure_trail_theme()
	_threat = new_threat
	var had_points := not _trail_points.is_empty()
	while not _trail_points.is_empty():
		if _trail_time - float(_trail_points[0]["time"]) > _trail_life:
			_trail_points.pop_front()
		else:
			break

	if _trail_points.size() < 2:
		if had_points:
			_trail_mesh.clear_surfaces()
		return

	_rebuild_trail_mesh(speed)

func _rebuild_trail_mesh(speed: float) -> void:
	_trail_mesh.clear_surfaces()
	var n := _trail_points.size()
	if n < 2:
		return

	var damage_f := clampf(damage / 25.0, 0.8, 1.25)
	var speed_factor := clampf(remap(speed, 5.0, 24.0, 0.55, 1.35), 0.55, 1.35)
	var base_half_w := RADIUS * (0.45 if is_pass else (1.42 if attack_profile in [AttackProfile.POWER, AttackProfile.PARRY, AttackProfile.VOLLEY] else 1.20))
	base_half_w *= speed_factor * (0.90 + 0.10 * damage_f)
	if _trail_mat:
		_trail_mat.set_shader_parameter("intensity", clampf(remap(speed, 6.0, 24.0, 0.45, 1.25), 0.45, 1.25) * (0.80 if is_pass else 1.0))

	if _threat > 0.0 and _trail_mat:
		_trail_mat.set_shader_parameter("edge_color", Color(FXC.c("threat").r, FXC.c("threat").g, FXC.c("threat").b, clampf(0.35 + 0.55 * _threat, 0.0, 0.9)))
		_trail_mat.set_shader_parameter("core_color", Color(1.0, 0.30, 0.16, 0.95))
		var pulse := 1.0 + 0.30 * _threat * sin(_trail_time * 18.0)
		_trail_mat.set_shader_parameter("intensity", clampf(remap(speed, 6.0, 24.0, 0.45, 1.25), 0.45, 1.25) * pulse)
	var curve_mag := 0.0
	if FXC.enabled(5) and not is_pass:
		curve_mag = clampf(curve_accel.length() * 0.08, 0.0, 1.2) / 1.2 * clampf(1.0 - _life * 0.65, 0.25, 1.0)
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var cam_pos := cam.global_position if cam != null else Vector3(0.0, 8.0, 20.0)

	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(n - 1):
		var p0: Vector3 = _trail_points[i]["pos"]
		var p1: Vector3 = _trail_points[i + 1]["pos"]
		var seg := p1 - p0
		if seg.length_squared() < 0.00001:
			continue
		var fwd := seg.normalized()
		var mid := (p0 + p1) * 0.5
		var to_cam := cam_pos - mid
		var side := fwd.cross(to_cam)
		if side.length_squared() < 0.0001:
			var ref := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
			side = fwd.cross(ref)
		side = side.normalized()
		var norm := side.cross(fwd).normalized()
		if norm.dot(to_cam) < 0.0:
			norm = -norm

		var u0 := float(i) / float(n - 1)
		var u1 := float(i + 1) / float(n - 1)
		var age0 := 1.0 - clampf((_trail_time - float(_trail_points[i]["time"])) / _trail_life, 0.0, 1.0)
		var age1 := 1.0 - clampf((_trail_time - float(_trail_points[i + 1]["time"])) / _trail_life, 0.0, 1.0)
		var w0 := base_half_w * (0.15 + 0.85 * u0) * age0
		var w1 := base_half_w * (0.15 + 0.85 * u1) * age1
		var d0 := float(_trail_points[i]["dist"])
		var d1 := float(_trail_points[i + 1]["dist"])

		var alpha_mul := 0.55 if is_pass else 1.0
		var c0 := Color(1.0, 1.0, 1.0, age0 * alpha_mul)
		var c1 := Color(1.0, 1.0, 1.0, age1 * alpha_mul)

		var p0w := p0
		var p1w := p1
		if curve_mag > 0.0:
			p0w += side * (sin(d0 * 7.0 - _trail_time * 26.0) * FXC.n("curve_wave") * curve_mag * u0)
			p1w += side * (sin(d1 * 7.0 - _trail_time * 26.0) * FXC.n("curve_wave") * curve_mag * u1)
		var a0 := p0w - side * w0
		var b0 := p0w + side * w0
		var a1 := p1w - side * w1
		var b1 := p1w + side * w1

		_trail_mesh.surface_set_normal(norm)
		_trail_mesh.surface_set_color(c0)
		_trail_mesh.surface_set_uv(Vector2(u0, 0.0))
		_trail_mesh.surface_set_uv2(Vector2(d0, 0.0))
		_trail_mesh.surface_add_vertex(a0)
		_trail_mesh.surface_set_normal(norm)
		_trail_mesh.surface_set_color(c0)
		_trail_mesh.surface_set_uv(Vector2(u0, 1.0))
		_trail_mesh.surface_set_uv2(Vector2(d0, 1.0))
		_trail_mesh.surface_add_vertex(b0)
		_trail_mesh.surface_set_normal(norm)
		_trail_mesh.surface_set_color(c1)
		_trail_mesh.surface_set_uv(Vector2(u1, 1.0))
		_trail_mesh.surface_set_uv2(Vector2(d1, 1.0))
		_trail_mesh.surface_add_vertex(b1)

		_trail_mesh.surface_set_normal(norm)
		_trail_mesh.surface_set_color(c0)
		_trail_mesh.surface_set_uv(Vector2(u0, 0.0))
		_trail_mesh.surface_set_uv2(Vector2(d0, 0.0))
		_trail_mesh.surface_add_vertex(a0)
		_trail_mesh.surface_set_normal(norm)
		_trail_mesh.surface_set_color(c1)
		_trail_mesh.surface_set_uv(Vector2(u1, 1.0))
		_trail_mesh.surface_set_uv2(Vector2(d1, 1.0))
		_trail_mesh.surface_add_vertex(b1)
		_trail_mesh.surface_set_normal(norm)
		_trail_mesh.surface_set_color(c1)
		_trail_mesh.surface_set_uv(Vector2(u1, 0.0))
		_trail_mesh.surface_set_uv2(Vector2(d1, 0.0))
		_trail_mesh.surface_add_vertex(a1)
	_trail_mesh.surface_end()

func _update_shadow(delta: float = 0.0) -> void:
	if _shadow_node == null or not is_instance_valid(_shadow_node):
		return
	var enabled := state != BallState.HELD and visible
	if _shadow_node.has_method("update_shadow"):
		_shadow_node.update_shadow(_visual_pos, enabled, delta)

func _physics_process(delta: float) -> void:
	if state == BallState.HELD:
		return
	if _clash_active or _clash_pending:
		return
	if _clash_cooldown > 0.0:
		_clash_cooldown = maxf(0.0, _clash_cooldown - delta)
	_frame_velocity = linear_velocity
	_life += delta
	if _impact_vfx_cd > 0.0:
		_impact_vfx_cd = maxf(0.0, _impact_vfx_cd - delta)
	if _pickup_delay > 0.0:
		_pickup_delay -= delta
		if _pickup_delay <= 0.0:
			pickable = true

	if not _hit_history.is_empty():
		var expired: Array = []
		for k in _hit_history:
			var rem: float = float(_hit_history[k]) - delta
			if rem <= 0.0:
				expired.append(k)
			else:
				_hit_history[k] = rem
		for k in expired:
			_hit_history.erase(k)

	var p := global_position
	if absf(p.x) > _ST.FLOOR_HX + 2.0 or absf(p.z) > _ST.FLOOR_HZ + 1.8 or p.y < -2.0:
		reset_to_spawn()
		return

	if state == BallState.GROUND and linear_velocity.length_squared() < 1.0:
		if _is_in_dead_zone(p):
			_unreachable_timer += delta
			if _unreachable_timer >= DEAD_BALL_RECOVERY_TIME:
				# Nada teleporta (criador, 2026-12-11): a bola fora de alcance recebe um empurrao
				# fisico para o centro e rola ate onde alguem a alcanca.
				var inward := Vector3(-p.x, 0.0, -p.z)
				if inward.length_squared() > 0.0001:
					# Velocidade direta (e nao impulso): acorda o corpo que o motor ja pos para dormir.
					can_sleep = false
					sleeping = false
					linear_velocity = inward.normalized() * DEAD_BALL_NUDGE_SPEED
				_unreachable_timer = 0.0
		else:
			_unreachable_timer = 0.0
	else:
		_unreachable_timer = 0.0

	if state == BallState.FLYING and game and game.is_playing():
		if not is_pass and curve_accel.length_squared() > 0.01:
			var curve_fade := clampf(1.0 - _life * 0.65, 0.25, 1.0)
			linear_velocity += curve_accel * (curve_fade * delta)
		_check_hits()
		if state != BallState.FLYING:
			return
		if _life > 0.85 and linear_velocity.length() < 1.2 and not sky_prep_active:
			state = BallState.GROUND
			attack_profile = AttackProfile.NORMAL
			is_pass = false
			pass_target = null
			ricochet_count = 0
			curve_accel = Vector3.ZERO
			pickable = true
	if physics_material_override != null:
		var bnc := 0.32
		if FXC.enabled(11):
			# velocidade de impacto = a maior entre a vertical (chao) e a horizontal (parede);
			# usar so a vertical deixava a bola morta ao bater na parede (restituicao minima)
			var impact := maxf(absf(linear_velocity.y), Vector2(linear_velocity.x, linear_velocity.z).length())
			bnc = clampf(remap(impact, 1.5, 12.0, 0.14, FXC.n("bounce_base")), 0.14, maxf(0.14, FXC.n("bounce_base"))) * maxf(0.55, pow(0.9, float(_bounces)))
		physics_material_override.bounce = bnc
		# O atrito da muralha e o RICOCHET_FRICTION (aplicado em _on_body_entered); a muralha tem
		# material de atrito zero, entao o atrito do material da bola so age no chao.
		physics_material_override.friction = FXC.n("friction")
	_update_ground_motion(delta)
	can_sleep = state == BallState.GROUND and _is_settled()
	_last_pos = global_position

func _update_ground_motion(delta: float) -> void:
	if state != BallState.GROUND:
		can_sleep = false
		return
	var grounded := global_position.y <= RADIUS + 0.10 and absf(linear_velocity.y) < 1.8
	if not grounded:
		return
	var hv := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	# Atrito de quadra: a velocidade horizontal cai 75% a cada segundo rolando no chão.
	hv *= pow(1.0 - FXC.n("ground_decel"), delta)
	if hv.length() < 0.25:
		hv = Vector3.ZERO
	linear_velocity.x = hv.x
	linear_velocity.z = hv.z
	var hs := hv.length()
	if hs > 0.45:
		# rolagem sem escorregamento: omega = (up x v) / raio
		var target_spin := Vector3.UP.cross(hv / hs) * (hs / RADIUS)
		angular_velocity = angular_velocity.lerp(target_spin, clampf(delta * 9.0, 0.0, 1.0))

func _is_in_dead_zone(p: Vector3) -> bool:
	# Presa acima da altura alcançável (ex.: topo de mureta)
	if p.y >= 1.35:
		return true
	if game != null and game.has_method("is_ball_in_reach"):
		return not game.is_ball_in_reach(p)
	return false

func _is_settled() -> bool:
	if state != BallState.GROUND:
		return false
	if global_position.y > RADIUS + 0.10:
		return false
	return linear_velocity.length() < 0.18 and angular_velocity.length() < 1.0

func _check_hits() -> void:
	if _clash_active or _clash_pending:
		return
	if not is_inside_tree():
		return
	var world := get_world_3d()
	if world == null:
		return
	var space := world.direct_space_state
	if space == null:
		return
	var hit_mask := HIT_LAYER | OUTER_LAYER # apoio tambem pode pegar a bola no ar
	_ray_query.collision_mask = hit_mask
	_hit_shape_query.collision_mask = hit_mask
	var start := _last_pos
	var end := global_position
	var dist := start.distance_to(end)
	# subdivide a varredura para bolas muito rápidas não atravessarem jogadores
	var steps := clampi(int(ceil(dist / SWEEP_STEP)), 1, SWEEP_MAX_STEPS)
	var prev := start
	for i in range(1, steps + 1):
		var t := float(i) / float(steps)
		var sample := start.lerp(end, t)
		if prev.distance_squared_to(sample) > 0.000001:
			_ray_query.from = prev
			_ray_query.to = sample
			var hit: Dictionary = space.intersect_ray(_ray_query)
			if not hit.is_empty():
				if _handle_player_hit(hit.get("collider"), hit.get("position", sample)):
					return
		_hit_shape_query.transform = Transform3D(Basis.IDENTITY, sample)
		var overlaps := space.intersect_shape(_hit_shape_query, 4)
		if overlaps.size() > 1:
			# Ordem de resultado nao e garantida; o contato mais proximo do
			# centro da bola decide o primeiro impacto do frame.
			overlaps.sort_custom(func(a, b):
				var ca = a.get("collider")
				var cb = b.get("collider")
				if not is_instance_valid(ca) or not is_instance_valid(cb):
					return false
				return sample.distance_squared_to(ca.global_position + Vector3(0.0, 0.9, 0.0)) < sample.distance_squared_to(cb.global_position + Vector3(0.0, 0.9, 0.0))
			)
		for result in overlaps:
			if _handle_player_hit(result.get("collider"), sample):
				return
		prev = sample

func _handle_player_hit(collider, pos: Vector3) -> bool:
	if _clash_active or _clash_pending:
		return false
	if collider is Area3D and is_instance_valid(collider):
		collider = collider.get_parent()
	if collider == null or not is_instance_valid(collider):
		return false
	if not collider.has_method("is_inner"):
		return false
	if not collider.alive:
		return false
	if collider == thrown_by and ricochet_count == 0:
		return false
	if _hit_history.has(collider.get_instance_id()):
		return false
	if not is_pass and not collider.is_inner():
		# Jogador de apoio: nao leva dano, mas pega a bola no ar se a janela de captura estiver aberta.
		if state == BallState.FLYING and "catch_timer" in collider and float(collider.catch_timer) > 0.0 \
				and not bool(collider.has_ball) and game != null and game.is_playing():
			if bool(collider.call("catch_ball", self)):
				return true
		return false
	if collider.team == team:
		if is_pass and state == BallState.FLYING:
			# O passe só pode ser recebido pelo alvo declarado. Um aliado
			# fora do alvo não intercepta a bola no meio do trajeto.
			if pass_target != null and is_instance_valid(pass_target) and collider != pass_target:
				return false
			if game != null and game.has_method("on_pass_received"):
				# Se a recepcao for recusada (ex.: clash), a bola continua
				# voando: nao confirma posse nem interrompe a varredura.
				if bool(game.on_pass_received(collider, self)):
					return true
				# Evita uma rajada de rejections do mesmo alvo no mesmo sweep.
				_hit_history[collider.get_instance_id()] = 0.15
				return false
			return true
		return false
	if is_pass or not collider.is_inner():
		return false
	if collider.has_method("is_invulnerable") and bool(collider.is_invulnerable()):
		return false
	if game == null or not game.is_playing():
		return false

	var speed := linear_velocity.length()
	var dir := linear_velocity.normalized() if speed > 0.01 else Vector3.UP
	_impact(0.36, dir)
	_last_impact_speed = speed

	var catch_timer := 0.0
	var already_holding := false
	if "catch_timer" in collider:
		catch_timer = float(collider.catch_timer)
	if "has_ball" in collider:
		already_holding = bool(collider.has_ball)
	if catch_timer <= 0.0 or already_holding:
		hit_player.emit(pos, speed)

	var push := Vector3.ZERO
	if linear_velocity.length_squared() > 0.01:
		push = linear_velocity.normalized() * (RADIUS * 1.1)
	if game.has_method("spawn_impact_vfx"):
		game.spawn_impact_vfx(pos, speed)
	if game.has_method("on_ball_hit"):
		game.on_ball_hit(collider, self, pos - push)
	return true

func _ensure_fx() -> void:
	if _fx != null and is_instance_valid(_fx):
		return
	if not is_inside_tree():
		return
	_fx = BALL_IMPACT_FX_SCRIPT.new()
	_fx.name = (name + "FX") if name != "" else "BallFX"
	var parent := get_parent()
	if parent != null and parent.is_inside_tree() and not parent.is_queued_for_deletion():
		parent.add_child(_fx)
	else:
		add_child(_fx)

func _clear_afterimages() -> void:
	for n in _afterimage_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_afterimage_nodes.clear()


func _clear_fx() -> void:
	_clear_trail()
	_clear_afterimages()
	for n in _transient_rings:
		if is_instance_valid(n):
			n.queue_free()
	_transient_rings.clear()
	if _shadow_node != null and is_instance_valid(_shadow_node):
		if _shadow_node.has_method("hide_shadow"):
			_shadow_node.hide_shadow()
		else:
			_shadow_node.visible = false
	if _fx != null and is_instance_valid(_fx):
		_fx.clear_all()

func _exit_tree() -> void:
	if _clash_active or _clash_pending:
		var d = _clash_director()
		if d != null and game != null and is_instance_valid(game) and game.is_inside_tree() and not game.is_queued_for_deletion():
			d.call("end_for_ball", self, "removed")
		else:
			clash_hold_end(Vector3.ZERO, Vector3.ZERO, false)
	for n in _transient_rings:
		if is_instance_valid(n):
			n.queue_free()
	_transient_rings.clear()
	_clear_afterimages()
	if _fx != null and is_instance_valid(_fx):
		_fx.queue_free()
		_fx = null


## Item 15: bola inimiga voando na direcao do jogador controlado.
func _compute_threat() -> float:
	if not FXC.enabled(15) or state != BallState.FLYING or is_pass or game == null:
		return 0.0
	var h = game.get("human")
	if h == null or not is_instance_valid(h) or int(h.get("team")) == team:
		return 0.0
	var sp := linear_velocity.length()
	if sp < 6.0:
		return 0.0
	var dir := linear_velocity / sp
	var to: Vector3 = (h as Node3D).global_position + Vector3(0.0, 0.9, 0.0) - global_position
	var along := to.dot(dir)
	if along < 0.5 or along > FXC.n("threat_range"):
		return 0.0
	var perp := (to - dir * along).length()
	if perp > 1.3:
		return 0.0
	return clampf(1.0 - perp / 1.3, 0.0, 1.0) * clampf(1.0 - along / FXC.n("threat_range") * 0.6, 0.0, 1.0)

## Item 12: anel no ponto de queda previsto (lobs e Sky Counter).
func _build_landing_marker() -> void:
	_landing_mat = ShaderMaterial.new()
	_landing_mat.shader = LANDING_SHADER
	_landing_mat.set_shader_parameter("color", Color(FXC.c("landing").r, FXC.c("landing").g, FXC.c("landing").b, 0.0))
	_landing_node = MeshInstance3D.new()
	_landing_node.name = "BallLandingMarker"
	_landing_node.top_level = true
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.0, 1.0)
	pm.orientation = PlaneMesh.FACE_Y
	_landing_node.mesh = pm
	_landing_node.material_override = _landing_mat
	_landing_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_landing_node.extra_cull_margin = 4.0
	_landing_node.visible = false
	add_child(_landing_node)

func _update_landing_marker() -> void:
	if _landing_node == null:
		return
	var shown := false
	if FXC.enabled(12) and not is_pass and state != BallState.HELD and visible:
		var g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * gravity_scale
		var h := global_position.y - RADIUS
		var sp := linear_velocity.length()
		var lob := sp < 16.0 or sky_prep_active or sky_second_floor or sky_bounce_authorized
		if g > 0.1 and h > 1.2 and lob:
			var vy := linear_velocity.y
			var tfall := (vy + sqrt(vy * vy + 2.0 * g * h)) / g
			if tfall > 0.3:
				var d := maxf(linear_damp, 0.01)
				var k := (1.0 - exp(-d * tfall)) / d
				var land := global_position + Vector3(linear_velocity.x, 0.0, linear_velocity.z) * k
				land.x = clampf(land.x, -_ST.FLOOR_HX, _ST.FLOOR_HX)
				land.z = clampf(land.z, -_ST.FLOOR_HZ, _ST.FLOOR_HZ)
				_landing_node.global_position = Vector3(land.x, 0.052, land.z)
				var near := clampf(tfall / 1.6, 0.0, 1.0)
				_landing_node.scale = Vector3.ONE * (0.75 + 0.9 * near) * FXC.FX_SCALE
				_landing_mat.set_shader_parameter("color", Color(FXC.c("landing").r, FXC.c("landing").g, FXC.c("landing").b, 0.35 + 0.5 * (1.0 - near)))
				shown = true
	_landing_node.visible = shown
