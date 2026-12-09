extends SceneTree
## Verifica o editor de ficha e o salvamento do Character Stats Lab.

var _checks := 0
var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, name: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(name)
		printerr("STATS_LAB_FAIL ", name)


func _run() -> void:
	var packed: PackedScene = load("res://tests/stats/stats_lab.tscn")
	var lab = packed.instantiate()
	root.add_child(lab)
	await process_frame
	await physics_frame
	await physics_frame
	_check(lab._edit_spins.size() == 4, "editor has four spinboxes")
	if lab._edit_spins.size() == 4:
		lab._edit_spins[0].value = 0
		lab._edit_spins[1].value = 0
		lab._edit_spins[2].value = 10
		lab._edit_spins[3].value = 10
		lab._apply_editor()
		_check(lab._use_custom_a, "custom profile applied")
		var p = lab._profile_a()
		_check(p != null and p.validation_errors().is_empty(), "custom profile valid")
		if p != null:
			_check(p.values() == Vector4i(0, 0, 10, 10), "custom values")
			lab._save_copy()
			_check("salvo e recarregado" in String(lab._status.text), "custom profile saved and reloaded")
	lab.queue_free()
	await process_frame
	print("STATS_LAB_RESULT ", JSON.stringify({
		"ok": _failures.is_empty(), "checks": _checks, "failed": _failures.size(),
		"failures": _failures,
	}))
	quit(0 if _failures.is_empty() else 1)
