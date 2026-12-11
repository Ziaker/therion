class_name VfxBudget
extends RefCounted

## Orcamento dinamico de VFX: ajusta quality_scale (0.4..1.0) conforme FPS medio
## para evitar quedas de frame durante impactos simultaneos.

const TARGET_FPS := 55.0
const MIN_SCALE := 0.40
const MAX_SCALE := 1.0

var quality_scale := 1.0
var _ema_fps := 60.0
var _active_fx := 0
var max_concurrent_fx := 24


func update_fps(fps: float) -> void:
	if fps <= 0.0:
		return
	_ema_fps = lerpf(_ema_fps, fps, 0.1)
	if _ema_fps < TARGET_FPS * 0.8:
		quality_scale = maxf(MIN_SCALE, quality_scale - 0.05)
	elif _ema_fps >= TARGET_FPS:
		quality_scale = minf(MAX_SCALE, quality_scale + 0.02)


func can_spawn_extra() -> bool:
	return _active_fx < int(round(float(max_concurrent_fx) * quality_scale))


func register_fx() -> void:
	_active_fx += 1


func release_fx() -> void:
	_active_fx = maxi(0, _active_fx - 1)
