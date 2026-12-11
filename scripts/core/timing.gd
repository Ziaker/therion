class_name Timing
extends RefCounted

## Utilitario de timers seguros vinculados a um Node.
## Substitui `await get_tree().create_timer(...)` solto, cancelando se o no sair da arvore.


static func after(owner: Node, seconds: float, callback: Callable, process_always: bool = false) -> SceneTreeTimer:
	if owner == null or not is_instance_valid(owner) or not owner.is_inside_tree():
		return null
	var tree := owner.get_tree()
	if tree == null:
		return null
	var timer := tree.create_timer(maxf(0.0, seconds), process_always)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(owner) and owner.is_inside_tree() and callback.is_valid():
			callback.call(),
		CONNECT_ONE_SHOT)
	return timer
