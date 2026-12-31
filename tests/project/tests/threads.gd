extends SceneTree
# Loads scripts and builds scenes on several threads. If this breaks, it crashes Godot,
# which opens a window on macOS: run it only when you expect it to pass.


func _initialize() -> void:
	DirAccess.make_dir_absolute("res://many")
	for i in 200:
		var file := FileAccess.open("res://many/s%d.mojo" % i, FileAccess.WRITE)
		file.store_string("# %d\n" % i)
		file.close()
	var threads: Array[Thread] = []
	for t in 6:
		threads.append(Thread.new())
		threads[t].start(func():
			for i in 200:
				ResourceLoader.load("res://many/s%d.mojo" % i, "", ResourceLoader.CACHE_MODE_IGNORE))
	for t in threads:
		t.wait_to_finish()
	check(true, "scripts load on six threads at once")

	var script: Script = load("res://scripts/player.mojo")
	var made: Array[Node] = []
	for t in 4:
		threads[t].start(func() -> Array:
			var nodes := []
			for i in 50:
				var p := Sprite2D.new()
				p.set_script(script)
				p.set("speed", 100.0 + i)
				nodes.append(p)
			return nodes)
	for t in 4:
		made.append_array(threads[t].wait_to_finish())
	for p in made:
		root.add_child(p)
	for i in 5:
		await process_frame
	check(made.size() == 200 and made.all(func(p): return p.position.x > 0.0), "nodes made on other threads run once they are in the tree")
	check(range(200).all(func(i): return made[i].get("speed") == 100.0 + i % 50), "with the values they were given")
	for p in made:
		p.free()
	print("TEST DONE")
	quit()


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FAILED: ", what)
