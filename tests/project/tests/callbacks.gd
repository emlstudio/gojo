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
	var keeper := root.get_node_or_null("Keeper")
	check(keeper != null, "a script can be an autoload")
	var caller := add("res://scripts/caller.mojo")
	var shopper := add("res://scripts/shopper.mojo")
	var quiet := add(QUIET)
	for i in 5:
		await physics_frame
	await process_frame
	OS.remove_logger(listener)
	check(quiet.get("beats") == 0 and quiet.get("draws") == 0, "a script without __init__ runs, and its fields start at 0")
	check(keeper and keeper.get("coins") == 2 and shopper.get("left") == 2, "and other scripts can call it")
	check(caller.get("order") == "enter ready ", "enter_tree comes before ready: %s" % caller.get("order"))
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
	check(caller.get("pressed") == KEY_SPACE, "and so does input")
	var board := Control.new()
	board.size = Vector2(50, 50)
	board.set_script(load("res://scripts/board.mojo"))
	root.add_child(board)
	await process_frame
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = Vector2(10, 10)
	click.pressed = true
	root.push_input(click)
	check(board.get("clicks") == 1, "a Control gets gui_input: %s" % board.get("clicks"))
	board.free()

	var clicker := Button.new()
	clicker.toggle_mode = true
	clicker.size = Vector2(50, 50)
	clicker.set_script(load("res://scripts/clicker.mojo"))
	root.add_child(clicker)
	await process_frame
	root.push_input(click)
	var release: InputEventMouseButton = click.duplicate()
	release.pressed = false
	root.push_input(release)
	check(clicker.get("presses") == 1 and clicker.get("on"), "a Button gets pressed and toggled: %s %s" % [clicker.get("presses"), clicker.get("on")])
	check(clicker.get_tooltip(Vector2(3, 0)) == "at 3.0", "Godot uses what such a method gives back: %s" % clicker.get_tooltip(Vector2(3, 0)))
	check(clicker._can_drop_data(Vector2(), "x") and not clicker._can_drop_data(Vector2(), 1), "with any argument")
	clicker.release_focus()
	root.push_input(event)
	check(clicker.get("keys") == "shortcut key ", "shortcut_input and unhandled_key_input: %s" % clicker.get("keys"))
	root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(clicker.get("told") == 1, "notification: %s" % clicker.get("told"))
	clicker.free()
	var misfit := Button.new()
	misfit.set_script(load("res://scripts/misfit.mojo"))
	root.add_child(misfit)
	misfit.call("pressed", 2)
	check(misfit.get("got") == 2 and not misfit.has_method("_pressed"), "a script's own method with such a name stays its own: %s" % misfit.get("got"))
	misfit.free()
	var body := RigidBody2D.new()
	body.set_script(load("res://scripts/body.mojo"))
	root.add_child(body)
	for i in 5:
		await physics_frame
	check(body.get("steps") > 0 and body.linear_velocity.x == 7, "a RigidBody2D gets integrate_forces: %s %s" % [body.get("steps"), body.linear_velocity])
	body.free()

	var waiter := add("res://scripts/waiter.mojo")
	waiter.call("start")
	await create_timer(0.1).timeout
	check(waiter.get("done") == 0, "after waits")
	await create_timer(0.2).timeout
	check(waiter.get("done") == 1, "and then calls, once: %s" % waiter.get("done"))
	waiter.call("start")
	paused = true
	await create_timer(0.4).timeout
	check(waiter.get("done") == 1, "not while the game is paused")
	paused = false
	await create_timer(0.3).timeout
	check(waiter.get("done") == 2, "but when it goes on")
	waiter.process_mode = Node.PROCESS_MODE_ALWAYS
	waiter.call("start")
	paused = true
	await create_timer(0.4).timeout
	check(waiter.get("done") == 3, "unless the node runs then too")
	paused = false
	print("EXPECT_ERROR res://scripts/waiter.mojo has no method fnish")
	waiter.call("wrong")
	print("EXPECT_ERROR takes in res://scripts/waiter.mojo takes (int)")
	waiter.call("more")
	waiter.call("start")
	waiter.free()
	await create_timer(0.3).timeout  # and nothing happens
	var thread := Thread.new()
	thread.start(func():
		var made := Node2D.new()
		made.set_script(load("res://scripts/caller.mojo"))
		return made)
	var made: Node2D = thread.wait_to_finish()
	root.add_child(made)
	await process_frame
	check(made.get("order") == "enter ready ", "a node made on another thread gets both too: %s" % made.get("order"))
	made.free()

	check(caller.call("set_while_running") == 1 and caller.get("key") == 2, "a field set while a method runs changes after it: %s" % caller.get("key"))
	root.remove_child(caller)
	check(caller.get("order") == "enter ready exit " and caller.has_meta("left"), "exit_tree runs when the node leaves: %s" % caller.get("order"))
	root.add_child(caller)
	await process_frame

	check(caller.call("add", 1, 2) == 3.0, "a method gives back its result, and whole numbers fit a Float64")
	check(caller.call("name_of", quiet) == "Quieté", "nodes go in and text comes out")
	check(caller.call("me") == caller, "a node comes out")
	var picture = caller.call("picture")
	check(picture is GradientTexture2D and picture.get_reference_count() == 1, "a resource comes out, with nothing else holding it")
	check(caller.has_method("add") and caller.has_method("_draw") and not caller.has_method("_process") and not caller.has_method("nope"), "has_method knows them")

	var source := FileAccess.get_file_as_string(QUIET)
	await rebuild(source + "\n    def process(mut self, delta: Float64):\n        self.beats += 1\n\n    def draw(mut self):\n        self.draws += 1\n\n    def input(mut self, event: InputEvent):\n        self.beats = -9999\n")
	await process_frame
	await process_frame
	check(quiet.is_processing() and quiet.get("beats") > 0, "process added while the game runs is called")
	check(quiet.get("draws") > 0, "and so is draw")
	root.push_input(event)
	check(quiet.get("beats") < 0, "and input")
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
