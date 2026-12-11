class_name InputActions
extends RefCounted
const _UserPaths = preload("res://scripts/core/user_paths.gd")

## Registro centralizado de acoes no InputMap com defaults de teclado e gamepad,
## alem de persistencia de remapeamento em user://input_remaps.cfg.

const REMAP_PATH := "user://input_remaps.cfg"

const DEFAULTS := {
	&"move_up": [KEY_W, KEY_UP],
	&"move_down": [KEY_S, KEY_DOWN],
	&"move_left": [KEY_A, KEY_LEFT],
	&"move_right": [KEY_D, KEY_RIGHT],
	&"jump": [KEY_SPACE],
	&"dodge": [KEY_C],
	&"throw_ball": [MOUSE_BUTTON_LEFT],
	&"catch_ball": [MOUSE_BUTTON_RIGHT],
	&"pass_ball": [KEY_Q],
	&"parry_ball": [KEY_F],
	&"special": [KEY_E],
	&"switch_char": [KEY_R],
	&"cycle_target": [KEY_TAB],
	&"pause_game": [KEY_ESCAPE],
}

const PAD_DEFAULTS := {
	&"dodge": JOY_BUTTON_A,
	&"catch_ball": JOY_BUTTON_X,
	&"parry_ball": JOY_BUTTON_Y,
	&"pass_ball": JOY_BUTTON_B,
	&"special": JOY_BUTTON_LEFT_SHOULDER,
	&"switch_char": JOY_BUTTON_DPAD_UP,
	&"pause_game": JOY_BUTTON_START,
}

static var _registered := false


static func ensure_registered(load_user_remaps: bool = true) -> void:
	if _registered:
		return
	_registered = true
	for action in DEFAULTS.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		if InputMap.action_get_events(action).is_empty():
			for code in DEFAULTS[action]:
				_add_code_event(action, int(code))
			if PAD_DEFAULTS.has(action):
				var jb := InputEventJoypadButton.new()
				jb.button_index = int(PAD_DEFAULTS[action]) as JoyButton
				InputMap.action_add_event(action, jb)
	if load_user_remaps:
		load_remaps()


static func _add_code_event(action: StringName, code: int) -> void:
	if code == MOUSE_BUTTON_LEFT or code == MOUSE_BUTTON_RIGHT or code == MOUSE_BUTTON_MIDDLE:
		var mb := InputEventMouseButton.new()
		mb.button_index = code as MouseButton
		InputMap.action_add_event(action, mb)
	else:
		var k := InputEventKey.new()
		k.keycode = code as Key
		k.physical_keycode = code as Key
		InputMap.action_add_event(action, k)


static func rebind_key(action: StringName, keycode: Key, save: bool = true) -> void:
	ensure_registered(false)
	if not InputMap.has_action(action):
		return
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			InputMap.action_erase_event(action, ev)
	var k := InputEventKey.new()
	k.keycode = keycode
	k.physical_keycode = keycode
	InputMap.action_add_event(action, k)
	if save:
		save_remaps()


static func reset_to_defaults() -> void:
	_registered = false
	for action in DEFAULTS.keys():
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
	ensure_registered(false)
	if FileAccess.file_exists(_UserPaths.resolve(REMAP_PATH)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_UserPaths.resolve(REMAP_PATH)))


static func save_remaps() -> void:
	var cfg := ConfigFile.new()
	for action in DEFAULTS.keys():
		if not InputMap.has_action(action):
			continue
		var keys: Array[int] = []
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				keys.append(int((ev as InputEventKey).physical_keycode))
		if not keys.is_empty():
			cfg.set_value("keys", String(action), keys)
	cfg.save(_UserPaths.resolve(REMAP_PATH))


static func load_remaps() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(_UserPaths.resolve(REMAP_PATH)) != OK:
		return
	for action_str in cfg.get_section_keys("keys"):
		var action := StringName(action_str)
		if not InputMap.has_action(action):
			continue
		var keys = cfg.get_value("keys", action_str, [])
		if keys is Array and not keys.is_empty():
			for ev in InputMap.action_get_events(action):
				if ev is InputEventKey:
					InputMap.action_erase_event(action, ev)
			for code in keys:
				_add_code_event(action, int(code))
