extends RefCounted
const _UserPaths = preload("res://scripts/core/user_paths.gd")
## Configuracao de partida e progresso de torneio.
## Modos inspirados em Battle Dodge Ball (Banpresto): partida avulsa (exibicao)
## e torneio contra os outros 5 times em ordem crescente de dificuldade.
## Nenhuma mecanica nova: so regras de fluxo, dificuldade e apresentacao.

const SAVE_PATH := "user://dodgeball_match.cfg"

const MODE_EXHIBITION := "exhibition"
const MODE_TOURNAMENT := "tournament"
const MODES := [
	{"id": MODE_EXHIBITION, "name": "AMISTOSO", "desc": "Uma partida avulsa."},
	{"id": MODE_TOURNAMENT, "name": "TORNEIO", "desc": "Enfrente os 5 times, um por vez."},
]

const DIFFICULTIES := [
	{"id": "easy", "name": "FÁCIL", "skill": 0.72},
	{"id": "normal", "name": "NORMAL", "skill": 1.0},
	{"id": "hard", "name": "DIFÍCIL", "skill": 1.25},
	{"id": "legend", "name": "LENDÁRIO", "skill": 1.5},
]

## Duracoes validas da partida, em segundos.
const TIME_OPTIONS := [90.0, 180.0, 300.0]

## Os 5 rivais do torneio. `profiles` = fichas de Character Stats dos 3 internos
## rivais (ja existentes em data/character_stats). `skill_bonus` soma ao nivel
## de dificuldade escolhido, entao o torneio sobe de nivel a cada rodada.
const TOURNAMENT_TEAMS := [
	{"name": "FERRO-VELHO", "tag": "FRV", "profiles": ["balanced", "fortress", "balanced"], "skill_bonus": -0.10},
	{"name": "ESPECTROS", "tag": "ESP", "profiles": ["ghost", "acrobat", "ghost"], "skill_bonus": 0.0},
	{"name": "ARTILHEIROS", "tag": "ART", "profiles": ["artillery", "balanced", "artillery"], "skill_bonus": 0.08},
	{"name": "MURALHA", "tag": "MUR", "profiles": ["fortress", "titan", "interceptor"], "skill_bonus": 0.16},
	{"name": "DUELISTAS", "tag": "DUE", "profiles": ["duelist", "interceptor", "duelist"], "skill_bonus": 0.26},
]

## Falso em testes/harness: nunca grava no disco do jogador.
var persist := true
var mode := MODE_EXHIBITION
var difficulty_index := 1
var time_index := 1
## Indice do tema de arena (ver arena_themes.gd).
var arena_index := 0
## Ultimo estilo de bola escolhido no menu (ver ball_presets.gd).
var ball_index := 0
## Ultimo personagem jogavel escolhido.
var character := "block"
## Indice do proximo rival do torneio (0..4). 5 = campeao.
var tournament_stage := 0
var tournament_wins := 0
var tournament_losses := 0
## Recordes persistidos.
var records := {"matches": 0, "wins": 0, "champion": 0, "best_hp": 0, "best_streak": 0, "streak": 0}


func difficulty() -> Dictionary:
	return DIFFICULTIES[clampi(difficulty_index, 0, DIFFICULTIES.size() - 1)]


func difficulty_profile() -> Resource:
	var id_str := String(difficulty().get("id", "normal"))
	var path := "res://data/ai/%s.tres" % id_str
	return load(path) if ResourceLoader.exists(path) else null


func match_time() -> float:
	return float(TIME_OPTIONS[clampi(time_index, 0, TIME_OPTIONS.size() - 1)])


func is_tournament() -> bool:
	return mode == MODE_TOURNAMENT


func current_rival() -> Dictionary:
	var i := clampi(tournament_stage, 0, TOURNAMENT_TEAMS.size() - 1)
	return TOURNAMENT_TEAMS[i]


## Habilidade final da IA rival na partida atual.
func rival_skill() -> float:
	var s := float(difficulty().skill)
	if is_tournament():
		s += float(current_rival().skill_bonus)
	return clampf(s, 0.5, 1.7)


func tournament_finished() -> bool:
	return tournament_stage >= TOURNAMENT_TEAMS.size()


func reset_tournament() -> void:
	tournament_stage = 0
	tournament_wins = 0
	tournament_losses = 0


## Registra o resultado de uma partida. Devolve um dicionario descrevendo o proximo passo.
func report_result(player_won: bool, hp_left: float) -> Dictionary:
	records["matches"] = int(records["matches"]) + 1
	var out := {"champion": false, "advance": false, "retry": false}
	if player_won:
		records["wins"] = int(records["wins"]) + 1
		records["streak"] = int(records["streak"]) + 1
		records["best_streak"] = maxi(int(records["best_streak"]), int(records["streak"]))
		records["best_hp"] = maxi(int(records["best_hp"]), int(round(hp_left)))
	else:
		records["streak"] = 0
	if is_tournament():
		if player_won:
			tournament_wins += 1
			tournament_stage += 1
			out["advance"] = true
			if tournament_finished():
				records["champion"] = int(records["champion"]) + 1
				out["champion"] = true
		else:
			tournament_losses += 1
			out["retry"] = true
	save()
	return out


func save() -> void:
	if not persist:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("match", "mode", mode)
	cfg.set_value("match", "difficulty", difficulty_index)
	cfg.set_value("match", "time", time_index)
	cfg.set_value("match", "arena", arena_index)
	cfg.set_value("match", "ball", ball_index)
	cfg.set_value("match", "character", character)
	cfg.set_value("tournament", "stage", tournament_stage)
	cfg.set_value("tournament", "wins", tournament_wins)
	cfg.set_value("tournament", "losses", tournament_losses)
	for k in records:
		cfg.set_value("records", String(k), records[k])
	cfg.save(_UserPaths.resolve(SAVE_PATH))


func load_saved() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(_UserPaths.resolve(SAVE_PATH)) != OK:
		return
	mode = String(cfg.get_value("match", "mode", mode))
	if mode != MODE_EXHIBITION and mode != MODE_TOURNAMENT:
		mode = MODE_EXHIBITION
	difficulty_index = clampi(int(cfg.get_value("match", "difficulty", difficulty_index)), 0, DIFFICULTIES.size() - 1)
	time_index = clampi(int(cfg.get_value("match", "time", time_index)), 0, TIME_OPTIONS.size() - 1)
	arena_index = clampi(int(cfg.get_value("match", "arena", arena_index)), 0, 2)
	ball_index = clampi(int(cfg.get_value("match", "ball", ball_index)), 0, 4)
	character = String(cfg.get_value("match", "character", character))
	tournament_stage = clampi(int(cfg.get_value("tournament", "stage", 0)), 0, TOURNAMENT_TEAMS.size())
	tournament_wins = int(cfg.get_value("tournament", "wins", 0))
	tournament_losses = int(cfg.get_value("tournament", "losses", 0))
	for k in records.keys():
		records[k] = int(cfg.get_value("records", String(k), records[k]))
