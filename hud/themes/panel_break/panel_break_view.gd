extends HudThemeView

## Panel Break — hand-inked comic strip / wide split roster.
## Geometry follows the final CSS in Dodgeball_HUD_Atelier.html, including the
## late overrides (team skew, clock rotation, balloon clip, ready throb).

const TEAM_W := 570.0
const TEAM_H := 135.47
const TEAM_BORDER := 4.0
const TEAM_PAD_X := 15.0
const TEAM_PAD_TOP := 11.0
const TEAM_SKEW := 4.0
const HEAD_H := 34.63
const UNIT_GAP := 6.0
const UNIT_H := 65.6
const BADGE_ROT := -7.0

const CLOCK_W := 184.02
const CLOCK_H := 108.82
const CLOCK_TOP := 17.0
const CLOCK_ROT := -3.0

const STATUS_LEFT := 28.0
const STATUS_BOTTOM := 25.0
const STATUS_H := 119.29
const PORTRAIT_W := 98.0
const PORTRAIT_H := 105.0
const STATUS_GAP := 12.0
const STATUS_MAIN_W := 290.0

const ACTION_RIGHT := 28.0
const ACTION_BOTTOM := 27.0
const ACTION_H := 100.13
const ACTION_MIN_W := 260.0
const ACTION_BORDER := 4.0
const ACTION_PAD_X := 17.0

const NOTICE_BOTTOM := 58.0
const NOTICE_H := 33.0


func _ink() -> Color: return profile.color("ink", Color("#121719"))
func _paper() -> Color: return profile.color("paper", Color("#f8efda"))
func _ally() -> Color: return profile.color("ally", Color("#62c4b5"))
func _enemy() -> Color: return profile.color("enemy", Color("#ef9a78"))
func _accent() -> Color: return profile.color("accent", Color("#ffe066"))


func draw_hud(fit: Dictionary) -> void:
	var lw: float = fit["lw"]
	var top: float = fit["top"]
	var bottom: float = fit["bottom"]
	var ally_x := 27.0
	var enemy_x := lw - 27.0 - TEAM_W
	_draw_team(fit, 0, ally_x, top + 25.0, -TEAM_SKEW)
	_draw_team(fit, 1, enemy_x, top + 25.0, TEAM_SKEW)
	_draw_active_badges(fit, ally_x, enemy_x, top + 25.0)
	_draw_clock(fit, top)
	_draw_status(fit, bottom)
	_draw_action(fit, lw, bottom)
	_draw_notice(fit, lw, bottom)
	draw_keys_box(fit, 14.0, profile.color("keys_bg", Color(20, 28, 31, 0.902)),
		profile.color("keys_border", Color(212, 216, 203, 0.333)),
		profile.color("keys_text", Color("#fff8e9")),
		profile.color("key_cap", Color("#e8e6d9")),
		profile.color("key_text", Color("#101716")))
	if HudPaint.EVENT_POPUPS_VISIBLE:
		_draw_event(fit, top)


func _draw_team(fit: Dictionary, team: int, x: float, y: float, angle: float) -> void:
	var ink := _ink()
	var paper := _paper()
	var team_color := _ally() if team == 0 else _enemy()
	var shadow := profile.color("shadow", ink)
	var unit_bg := profile.color("unit_bg", Color("#e2dcc9"))
	var hp_bg := profile.color("hp_bg", Color("#353c39"))
	var low := profile.color("low", Color("#fa5c53"))
	var m := HudPaint.skew_matrix(fit, Vector2(x, y), Vector2(TEAM_W * 0.5, TEAM_H * 0.5), angle)
	HudPaint.begin_group(self, fit, m)

	HudPaint.rect(self, 7.0, 7.0, TEAM_W, TEAM_H, shadow)
	HudPaint.rect(self, 0.0, 0.0, TEAM_W, TEAM_H, ink)
	HudPaint.rect(self, TEAM_BORDER, TEAM_BORDER, TEAM_W - TEAM_BORDER * 2.0, TEAM_H - TEAM_BORDER * 2.0, paper)

	var hx := TEAM_BORDER + TEAM_PAD_X
	var hy := TEAM_BORDER + TEAM_PAD_TOP
	var hw := TEAM_W - (TEAM_BORDER + TEAM_PAD_X) * 2.0
	HudPaint.rect(self, hx, hy + HEAD_H - TEAM_BORDER, hw, TEAM_BORDER, ink)
	var tag := "SEU TIME" if team == 0 else String(snapshot().get("rival_name", "RIVAIS"))
	var tag_w := HudPaint.text_width(display_font, tag, 19, 1.0) + 18.0
	HudPaint.rect(self, hx, hy, tag_w, 25.0, team_color)
	HudPaint.text(self, display_font, tag, hx + 9.0, hy + 3.0, 19, 19.0, ink,
		HORIZONTAL_ALIGNMENT_LEFT, 1.0)
	var count := "%d / 3" % team_alive(team)
	HudPaint.text(self, mono_bold_font, count, hx + hw, hy + 5.0, 13, 13.0, ink,
		HORIZONTAL_ALIGNMENT_RIGHT, 0.0)

	var roster_x := hx
	var roster_y := hy + HEAD_H + 5.0
	var roster_w := hw
	var unit_w := (roster_w - UNIT_GAP * 2.0) / 3.0
	for i in range(3):
		var ux := roster_x + i * (unit_w + UNIT_GAP)
		var entry := player_entry(team, i)
		var ko := is_ko(entry)
		var col := HudPaint.ko_color(ink) if ko else ink
		var bg := HudPaint.ko_color(unit_bg) if ko else unit_bg
		HudPaint.rect(self, ux, roster_y, unit_w, UNIT_H, bg)
		HudPaint.rect_outline(self, ux, roster_y, unit_w, UNIT_H, col, 2.0)

		var avatar_x := ux + 7.0
		var avatar_y := roster_y + (UNIT_H - 52.0) * 0.5
		var tex := HudPortraits.gray_texture(team, i) if ko else HudPortraits.texture(team, i)
		HudPaint.rect(self, avatar_x, avatar_y, 49.0, 52.0, col)
		HudPaint.texture_fit(self, tex, avatar_x + 3.0, avatar_y + 3.0, 43.0, 46.0,
			HudPaint.ko_modulate() if ko else Color.WHITE)

		var info_x := ux + 65.0
		var info_y := roster_y + 7.39
		var info_w := unit_w - 65.0 - 7.0
		HudPaint.text(self, display_font, display_name_or(entry, _default_name(team, i)),
			info_x, info_y, 14, 14.0, col, HORIZONTAL_ALIGNMENT_LEFT, 0.0)
		var hp_value := hp_text(entry) if bool(entry.get("present", false)) else "—"
		var hp_size := 20 if hp_value == "KO" else 23
		var hp_lh := 19.0 if hp_value == "KO" else 21.85
		HudPaint.text(self, display_font, hp_value, info_x, info_y + 14.0, hp_size, hp_lh,
			col, HORIZONTAL_ALIGNMENT_LEFT, -1.0)

		var bar_x := info_x
		var bar_y := info_y + 40.82
		var bar_w := info_w
		var ratio := display_ratio(team, i)
		HudPaint.rect(self, bar_x, bar_y, bar_w, 10.0, col)
		HudPaint.rect(self, bar_x + 2.0, bar_y + 2.0, bar_w - 4.0, 6.0, HudPaint.ko_color(hp_bg) if ko else hp_bg)
		var fill := low if is_low(entry) else team_color
		if ko:
			fill = HudPaint.ko_color(fill)
		HudPaint.rect(self, bar_x + 2.0, bar_y + 2.0, (bar_w - 4.0) * ratio, 6.0, fill)

	HudPaint.begin_base(self, fit)


func _draw_active_badges(fit: Dictionary, ally_x: float, enemy_x: float, y: float) -> void:
	var hx := TEAM_BORDER + TEAM_PAD_X
	var roster_x := hx
	var roster_w := TEAM_W - (TEAM_BORDER + TEAM_PAD_X) * 2.0
	var unit_w := (roster_w - UNIT_GAP * 2.0) / 3.0
	var roster_y := TEAM_BORDER + TEAM_PAD_TOP + HEAD_H + 5.0
	var team_center := Vector2(TEAM_W * 0.5, TEAM_H * 0.5)
	var tan_angle := tan(deg_to_rad(-TEAM_SKEW))
	for i in range(3):
		var entry := player_entry(0, i)
		if not is_active(entry):
			continue
		var local := Vector2(roster_x + i * (unit_w + UNIT_GAP) - 5.0, roster_y - 6.0)
		var skew := Vector2(local.x + (local.y - team_center.y) * tan_angle, local.y)
		var design := Vector2(ally_x, y) + skew
		var badge_w := HudPaint.text_width(mono_bold_font, "1P", 12, 0.0) + 14.0
		var badge_h := 22.0
		_draw_badge(fit, design, badge_w, badge_h, BADGE_ROT)


func _draw_badge(fit: Dictionary, pos: Vector2, w: float, h: float, angle: float) -> void:
	var ink := _ink()
	var accent := _accent()
	var m := HudPaint.rotate_matrix(fit, pos, Vector2(w * 0.5, h * 0.5), angle)
	HudPaint.begin_group(self, fit, m)
	HudPaint.rect(self, 0.0, 0.0, w, h, ink)
	HudPaint.rect(self, 2.0, 2.0, w - 4.0, h - 4.0, accent)
	HudPaint.text(self, mono_bold_font, "1P", w * 0.5, 5.0, 12, 12.0, ink,
		HORIZONTAL_ALIGNMENT_CENTER, 0.0)
	HudPaint.begin_base(self, fit)


func _hp_color(ratio: float) -> Color:
	if ratio > 0.5:
		return Color("#2fa24a")
	if ratio > 0.25:
		return Color("#e8a900")
	return Color("#e03a2c")


## Vida do jogador controlado em 3 variantes (hp_style 1..3) para escolha.
func _draw_hp(x: float, y: float, w: float, entry: Dictionary, ink: Color, paper: Color) -> void:
	var hp := ceili(float(entry.get("hp", 0.0)))
	var ratio := clampf(float(entry.get("hp_ratio", 0.0)), 0.0, 1.0)
	var col := _hp_color(ratio)
	var num := str(hp)
	if hp_style == 2:
		HudPaint.text(self, display_font, num, x, y + 44.0, 36, 32.0, col,
			HORIZONTAL_ALIGNMENT_LEFT, -1.5, [], 3, ink)
		HudPaint.text(self, mono_bold_font, "/ %d  HP" % int(entry.get("hp_max", 100)),
			x + HudPaint.text_width(display_font, num, 36, -1.5) + 10.0, y + 56.0, 12, 13.0,
			ink, HORIZONTAL_ALIGNMENT_LEFT, 0.7)
		return
	var bar_w := w if hp_style == 1 else 168.0
	var by := y + 45.5
	var bh := 21.0
	HudPaint.rect(self, x, by, bar_w, bh, ink)
	HudPaint.rect(self, x + 3.0, by + 3.0, bar_w - 6.0, bh - 6.0, Color(0.0, 0.0, 0.0, 0.18))
	HudPaint.rect(self, x + 3.0, by + 3.0, (bar_w - 6.0) * ratio, bh - 6.0, col)
	if hp_style == 1:
		HudPaint.text(self, display_font, "%d" % hp, x + 10.0, by + 0.5, 19, 18.0, Color.WHITE,
			HORIZONTAL_ALIGNMENT_LEFT, -0.5, [], 3, ink)
	else:
		HudPaint.text(self, display_font, num, x + bar_w + 12.0, y + 45.0, 26, 22.0, col,
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, [], 3, ink)


func _draw_clock(fit: Dictionary, top: float) -> void:
	var ink := _ink()
	var accent := _accent()
	var urgent := bool(snapshot().get("time_critical", false))
	var fill := profile.color("urgent", Color("#ff6b54")) if urgent else accent
	var x: float = float(fit["center_x"]) - CLOCK_W * 0.5
	var y := top + CLOCK_TOP
	var m := HudPaint.rotate_matrix(fit, Vector2(x, y), Vector2(CLOCK_W * 0.5, CLOCK_H * 0.5), CLOCK_ROT)
	HudPaint.begin_group(self, fit, m)
	HudPaint.rect(self, 6.0, 6.0, CLOCK_W, CLOCK_H, ink)
	HudPaint.rect(self, 0.0, 0.0, CLOCK_W, CLOCK_H, ink)
	HudPaint.rect(self, 5.0, 5.0, CLOCK_W - 10.0, CLOCK_H - 10.0, fill)
	HudPaint.text(self, display_font, time_text(), CLOCK_W * 0.5, 18.52, 62, 55.8,
		ink, HORIZONTAL_ALIGNMENT_CENTER, -5.0)
	HudPaint.text(self, mono_bold_font, ("MORTE SÚBITA" if bool(snapshot().get("sudden_death", false)) else "TEMPO · %d BOLAS" % int(snapshot().get("ball_count_configured", 6))),
		CLOCK_W * 0.5, 82.3, 12, 12.0, ink, HORIZONTAL_ALIGNMENT_CENTER, 1.0)
	HudPaint.begin_base(self, fit)


func _draw_status(fit: Dictionary, bottom: float) -> void:
	var ink := _ink()
	var paper := _paper()
	var accent := _accent()
	var ally := _ally()
	var low := profile.color("low", Color("#fa5c53"))
	var dot := profile.color("dot", Color(23, 33, 32, 0.094))
	var entry := status_entry()
	var x := STATUS_LEFT
	var y := bottom - STATUS_BOTTOM - STATUS_H

	var portrait_m := HudPaint.rotate_matrix(fit, Vector2(x, y), Vector2(PORTRAIT_W * 0.5, PORTRAIT_H * 0.5), -4.0)
	HudPaint.begin_group(self, fit, portrait_m)
	HudPaint.rect(self, 5.0, 5.0, PORTRAIT_W, PORTRAIT_H, ink)
	HudPaint.rect(self, 0.0, 0.0, PORTRAIT_W, PORTRAIT_H, ink)
	HudPaint.rect(self, 4.0, 4.0, PORTRAIT_W - 8.0, PORTRAIT_H - 8.0, ally)
	if not entry.is_empty():
		var team := int(entry.get("team", 0))
		var index := int(entry.get("index", 0))
		var ko := is_ko(entry)
		var tex := HudPortraits.gray_texture(team, index) if ko else HudPortraits.texture(team, index)
		HudPaint.texture_fit(self, tex, 4.0, 4.0, PORTRAIT_W - 8.0, PORTRAIT_H - 8.0,
			HudPaint.ko_modulate() if ko else Color.WHITE)
	else:
		HudPaint.text(self, display_font, "—", PORTRAIT_W * 0.5, 42.0, 40, 36.0,
			Color(0.15, 0.17, 0.16, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 0.0)
	HudPaint.begin_base(self, fit)

	var sx := x + PORTRAIT_W + STATUS_GAP
	var sw := STATUS_MAIN_W
	HudPaint.panel(self, sx, y, sw, STATUS_H, paper, ink, 4.0, ink, Vector2(7, 7))
	HudPaint.dotted_grid(self, sx + 4.0, y + 4.0, sw - 8.0, STATUS_H - 8.0, 6.0, 1.0, dot)

	var content_x := sx + 21.0
	HudPaint.text(self, display_font, status_name(), content_x, y + 11.5, 31, 27.9,
		ink, HORIZONTAL_ALIGNMENT_LEFT, -1.5, [], 0, Color.BLACK, 1.0, true, HudPaint.base_matrix(fit))
	if hp_style == 0 or entry.is_empty():
		HudPaint.text(self, mono_bold_font, status_sub_text(), content_x, y + 50.51, 12, 13.58,
			ink, HORIZONTAL_ALIGNMENT_LEFT, 1.0)
	else:
		_draw_hp(content_x, y, sw - 42.0, entry, ink, paper)
	var pips := special_count()
	for i in range(4):
		var px := content_x + i * (36.99 + 5.0)
		var py := y + 76.0
		var pm := HudPaint.skew_matrix(fit, Vector2(px, py), Vector2(36.99 * 0.5, 15.0 * 0.5), -12.0)
		HudPaint.begin_group(self, fit, pm)
		HudPaint.rect(self, 0.0, 0.0, 36.99, 15.0, ink)
		HudPaint.rect(self, 2.0, 2.0, 32.99, 11.0, accent if i < pips else profile.color("pip_off", Color("#464947")))
		HudPaint.begin_base(self, fit)
	HudPaint.text(self, mono_bold_font, "ESPECIAL", content_x + 4.0 * (36.99 + 5.0) + 6.0, y + 76.5, 12, 13.58, ink,
		HORIZONTAL_ALIGNMENT_LEFT, 0.7)
	draw_status_stats(content_x, y + 97.0, 13, 14.5)


func _draw_action(fit: Dictionary, lw: float, bottom: float) -> void:
	var ink := _ink()
	var accent := _accent()
	var ctx := context()
	var label := String(ctx.get("label", ""))
	var big := String(ctx.get("big", ""))
	var sub := String(ctx.get("sub", ""))
	var kind := String(ctx.get("kind", ""))
	var w := _action_width(kind, big, label, sub)
	var x := lw - ACTION_RIGHT - w
	var y := bottom - ACTION_BOTTOM - ACTION_H
	var m := HudPaint.skew_matrix(fit, Vector2(x, y), Vector2(w * 0.5, ACTION_H * 0.5), -5.0)
	HudPaint.begin_group(self, fit, m)
	HudPaint.panel(self, 0.0, 0.0, w, ACTION_H, accent, ink, ACTION_BORDER, ink, Vector2(7, 7))
	HudPaint.dotted_grid(self, ACTION_BORDER, ACTION_BORDER,
		w - ACTION_BORDER * 2.0, ACTION_H - ACTION_BORDER * 2.0, 6.0, 1.0,
		profile.color("dot", Color(23, 33, 32, 0.094)))
	var tx := ACTION_BORDER + ACTION_PAD_X
	HudPaint.text(self, mono_bold_font, label, tx, 16.0, 14, 14.0, ink, HORIZONTAL_ALIGNMENT_LEFT, 1.0)
	var pulse := float(state.get("pulse_alpha", 1.0)) if bool(ctx.get("ready", false)) else 1.0
	HudPaint.text(self, display_font, big, tx, 30.0, 33, 31.35, ink,
		HORIZONTAL_ALIGNMENT_LEFT, -1.5, [], 0, Color.BLACK, pulse)
	HudPaint.text(self, mono_bold_font, sub, tx, 67.0, 13, 17.55, ink, HORIZONTAL_ALIGNMENT_LEFT, 0.0)
	HudPaint.begin_base(self, fit)


func _action_width(kind: String, big: String, label: String, sub: String) -> float:
	var reference := 0.0
	match kind:
		"has_ball", "special_ready":
			reference = 265.26
		"special_no_ball", "no_ball":
			reference = 298.17
		"preparing":
			reference = 282.03
		"event":
			reference = 260.0 if big == "REBATA!" else 282.03
		"pause", "observed", "none":
			reference = 260.0
		_:
			reference = 0.0
	var content := HudPaint.text_width(mono_bold_font, label, 14, 1.0)
	content = maxf(content, HudPaint.text_width(display_font, big, 33, -1.5))
	content = maxf(content, HudPaint.text_width(mono_bold_font, sub, 13, 0.0))
	var required := content + ACTION_BORDER * 2.0 + ACTION_PAD_X * 2.0
	return maxf(ACTION_MIN_W, maxf(reference, required))


func _draw_notice(fit: Dictionary, lw: float, bottom: float) -> void:
	var text := String(context().get("notice", ""))
	if text.is_empty():
		return
	var ink := _ink()
	var accent := _accent()
	var w := HudPaint.text_width(mono_bold_font, text, 15, 1.0) + 36.0
	var x := lw * 0.5 - w * 0.5
	var y := bottom - NOTICE_BOTTOM - NOTICE_H
	HudPaint.rect(self, x, y, w, NOTICE_H, ink)
	HudPaint.text(self, mono_bold_font, text, x + w * 0.5, y + 9.0, 15, 15.0, accent,
		HORIZONTAL_ALIGNMENT_CENTER, 1.5)


func _draw_event(fit: Dictionary, top: float) -> void:
	var a := announcement()
	var alpha := announce_alpha()
	if alpha <= 0.0 or String(a.get("text", "")).is_empty():
		return
	var big := String(a.get("text", ""))
	var sub := String(a.get("sub", ""))
	var big_w := HudPaint.text_width(display_font, big, 68, -5.0)
	var sub_w := HudPaint.text_width(mono_bold_font, sub, 16, 2.0)
	var w := maxf(big_w, sub_w) + 82.0
	var h := 143.24
	var cx: float = float(fit["center_x"])
	var cy := top + 225.0
	var m := HudPaint.rotate_matrix(fit, Vector2(cx - w * 0.5, cy - h * 0.5), Vector2(w * 0.5, h * 0.5), -6.0)
	m = HudPaint.scale_matrix_around(m, Vector2(w * 0.5, h * 0.5), HudPaint.EVENT_SCALE)
	HudPaint.begin_group(self, fit, m)
	var points := PackedVector2Array([
		Vector2(0.00, 0.15), Vector2(0.12, 0.15), Vector2(0.09, 0.00), Vector2(0.28, 0.10),
		Vector2(0.40, 0.00), Vector2(0.54, 0.10), Vector2(0.77, 0.00), Vector2(0.75, 0.14),
		Vector2(1.00, 0.10), Vector2(0.92, 0.42), Vector2(1.00, 0.78), Vector2(0.82, 0.80),
		Vector2(0.86, 1.00), Vector2(0.64, 0.90), Vector2(0.50, 1.00), Vector2(0.34, 0.90),
		Vector2(0.10, 1.00), Vector2(0.16, 0.79), Vector2(0.00, 0.82), Vector2(0.07, 0.53),
	])
	var scaled := PackedVector2Array()
	for p in points:
		scaled.append(Vector2(p.x * w, p.y * h))
	var balloon := profile.color("balloon", Color("#f8eddb"))
	balloon.a *= alpha
	HudPaint.polygon(self, scaled, balloon)
	HudPaint.text(self, display_font, big, 44.0, 27.0, 68, 59.16, _ink(),
		HORIZONTAL_ALIGNMENT_LEFT, -5.0,
		[HudPaint.text_shadow(Vector2(3, 3), profile.color("balloon_shadow", Color("#f6b34d")))],
		0, Color.BLACK, alpha, true, m)
	HudPaint.text(self, mono_bold_font, sub, w * 0.5, 98.16, 16, 18.08,
		profile.color("event_small", Color("#191b18")), HORIZONTAL_ALIGNMENT_CENTER, 2.0,
		[], 0, Color.BLACK, alpha)
	HudPaint.begin_base(self, fit)


func _default_name(team: int, index: int) -> String:
	return ("INTERNO %02d" if team == 0 else "RIVAL %02d") % (index + 1)
