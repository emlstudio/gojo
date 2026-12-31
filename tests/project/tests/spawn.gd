extends SceneTree
# Scripts that add more scripts while the first build is being taken into use.

const CURRENT := "res://.godot/gojo/build/current"


func _initialize() -> void:
	print("EXPECT_ERROR Gojo can't run the project's scripts")
	var script: Script = load("res://scripts/spawner.mojo")
	await process_frame  # nodes send visibility_changed when they enter the scene, so do that first
	var spawners: Array[Node2D] = []
	for i in 20:
		var s := Node2D.new()
		s.set_script(script)
		root.add_child(s)
		s.visibility_changed.connect(func():
			for j in 40:
				var kid := Node2D.new()
				kid.set_script(script)
				s.add_child(kid))
		spawners.append(s)
	await process_frame
	GojoBuilder.new().build_and_wait()
	await create_timer(0.4).timeout
	check(spawners.all(func(s): return s.get("readies") == 1), "every waiting script starts, once")
	check(spawners.all(func(s): return s.get_child_count() == 40 and s.get_children().all(func(k): return k.get("readies") == 1)), "and so does every script they add")
	for s in spawners:
		s.free()
	print("TEST DONE")
	quit()


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FAILED: ", what)
