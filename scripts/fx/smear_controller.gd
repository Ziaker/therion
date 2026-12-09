class_name SmearController
extends Node

## Controller unificado de VFX (Godot 4) — substitui os controllers antigos conflitantes.
## Orquestra as 3 famílias sem conflito:
##   1) Smear contínuo por velocidade + Impact Frame + Hit Flash
##   2) AfterImageBlink (capturando a pose ANTES do teleporte + lascas 3D independentes)
##   3) Echo Phase (jitter horizontal + camadas fantasma + espinhos)

@export var target_meshes: Array[MeshInstance3D] = []

@export_group("Smear por Velocidade")
@export var enable_velocity_smear: bool = false
@export var smear_material: ShaderMaterial
@export var velocity_scale: float = 0.09
@export var max_smear: float = 1.8
@export var min_speed_threshold: float = 1.5
@export var smooth_speed: float = 22.0

@export_group("AfterImage Blink & Echo")
@export_range(1, 5) var ghost_count: int = 2
@export var ghost_duration: float = 0.46
@export var settle_duration: float = 0.20
@export var blink_strength: float = 1.28
@export_enum("Direção do Teleporte:1", "Para Trás (Rastro):-1") var dissipate_sign: int = 1
@export var spawn_independent_shards: bool = true
@export_range(1, 4) var echo_layers: int = 2
@export var echo_out_duration: float = 0.24
@export var echo_in_duration: float = 0.24
@export var echo_spike_strength: float = 1.12
@export var anime_energy_color: Color = Color(0.45, 0.92, 1.0)

var _prev_pos: Vector3
var _current_smear: float = 0.0
var _initialized: bool = false


func _ready() -> void:
	if target_meshes.is_empty():
		var parent := get_parent()
		if parent is MeshInstance3D:
			target_meshes.append(parent as MeshInstance3D)
		elif parent != null:
			for child in parent.find_children("*", "MeshInstance3D", true, false):
				target_meshes.append(child as MeshInstance3D)

	if smear_material == null and not target_meshes.is_empty():
		var mat_ov := target_meshes[0].material_override
		if mat_ov is ShaderMaterial:
			smear_material = mat_ov as ShaderMaterial

	var root_3d := _get_root_3d()
	if root_3d != null:
		_prev_pos = root_3d.global_position
		_sync_mesh_bounds()
		_initialized = true


func _get_root_3d() -> Node3D:
	if get_parent() is Node3D:
		return get_parent() as Node3D
	if not target_meshes.is_empty():
		return target_meshes[0]
	return null


func _sync_mesh_bounds() -> void:
	if target_meshes.is_empty() or smear_material == null:
		return
	var aabb: AABB = target_meshes[0].get_aabb()
	smear_material.set_shader_parameter("mesh_center", aabb.get_center())
	smear_material.set_shader_parameter("mesh_half_extents", (aabb.size * 0.5).max(Vector3(0.05, 0.05, 0.05)))


func _physics_process(delta: float) -> void:
	if not enable_velocity_smear or not _initialized or smear_material == null or delta <= 0.0:
		return
	var root_3d := _get_root_3d()
	if root_3d == null:
		return
	var pos := root_3d.global_position
	var vel := (pos - _prev_pos) / delta
	_prev_pos = pos

	var speed := vel.length()
	var target_strength := 0.0
	if speed > min_speed_threshold:
		target_strength = clampf((speed - min_speed_threshold) * velocity_scale, 0.0, max_smear)
		smear_material.set_shader_parameter("smear_dir_world", vel.normalized())

	_current_smear = lerpf(_current_smear, target_strength, clampf(smooth_speed * delta, 0.0, 1.0))
	smear_material.set_shader_parameter("smear_strength", _current_smear)


func trigger_impact_frame(duration: float = 0.06, _invert: bool = false) -> void:
	if smear_material == null or not is_inside_tree():
		return
	# Padrão seguro de fotossensibilidade: evita inversão abrupta de luminância (impact_invert sempre false)
	smear_material.set_shader_parameter("impact_invert", false)
	smear_material.set_shader_parameter("impact_frame", 0.65)
	await get_tree().create_timer(clampf(duration, 0.01, 0.12)).timeout
	if is_instance_valid(self) and is_instance_valid(smear_material):
		smear_material.set_shader_parameter("impact_frame", 0.0)


func trigger_hit_flash(duration: float = 0.08, color: Color = Color.WHITE) -> void:
	if smear_material == null or not is_inside_tree():
		return
	smear_material.set_shader_parameter("hit_flash_color", color)
	smear_material.set_shader_parameter("hit_flash", 0.75)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void:
		if is_instance_valid(smear_material):
			smear_material.set_shader_parameter("hit_flash", v)
	, 0.75, 0.0, maxf(duration, 0.01))


## Captura pose ANTES de teleportar, move o personagem e gera os fantasmas + lascas 3D.
func trigger_afterimage_blink(teleport_offset: Vector3) -> void:
	if target_meshes.is_empty():
		return
	var root_3d := _get_root_3d()
	var start_pos := root_3d.global_position if root_3d != null else target_meshes[0].global_position
	var end_pos := start_pos + teleport_offset
	var snaps := SmearFX.capture_pose_snapshots(target_meshes)
	if root_3d != null:
		root_3d.global_position = end_pos
	SmearFX.play_afterimage_blink_from_snapshots(
		snaps, target_meshes, start_pos, end_pos,
		ghost_count, ghost_duration, settle_duration, blink_strength,
		float(dissipate_sign), spawn_independent_shards
	)


func trigger_echo_phase(dir: Vector3, teleport_offset: Vector3 = Vector3.ZERO) -> void:
	if target_meshes.is_empty():
		return
	var root_3d := _get_root_3d()
	var midpoint := Callable()
	if root_3d != null and teleport_offset.length_squared() > 0.0001:
		midpoint = func() -> void:
			if is_instance_valid(root_3d):
				root_3d.global_position += teleport_offset
	SmearFX.play_echo_phase(
		target_meshes, dir * float(dissipate_sign),
		echo_out_duration, echo_in_duration, echo_spike_strength, midpoint, echo_layers
	)


func trigger_anime_flash_step(teleport_offset: Vector3) -> void:
	if target_meshes.is_empty():
		return
	var root_3d := _get_root_3d()
	var start_pos := root_3d.global_position if root_3d != null else target_meshes[0].global_position
	var end_pos := start_pos + teleport_offset
	var snaps := SmearFX.capture_pose_snapshots(target_meshes)
	var host := get_tree().current_scene if get_tree() else root_3d
	if root_3d != null:
		root_3d.global_position = end_pos
	SmearFX.play_anime_flash_step_from_snapshots(
		snaps, target_meshes, start_pos, end_pos, host,
		anime_energy_color, maxi(ghost_count, 2), float(dissipate_sign)
	)


