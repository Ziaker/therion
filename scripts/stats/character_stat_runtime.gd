extends RefCounted
const Rules = preload("res://scripts/stats/stat_rules.gd")
const Profile = preload("res://scripts/stats/character_stat_profile.gd")
const Modifiers = preload("res://scripts/stats/modifier_controller.gd")
const Dodge = preload("res://scripts/stats/dodge_controller.gd")
var _base := Vector4i(5, 5, 5, 5)
var _profile_id: StringName = &"balanced"
var modifiers := Modifiers.new()
var dodge := Dodge.new()
var _alive := true
var _valid := false

func configure(profile: Profile) -> bool:
	if _valid or profile == null or not profile.validation_errors().is_empty():
		return false
	_base = profile.values()
	_profile_id = profile.profile_id
	_valid = true
	return true

func is_valid() -> bool:
	return _valid

func is_alive() -> bool:
	return _alive and _valid

func base_values() -> Vector4i:
	return _base

func effective_values() -> Vector4i:
	return modifiers.effective(_base)

func max_hp() -> int:
	return Rules.max_hp(_base.y)

func apply_modifier(attribute: int, amount: int, duration: float = Rules.MODIFIER_DURATION) -> bool:
	return is_alive() and modifiers.apply(attribute, amount, duration)

func request_dodge(direction: Vector3, grounded: bool, playing: bool, action_busy: bool, outer: bool = false) -> bool:
	return dodge.request(direction, effective_values().z, is_alive(), grounded, playing, action_busy, outer)

func advance(active_delta: float) -> void:
	if not is_alive():
		return
	# Modifier expiry is evaluated first at the active tick boundary.
	modifiers.advance(active_delta)
	dodge.advance(active_delta, effective_values().w)

func reset() -> void:
	modifiers.clear()
	dodge.clear()
	_alive = true

func mark_ko() -> void:
	modifiers.clear()
	dodge.clear()
	_alive = false

func snapshot() -> Dictionary:
	var result := Rules.resolve(_base, effective_values())
	result["profile_id"] = _profile_id
	result["alive"] = is_alive()
	result["modifiers"] = modifiers.snapshot()
	result["dodge"] = dodge.snapshot()
	return result
