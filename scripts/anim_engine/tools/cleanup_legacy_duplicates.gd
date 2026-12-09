extends SceneTree

## Auditoria e limpeza segura de arquivos legados/duplicados detectados no projeto.
## Modo dry-run (apenas lista):
##   godot --headless --script res://scripts/anim_engine/tools/cleanup_legacy_duplicates.gd
## Modo remoção efetiva:
##   godot --headless --script res://scripts/anim_engine/tools/cleanup_legacy_duplicates.gd -- --apply

const LEGACY_TARGETS: Array[String] = [
	"res://scripts/smear_controller.gd",
	"res://scripts/smear_controller.gd.uid",
	"res://scripts/main.gd.bak",
]

func _init() -> void:
	var apply := OS.get_cmdline_user_args().has("--apply")
	var found := 0
	var removed := 0
	for res_path in LEGACY_TARGETS:
		var abs_path := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(res_path):
			found += 1
			if apply:
				var err := DirAccess.remove_absolute(abs_path)
				if err == OK:
					removed += 1
					print("REMOVED ", res_path)
				else:
					print("FAILED_REMOVE ", res_path, " err=", err)
			else:
				print("WOULD_REMOVE ", res_path)
	print("CLEANUP_REPORT apply=%s found=%d removed=%d" % [apply, found, removed])
	quit(0)
