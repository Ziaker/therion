extends SceneTree

## Testes unitarios dos modulos centrais criados na refatoracao:
## InputActions, Timing, GameLog, ReplayRecorder, VfxBudget, AiDifficulty, SaveStore, SfxBank.

const InputActionsScript = preload("res://scripts/input/input_actions.gd")
const TimingScript = preload("res://scripts/core/timing.gd")
const GameLogScript = preload("res://scripts/core/log.gd")
const ReplayRecorderScript = preload("res://scripts/match/replay_recorder.gd")
const VfxBudgetScript = preload("res://scripts/fx/vfx_budget.gd")
const SaveStoreScript = preload("res://scripts/core/save_store.gd")
const SfxBankScript = preload("res://scripts/audio/sfx_bank.gd")

var _checks := 0
var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _check(cond: bool, label: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(label)


func _run() -> void:
	# 1. InputActions
	InputActionsScript.ensure_registered(false)
	_check(InputMap.has_action(&"dodge"), "input_has_dodge")
	_check(InputMap.has_action(&"throw_ball"), "input_has_throw")
	InputActionsScript.rebind_key(&"dodge", KEY_V, false)
	var has_v := false
	for ev in InputMap.action_get_events(&"dodge"):
		if ev is InputEventKey and (ev as InputEventKey).keycode == KEY_V:
			has_v = true
	_check(has_v, "input_rebind_dodge_to_V")
	InputActionsScript.reset_to_defaults()

	# 2. ReplayRecorder
	var rec := ReplayRecorderScript.new()
	var n := Node3D.new()
	root.add_child(n)
	for i in range(10):
		n.position = Vector3(float(i), 0.0, 0.0)
		rec.step(0.05, [n], [])
	_check(rec.frame_count() == 10, "replay_frame_count")
	_check(rec.get_clip(0.2).size() >= 1, "replay_get_clip")
	rec.clear()
	_check(rec.frame_count() == 0, "replay_clear")
	n.queue_free()

	# 3. VfxBudget
	var budget := VfxBudgetScript.new()
	for _i in range(30):
		budget.update_fps(20.0)
	_check(budget.quality_scale < 1.0, "vfx_budget_scales_down_on_low_fps")
	_check(budget.quality_scale >= budget.MIN_SCALE, "vfx_budget_respects_min")

	# 4. AiDifficulty resources & MatchSettings.difficulty_profile()
	for diff_name in ["easy", "normal", "hard", "legend"]:
		var res := load("res://data/ai/%s.tres" % diff_name)
		_check(res != null, "ai_diff_load_" + diff_name)
	var ms = load("res://scripts/match/match_settings.gd").new()
	ms.difficulty_index = 2
	var prof = ms.difficulty_profile()
	_check(prof != null and String(prof.get("id")) == "hard", "match_settings_difficulty_profile")

	# 5. SaveStore migration
	var migrated := SaveStoreScript.migrate({"stats": {"wins": 7}})
	_check(int(migrated.version) == SaveStoreScript.SCHEMA_VERSION, "save_version")
	_check(int(migrated.stats.wins) == 7, "save_preserves_wins")
	_check(migrated.has("accessibility") and migrated.has("progression"), "save_adds_missing_sections")

	# 6. SfxBank
	var bank := SfxBankScript.new()
	root.add_child(bank)
	bank.build_defaults()
	bank.play("throw")
	_check(bank.get_child_count() > 0, "sfx_bank_builds_players")
	bank.queue_free()

	# 7. Timing.after bound to node
	var host := Node.new()
	root.add_child(host)
	var fired := {"ok": false}
	TimingScript.after(host, 0.02, func() -> void: fired.ok = true)
	await create_timer(0.08).timeout
	_check(fired.ok, "timing_after_fires")
	host.queue_free()

	# 8. GameLog
	GameLogScript.set_channel_enabled(&"test", true)
	GameLogScript.debug(&"test", "core_systems_test ok")
	_check(true, "gamelog_callable")

	var ok := _failures.is_empty()
	print("CORE_SYSTEMS_RESULT checks=%d failed=%d ok=%s failures=%s" % [_checks, _failures.size(), ok, JSON.stringify(_failures)])
	quit(0 if ok else 1)
