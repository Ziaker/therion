extends RefCounted
## Facade owned by main.gd. Exactly one active-physics advance per match tick.
const Profile = preload("res://scripts/stats/character_stat_profile.gd")
const Runtime = preload("res://scripts/stats/character_stat_runtime.gd")
const Rules = preload("res://scripts/stats/stat_rules.gd")
const Defense = preload("res://scripts/stats/defensive_resolution.gd")
var _characters: Dictionary = {}
var _match_id: int = -1
var _last_tick: int = -1
var _running := false

func begin_match(match_id: int) -> void:
	end_match()
	_match_id = match_id
	_last_tick = -1
	_running = true

func register_character(id: StringName, profile: Profile) -> Runtime:
	if not _running or String(id).strip_edges().is_empty() or _characters.has(id):
		return null
	var runtime := Runtime.new()
	if not runtime.configure(profile):
		return null
	_characters[id] = runtime
	return runtime

func get_character(id: StringName) -> Runtime:
	return _characters.get(id) as Runtime

func unregister_character(id: StringName) -> void:
	var runtime := get_character(id)
	if runtime != null:
		runtime.mark_ko()
	_characters.erase(id)

func advance_physics(match_id: int, tick_id: int, delta: float, playing: bool, hitstop: bool) -> bool:
	if not _running or match_id != _match_id or tick_id < 0 or tick_id <= _last_tick:
		return false
	if not is_finite(delta) or delta <= 0.0:
		return false
	_last_tick = tick_id
	if not playing or hitstop:
		return false
	for runtime in _characters.values():
		runtime.advance(delta)
	return true

func end_match() -> void:
	for runtime in _characters.values():
		runtime.mark_ko()
	_characters.clear()
	_running = false
	_match_id = -1
	_last_tick = -1

func resolve_defense(id: StringName, incoming_velocity: Vector3, raw_damage: float,
		eligible_contact: bool, parry_eligible: bool, catch_eligible: bool) -> Dictionary:
	var runtime := get_character(id)
	if runtime == null or not runtime.is_alive():
		return Defense.resolve(Vector4i.ZERO, incoming_velocity, raw_damage, false, false, false)
	return Defense.resolve(runtime.effective_values(), incoming_velocity, raw_damage,
		eligible_contact, parry_eligible, catch_eligible)

func snapshot(id: StringName) -> Dictionary:
	var runtime := get_character(id)
	return runtime.snapshot() if runtime != null else {}
