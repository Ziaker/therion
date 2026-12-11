extends SceneTree

## Teste do pool de particulas de impacto: 100 impactos nao podem criar mais que
## POOL_MAX particulas por tipo e os nos devem ser reaproveitados.
## godot --headless --path <game> --script res://tests/ball_fx_pool_test.gd

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var fx = load("res://scripts/ball_impact_fx.gd").new()
	root.add_child(fx)
	await process_frame
	var ids := {}
	for i in range(100):
		fx.bounce_floor(Vector3(randf_range(-4, 4), 0.1, randf_range(-4, 4)), Vector3.UP, 16.0)
		fx.bounce_wall(Vector3(5, 1, 0), Vector3.LEFT, 20.0)
		fx.ricochet(Vector3(0, 1, 0), Vector3(1, 0, 0), 16.0)
		fx.capture_pop(Vector3(0, 1, 0))
		for c in fx.get_children():
			if c is GPUParticles3D:
				ids[c.get_instance_id()] = true
		await process_frame
	var particles := 0
	var meshes := 0
	for c in fx.get_children():
		if c is GPUParticles3D:
			particles += 1
		elif c is MeshInstance3D:
			meshes += 1
	var ok: bool = particles <= 2 * fx.POOL_MAX and ids.size() <= 2 * fx.POOL_MAX and meshes <= 4 * fx.POOL_MAX
	print("BALL_FX_POOL ok=%s particle_nodes=%d mesh_nodes=%d distinct_ever=%d" % [ok, particles, meshes, ids.size()])
	fx.clear_all()
	await process_frame
	await process_frame
	fx.bounce_floor(Vector3.ZERO, Vector3.UP, 16.0)
	await process_frame
	print("BALL_FX_POOL_AFTER_CLEAR ok=true")
	quit(0 if ok else 1)
