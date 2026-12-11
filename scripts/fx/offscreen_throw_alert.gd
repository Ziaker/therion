extends Node
## Alerta "!" vermelho (pedido do criador, 2026-12-10): "adicione um alerta ! em vermelho que toca ao lado
## do jogador pra quando um inimigo esta prestes a lancar uma bola sem que o jogador esteja vendo".
## Estilo A, depois "sem o triangulo so um ! bem estilizado", "menos redondo, mais quadrado" e
## "um dos cantos da tela pra indicar de onde vem" + "So o do canto": so o indicador de canto da tela.
##
## "Prestes a lancar" = inimigo interno com a bola em windup (_throw_phase == 1).
## "Sem estar vendo"  = o inimigo esta fora da tela (ou atras da camera).
## PENDENTE de decisao do criador: tempo na tela, som, tamanho final, forma exata do selo.

const CORNER_SHADER := preload("res://shaders/alert_badge_ui.gdshader")
const GLOW_SHADER := preload("res://shaders/alert_edge_glow.gdshader")
## Faixa em que a distancia mira x jogador muda a intensidade do brilho (provisorio): 0 m = maximo, >= 4 m = minimo.
const AIM_RANGE_M := 4.0

## Valores provisorios para o criador julgar; nao sao decisao dele.
## Criador: "ate a bola sair" -> fica enquanto o inimigo prepara o arremesso; so ha um teto de seguranca.
const MAX_HOLD := 3.0
const SOUND := "beep"
const POP_IN := 0.30
const POP_OUT := 0.14
## Indicador de canto (pedido do criador: "um dos cantos da tela pra indicar de onde vem"): 4 cantos, o mais proximo da direcao do inimigo.
const CORNER_SIZE := 260.0
const CORNER_MARGIN := 28.0

var enabled := true

var _game: Node = null
var _was_winding := {}
var _age := -1.0
var _out_t := -1.0
var _enemy_ref: Node = null
var _canvas: CanvasLayer = null
var _corner: ColorRect = null
var _corner_mat: ShaderMaterial = null
var _glow: ColorRect = null
var _glow_mat: ShaderMaterial = null


func _ready() -> void:
	_game = get_parent()
	_canvas = CanvasLayer.new()
	_canvas.layer = 20
	add_child(_canvas)
	# lateral da tela ficando vermelha em parte (criador: "o lado da tela podia ficar vermelha em parte")
	_glow_mat = ShaderMaterial.new()
	_glow_mat.shader = GLOW_SHADER
	_glow = ColorRect.new()
	_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.material = _glow_mat
	_glow.visible = false
	_canvas.add_child(_glow)
	_corner_mat = ShaderMaterial.new()
	_corner_mat.shader = CORNER_SHADER
	_corner = ColorRect.new()
	_corner.size = Vector2(CORNER_SIZE, CORNER_SIZE)
	_corner.pivot_offset = _corner.size * 0.5
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corner.material = _corner_mat
	_corner.visible = false
	_canvas.add_child(_corner)


func _process(delta: float) -> void:
	if _game == null or not enabled:
		_hide()
		return
	var human = _game.get("human")
	var cam: Camera3D = _game.get("camera")
	if human == null or not is_instance_valid(human) or cam == null or not _game.is_playing() or not bool(human.alive):
		_hide()
		_was_winding.clear()
		return
	var foe := 1 - int(human.team)
	for e in _game.inner_team[foe]:
		if not is_instance_valid(e) or not bool(e.alive):
			continue
		var winding: bool = int(e.get("_throw_phase")) == 1 and bool(e.has_ball)
		var before: bool = bool(_was_winding.get(e, false))
		_was_winding[e] = winding
		if winding and not before and not _is_seen(cam, e):
			_trigger(e)
	if _age >= 0.0:
		if _enemy_ref == null or not is_instance_valid(_enemy_ref):
			_hide()
			return
		var still: bool = int(_enemy_ref.get("_throw_phase")) == 1 and bool(_enemy_ref.has_ball) and bool(_enemy_ref.alive)
		if _out_t < 0.0:
			_age += delta
			if not still or _age >= MAX_HOLD:
				_out_t = 0.0
		else:
			_out_t += delta
		if _out_t >= POP_OUT:
			_hide()
		else:
			_animate(human, cam)


func _is_seen(cam: Camera3D, e: Node3D) -> bool:
	var p: Vector3 = e.global_position + Vector3(0.0, 1.0, 0.0)
	if cam.is_position_behind(p):
		return false
	return cam.get_viewport().get_visible_rect().has_point(cam.unproject_position(p))


func _trigger(e: Node) -> void:
	_enemy_ref = e
	_age = 0.0
	_out_t = -1.0
	if _game.has_method("play_sfx"):
		_game.play_sfx(SOUND, 1.4)


func _hide() -> void:
	_age = -1.0
	_out_t = -1.0
	if _corner != null:
		_corner.visible = false
	if _glow != null:
		_glow.visible = false


## Entrada elastica com overshoot, tremida de alerta, brilho passando, anel de pulso e saida rapida.
func _animate(_human: Node3D, cam: Camera3D) -> void:
	var t := _age
	var scale := 1.0
	if t < POP_IN:
		var k := t / POP_IN
		scale = lerpf(0.0, 1.0, minf(k * 3.0, 1.0)) * (1.0 + 0.45 * sin(k * PI))
	if _out_t >= 0.0:
		scale = clampf(1.0 - _out_t / POP_OUT, 0.0, 1.0)
	var wig := sin(t * 38.0) * clampf(1.0 - t / 1.2, 0.15, 1.0)
	_animate_corner(cam, t, scale, wig, fposmod(t, 0.4) / 0.4)


## Canto da tela mais proximo da direcao do inimigo (atras da camera inverte a direcao).
func _animate_corner(cam: Camera3D, t: float, scale: float, wig: float, rp: float) -> void:
	var vp := cam.get_viewport().get_visible_rect().size
	var c := vp * 0.5
	var ep: Vector3 = _enemy_ref.global_position + Vector3(0.0, 1.0, 0.0)
	var sp := cam.unproject_position(ep)
	if cam.is_position_behind(ep):
		sp = c + (c - sp)
	var right := sp.x >= c.x
	var bottom := sp.y >= c.y
	_corner.visible = true
	# os cantos reais estao ocupados pela HUD (placares em cima, cartoes embaixo): fica na area livre do canto
	var top_y := vp.y * 0.19
	var bottom_y := vp.y * 0.80 - CORNER_SIZE
	_corner.position = Vector2(
		vp.x - CORNER_SIZE - CORNER_MARGIN if right else CORNER_MARGIN,
		bottom_y if bottom else top_y)
	_corner.scale = Vector2.ONE * maxf(scale, 0.001)
	_glow.visible = true
	var human = _game.get("human")
	var aim: Vector3 = _enemy_ref.get("_throw_target")
	var off := Vector3(aim.x - human.global_position.x, 0.0, aim.z - human.global_position.z)
	var prox := clampf(1.0 - off.length() / AIM_RANGE_M, 0.0, 1.0)
	_glow_mat.set_shader_parameter("width", lerpf(0.06, 0.40, prox))
	_glow_mat.set_shader_parameter("side", 1.0 if right else -1.0)
	_glow_mat.set_shader_parameter("vert", 1.0 if bottom else -1.0)
	_glow_mat.set_shader_parameter("intensity", clampf(scale, 0.0, 1.0) * (0.10 + 0.90 * pow(prox, 1.4)) * (0.70 + 0.25 * sin(t * (14.0 + prox * 36.0))))
	_corner_mat.set_shader_parameter("wiggle", wig)
	_corner_mat.set_shader_parameter("shine", fposmod(t * 1.6, 1.0))
	_corner_mat.set_shader_parameter("flash", clampf(1.0 - t / 0.12, 0.0, 1.0))
	_corner_mat.set_shader_parameter("ring", rp)
