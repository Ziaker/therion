class_name SaveStore
extends RefCounted
const _UserPaths = preload("res://scripts/core/user_paths.gd")

## Persistencia versionada em JSON (user://save_v1.json) com migracao automatica de schema.

const SAVE_PATH := "user://save_v1.json"
const SCHEMA_VERSION := 1


static func default_data() -> Dictionary:
	return {
		"version": SCHEMA_VERSION,
		"stats": {
			"matches_played": 0,
			"wins": 0,
			"kos": 0,
			"parries": 0,
		},
		"accessibility": {
			"colorblind_mode": false,
			"reduced_shake": false,
			"hud_scale": 1.0,
			"throw_toggle": false,
		},
		"progression": {
			"xp": 0,
			"unlocked_balls": ["classic"],
		},
	}


static func load_data() -> Dictionary:
	var base := default_data()
	if not FileAccess.file_exists(_UserPaths.resolve(SAVE_PATH)):
		return base
	var f := FileAccess.open(_UserPaths.resolve(SAVE_PATH), FileAccess.READ)
	if f == null:
		return base
	var parsed = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return base
	return migrate(parsed as Dictionary)


static func save_data(data: Dictionary) -> int:
	var out := migrate(data)
	var f := FileAccess.open(_UserPaths.resolve(SAVE_PATH), FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(out, "\t"))
	return OK


static func migrate(raw: Dictionary) -> Dictionary:
	var out := default_data()
	for section in ["stats", "accessibility", "progression"]:
		if raw.has(section) and raw[section] is Dictionary:
			for k in raw[section].keys():
				out[section][k] = raw[section][k]
	out["version"] = SCHEMA_VERSION
	return out
