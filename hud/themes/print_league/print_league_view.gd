extends HudThemeView

## Print League — zine / PS1 sporting broadcast. Vertical team columns, spare
## center, aged paper, monospaced score hierarchy.

const TEAM_TOP := 39.0
const TEAM_W := 238.0
const TEAM_H := 256.3
const TEAM_BORDER := 3.0
const HEAD_H := 41.92
const UNIT_GAP_AFTER_HEAD := 5.0
const UNIT_H := 68.59
const UNIT_H_LAST := 66.59

const CLOCK_W := 190.1
const CLOCK_H := 95.7
const CLOCK_TOP := 28.0

const STATUS_BOTTOM := 27.0
const STATUS_H := 112.88
const STATUS_W := 362.42
const PORTRAIT_W := 83.0
const PORTRAIT_H := 105.0
const STATUS_MAIN_W := 274.0
const STATUS_MAIN_H := 106.88

const ACTION_RIGHT := 28.0
const ACTION_BOTTOM := 27.0
const ACTION_W := 250.0
const ACTION_H := 89.86

const NOTICE_BOTTOM := 58.0


func _ink() -> Color: return profile.color("ink", Color("#222621"))
func _paper() -> Color: return profile.color("paper", Color("#f3e9ce"))
func _panel_color() -> Color: return profile.color("panel", Color("#e7dcc3"))
func _ally() -> Color: return profile.color("ally", Color("#62c4b5"))
func _enemy() -> Color: return profile.color("enemy", Color("#ef9a78"))
func _accent() -> Color: return profile.color("accent", Color("#ffcf43"))


func draw_hud(fit: Dictionary) -> void:
	var lw: float = fit["lw"]
	var top: float = fit["top"]
	var bottom: float = fit["bottom"]
	_draw_team(fit, 0, 26.0, top + TEAM_TOP)
	_draw_team(fit, 1, lw - 26.0 - TEAM_W, top + TEAM_TOP)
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


func _draw_team(fit: Dictionary, team: int, x: float, y: float) -> void:
	var ink := _ink()
	var paper := _panel_color()
	var team_color := _ally() if team == 0 else _enemy()
	var shadow := profile.color("team_shadow", Color("#1b211d"))
	HudPaint.rect(self, x + 6.0, y + 6.0, TEAM_W, TEAM_H, shadow)
	HudPaint.rect(self, x, y, TEAM_W, TEAM_H, ink)
	HudPaint.rect(self, x + TEAM_BORDER, y + TEAM_BORDER, TEAM_W - TEAM_BORDER * 2.0,
		TEAM_H - TEAM_BORDER * 2.0, paper)

	var hx := x + TEAM_BORDER
	var hy := y + TEAM_BORDER
	var hw := TEAM_W - TEAM_BORDER * 2.0
	HudPaint.rect(self, hx, hy, hw, HEAD_H, team_color)
	HudPaint.dotted_grid(self, hx, hy, hw, HEAD_H, 4.0, 1.0,
		profile.color("teamhead_dot", Color(18, 27, 25, 0.14)))
	HudPaint.rect(self, hx, hy + HEAD_H - TEAM_BORDER, hw, TEAM_BORDER, ink)
	var tag := "SEU TIME" if team == 0 else String(snapshot().get("rival_name", "RIVAIS"))
	HudPaint.text(self, mono_bold_font, tag, hx + 13.0, hy + 11.0, 15, 15.0, ink,
		HORIZONTAL_ALIGNMENT_LEFT, 0.7)
	HudPaint.text(self, mono_bold_font, "%d / 3" % team_alive(team), hx + hw - 13.0, hy + 11.0,
		13, 13.0, ink, HORIZONTAL_ALIGNMENT_RIGHT, 0.0)

	var roster_y := hy + HEAD_H + UNIT_GAP_AFTER_HEAD
	for i in range(3):
		var uy := roster_y
		if i > 0:
			uy = roster_y + UNIT_H * i
		var uh := UNIT_H_LAST if i == 2 else UNIT_H
		var entry := player_entry(team, i)
		if is_active(entry):
			HudPaint.rect(self, hx, uy, hw, uh, profile.color("active_bg", Color("#ffda56")))
		if i < 2:
			HudPaint.rect(self, hx, uy + uh - TEAM_BORDER, hw, TEAM_BORDER,
				profile.color("unit_line", Color("#898776")))
		var ko := is_ko(entry)
		var col := HudPaint.ko_color(ink) if ko else ink
		var avatar_x := hx + 10.0
		var avatar_y := uy + 11.4
		var tex := HudPortraits.gray_texture(team, i) if ko else HudPortraits.texture(team, i)
		HudPaint.rect(self, avatar_x, avatar_y, 42.0, 44.0, col)
		HudPaint.texture_fit(self, tex, avatar_x + 2.0, avatar_y + 2.0, 38.0, 40.0,
			HudPaint.ko_modulate() if ko else Color.WHITE)
		var info_x := hx + 61.0
		var info_w := hw - 61.0 - 10.0
		HudPaint.text(self, display_font, display_name_or(entry, _default_name(team, i)),
			info_x, uy + 9.0, 14, 14.0, col, HORIZONTAL_ALIGNMENT_LEFT, 0.0)
		var hp_value := hp_text(entry) if bool(entry.get("present", false)) else "—"
		HudPaint.text(self, mono_bold_font, hp_value, info_x, uy + 23.0,
			20 if hp_value == "KO" else 24, 19.0 if hp_value == "KO" else 22.8, col,
			HORIZONTAL_ALIGNMENT_LEFT, -1.0)
		var bar_x := info_x
		var bar_y := uy + 50.79
		var ratio := display_ratio(team, i)
		var hp_bg := profile.color("hp_bg", Color("#343b35"))
		HudPaint.rect(self, bar_x, bar_y, info_w, 7.0,
			HudPaint.ko_color(hp_bg) if ko else hp_bg)
		var fill := profile.color("low", Color("#fa5c53")) if is_low(entry) else team_color
		if ko:
			fill = HudPaint.ko_color(fill)
		HudPaint.rect(self, bar_x, bar_y, info_w * ratio, 7.0, fill)

		if is_active(entry):
			var bw := HudPaint.text_width(mono_bold_font, "1P", 10, 0.0) + 14.0
			_draw_badge(fit, Vector2(hx + 3.0, uy + 1.0), bw, 20.0, -7.0)


func _draw_badge(fit: Dictionary, pos: Vector2, w: float, h: float, angle: float) -> void:
	var m := HudPaint.rotate_matrix(fit, pos, Vector2(w * 0.5, h * 0.5), angle)
	HudPaint.begin_group(self, fit, m)
	HudPaint.rect(self, 0.0, 0.0, w, h, _ink())
	HudPaint.rect(self, 2.0, 2.0, w - 4.0, h - 4.0, _accent())
	HudPaint.text(self, mono_bold_font, "1P", w * 0.5, 4.0, 10, 10.0, _ink(),
		HORIZONTAL_ALIGNMENT_CENTER, 0.0)
	HudPaint.begin_base(self, fit)


func _draw_clock(fit: Dictionary, top: float) -> void:
	var ink := _ink()
	var urgent := bool(snapshot().get("time_critical", false))
	var fill := profile.color("urgent", Color("#e9856c")) if urgent else profile.color("clock_bg", Color("#f4ecd7"))
	var x: float = float(fit["center_x"]) - CLOCK_W * 0.5
	var y := top + CLOCK_TOP
	HudPaint.rect(self, x + 5.0, y + 5.0, CLOCK_W, CLOCK_H, profile.color("clock_shadow", Color("#1e251f")))
	HudPaint.rect(self, x, y, CLOCK_W, CLOCK_H, ink)
	HudPaint.rect(self, x + 3.0, y + 3.0, CLOCK_W - 6.0, CLOCK_H - 6.0, fill)
	HudPaint.text(self, mono_bold_font, time_text(), x + CLOCK_W * 0.5, y + 12.7, 57, 51.3,
		ink, HORIZONTAL_ALIGNMENT_CENTER, -4.0)
	HudPaint.text(self, mono_bold_font, ("MORTE SÚBITA" if bool(snapshot().get("sudden_death", false)) else "TEMPO · %d BOLAS" % int(snapshot().get("ball_count_configured", 6))),
		x + CLOCK_W * 0.5, y + 71.99, 11, 11.0, ink, HORIZONTAL_ALIGNMENT_CENTER, 2.0)


func _draw_status(fit: Dictionary, bottom: float) -> void:
	var ink := _ink()
	var accent := _accent()
	var entry := status_entry()
	var x := 26.0
	var y := bottom - STATUS_BOTTOM - STATUS_H
	HudPaint.rect(self, x + 5.0, y + 5.0, STATUS_W, STATUS_H, profile.color("status_shadow", Color("#20251f")))
	HudPaint.rect(self, x, y, STATUS_W, STATUS_H, profile.color("status_border", Color("#25291f")))

	var px := x + 3.0
	var py := y + 3.0
	HudPaint.rect(self, px, py, 80.0, PORTRAIT_H, _ally())
	if not entry.is_empty():
		var team := int(entry.get("team", 0))
		var index := int(entry.get("index", 0))
		var ko := is_ko(entry)
		var tex := HudPortraits.gray_texture(team, index) if ko else HudPortraits.texture(team, index)
		HudPaint.texture_fit(self, tex, px, py, 80.0, PORTRAIT_H,
			HudPaint.ko_modulate() if ko else Color.WHITE)
	else:
		HudPaint.text(self, display_font, "—", px + 40.0, py + 36.0, 36, 34.0,
			Color(0.15, 0.17, 0.16, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 0.0)
	HudPaint.rect(self, px + 80.0, py, 3.0, PORTRAIT_H, ink)

	var sx := x + 86.0
	var sy := y + 3.0
	HudPaint.rect(self, sx, sy, STATUS_MAIN_W, STATUS_MAIN_H,
		profile.color("status_bg", Color("#e8dec4")))
	HudPaint.text(self, mono_bold_font, status_name(), sx + 17.0, sy + 12.0, 27, 24.3, ink,
		HORIZONTAL_ALIGNMENT_LEFT, -1.5)
	HudPaint.text(self, mono_bold_font, status_sub_text(), sx + 17.0, sy + 43.3, 12, 13.58, ink,
		HORIZONTAL_ALIGNMENT_LEFT, 1.0)
	var pips := special_count()
	for i in range(4):
		var bx := sx + 17.0 + i * (36.0 + 5.0)
		var by := sy + 64.87
		HudPaint.rect(self, bx, by, 36.0, 14.0, ink)
		HudPaint.rect(self, bx + 2.0, by + 2.0, 32.0, 10.0,
			accent if i < pips else profile.color("pip_off", Color("#4f574a")))
	HudPaint.text(self, mono_bold_font, "ESPECIAL", sx + 17.0 + 4.0 * 41.0 + 3.0, sy + 64.5, 12, 13.58, ink,
		HORIZONTAL_ALIGNMENT_LEFT, 0.7)
	draw_status_stats(sx + 17.0, sy + 84.0, 13, 14.5)


func _draw_action(fit: Dictionary, lw: float, bottom: float) -> void:
	var ctx := context()
	var label := String(ctx.get("label", ""))
	var big := String(ctx.get("big", ""))
	var sub := String(ctx.get("sub", ""))
	var content := HudPaint.text_width(mono_bold_font, label, 14, 1.0)
	content = maxf(content, HudPaint.text_width(mono_bold_font, big, 26, -1.0))
	content = maxf(content, HudPaint.text_width(mono_bold_font, sub, 13, 0.0))
	var w := maxf(ACTION_W, content + 46.0)
	var x := lw - ACTION_RIGHT - w
	var y := bottom - ACTION_BOTTOM - ACTION_H
	var ink := _ink()
	var cream := profile.color("action_text", Color("#f6ecd7"))
	var accent := _accent()
	HudPaint.rect(self, x, y, w, ACTION_H, profile.color("action_border", Color("#d9d1ba")))
	HudPaint.rect(self, x + 2.0, y + 2.0, w - 4.0, ACTION_H - 4.0,
		profile.color("action_bg", Color("#1d2826")))
	HudPaint.rect(self, x, y, 10.0, ACTION_H, accent)
	var tx := x + 27.0
	HudPaint.text(self, mono_bold_font, label, tx, y + 14.0, 14, 14.0,
		cream, HORIZONTAL_ALIGNMENT_LEFT, 1.0)
	var pulse := float(state.get("pulse_alpha", 1.0)) if bool(ctx.get("ready", false)) else 1.0
	HudPaint.text(self, mono_bold_font, big, tx, y + 28.0, 26, 24.7,
		cream, HORIZONTAL_ALIGNMENT_LEFT, -1.0, [], 0, Color.BLACK, pulse)
	HudPaint.text(self, mono_bold_font, sub, tx, y + 58.5, 13, 17.55,
		cream, HORIZONTAL_ALIGNMENT_LEFT, 0.0)


func _draw_notice(fit: Dictionary, lw: float, bottom: float) -> void:
	var text := String(context().get("notice", ""))
	if text.is_empty():
		return
	var ink := _ink()
	var w := HudPaint.text_width(mono_bold_font, text, 15, 1.0) + 40.0
	var h := 36.62
	var x := lw * 0.5 - w * 0.5
	var y := bottom - NOTICE_BOTTOM - h
	HudPaint.panel(self, x, y, w, h, profile.color("notice_bg", Color("#e7dcc3")), ink, 2.0)
	HudPaint.text(self, mono_bold_font, text, x + w * 0.5, y + 10.0, 15, 15.0, ink,
		HORIZONTAL_ALIGNMENT_CENTER, 1.5)


func _draw_event(fit: Dictionary, top: float) -> void:
	var a := announcement()
	var alpha := announce_alpha()
	if alpha <= 0.0 or String(a.get("text", "")).is_empty():
		return
	var big := String(a.get("text", ""))
	var sub := String(a.get("sub", ""))
	var big_w := HudPaint.text_width(display_font, big, 64, -4.0)
	var sub_w := HudPaint.text_width(mono_bold_font, sub, 16, 2.0)
	var cx: float = float(fit["center_x"])
	var cy := top + 261.0
	var block_h := 60.8 + 12.0 + 18.08
	var big_top := cy - block_h * 0.5
	var w := maxf(big_w, sub_w)
	var m := HudPaint.rotate_matrix(fit, Vector2(cx - w * 0.5, cy - block_h * 0.5),
		Vector2(w * 0.5, block_h * 0.5), -6.0)
	m = HudPaint.scale_matrix_around(m, Vector2(w * 0.5, block_h * 0.5), HudPaint.EVENT_SCALE)
	HudPaint.begin_group(self, fit, m)
	HudPaint.text(self, display_font, big, 0.0, 0.0, 64, 60.8,
		profile.color("event", Color("#ffe15d")), HORIZONTAL_ALIGNMENT_LEFT, -4.0,
		[
			HudPaint.text_shadow(Vector2(5, 5), profile.color("event_shadow", Color("#18201d"))),
			HudPaint.text_shadow(Vector2(-2, -2), profile.color("event_shadow", Color("#18201d"))),
		], 0, Color.BLACK, alpha, true, m)
	HudPaint.text(self, mono_bold_font, sub, w * 0.5, 60.8 + 12.0, 16, 18.08, Color.WHITE,
		HORIZONTAL_ALIGNMENT_CENTER, 2.0,
		[HudPaint.text_shadow(Vector2(2, 2), Color("#111111"))], 0, Color.BLACK, alpha)
	HudPaint.begin_base(self, fit)


func _default_name(team: int, index: int) -> String:
	return ("INTERNO %02d" if team == 0 else "RIVAL %02d") % (index + 1)
