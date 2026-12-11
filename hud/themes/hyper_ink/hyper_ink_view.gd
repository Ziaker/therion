extends HudThemeView

## Hyper Ink — kinetic pop sport. Bottom roster, isolated clock with clipped
## corners, acid accents, lilac action panel and diagonal cuts.

const TEAM_W := 516.0
const TEAM_H := 101.87
const TEAM_BORDER := 2.0
const TEAM_PAD_X := 12.0
const TEAM_PAD_TOP := 8.0
const HEAD_H := 15.4
const HEAD_GAP := 10.0
const UNIT_GAP := 6.0
const UNIT_H := 54.88

const CLOCK_W := 200.66
const CLOCK_H := 96.81
const CLOCK_TOP := 24.0

const STATUS_BOTTOM := 17.0
const STATUS_H := 67.0
const STATUS_LEFT := 24.0
const PORTRAIT_W := 65.0
const PORTRAIT_H := 67.0
const STATUS_MAIN_W := 445.0

const ACTION_RIGHT := 24.0
const ACTION_BOTTOM := 17.0
const ACTION_W := 360.0
const ACTION_H := 67.0

const NOTICE_BOTTOM := 80.0


func _ink() -> Color: return profile.color("ink", Color("#161423"))
func _paper() -> Color: return profile.color("paper", Color("#f5f2e8"))
func _ally() -> Color: return profile.color("ally", Color("#62c4b5"))
func _enemy() -> Color: return profile.color("enemy", Color("#ef9a78"))
func _accent() -> Color: return profile.color("accent", Color("#e9fc53"))
func _secondary() -> Color: return profile.color("secondary", Color("#b6a4f4"))


func draw_hud(fit: Dictionary) -> void:
	var lw: float = fit["lw"]
	var top: float = fit["top"]
	var bottom: float = fit["bottom"]
	_draw_team(fit, 0, 24.0, bottom - 98.0 - TEAM_H)
	_draw_team(fit, 1, lw - 24.0 - TEAM_W, bottom - 98.0 - TEAM_H)
	_draw_clock(fit, top)
	_draw_status(fit, bottom)
	_draw_action(fit, lw, bottom)
	_draw_notice(fit, lw, bottom)
	draw_keys_box(fit, 20.0, profile.color("keys_bg", Color(20, 28, 31, 0.902)),
		profile.color("keys_border", Color(212, 216, 203, 0.333)),
		profile.color("keys_text", Color("#fff8e9")),
		profile.color("key_cap", Color("#e8e6d9")),
		profile.color("key_text", Color("#101716")))
	if HudPaint.EVENT_POPUPS_VISIBLE:
		_draw_event(fit, top)


func _draw_team(fit: Dictionary, team: int, x: float, y: float) -> void:
	var ink := _ink()
	var paper := _paper()
	var team_color := _ally() if team == 0 else _enemy()
	HudPaint.rect(self, x + 5.0, y + 5.0, TEAM_W, TEAM_H, profile.color("team_shadow", Color("#11101b")))
	HudPaint.rect(self, x, y, TEAM_W, TEAM_H, profile.color("team_border", Color("#8a8999")))
	HudPaint.rect(self, x + TEAM_BORDER, y + TEAM_BORDER, TEAM_W - TEAM_BORDER * 2.0,
		TEAM_H - TEAM_BORDER * 2.0, ink)

	var hx := x + TEAM_BORDER + TEAM_PAD_X
	var hy := y + TEAM_BORDER + TEAM_PAD_TOP
	var hw := TEAM_W - (TEAM_BORDER + TEAM_PAD_X) * 2.0
	HudPaint.text(self, display_font, "SEU TIME" if team == 0 else String(snapshot().get("rival_name", "RIVAIS")), hx, hy, 13, 13.0,
		team_color, HORIZONTAL_ALIGNMENT_LEFT, 2.0)
	HudPaint.text(self, mono_bold_font, "%d / 3" % team_alive(team), hx + hw, hy, 13, 13.0,
		team_color, HORIZONTAL_ALIGNMENT_RIGHT, 0.0)

	var roster_y := hy + HEAD_H + HEAD_GAP
	var unit_w := (hw - UNIT_GAP * 2.0) / 3.0
	for i in range(3):
		var ux := hx + i * (unit_w + UNIT_GAP)
		var entry := player_entry(team, i)
		var ko := is_ko(entry)
		var unit_bg := profile.color("unit_bg", Color("#2c2a3b"))
		HudPaint.rect(self, ux, roster_y, unit_w, UNIT_H,
			HudPaint.ko_color(unit_bg) if ko else unit_bg)
		HudPaint.rect(self, ux, roster_y, 5.0, UNIT_H, team_color)
		if ko:
			HudPaint.rect(self, ux, roster_y, 5.0, UNIT_H, HudPaint.ko_color(team_color))
		if is_active(entry):
			HudPaint.rect_outline(self, ux + 1.0, roster_y + 1.0, unit_w - 2.0, UNIT_H - 2.0,
				_accent(), 2.0)
		var avatar_x := ux + 10.0
		var avatar_y := roster_y + 5.92
		var tex := HudPortraits.gray_texture(team, i) if ko else HudPortraits.texture(team, i)
		HudPaint.texture_fit(self, tex, avatar_x, avatar_y, 40.0, 43.0,
			HudPaint.ko_modulate() if ko else Color.WHITE)
		var info_x := ux + 57.0
		var info_w := unit_w - 57.0 - 5.0
		var name_col := HudPaint.ko_color(paper) if ko else paper
		HudPaint.text(self, display_font, display_name_or(entry, _default_name(team, i)),
			info_x, roster_y + 5.0, 12, 12.0, name_col, HORIZONTAL_ALIGNMENT_LEFT, 0.0)
		var hp_value := hp_text(entry) if bool(entry.get("present", false)) else "—"
		HudPaint.text(self, display_font, hp_value, info_x, roster_y + 17.0,
			20 if hp_value == "KO" else 22, 19.0 if hp_value == "KO" else 20.9,
			name_col, HORIZONTAL_ALIGNMENT_LEFT, -1.0)
		var bar_y := roster_y + 42.89
		var hp_bg := profile.color("hp_bg", Color("#575369"))
		HudPaint.rect(self, info_x, bar_y, info_w, 7.0,
			HudPaint.ko_color(hp_bg) if ko else hp_bg)
		var ratio := display_ratio(team, i)
		var fill := profile.color("low", Color("#fa5c53")) if is_low(entry) else team_color
		if ko:
			fill = HudPaint.ko_color(fill)
		HudPaint.rect(self, info_x, bar_y, info_w * ratio, 7.0, fill)
		if is_active(entry):
			var badge_w := HudPaint.text_width(mono_bold_font, "1P", 10, 0.0) + 14.0
			_draw_badge(fit, Vector2(ux - 1.0, roster_y - 9.0), badge_w, 22.0, -7.0)


func _draw_badge(fit: Dictionary, pos: Vector2, w: float, h: float, angle: float) -> void:
	var m := HudPaint.rotate_matrix(fit, pos, Vector2(w * 0.5, h * 0.5), angle)
	HudPaint.begin_group(self, fit, m)
	HudPaint.rect(self, 0.0, 0.0, w, h, _ink())
	HudPaint.rect(self, 2.0, 2.0, w - 4.0, h - 4.0, _accent())
	HudPaint.text(self, mono_bold_font, "1P", w * 0.5, 5.0, 10, 10.0, _ink(),
		HORIZONTAL_ALIGNMENT_CENTER, 0.0)
	HudPaint.begin_base(self, fit)


func _draw_clock(fit: Dictionary, top: float) -> void:
	var ink := _ink()
	var paper := _paper()
	var accent := _accent()
	var urgent := bool(snapshot().get("time_critical", false))
	var x: float = float(fit["center_x"]) - CLOCK_W * 0.5
	var y := top + CLOCK_TOP
	var p := PackedVector2Array([
		Vector2(0, 0), Vector2(CLOCK_W, 0), Vector2(CLOCK_W, CLOCK_H * 0.76),
		Vector2(CLOCK_W * 0.90, CLOCK_H), Vector2(CLOCK_W * 0.10, CLOCK_H),
		Vector2(0, CLOCK_H * 0.76),
	])
	var world := PackedVector2Array()
	for v in p:
		world.append(v + Vector2(x, y))
	HudPaint.polygon(self, world, ink)
	HudPaint.rect(self, x, y, CLOCK_W, 6.0, profile.color("urgent", Color("#fa796b")) if urgent else accent)
	HudPaint.text(self, display_font, time_text(), x + CLOCK_W * 0.5, y + 14.43, 56, 50.4,
		paper, HORIZONTAL_ALIGNMENT_CENTER, -5.0)
	HudPaint.text(self, mono_bold_font, ("MORTE SÚBITA" if bool(snapshot().get("sudden_death", false)) else "TEMPO · %d BOLAS" % int(snapshot().get("ball_count_configured", 6))),
		x + CLOCK_W * 0.5, y + 72.82, 11, 11.0, accent, HORIZONTAL_ALIGNMENT_CENTER, 2.0)


func _draw_status(fit: Dictionary, bottom: float) -> void:
	var ink := _ink()
	var paper := _paper()
	var accent := _accent()
	var entry := status_entry()
	var x := STATUS_LEFT
	var y := bottom - STATUS_BOTTOM - STATUS_H
	HudPaint.rect(self, x, y, PORTRAIT_W, PORTRAIT_H, ink)
	HudPaint.rect(self, x + 3.0, y + 3.0, PORTRAIT_W - 6.0, PORTRAIT_H - 6.0, _ally())
	if not entry.is_empty():
		var team := int(entry.get("team", 0))
		var index := int(entry.get("index", 0))
		var ko := is_ko(entry)
		var tex := HudPortraits.gray_texture(team, index) if ko else HudPortraits.texture(team, index)
		HudPaint.texture_fit(self, tex, x + 3.0, y + 3.0, PORTRAIT_W - 6.0, PORTRAIT_H - 6.0,
			HudPaint.ko_modulate() if ko else Color.WHITE)
	else:
		HudPaint.text(self, display_font, "—", x + PORTRAIT_W * 0.5, y + 20.0, 26, 24.0,
			Color(0.15, 0.17, 0.16, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 0.0)

	var sx := x + PORTRAIT_W
	HudPaint.rect(self, sx + 5.0, y + 5.0, STATUS_MAIN_W, STATUS_H, ink)
	HudPaint.rect(self, sx, y, STATUS_MAIN_W, STATUS_H, ink)
	HudPaint.rect(self, sx + 3.0, y + 3.0, STATUS_MAIN_W - 6.0, STATUS_H - 6.0, accent)
	HudPaint.text(self, display_font, status_name(), sx + 16.0, y + 16.2, 22, 19.8, ink,
		HORIZONTAL_ALIGNMENT_LEFT, -1.5, [], 0, Color.BLACK, 1.0)
	HudPaint.text(self, mono_bold_font, status_sub_text(), sx + 16.0, y + 39.0, 10, 13.5, ink,
		HORIZONTAL_ALIGNMENT_LEFT, 1.0)
	draw_status_stats(sx + 16.0, y + 50.0, 11, 12.0)
	var pips := special_count()
	for i in range(4):
		var px := sx + 279.0 + i * (31.0 + 3.0)
		var py := y + 15.85
		var pm := HudPaint.skew_matrix(fit, Vector2(px, py), Vector2(31.0 * 0.5, 15.0 * 0.5), -12.0)
		HudPaint.begin_group(self, fit, pm)
		HudPaint.rect(self, 0.0, 0.0, 31.0, 15.0, ink)
		HudPaint.rect(self, 2.0, 2.0, 27.0, 11.0, profile.color("pip_on", Color("#29283b")) if i < pips else profile.color("pip_off", Color("#55573e")))
		HudPaint.begin_base(self, fit)
	HudPaint.text(self, mono_bold_font, "ESPECIAL", sx + 279.0, y + 36.0, 11, 13.58, ink,
		HORIZONTAL_ALIGNMENT_LEFT, 0.7)


func _draw_action(fit: Dictionary, lw: float, bottom: float) -> void:
	var ink := _ink()
	var ctx := context()
	var label := String(ctx.get("label", ""))
	var big := String(ctx.get("big", ""))
	var sub := String(ctx.get("sub", ""))
	var content := HudPaint.text_width(mono_bold_font, label, 11, 1.0)
	content = maxf(content, HudPaint.text_width(display_font, big, 24, -1.5))
	content = maxf(content, HudPaint.text_width(mono_bold_font, sub, 10, 0.0))
	var w := maxf(ACTION_W, content + 34.0)
	var x := lw - ACTION_RIGHT - w
	var y := bottom - ACTION_BOTTOM - ACTION_H
	var m := HudPaint.skew_matrix(fit, Vector2(x, y), Vector2(w * 0.5, ACTION_H * 0.5), -5.0)
	HudPaint.begin_group(self, fit, m)
	HudPaint.rect(self, 5.0, 5.0, w, ACTION_H, ink)
	HudPaint.rect(self, 0.0, 0.0, w, ACTION_H, ink)
	HudPaint.rect(self, 3.0, 3.0, w - 6.0, ACTION_H - 6.0, _secondary())
	HudPaint.text(self, mono_bold_font, label, 17.0, 9.0, 11, 11.0,
		ink, HORIZONTAL_ALIGNMENT_LEFT, 1.0)
	var pulse := float(state.get("pulse_alpha", 1.0)) if bool(ctx.get("ready", false)) else 1.0
	HudPaint.text(self, display_font, big, 17.0, 20.0, 24, 22.8,
		ink, HORIZONTAL_ALIGNMENT_LEFT, -1.5, [], 0, Color.BLACK, pulse, true, m)
	HudPaint.text(self, mono_bold_font, sub, 17.0, 45.5, 10, 13.5,
		ink, HORIZONTAL_ALIGNMENT_LEFT, 0.0)
	HudPaint.begin_base(self, fit)


func _draw_notice(fit: Dictionary, lw: float, bottom: float) -> void:
	var text := String(context().get("notice", ""))
	if text.is_empty():
		return
	var accent := _accent()
	var w := HudPaint.text_width(mono_bold_font, text, 15, 1.0) + 36.0
	var x := lw * 0.5 - w * 0.5
	var y := bottom - NOTICE_BOTTOM - 33.0
	HudPaint.rect(self, x, y, w, 33.0, accent)
	HudPaint.text(self, mono_bold_font, text, x + w * 0.5, y + 9.0, 15, 15.0, _ink(),
		HORIZONTAL_ALIGNMENT_CENTER, 1.5)


func _draw_event(fit: Dictionary, top: float) -> void:
	var a := announcement()
	var alpha := announce_alpha()
	if alpha <= 0.0 or String(a.get("text", "")).is_empty():
		return
	var big := String(a.get("text", ""))
	var sub := String(a.get("sub", ""))
	var big_w := HudPaint.text_width(display_font, big, 80, -5.0)
	var sub_w := HudPaint.text_width(mono_bold_font, sub, 16, 2.0)
	var w := maxf(big_w, sub_w)
	var block_h := 69.6 + 12.0 + 18.08
	var cx: float = float(fit["center_x"])
	var cy := top + 216.0
	var m := HudPaint.rotate_matrix(fit, Vector2(cx - w * 0.5, cy - block_h * 0.5),
		Vector2(w * 0.5, block_h * 0.5), -6.0)
	m = HudPaint.scale_matrix_around(m, Vector2(w * 0.5, block_h * 0.5), HudPaint.EVENT_SCALE)
	HudPaint.begin_group(self, fit, m)
	HudPaint.text(self, display_font, big, 0.0, 0.0, 80, 69.6, _accent(),
		HORIZONTAL_ALIGNMENT_LEFT, -5.0,
		[
			HudPaint.text_shadow(Vector2(6, 6), profile.color("event_shadow", Color("#30214c"))),
			HudPaint.text_shadow(Vector2(-3, -3), profile.color("event_shadow", Color("#30214c"))),
		], 0, Color.BLACK, alpha, true, m)
	HudPaint.text(self, mono_bold_font, sub, w * 0.5, 69.6 + 12.0, 16, 18.08, Color.WHITE,
		HORIZONTAL_ALIGNMENT_CENTER, 2.0,
		[HudPaint.text_shadow(Vector2(2, 2), Color("#111111"))], 0, Color.BLACK, alpha)
	HudPaint.begin_base(self, fit)


func _default_name(team: int, index: int) -> String:
	return ("INTERNO %02d" if team == 0 else "RIVAL %02d") % (index + 1)
