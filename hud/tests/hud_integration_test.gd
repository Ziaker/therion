extends Node

## Real-match HUD integration test. It starts an AI vs AI match and only
## observes events emitted by the live gameplay; it never calls take_damage,
## catch_ball, launch or any other forcing function.
## Run windowed (needs real gameplay/physics):
##   godot --path game res://hud/tests/hud_integration_test.tscn

const MainScene: PackedScene = preload("res://main.tscn")

var main: Node
var bus: Node
var events: Array[HudEvent] = []
var failures := 0
var last_seq := 0
var theme_switches := 0


func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1600, 900))
	for i in range(6):
		await get_tree().process_frame
	main = MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	bus = main.hud_events
	bus.occurred.connect(_on_event)
	main._autoplay = true
	main.start_match()
	Engine.time_scale = 2.0
	var ids: Array[String] = main.hud_controller.theme_ids()
	var elapsed := 0.0
	var switch_at := 6.0
	var deadline := 30.0
	while elapsed < deadline and int(main.match_state) == 1:
		await get_tree().create_timer(0.25).timeout
		elapsed += 0.25
		if elapsed >= switch_at:
			switch_at += 6.0
			main.hud_controller.apply_theme(ids[theme_switches % ids.size()], false)
			theme_switches += 1
	Engine.time_scale = 1.0
	await get_tree().create_timer(0.3).timeout
	_validate()
	print("HUD_INTEGRATION events=%d damage=%d throws=%d captures=%d parries=%d kos=%d specials=%d passes=%d switches=%d failures=%d" % [
		events.size(), _count(HudEvent.Kind.DAMAGE_APPLIED), _count(HudEvent.Kind.THROW_RELEASED),
		_count(HudEvent.Kind.CAPTURE_CONFIRMED), _count(HudEvent.Kind.PARRY_ATTEMPTED),
		_count(HudEvent.Kind.KNOCKOUT), _count(HudEvent.Kind.SPECIAL_USED),
		_count(HudEvent.Kind.PASS_RECEIVED), theme_switches, failures
	])
	get_tree().quit(0 if failures == 0 else 1)


func _on_event(event: HudEvent) -> void:
	events.append(event)
	if event.match_id != int(main._match_id):
		failures += 1
		print("HUD_INTEGRATION FAIL stale_match event=%s current=%d" % [event, main._match_id])
	if event.seq <= last_seq:
		failures += 1
		print("HUD_INTEGRATION FAIL non_monotonic seq=%d last=%d" % [event.seq, last_seq])
	last_seq = event.seq
	if event.kind == HudEvent.Kind.DAMAGE_APPLIED:
		if event.hp_after > event.hp_before + 0.001 or event.hp_after < -0.001:
			failures += 1
			print("HUD_INTEGRATION FAIL damage_range %s" % event)
		if event.amount < -0.001 or event.amount > event.hp_before + 0.001:
			failures += 1
			print("HUD_INTEGRATION FAIL damage_amount %s" % event)
	if event.kind == HudEvent.Kind.CAPTURE_CONFIRMED:
		var gain := event.charges_after - event.charges_before
		if gain < 0 or gain > 1:
			failures += 1
			print("HUD_INTEGRATION FAIL capture_gain %s" % event)
		if event.charges_before >= 4 and event.charges_after != 4:
			failures += 1
			print("HUD_INTEGRATION FAIL capture_at_max %s" % event)


func _validate() -> void:
	if events.is_empty():
		failures += 1
		print("HUD_INTEGRATION FAIL no_events")
	if _count(HudEvent.Kind.DAMAGE_APPLIED) == 0:
		print("HUD_INTEGRATION NOTE no_real_damage_in_sample (presentation/unit tests cover HP/KO; integration only reports observed coverage)")
	if _count(HudEvent.Kind.THROW_RELEASED) == 0:
		failures += 1
		print("HUD_INTEGRATION FAIL no_real_throws")
	if main.hud_controller.view_host.get_child_count() != 1:
		failures += 1
		print("HUD_INTEGRATION FAIL view_leak %d" % main.hud_controller.view_host.get_child_count())
	if bus.occurred.get_connections().size() != 2:
		failures += 1
		print("HUD_INTEGRATION FAIL bus_connections %d" % bus.occurred.get_connections().size())


func _count(kind: int) -> int:
	var total := 0
	for event in events:
		if event.kind == kind:
			total += 1
	return total
