class_name AnimSkeletonProfile
extends Resource

## Mapeamento semântico de ossos e capacidades anatômicas de uma família de personagens.
## Nome da classe evita colisão com a classe embutida do motor (SkeletonProfile, usada em retargeting).
## Não presume anatomia humanoide: todos os campos são opcionais e preenchidos após inspeção real do GLB.

@export var family_id: String = ""
@export var root_bone: String = ""
@export var hips_bone: String = ""
@export var spine_bone: String = ""
@export var chest_bone: String = ""
@export var head_bone: String = ""
@export var hand_right_bone: String = ""
@export var hand_left_bone: String = ""
@export var foot_right_bone: String = ""
@export var foot_left_bone: String = ""

## Direção frontal do esqueleto no espaço local do GLB (ex.: Vector3(0, 0, 1) ou Vector3(0, 0, -1)).
@export var skeleton_forward_axis: Vector3 = Vector3(0.0, 0.0, 1.0)
@export var is_humanoid_compatible: bool = false
@export var supports_ik: bool = false
## Grupos nomeados de ossos para bone masking (ex.: {"upper_body": PackedStringArray([...])}).
@export var bone_groups: Dictionary = {}
## Ossos extras para anatomias não humanoides (cauda, asas, tentáculos, armas).
@export var custom_bones: Dictionary = {}
@export_multiline var notes: String = ""

func get_all_referenced_bones() -> PackedStringArray:
	var out := PackedStringArray()
	var slots := [
		root_bone, hips_bone, spine_bone, chest_bone, head_bone,
		hand_right_bone, hand_left_bone, foot_right_bone, foot_left_bone,
	]
	for b in slots:
		if b != "" and not out.has(b):
			out.append(b)
	for g_name in bone_groups:
		var arr = bone_groups[g_name]
		if arr is PackedStringArray or arr is Array:
			for b in arr:
				var s := String(b)
				if s != "" and not out.has(s):
					out.append(s)
	for c_key in custom_bones:
		var s := String(custom_bones[c_key])
		if s != "" and not out.has(s):
			out.append(s)
	return out
