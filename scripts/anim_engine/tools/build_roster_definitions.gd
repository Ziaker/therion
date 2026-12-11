extends SceneTree

## Gera res://data/characters/<id>.tres (CharacterDefinition + AnimationProfile) a partir do
## mapeamento aprovado em data/dq_tact_units/animations.json e do roster do jogo.
##   godot --headless --path <projeto> --script res://scripts/anim_engine/tools/build_roster_definitions.gd
## Para ajustar tamanho/clipes de um personagem: edite o .tres (ou este mapa) e rode de novo.

const OUT_DIR := "res://data/characters"

## id do jogo -> dados do personagem. model_scale: porte equivalente ao Mummy em jogo.
const ROSTER := {
	"badboon": {
		"display": "Badboon", "family": "0319", "json": "badboon", "code": "0319",
		"glb": "res://assets/dq_tact_units/glb/Badboon.glb", "model_scale": 2.48,
		"throw": "0319_11", "throw_b": "0319_12", "charge": "0319_02",
		"hit": "0319_10", "parry": "0319_32", "block": "0319_03", "dodge": "0319_03",
		"dead": "0319_30", "victory": "0319_50", "idle": "0319_00", "run": "0319_01",
		"run_speed": 1.25, "parry_speed": 1.25,
	},
	"ronin": {
		"display": "Ronin Raccoon", "family": "0295", "json": "ronin_raccoon", "code": "0295",
		"glb": "res://assets/dq_tact_units/glb/RoninRaccoon.glb", "model_scale": 2.01,
		"throw": "0295_11", "throw_b": "0295_12", "charge": "0295_02",
		"hit": "0295_10", "parry": "0295_32", "block": "0295_03", "dodge": "0295_03",
		"dead": "0295_30", "victory": "0295_50", "idle": "0295_00", "run": "0295_01",
		"run_speed": 1.25, "parry_speed": 1.0,
	},
}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var fails := 0
	for id in ROSTER:
		fails += _build(String(id), ROSTER[id])
	print("ROSTER_DEFS failures=", fails)
	quit(1 if fails > 0 else 0)


func _clip(ap: AnimationPlayer, code: String) -> String:
	for n in ap.get_animation_list():
		if code in String(n):
			return String(n)
	return ""


func _build(id: String, d: Dictionary) -> int:
	var scene := load(String(d["glb"])) as PackedScene
	if scene == null:
		push_error("GLB ausente: " + String(d["glb"]))
		return 1
	var model := scene.instantiate()
	var aps := model.find_children("*", "AnimationPlayer", true, false)
	var ap: AnimationPlayer = aps[0]

	var def := CharacterDefinition.new()
	def.id = id
	def.display_name = String(d["display"])
	def.model_scene_path = String(d["glb"])
	def.family_id = "tact_" + String(d["family"])
	def.model_scale = float(d["model_scale"])
	def.approved_for_gameplay = false # aprovacao visual e do criador

	var skp := AnimSkeletonProfile.new()
	skp.family_id = def.family_id
	skp.root_bone = "n_root"
	skp.hips_bone = "n_hara"
	skp.head_bone = "j_head"
	def.skeleton_profile = skp

	var prof := AnimationProfile.new()
	prof.family_id = def.family_id
	var missing := 0
	var entries: Array[ActionClipDef] = []
	var map := [
		[AnimActions.Action.IDLE, "idle", ActionClipDef.LoopPolicy.FORCE_LINEAR, 1.0],
		[AnimActions.Action.RUN, "run", ActionClipDef.LoopPolicy.FORCE_LINEAR, float(d["run_speed"])],
		[AnimActions.Action.THROW, "throw", ActionClipDef.LoopPolicy.FORCE_NONE, 1.0],
		[AnimActions.Action.POWER_THROW, "throw_b", ActionClipDef.LoopPolicy.FORCE_NONE, 1.0],
		[AnimActions.Action.CHARGE, "charge", ActionClipDef.LoopPolicy.FORCE_NONE, 1.0],
		[AnimActions.Action.HIT_LIGHT, "hit", ActionClipDef.LoopPolicy.FORCE_NONE, 1.0],
		[AnimActions.Action.PARRY, "parry", ActionClipDef.LoopPolicy.FORCE_NONE, float(d["parry_speed"])],
		[AnimActions.Action.CATCH, "block", ActionClipDef.LoopPolicy.FORCE_NONE, 1.0],
		[AnimActions.Action.DODGE, "dodge", ActionClipDef.LoopPolicy.FORCE_NONE, 1.0],
		[AnimActions.Action.KO, "dead", ActionClipDef.LoopPolicy.FORCE_NONE, 1.0],
		[AnimActions.Action.VICTORY, "victory", ActionClipDef.LoopPolicy.FORCE_NONE, 1.0],
	]
	for m in map:
		var clip := _clip(ap, String(d[m[1]]))
		if clip == "":
			push_error("%s: clipe %s (%s) nao existe no GLB" % [id, m[1], d[m[1]]])
			missing += 1
			continue
		var c := ActionClipDef.new()
		c.action = m[0]
		c.clip_name = clip
		c.loop_policy = m[2]
		c.playback_speed = m[3]
		c.hold_last_frame = m[0] in [AnimActions.Action.CHARGE, AnimActions.Action.VICTORY, AnimActions.Action.DODGE]
		c.approved = false
		entries.append(c)
	prof.actions = entries
	def.animation_profile = prof
	model.free()

	var err := ResourceSaver.save(def, "%s/%s.tres" % [OUT_DIR, id])
	print("ROSTER_DEF ", id, " actions=", entries.size(), " save_err=", err)
	return missing + (1 if err != OK else 0)
