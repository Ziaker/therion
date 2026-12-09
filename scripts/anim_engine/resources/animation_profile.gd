class_name AnimationProfile
extends Resource

## Mapeia ações universais (AnimActions.Action) para ActionClipDef reais de uma família.
## Suporta herança via parent_profile: variantes (ex.: Mummy herdando de Blood Mummy)
## sobrescrevem apenas as ações ou parâmetros diferentes.

@export var family_id: String = ""
@export var parent_profile: AnimationProfile
@export var actions: Array[ActionClipDef] = []
@export_range(0.0, 1.0, 0.01) var default_crossfade: float = 0.12
@export_multiline var notes: String = ""

## Busca direta (incluindo herança de parent_profile, sem fallbacks semânticos).
func find_direct_action(action_id: int, _depth: int = 0) -> ActionClipDef:
	if _depth > 8:
		return null
	for entry in actions:
		if entry != null and entry.action == action_id:
			return entry
	if parent_profile != null:
		return parent_profile.find_direct_action(action_id, _depth + 1)
	return null

## Resolve a ação com suporte a herança + cadeia de fallbacks aprovados.
## Retorna Dictionary: {"clip_def": ActionClipDef, "resolved_action": int, "is_fallback": bool}
func resolve_action(action_id: int, allow_fallback: bool = true) -> Dictionary:
	var direct := find_direct_action(action_id)
	if direct != null and direct.clip_name != "":
		return {
			"clip_def": direct,
			"resolved_action": action_id,
			"is_fallback": false,
		}
	if allow_fallback:
		for fb_action in AnimActions.get_fallbacks(action_id):
			var fb := find_direct_action(int(fb_action))
			if fb != null and fb.clip_name != "":
				return {
					"clip_def": fb,
					"resolved_action": int(fb_action),
					"is_fallback": true,
				}
	return {
		"clip_def": null,
		"resolved_action": -1,
		"is_fallback": false,
	}

## Retorna todas as ações efetivamente configuradas (incluindo herdadas).
func get_effective_action_map(_depth: int = 0) -> Dictionary:
	if _depth > 8:
		return {}
	var merged: Dictionary = {}
	if parent_profile != null:
		merged = parent_profile.get_effective_action_map(_depth + 1)
	for entry in actions:
		if entry != null:
			merged[int(entry.action)] = entry
	return merged
