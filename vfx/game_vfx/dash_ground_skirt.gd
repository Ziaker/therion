extends Node3D
## Saia de terra/poeira exportada do THERION VFX STUDIO ("vfx3" / GROUND SKIRT).
##
## Toca na arrancada do personagem (inicio de corrida/sprint) e na esquiva.
## Convencao do export: o efeito avanca no -X local e o chao fica em Y=0.
## Regra de jogo: a saia fica SEMPRE atras do personagem, na posicao oposta ao
## avanco. O conjunto e o espelho da composicao do estudio em volta do corpo:
## o node fica 1,55 m atras e o -X local aponta contra a arrancada, de modo que
## a abertura (+X) continua voltada para o personagem.

const VFX := preload("res://vfx/vfx3/ThVfx_vfx3.gd")
const BASE_DIR := "res://vfx/vfx3/"
## Posicao da silhueta de referencia no estudio (+1,55 m em +X).
const STUDIO_CHARACTER_OFFSET := 1.55
## Tempo extra antes de liberar o node (o shader ja descartou quase tudo).
const FADE_MARGIN := 0.18

## Empurra a saia um pouco mais para tras, contra a arrancada.
@export var behind_offset := 0.0
## Escala do efeito inteiro.
@export var effect_scale := 1.0

var effect_duration := 0.47
var _fx: Node3D
## Pool (main.gd): montar o efeito custa ~23 ms; instancias do pool voltam a ficar ocultas em vez de serem liberadas.
var pooled := false
var busy := false


func fire(origin: Vector3, direction: Vector3) -> void:
	var dir := Vector3(direction.x, 0.0, direction.z)
	if dir.length_squared() < 0.0001:
		queue_free()
		return
	dir = dir.normalized()

	if _fx == null:
		_fx = VFX.new()
		_fx.name = "ThVfx_vfx3"
		_fx.set("base_dir", BASE_DIR)
		add_child(_fx)
		effect_duration = float(_fx.get("duration"))
		for node in _fx.find_children("*", "GeometryInstance3D", true, false):
			var gi := node as GeometryInstance3D
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gi.extra_cull_margin = 8.0

	busy = true
	visible = true
	scale = Vector3.ONE * effect_scale
	# -X local aponta contra a arrancada; a saia fica atras do corpo.
	rotation.y = atan2(-dir.z, dir.x)
	global_position = origin - dir * ((STUDIO_CHARACTER_OFFSET + behind_offset) * effect_scale)

	_fx.call("play")
	await get_tree().create_timer(effect_duration + FADE_MARGIN).timeout
	if pooled:
		busy = false
		visible = false
	else:
		queue_free()
