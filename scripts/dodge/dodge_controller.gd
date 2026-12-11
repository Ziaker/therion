class_name DodgeController
extends RefCounted
const AnimOverrides = preload("res://scripts/lab/anim_overrides.gd")
const Rules = preload("res://scripts/stats/stat_rules.gd")
## Sistema de esquiva autocontido do Therion.
##
## Dono: um Player (CharacterBody3D). Este arquivo não depende de nenhum outro
## trecho de esquiva espalhado pelo player.gd/main.gd — ele guarda estado,
## física, janelas de i-frame, cooldown, buffer, reação da IA e o VFX.
##
## Estilos aprovados:
##   AFTERIMAGE_BLINK  -> Silhueta AfterImageBlink (vídeo 1)
##   ECHO_PHASE        -> Echo Phase (vídeo 2)
## O VFX em si mora em scripts/fx/smear_fx.gd (SmearFX.*); aqui só é orquestrado.

enum VfxStyle { AFTERIMAGE_BLINK, ECHO_PHASE }

const BLOCK_DODGE_DURATION := 0.20
const BLOCK_DODGE_SPEED := 9.0
const HUMAN_COOLDOWN := 0.60
const IFRAME_TIME := 0.24
const BUFFER_TIME := 0.12
const AI_REACT_COOLDOWN := 0.38

var player: CharacterBody3D = null
var style: int = VfxStyle.AFTERIMAGE_BLINK
## Demonstração/captura: mantém o corpo visível durante o deslocamento da esquiva.
var preview_keep_visual := false

# --- Humano ---
var human_active := false
var human_dir := Vector3.ZERO
var human_speed := 0.0
var human_elapsed := 0.0
var human_reappeared := false
var human_lean := 0.0
var human_cd := 0.0
var human_buffer := 0.0
var human_buffer_dir := Vector3.ZERO
var human_recover_tween: Tween = null

# --- IA bloco ---
var ai_timer := 0.0
var ai_dir := Vector3.ZERO
var ai_elapsed := 0.0
var ai_reappeared := false
var ai_speed := 0.0

# --- Múmia ---
var mummy_active := false
var mummy_dir := Vector3.ZERO
var mummy_speed := 0.0
var mummy_elapsed := 0.0
var mummy_reappeared := false
var mummy_lean := 0.0
var mummy_recover_tween: Tween = null

# --- Reação da IA (uma decisão por ameaça) ---
var react_cd := 0.0
var reacted_ball_id := 0

var _fx_nodes: Array[Node] = []
## 0 none, 1 human, 2 AI block, 3 mummy. A mecanica pertence ao runtime de
## atributos; este controlador guarda apenas apresentacao e compatibilidade.
var _stats_owner := 0


func setup(owner: CharacterBody3D) -> void:
	player = owner


func _stats():
	if player == null or not is_instance_valid(player):
		return null
	return player.get("stats_runtime")


func _stats_dodge():
	var rt = _stats()
	if rt == null or not rt.is_valid():
		return null
	return rt.dodge


func _stats_playing() -> bool:
	var g := _game()
	return g != null and g.is_playing()


func set_style(p_style: int) -> void:
	style = VfxStyle.ECHO_PHASE if p_style == VfxStyle.ECHO_PHASE else VfxStyle.AFTERIMAGE_BLINK


func get_style() -> int:
	return style


func _game() -> Node:
	if player == null or not is_instance_valid(player):
		return null
	return player.get("game")


# ============================================================
# Ciclo
# ============================================================
func tick(delta: float) -> void:
	if player == null:
		return
	_reconcile_stats_owner()
	if react_cd > 0.0:
		react_cd = maxf(0.0, react_cd - delta)
		if react_cd <= 0.0:
			reacted_ball_id = 0
	if human_cd > 0.0:
		human_cd = maxf(0.0, human_cd - delta)
	if human_buffer > 0.0:
		human_buffer = maxf(0.0, human_buffer - delta)
	if ai_timer > 0.0:
		_update_block_dodge(delta)
	if human_active:
		_update_human_dodge(delta)
	if mummy_active:
		_update_mummy_dash(delta)


func _reconcile_stats_owner() -> void:
	var sd = _stats_dodge()
	if sd == null:
		return
	match _stats_owner:
		1:
			if not human_active:
				if sd.is_active():
					sd.clear()
				_stats_owner = 0
		2:
			if ai_timer <= 0.0:
				if sd.is_active():
					sd.clear()
				_stats_owner = 0
		3:
			if not mummy_active:
				if sd.is_active():
					sd.clear()
				_stats_owner = 0


func reset() -> void:
	_stats_owner = 0
	_kill_tween(human_recover_tween)
	human_recover_tween = null
	_kill_tween(mummy_recover_tween)
	mummy_recover_tween = null
	_clear_fx()

	human_active = false
	human_dir = Vector3.ZERO
	human_speed = 0.0
	human_elapsed = 0.0
	human_reappeared = false
	human_lean = 0.0
	human_cd = 0.0
	human_buffer = 0.0
	human_buffer_dir = Vector3.ZERO

	ai_timer = 0.0
	ai_dir = Vector3.ZERO
	ai_elapsed = 0.0
	ai_reappeared = false
	ai_speed = 0.0

	mummy_active = false
	mummy_dir = Vector3.ZERO
	mummy_speed = 0.0
	mummy_elapsed = 0.0
	mummy_reappeared = false
	mummy_lean = 0.0

	react_cd = 0.0
	reacted_ball_id = 0

	if player == null:
		return
	for m in meshes():
		SmearFX.clear_character_smear(m)
	var block = player.get("block_mesh")
	if block != null and is_instance_valid(block):
		block.visible = true
		block.rotation = Vector3.ZERO
		block.scale = Vector3.ONE
	var mummy = player.get("_mummy_model")
	if mummy != null and is_instance_valid(mummy):
		mummy.visible = true
		mummy.rotation = Vector3.ZERO
		mummy.scale = _rest_scale(mummy)


func clear() -> void:
	_kill_tween(human_recover_tween)
	human_recover_tween = null
	_kill_tween(mummy_recover_tween)
	mummy_recover_tween = null
	_clear_fx()


func cancel_all(immediate: bool) -> void:
	var sd = _stats_dodge()
	if sd != null:
		sd.clear()
	_stats_owner = 0
	_end_human_dodge(immediate)
	_end_mummy_dash(immediate)
	ai_timer = 0.0
	ai_speed = 0.0
	var block = player.get("block_mesh") if player != null else null
	if block != null and is_instance_valid(block):
		block.visible = true


# ============================================================
# Humano
# ============================================================
func request_human(dir: Vector3) -> bool:
	if player == null or not bool(player.get("is_human")) or not bool(player.get("alive")):
		return false
	var g := _game()
	if g == null or not g.is_playing():
		return false
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.01:
		return false
	flat = flat.normalized()
	var rt = _stats()
	if rt == null:
		return _request_human_legacy(flat)
	var busy := int(player.get("_throw_phase")) == 1 or bool(player.call("is_knocked"))
	if not rt.request_dodge(flat, player.is_on_floor(), true, busy,
			int(player.get("role")) == 1):
		if human_active or human_cd > 0.0:
			human_buffer = BUFFER_TIME
			human_buffer_dir = flat
		return false
	_stats_owner = 1
	human_dir = flat
	human_speed = rt.dodge.movement_intent().length()
	human_elapsed = 0.0
	human_reappeared = false
	human_lean = 0.0
	human_active = true
	human_cd = 0.0

	var vnode := visual_node()
	if vnode != null:
		_kill_tween(human_recover_tween)
		human_recover_tween = null
		vnode.rotation = Vector3.ZERO
		vnode.scale = _rest_scale(vnode)
	_spawn_origin_fx(meshes(), human_dir, 0.20, 1.18)
	_spawn_ground_skirt(human_dir)
	if vnode != null and not preview_keep_visual:
		vnode.visible = false
	if g.has_method("play_sfx"):
		g.play_sfx("dodge")
	return true


func _request_human_legacy(flat: Vector3) -> bool:
	if human_active or human_cd > 0.0 or int(player.get("_throw_phase")) == 1:
		human_buffer = BUFFER_TIME
		human_buffer_dir = flat
		return false
	human_dir = flat
	human_speed = BLOCK_DODGE_SPEED
	human_elapsed = 0.0
	human_reappeared = false
	human_lean = 0.0
	human_active = true
	human_cd = HUMAN_COOLDOWN
	var vnode := visual_node()
	if vnode != null:
		_kill_tween(human_recover_tween)
		human_recover_tween = null
		vnode.rotation = Vector3.ZERO
		vnode.scale = _rest_scale(vnode)
	_spawn_origin_fx(meshes(), human_dir, 0.20, 1.18)
	_spawn_ground_skirt(human_dir)
	if vnode != null and not preview_keep_visual:
		vnode.visible = false
	var g := _game()
	if g != null and g.has_method("play_sfx"):
		g.play_sfx("dodge")
	return true


func take_buffered_dir() -> Vector3:
	if human_buffer > 0.0 and human_cd <= 0.0 and not human_active:
		var d := human_buffer_dir
		human_buffer = 0.0
		return d
	return Vector3.ZERO


func _update_human_dodge(delta: float) -> void:
	if not human_active:
		return
	if not bool(player.get("alive")):
		_end_human_dodge(true)
		return
	var sd = _stats_dodge()
	var vnode := visual_node()
	if sd != null:
		if not sd.is_active():
			# O runtime entrou em RECOVERY: a apresentacao termina e o jogador
			# recupera o controle normal imediatamente.
			human_active = false
			human_speed = 0.0
			human_cd = float(sd.snapshot().remaining)
			_stats_owner = 0
			if not human_reappeared:
				human_reappeared = true
				if vnode != null:
					vnode.visible = true
				_play_arrival_fx(meshes(), human_dir, 0.18, 0.80)
			_end_human_dodge(false)
			return
		human_speed = sd.movement_intent().length()
		human_elapsed += delta
		return
	human_elapsed += delta
	if human_elapsed < BLOCK_DODGE_DURATION:
		human_speed = maxf(0.0, human_speed * exp(-1.5 * delta))
	else:
		if not human_reappeared:
			human_reappeared = true
			if vnode != null:
				vnode.visible = true
			_play_arrival_fx(meshes(), human_dir, 0.18, 0.80)
		human_speed = maxf(0.0, human_speed * exp(-6.0 * delta) - 12.0 * delta)
	if human_reappeared and vnode != null:
		var brake_ratio := clampf(human_speed / 6.5, 0.0, 1.0)
		var target_lean := -0.18 * brake_ratio
		human_lean = lerpf(human_lean, target_lean, clampf(delta * 18.0, 0.0, 1.0))
		var vis = player.get("visual")
		var visual_yaw: float = (vis as Node3D).rotation.y if vis is Node3D else 0.0
		var local_dir := (Basis(Vector3.UP, -visual_yaw) * human_dir).normalized()
		vnode.rotation = Vector3(local_dir.z * human_lean, 0.0, -local_dir.x * human_lean)
		var sq := 0.06 * brake_ratio
		vnode.scale = _rest_scale(vnode) * Vector3(1.0 + sq * 0.5, 1.0 - sq, 1.0 + sq * 0.5)
	if human_elapsed >= 0.54 or (human_reappeared and human_speed <= 0.05):
		_end_human_dodge(false)


func _end_human_dodge(immediate: bool) -> void:
	var was_active := human_active
	human_active = false
	human_speed = 0.0
	human_lean = 0.0
	var vnode := visual_node()
	if vnode == null:
		return
	vnode.visible = true
	if immediate:
		vnode.rotation = Vector3.ZERO
		vnode.scale = _rest_scale(vnode)
	elif was_active and player != null:
		_kill_tween(human_recover_tween)
		human_recover_tween = player.create_tween()
		human_recover_tween.bind_node(vnode)
		human_recover_tween.set_parallel(true)
		human_recover_tween.tween_property(vnode, "rotation", Vector3.ZERO, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		human_recover_tween.tween_property(vnode, "scale", _rest_scale(vnode), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ============================================================
# IA bloco
# ============================================================
func begin_block(dir: Vector3) -> void:
	if player == null:
		return
	var meshes_arr := meshes()
	if meshes_arr.is_empty():
		return
	var flat := Vector3(dir.x, 0.0, dir.z)
	flat = flat.normalized() if flat.length_squared() > 0.0001 else Vector3.RIGHT
	if not bool(player.get("is_human")) and player.get("_mummy_ap") == null:
		var rt = _stats()
		if rt != null:
			var busy := int(player.get("_throw_phase")) == 1 or bool(player.call("is_knocked"))
			if not rt.request_dodge(flat, player.is_on_floor(), _stats_playing(), busy,
					int(player.get("role")) == 1):
				return
			_stats_owner = 2
			ai_dir = flat
			ai_speed = rt.dodge.movement_intent().length()
			ai_elapsed = 0.0
			ai_reappeared = false
			ai_timer = Rules.DODGE_DURATION
		else:
			ai_dir = flat
			ai_speed = BLOCK_DODGE_SPEED
			ai_elapsed = 0.0
			ai_reappeared = false
			ai_timer = 0.46
		_spawn_origin_fx(meshes_arr, flat, 0.20, 1.15)
		_spawn_ground_skirt(flat)
		var block = player.get("block_mesh")
		if block != null and is_instance_valid(block) and not preview_keep_visual:
			block.visible = false


func _update_block_dodge(delta: float) -> void:
	var block = player.get("block_mesh")
	var sd = _stats_dodge()
	if sd != null:
		if not sd.is_active():
			ai_timer = 0.0
			ai_speed = 0.0
			_stats_owner = 0
			if not ai_reappeared:
				ai_reappeared = true
				if block != null and is_instance_valid(block):
					block.visible = true
				_play_arrival_fx(meshes(), ai_dir, 0.18, 0.80)
			return
		ai_elapsed += delta
		ai_speed = sd.movement_intent().length()
		return
	ai_elapsed += delta
	ai_timer = maxf(0.0, ai_timer - delta)
	if ai_elapsed < BLOCK_DODGE_DURATION:
		ai_speed = maxf(0.0, ai_speed * exp(-1.5 * delta))
	else:
		if not ai_reappeared:
			ai_reappeared = true
			if block != null and is_instance_valid(block):
				block.visible = true
			_play_arrival_fx(meshes(), ai_dir, 0.18, 0.80)
		ai_speed = maxf(0.0, ai_speed * exp(-6.0 * delta) - 12.0 * delta)
	if ai_timer <= 0.0 or (ai_reappeared and ai_speed <= 0.08):
		ai_timer = 0.0
		ai_speed = 0.0
		if block != null and is_instance_valid(block):
			block.visible = true


func reaction_blocked() -> bool:
	if player != null and is_instance_valid(player) and player.has_method("is_incapacitated") and player.is_incapacitated():
		return true
	return react_cd > 0.0 or ai_timer > 0.0 or mummy_active or human_active


func is_reacted_ball(ball: Node) -> bool:
	return ball != null and reacted_ball_id != 0 and ball.get_instance_id() == reacted_ball_id


func mark_reacted(ball: Node) -> void:
	if ball == null:
		return
	reacted_ball_id = ball.get_instance_id()
	react_cd = AI_REACT_COOLDOWN


# ============================================================
# Múmia
# ============================================================
func start_mummy(preferred: Vector3 = Vector3.ZERO) -> void:
	if player == null or player.get("_mummy_ap") == null or player.get("_mummy_model") == null:
		return
	if not bool(player.get("alive")) or mummy_active:
		return
	var pref := Vector3(preferred.x, 0.0, preferred.z)
	if pref.length_squared() < 0.001:
		pref = Vector3(0.0, 0.0, 1.0) if int(player.get("team")) == 0 else Vector3(0.0, 0.0, -1.0)
	var dir := pref.normalized()
	var test := player.global_position + dir * 2.1
	var home_x := 0.7 if int(player.get("team")) == 0 else -0.7
	var crossed := (int(player.get("team")) == 0 and test.x < home_x) or (int(player.get("team")) == 1 and test.x > home_x)
	if crossed:
		dir = -dir

	var rt = _stats()
	if rt != null:
		var busy := int(player.get("_throw_phase")) == 1 or bool(player.call("is_knocked"))
		if not rt.request_dodge(dir, player.is_on_floor(), _stats_playing(), busy, false):
			return
		_stats_owner = 3
		mummy_speed = rt.dodge.movement_intent().length()
	else:
		mummy_speed = 8.8
	mummy_dir = dir
	mummy_elapsed = 0.0
	mummy_reappeared = false
	mummy_lean = 0.0
	mummy_active = true
	var mummy = player.get("_mummy_model")
	if mummy != null and is_instance_valid(mummy):
		mummy.rotation = Vector3.ZERO
		mummy.scale = _rest_scale(mummy)
		if not preview_keep_visual:
			mummy.visible = false
	_spawn_origin_fx(meshes(), mummy_dir, 0.20, 1.18)
	_spawn_ground_skirt(mummy_dir)


func _update_mummy_dash(delta: float) -> void:
	if not mummy_active:
		return
	if not bool(player.get("alive")):
		_end_mummy_dash(true)
		return
	if ai_timer > 0.0:
		ai_timer = 0.0
		ai_speed = 0.0
		var block = player.get("block_mesh")
		if block != null and is_instance_valid(block):
			block.visible = true
	var mummy = player.get("_mummy_model")
	var sd = _stats_dodge()
	if sd != null:
		if not sd.is_active():
			mummy_active = false
			mummy_speed = 0.0
			_stats_owner = 0
			if not mummy_reappeared:
				mummy_reappeared = true
				if mummy != null and is_instance_valid(mummy):
					mummy.visible = true
				_play_arrival_fx(meshes(), mummy_dir, 0.18, 0.80)
			_end_mummy_dash(false)
			return
		mummy_elapsed += delta
		mummy_speed = sd.movement_intent().length()
		return
	mummy_elapsed += delta
	if mummy_elapsed < BLOCK_DODGE_DURATION:
		mummy_speed = maxf(0.0, mummy_speed * exp(-1.5 * delta))
	else:
		if not mummy_reappeared:
			mummy_reappeared = true
			if mummy != null and is_instance_valid(mummy):
				mummy.visible = true
			_play_arrival_fx(meshes(), mummy_dir, 0.18, 0.80)
		mummy_speed = maxf(0.0, mummy_speed * exp(-6.0 * delta) - 12.0 * delta)
	if mummy_reappeared and mummy != null and is_instance_valid(mummy):
		var brake_ratio := clampf(mummy_speed / 6.5, 0.0, 1.0)
		var target_lean := -0.18 * brake_ratio
		mummy_lean = lerpf(mummy_lean, target_lean, clampf(delta * 18.0, 0.0, 1.0))
		var vis = player.get("visual")
		var visual_yaw: float = (vis as Node3D).rotation.y if vis is Node3D else 0.0
		var local_dir := (Basis(Vector3.UP, -visual_yaw) * mummy_dir).normalized()
		mummy.rotation = Vector3(local_dir.z * mummy_lean, 0.0, -local_dir.x * mummy_lean)
		var sq := 0.06 * brake_ratio
		mummy.scale = _rest_scale(mummy) * Vector3(1.0 + sq * 0.5, 1.0 - sq, 1.0 + sq * 0.5)
	if mummy_elapsed >= 0.58 or (mummy_speed <= 0.05 and mummy_reappeared):
		_end_mummy_dash(false)


func _end_mummy_dash(immediate: bool) -> void:
	var was_active := mummy_active
	mummy_active = false
	mummy_speed = 0.0
	mummy_lean = 0.0
	var mummy = player.get("_mummy_model") if player != null else null
	if mummy == null or not is_instance_valid(mummy):
		return
	mummy.visible = true
	if immediate:
		mummy.rotation = Vector3.ZERO
		mummy.scale = _rest_scale(mummy)
	elif was_active and player != null:
		_kill_tween(mummy_recover_tween)
		mummy_recover_tween = player.create_tween()
		mummy_recover_tween.bind_node(mummy)
		mummy_recover_tween.set_parallel(true)
		mummy_recover_tween.tween_property(mummy, "rotation", Vector3.ZERO, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		mummy_recover_tween.tween_property(mummy, "scale", _rest_scale(mummy), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ============================================================
# i-frames
# ============================================================
func is_invulnerable() -> bool:
	# Character Stats V1: a esquiva nao concede i-frames.
	return false


# ============================================================
# VFX
# ============================================================
func meshes() -> Array:
	if player == null:
		return []
	var mm = player.get("_mummy_meshes")
	if mm is Array and not mm.is_empty():
		return mm
	var block = player.get("block_mesh")
	if block != null and is_instance_valid(block):
		return [block]
	return []


## Escala de repouso do modelo (model_scale do personagem); bloco/sem modulo = 1.
func _rest_scale(node: Node) -> Vector3:
	if player != null and node == player.get("_mummy_model") and player.has_method("_module_base_scale"):
		return player.call("_module_base_scale")
	return Vector3.ONE


func visual_node() -> Node3D:
	if player == null:
		return null
	var mummy = player.get("_mummy_model")
	if mummy != null and is_instance_valid(mummy):
		return mummy
	var block = player.get("block_mesh")
	if block != null and is_instance_valid(block):
		return block
	return null


func _spawn_origin_fx(meshes_arr: Array, dir: Vector3, duration: float, strength: float) -> void:
	# Echo de partida: congela a pose na origem e dissolve em fatias (SmearFX).
	for m in meshes_arr:
		if m is MeshInstance3D:
			SmearFX.clear_character_smear(m)
	if meshes_arr.is_empty() or not AnimOverrides.echo_enabled():
		return
	var g := _game()
	if g == null:
		return
	var echo_dur := AnimOverrides.echo_duration(duration)
	_track_fx(SmearFX.play_dodge_echo_departure(meshes_arr, dir, g, echo_dur, strength))


func _spawn_ground_skirt(dir: Vector3) -> void:
	var g := _game()
	if g == null or player == null or not is_instance_valid(player):
		return
	if g.has_method("spawn_dash_ground_skirt"):
		g.spawn_dash_ground_skirt(player.global_position, dir)


func _play_arrival_fx(meshes_arr: Array, dir: Vector3, duration: float, strength: float) -> void:
	# Echo de chegada: rematerializa a malha viva em fatias/espinhos (SmearFX).
	if meshes_arr.is_empty() or not AnimOverrides.echo_enabled():
		return
	SmearFX.play_dodge_echo_arrival(meshes_arr, dir, AnimOverrides.echo_duration(duration), strength)


func _track_fx(nodes: Array[Node]) -> void:
	for i in range(_fx_nodes.size() - 1, -1, -1):
		if not is_instance_valid(_fx_nodes[i]):
			_fx_nodes.remove_at(i)
	for n in nodes:
		if n != null and is_instance_valid(n):
			_fx_nodes.append(n)


func _clear_fx() -> void:
	for n in _fx_nodes:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_fx_nodes.clear()


func _kill_tween(tw: Tween) -> void:
	if tw != null and tw.is_valid():
		tw.kill()
