extends Resource
## Immutable by convention after validation. Runtime copies the four integers.
@export var profile_id: StringName = &"balanced"
@export var display_name: String = "Equilibrado"
@export_range(0, 10, 1) var strength: int = 5
@export_range(0, 10, 1) var defense: int = 5
@export_range(0, 10, 1) var agility: int = 5
@export_range(0, 10, 1) var sagacity: int = 5

func values() -> Vector4i:
	return Vector4i(strength, defense, agility, sagacity)

func validation_errors() -> PackedStringArray:
	var errors := PackedStringArray()
	if String(profile_id).strip_edges().is_empty():
		errors.append("profile_id vazio")
	var v := values()
	for i in range(4):
		if v[i] < 0 or v[i] > 10:
			errors.append("Atributo %d fora de 0..10" % i)
	if v.x + v.y + v.z + v.w != 20:
		errors.append("A ficha permanente deve somar 20 pontos")
	return errors
