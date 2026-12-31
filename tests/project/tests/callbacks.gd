extends SceneTree
# Everything Godot calls in a script, and calls to a script's own methods.

const QUIET := "res://scripts/quiet.mojo"


class Listener extends Logger:
	var heard: Array[String] = []

	func _log_message(message: String, _error: bool) -> void:
		heard.append(message.strip_edges())


func _initialize() -> void:
	var listener := Listener.new()
	OS.add_logger(listener)
	var caller := add("res://scripts/caller.mojo")
	var quiet := add(QUIET)
	for i in 5:
		await physics_frame
	await process_frame
	OS.remove_logger(listener)
	check(quiet.get("beats") == 0 and quiet.get("draws") == 0, "a script without __init__ runs, and its fields start at 0")
	check(caller.get("readies") == 1, "ready runs once")
	check(caller.get("steps") > 0 and is_equal_approx(caller.get("step_time"), 1.0 / 60), "physics_process gets the step")
	check(not caller.is_processing(), "a script without process isn't processed")
	check(not quiet.is_physics_processing() and not quiet.is_processing_unhandled_input(), "nor called for anything else it lacks")
	check("a 1 2.5" in listener.heard, "Godot.print reaches Godot's log: %s" % [listener.heard])
	check(not "only in the terminal" in listener.heard, "and Mojo's print doesn't")

	check(caller.get("draws") == 1, "draw runs once: %s" % caller.get("draws"))
	caller.queue_redraw()
	await process_frame
	await process_frame
	check(caller.get("draws") == 2, "and again when asked")

	var event := InputEventKey.new()
	event.keycode = KEY_SPACE
	event.pressed = true
	root.push_input(event)
	check(caller.get("key") == KEY_SPACE, "unhandled_input gets the event as an InputEventKey")

	check(caller.call("add", 1, 2) == 3.0, "a method gives back its result, and whole numbers fit a Float64")
	check(caller.call("name_of", quiet) == "Quieté", "nodes go in and text comes out")
	check(caller.call("me") == caller, "a node comes out")
	var picture = caller.call("picture")
	check(picture is GradientTexture2D and picture.get_reference_count() == 1, "a resource comes out, with nothing else holding it")
	check(caller.has_method("add") and caller.has_method("_draw") and not caller.has_method("_process") and not caller.has_method("nope"), "has_method knows them")

	var source := FileAccess.get_file_as_string(QUIET)
	await rebuild(source + "\n    def process(mut self, delta: Float64):\n        self.beats += 1\n\n    def draw(mut self):\n        self.draws += 1\n")
	await process_frame
	await process_frame
	check(quiet.is_processing() and quiet.get("beats") > 0, "process added while the game runs is called")
	check(quiet.get("draws") > 0, "and so is draw")
	await rebuild(source)
	check(not quiet.is_processing(), "process taken away is no longer called")
	caller.set_physics_process(false)
	await rebuild(source + "\n    def spare(self):\n        pass\n")
	check(not caller.is_physics_processing(), "a reload doesn't turn on what a script turned off")

	caller.free()
	quiet.free()
	print("TEST DONE")
	quit()


func add(path: String) -> Node2D:
	var node := Node2D.new()
	node.name = path.get_file().get_basename().capitalize()
	node.set_script(load(path))
	root.add_child(node)
	return node


func rebuild(text: String) -> void:
	var file := FileAccess.open(QUIET, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	GojoBuilder.new().build_and_wait()
	await create_timer(0.3).timeout


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FAILED: ", what)
