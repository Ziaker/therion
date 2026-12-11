class_name HudThemeView
extends Control

## Base class for the three independent layouts. The controller owns all state
## and animation values; views are pure renderers and never talk to gameplay.

## Estilo de exibicao da vida no card (0 = texto original; 1 = barra grande; 2 = so numero; 3 = barra + numero).
static var hp_style := 3
var profile: HudThemeProfile = null
var state: Dictionary = {}
var display_font: Font = null
var mono_font: Font = null
var mono_bold_font: Font = null
var lay: Dictionary = {}
var pal: Dictionary = {}


func setup(p_profile: HudThemeProfile) -> void:
	profile = p_profile
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if profile != null:
		display_font = HudFonts.display(profile)
		mono_font = HudFonts.mono(profile)
		mono_bold_font = HudFonts.mono_bold(profile)
		lay = profile.layout
		pal = profile.palette
	queue_redraw()


func render(p_state: Dictionary) -> void:
	state = p_state
	queue_redraw()


func _draw() -> void:
	if profile == null or state.is_empty():
		return
	var fit := HudPaint.fit_for(size)
	HudPaint.begin_base(self, fit)
	draw_hud(fit)


func draw_hud(_fit: Dictionary) -> void:
	pass


func snapshot() -> Dictionary:
	return state.get("snapshot", {})


func context() -> Dictionary:
	return state.get("context", {})


func announcement() -> Dictionary:
	return state.get("announcement", {})


func announce_alpha() -> float:
	return float(announcement().get("alpha", 0.0))


func player_entry(team: int, index: int) -> Dictionary:
	var players: Array = snapshot().get("players", [])
	for entry in players:
		if int(entry.get("team", -1)) == team and String(entry.get("role", "")) == "inner" and int(entry.get("index", -1)) == index:
			return entry
	return {}


func hp_display(team: int, index: int) -> float:
	var rows: Array = state.get("hp_display", [[], []])
	if team < rows.size():
		var row: Array = rows[team]
		if index < row.size():
			return float(row[index])
	var entry := player_entry(team, index)
	return float(entry.get("hp", 0.0))


func team_alive(team: int) -> int:
	var teams: Array = snapshot().get("teams", [])
	if team < teams.size():
		return int(teams[team].get("alive", 0))
	return 0


func controlled() -> Dictionary:
	var id := String(snapshot().get("controlled_id", ""))
	if id.is_empty():
		return {}
	for entry in snapshot().get("players", []):
		if String(entry.get("id", "")) == id:
			return entry
	return {}


func observed() -> Dictionary:
	var id := String(snapshot().get("observed_id", ""))
	if id.is_empty():
		return {}
	for entry in snapshot().get("players", []):
		if String(entry.get("id", "")) == id:
			return entry
	return {}


func display_name_or(entry: Dictionary, fallback: String) -> String:
	var n := String(entry.get("display_name", ""))
	return n if not n.is_empty() else fallback


func bonus_color() -> Color:
	return profile.color("accent", Color("#ffe066"))


func time_text() -> String:
	var secs := int(snapshot().get("time_ceil", 0))
	return "%d:%02d" % [secs / 60, secs % 60]


func hp_text(entry: Dictionary) -> String:
	if not bool(entry.get("alive", false)):
		return "KO"
	return str(ceili(float(entry.get("hp", 0.0))))


func hp_text_value(entry: Dictionary, team: int, index: int) -> String:
	if not bool(entry.get("alive", false)):
		return "KO"
	return str(ceili(hp_display(team, index)))


func active_id() -> String:
	return String(snapshot().get("controlled_id", ""))


func is_active(entry: Dictionary) -> bool:
	if entry.is_empty() or not bool(entry.get("is_human", false)):
		return false
	return String(entry.get("id", "")) == active_id() and not active_id().is_empty()


func is_low(entry: Dictionary) -> bool:
	return bool(entry.get("alive", false)) and float(entry.get("hp_ratio", 0.0)) <= 0.25


func is_ko(entry: Dictionary) -> bool:
	return bool(entry.get("present", false)) and not bool(entry.get("alive", false))


func status_entry() -> Dictionary:
	var c := controlled()
	if not c.is_empty():
		return c
	var o := observed()
	if not o.is_empty():
		return o
	return {}


func status_name() -> String:
	var e := status_entry()
	if e.is_empty():
		return "SEM CONTROLE"
	return display_name_or(e, "INTERNO 01")


func status_sub_text() -> String:
	var e := status_entry()
	if e.is_empty():
		return "—"
	var hp := ceili(float(e.get("hp", 0.0)))
	var hp_max := int(e.get("hp_max", 100))
	var prefix := "1P · " if is_active(e) else ""
	return "%s%d / %d HP" % [prefix, hp, hp_max]


## Linha de atributos do personagem (STR/DEF/AGI/SAG efetivos) para o card.
const STAT_COLORS := {"str": Color("#c8321e"), "def": Color("#1f5fbf"), "agi": Color("#1f8a3c"), "sag": Color("#8a2fb5")}


## Desenha STR/DEF/AGI/SAG, cada atributo com a sua cor. Retorna sem desenhar se nao houver dados.
func draw_status_stats(x: float, top: float, size: int, line_h: float) -> void:
	var e := status_entry()
	var a = e.get("attrs", {}) if not e.is_empty() else {}
	if not (a is Dictionary) or a.is_empty():
		return
	var cx := x
	for key in ["str", "def", "agi", "sag"]:
		var seg := "%s %d" % [String(key).to_upper(), int(a.get(key, 0))]
		HudPaint.text(self, mono_bold_font, seg, cx, top, size, line_h, STAT_COLORS[key],
			HORIZONTAL_ALIGNMENT_LEFT, 0.3)
		cx += HudPaint.text_width(mono_bold_font, seg, size, 0.3) + float(size) * 0.8


func status_stats_text() -> String:
	var e := status_entry()
	var a = e.get("attrs", {}) if not e.is_empty() else {}
	if not (a is Dictionary) or a.is_empty():
		return ""
	return "STR %d · DEF %d · AGI %d · SAG %d" % [int(a.get("str", 0)), int(a.get("def", 0)), int(a.get("agi", 0)), int(a.get("sag", 0))]


func special_count() -> int:
	var e := controlled()
	if e.is_empty():
		e = observed()
	return int(e.get("special", 0)) if not e.is_empty() else 0


func special_max() -> int:
	var e := controlled()
	if e.is_empty():
		e = observed()
	return int(e.get("special_max", 4)) if not e.is_empty() else 4


func display_ratio(team: int, index: int) -> float:
	var entry := player_entry(team, index)
	var max_hp := float(entry.get("hp_max", 100.0))
	if max_hp <= 0.0:
		return 0.0
	return clampf(hp_display(team, index) / max_hp, 0.0, 1.0)


func draw_keys_box(fit: Dictionary, bottom: float, box_bg: Color, box_border: Color,
		text_color: Color, key_bg: Color, key_text: Color, alpha: float = 1.0) -> void:
	var w := 457.47
	var h := 33.4
	var x: float = float(fit["center_x"]) - w * 0.5
	var y: float = float(fit["bottom"]) - bottom - h
	var bg := box_bg
	bg.a *= alpha
	HudPaint.rect(self, x, y, w, h, bg)
	var border := box_border
	border.a *= alpha
	HudPaint.rect_outline(self, x, y, w, h, border, 1.0)
	var cursor := x + 12.0
	var top := y + 9.0
	var line := 15.6
	var segments := [
		["WASD", true], [" mover ", false], ["SHIFT", true], [" correr ", false],
		["RMB", true], [" catch ", false], ["F", true], [" tapa ", false],
		["TAB", true], [" alvo", false],
	]
	for segment in segments:
		var value: String = segment[0]
		var is_key: bool = segment[1]
		if is_key:
			cursor += 6.0
			var tw := HudPaint.text_width(mono_bold_font, value, 12, 0.2)
			var kw := tw + 8.0
			var cap := key_bg
			cap.a *= alpha
			HudPaint.rect(self, cursor, y + 7.0, kw, 19.6, cap)
			var kc := key_text
			kc.a *= alpha
			HudPaint.text(self, mono_bold_font, value, cursor + 4.0, y + 9.0, 12, line, kc,
				HORIZONTAL_ALIGNMENT_LEFT, 0.2, [], 0, Color.BLACK, alpha)
			cursor += kw + 3.0
		else:
			var tc := text_color
			tc.a *= alpha
			HudPaint.text(self, mono_bold_font, value, cursor, top, 12, line, tc,
				HORIZONTAL_ALIGNMENT_LEFT, 0.2, [], 0, Color.BLACK, alpha)
			cursor += HudPaint.text_width(mono_bold_font, value, 12, 0.2)


