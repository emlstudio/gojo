extends SceneTree

const LISTENER := "res://scripts/listener.mojo"
const CURRENT := "res://.godot/gojo/build/current"


func _initialize() -> void:
	var speaker := add("res://scripts/speaker.mojo", root)
	var listener := add(LISTENER, speaker)
	await process_frame
	var before: int = listener.get("seen")
	listener.visible = false
	check(listener.get("seen") == before + 1, "a node's own signal calls the script")

	check(speaker.has_signal("scored"), "Godot sees a script's signals")
	var said: Dictionary = speaker.get_signal_list().filter(func(s): return s.name == "said")[0]
	check(said.args.map(func(a): return a.type) == [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_VECTOR2], "with their argument types")
	var heard := []
	speaker.connect("said", func(a, b, c, d, e): heard.append_array([a, b, c, d, e]))
	speaker.connect("gave", func(who, what): heard.append_array([who, what.get_width()]))
	var short := []
	var on_said := func(a, _b, _c, _d, _e): short.append(a)
	speaker.said.connect(on_said)
	check(speaker.said is Signal and speaker.said.is_connected(on_said) and speaker.said.get_object() == speaker, "a script's signal is a property, as in GDScript")
	var ringer := Timer.new()
	var say: Variant = speaker.get("say")
	check(say is Callable and say.get_object() == speaker and say.get_method() == "say", "and a method is one too: %s" % [say])
	if say is Callable:
		ringer.timeout.connect(speaker.say)
		ringer.timeout.emit()
		check(short == [true], "which another signal can call")
		short.clear()
		heard.clear()
	ringer.free()
	check(speaker.rotation is float and speaker.get("nothing") == null, "but the node's own properties come first")
	listener.call("listen", speaker)
	speaker.call("say")
	check(short == [true], "and connects as one: %s" % [short])
	speaker.said.disconnect(on_said)
	check(heard == [true, 3, 2.5, "é", Vector2(1, 2), speaker, 64], "each type reaches Godot: %s" % [heard])
	check(listener.get("log") == "True 3 2.5 é 2.0 Speaker 64 over ", "and another script: %s" % listener.get("log"))
	listener.call("leave", speaker)
	speaker.call("say")
	check(str(listener.get("log")).count("over") == 1, "disconnect stops it")

	speaker.call("hear")
	speaker.call("begin")
	check(speaker.get("log") == "begin 4.0 end poked0 poked1 poked2 ", "a running script's calls wait, in order: %s" % speaker.get("log"))
	speaker.set("log", "")
	speaker.connect("scored", func(_n): print("EXPECT_ERROR count was called while res://scripts/speaker.mojo was busy"); check(speaker.call("count") == 0, "a result can't wait"), CONNECT_ONE_SHOT)
	check(speaker.call("count") == 7, "a call that needn't wait gives its result")

	var looper := add("res://scripts/looper.mojo", root)
	print("EXPECT_ERROR res://scripts/looper.mojo keeps setting off its own on_again")
	looper.call("begin")
	check(looper.get("rounds") > 1000, "a script that sets itself off without end is stopped: %s" % looper.get("rounds"))
	looper.call("many")
	check(looper.get("sent") == 150000, "but many calls that do end all happen: %s" % looper.get("sent"))
	looper.free()

	var wired: Node = load("res://wired.tscn").instantiate()
	root.add_child(wired)
	check(wired.get("seen") == 1, "a connection saved in a scene works")
	wired.free()

	var presser := add("res://scripts/presser.mojo", root)
	var button := Button.new()
	presser.add_child(button)
	button.pressed.connect(Callable(presser, "_on_button_pressed"))
	button.pressed.emit()
	check(presser.get("presses") == 1, "a method with the name that Godot suggests is called")

	print("EXPECT_ERROR res://scripts/listener.mojo has no method on_nothing, so visibility_changed can't be connected to it")
	listener.call("wrong", 0, speaker)
	print("EXPECT_ERROR takes_text in res://scripts/listener.mojo takes (String), but scored sends (int), so they can't be connected")
	listener.call("wrong", 1, speaker)
	print("EXPECT_ERROR on_over in res://scripts/listener.mojo takes (), but scored sends (int), so they can't be connected")
	listener.call("wrong", 2, speaker)
	print("EXPECT_ERROR This Node2D has no signal nothing, so it can't be connected to on_over in res://scripts/listener.mojo")
	listener.call("wrong", 3, speaker)

	var source := FileAccess.get_file_as_string(LISTENER)
	write(LISTENER, source + "\n    def spare(self):\n        pass\n")
	GojoBuilder.new().build_and_wait()
	await wait()
	for i in 20:
		write(CURRENT, "1" if i % 2 == 0 else "2")
		await wait()
		check(listener.has_method("spare") == (i % 2 == 1), "reload %d" % i)
	before = listener.get("seen")
	listener.visible = true
	check(listener.get("seen") == before + 1, "after 20 reloads a signal still arrives once")
	var second := add(LISTENER, root)
	write(LISTENER, source.replace("def on_seen(mut self)", "def on_sight(mut self)").replace("on_scored(mut self, number: Int)", "on_scored(mut self, number: Vector2)").replace("Float32(number)", "number.x"))
	print("EXPECT_ERROR res://scripts/listener.mojo has no method on_seen, so visibility_changed can't be connected to it")
	print("EXPECT_ERROR on_scored in res://scripts/listener.mojo takes (Vector2), but scored sends (int)")
	GojoBuilder.new().build_and_wait()
	await wait()
	second.free()
	listener.visible = false
	await process_frame

	var bell := Node2D.new()
	bell.name = "Bell"
	root.add_child(bell)
	speaker.set("log", "")
	bell.visibility_changed.connect(func():
		for i in 3:
			speaker.call("on_poked", i)
		speaker.free())
	speaker.set("vanish", true)
	await process_frame
	await process_frame
	check(not is_instance_valid(speaker), "a script freed while calls to it wait takes them with it")
	bell.free()
	print("TEST DONE")
	quit()


func add(path: String, parent: Node) -> Node2D:
	var node := Node2D.new()
	node.name = path.get_file().get_basename().capitalize()
	node.set_script(load(path))
	parent.add_child(node)
	return node


func write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func wait() -> void:
	await create_timer(0.25).timeout


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FAILED: ", what)
