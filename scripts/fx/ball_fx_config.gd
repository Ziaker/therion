extends RefCounted

## Liga/desliga e VALORES dos 15 extras de FX da bola + fisica da bola.
## O lab (F7 > BOLA / BOLA FX) altera estes valores em tempo real.
## Os padroes abaixo sao so ponto de partida: quem decide os valores e o criador.

const NAMES := {
	1: "Cor do time no trail/faiscas",
	2: "Afterimage na paleta laranja",
	3: "Afterimage mais cedo",
	4: "Trail mais longo com a carga",
	5: "Trail ondula na curva",
	6: "Faiscas para tras",
	7: "Marca no chao por quique",
	8: "Anel por categoria",
	9: "Anel sonico no arremesso",
	10: "Squash decai por quique",
	11: "Recuo varia com impacto",
	12: "Marcador de queda",
	13: "Brilho da bola do especial",
	14: "Sombra em lobs altos",
	15: "Aviso da bola vindo em voce",
}

## Escala dos efeitos da bola (aneis, poeira, marca no chao, sombra, fita...): +20% sobre o tamanho anterior.
const FX_SCALE := 1.2

static var on: Dictionary = {}

## Fita helicoidal do disparo (30+ m/s): ligada/desligada nas opcoes (guardada em dodgeball_options.cfg).
static var helix_on := true

## valores ajustaveis: chave -> [padrao, minimo, maximo, passo, rotulo]
const NUM_DEFS := {
	# +40% de atrito (pedido do criador, 2026-12-11): friction 1.0 -> 1.4; a taxa de amortecimento no chao
	# (-ln(1-d) = 1,386/s) x1,4 = 1,94/s, ou seja d = 0,856 (somar 40% direto em 0,75 passaria de 1).
	"ground_decel": [0.856, 0.0, 0.99, 0.01, "Atrito no chao (desaceleracao/s)"],
	"friction": [1.4, 0.0, 3.0, 0.05, "Atrito do material"],
	"bounce_base": [0.34, 0.0, 1.0, 0.01, "Quique maximo (item 11)"],
	"gravity_scale": [0.5, 0.05, 2.0, 0.05, "Gravidade da bola (x)"],
	"ghost_speed": [15.5, 8.0, 30.0, 0.5, "Afterimage a partir de (m/s) - item 3"],
	"sonic_speed": [9.0, 4.0, 30.0, 0.5, "Anel sonico a partir de (m/s) - item 9"],
	"shadow_max_h": [8.0, 2.0, 15.0, 0.5, "Sombra visivel ate (m) - item 14"],
	"bounce_decay": [0.72, 0.3, 1.0, 0.01, "Squash por quique x (item 10)"],
	"trail_gain": [0.9, 0.0, 3.0, 0.05, "Trail mais longo com a carga (item 4)"],
	"curve_wave": [0.16, 0.0, 0.6, 0.01, "Onda do trail na curva (m) - item 5"],
	"threat_range": [22.0, 6.0, 40.0, 1.0, "Alcance do aviso (m) - item 15"],
}
static var num: Dictionary = {}

## cores ajustaveis: chave -> [padrao, rotulo]
const COLOR_DEFS := {
	"team_a": [Color(0.25, 0.75, 1.0), "Cor do time 0 (item 1)"],
	"team_b": [Color(1.0, 0.30, 0.55), "Cor do time 1 (item 1)"],
	"ring_floor": [Color(1.0, 0.93, 0.78), "Anel: chao (item 8)"],
	"ring_wall": [Color(0.72, 0.88, 1.0), "Anel: parede (item 8)"],
	"ring_hit": [Color(1.0, 0.58, 0.25), "Anel: acerto (item 8)"],
	"ring_catch": [Color(0.65, 1.0, 0.85), "Anel: captura (item 8)"],
	"landing": [Color(1.0, 0.78, 0.45), "Marcador de queda (item 12)"],
	"threat": [Color(1.0, 0.10, 0.06), "Aviso de ameaca (item 15)"],
}
static var col: Dictionary = {}

static func enabled(i: int) -> bool:
	return bool(on.get(i, true))

static func set_enabled(i: int, v: bool) -> void:
	on[i] = v

static func n(key: String) -> float:
	return float(num.get(key, NUM_DEFS[key][0]))

static func set_n(key: String, v: float) -> void:
	num[key] = v

static func c(key: String) -> Color:
	return col.get(key, COLOR_DEFS[key][0])

static func set_c(key: String, v: Color) -> void:
	col[key] = v

static func team_color(t: int) -> Color:
	return c("team_a") if t == 0 else c("team_b")

static func reset_defaults() -> void:
	on.clear()
	num.clear()
	col.clear()
