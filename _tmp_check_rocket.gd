extends SceneTree

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var rocket := (load("res://assets/prefabs/rocket.tscn") as PackedScene).instantiate()
	root.add_child(rocket)
	await process_frame
	await process_frame
	var shake: Node2D = rocket.get_node("ShakeRoot")
	print("shake_children=", shake.get_child_count())
	for child in shake.get_children():
		print("visual=", child.get_script().resource_path if child.get_script() != null else "no-script", " name=", child.name)
	quit()
