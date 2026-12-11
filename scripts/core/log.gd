class_name GameLog
extends RefCounted

## Logger estruturado por nivel e canal. Em builds release, silencia DEBUG/INFO por padrao.

enum Level { DEBUG = 0, INFO = 1, WARN = 2, ERROR = 3, OFF = 4 }

static var min_level: int = Level.INFO if OS.is_debug_build() else Level.WARN
static var disabled_channels: Dictionary = {}


static func set_channel_enabled(channel: StringName, enabled: bool) -> void:
	if enabled:
		disabled_channels.erase(channel)
	else:
		disabled_channels[channel] = true


static func debug(channel: StringName, msg: String) -> void:
	_emit(Level.DEBUG, channel, msg)


static func info(channel: StringName, msg: String) -> void:
	_emit(Level.INFO, channel, msg)


static func warn(channel: StringName, msg: String) -> void:
	_emit(Level.WARN, channel, msg)


static func error(channel: StringName, msg: String) -> void:
	_emit(Level.ERROR, channel, msg)


static func _emit(level: int, channel: StringName, msg: String) -> void:
	if level < min_level or disabled_channels.get(channel, false):
		return
	var tag: String = ["DBG", "INF", "WRN", "ERR"][clampi(level, 0, 3)]
	var line := "[%s][%s] %s" % [tag, String(channel), msg]
	if level == Level.WARN:
		push_warning(line)
	elif level == Level.ERROR:
		push_error(line)
	else:
		print(line)
