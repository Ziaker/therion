class_name HudThemeProfile
extends Resource

## Configurable presentation profile. One file per approved art direction.
## The view scene owns the composition; this resource owns identity, palette,
## typography, layout constants, graphic resources and animation timings.

@export var id: StringName = &""
@export var display_name: String = ""
@export var view_scene: PackedScene = null
@export var palette: Dictionary = {}
@export var fonts: Dictionary = {}
@export var layout: Dictionary = {}
@export var animation: Dictionary = {}
@export var portraits: Dictionary = {}
@export var resources: Dictionary = {}


func color(key: String, fallback: Color = Color.MAGENTA) -> Color:
	var value: Variant = palette.get(key, fallback)
	if value is Color:
		return value
	if value is String:
		return Color(String(value))
	return fallback


func layout_value(key: String, fallback: Variant) -> Variant:
	return layout.get(key, fallback)


func layout_float(key: String, fallback: float) -> float:
	return float(layout.get(key, fallback))


func layout_vector(key: String, fallback: Vector2) -> Vector2:
	var value: Variant = layout.get(key, fallback)
	if value is Vector2:
		return value
	if value is Array and value.size() >= 2:
		return Vector2(float(value[0]), float(value[1]))
	return fallback


func anim(key: String, fallback: float) -> float:
	return float(animation.get(key, fallback))


func anim_curve(key: String) -> Array:
	var value: Variant = animation.get(key, [])
	if value is Array and value.size() >= 4:
		return value
	return []


func font_names(key: String) -> PackedStringArray:
	var value: Variant = fonts.get(key, PackedStringArray())
	if value is PackedStringArray:
		return value
	if value is Array:
		return PackedStringArray(value)
	return PackedStringArray()


func font_weight(key: String, fallback: int = 400) -> int:
	return int(fonts.get(key + "_weight", fallback))


func is_valid() -> bool:
	return String(id) != "" and view_scene != null
