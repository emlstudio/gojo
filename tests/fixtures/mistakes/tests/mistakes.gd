extends SceneTree
# Mistakes that end a Mojo program. Here they end only the method.


func _initialize() -> void:
	var node := add()
	var same := add()
	var other := add()
	await process_frame
	await process_frame
	node.speed = 7.5
	node.items = [4, 5, 6]
	expect("READ", "index 9 is out of bounds, valid range is 0 to 2")
	check(node.read(9) == 0, "a method with a mistake gives an empty result")
	check(node.read(1) == 0, "and its script has stopped")
	check(node.speed == 7.5 and node.items == [1, 2, 3], "with the numbers it had, and lists as they started: %s %s" % [node.speed, node.items])
	same.read(9)
	check(other.read(1) == 2, "other scripts go on, and the same mistake is logged once")
	node.free()

	expect("VALUE", "`Optional.value()` called on empty `Optional`")
	add_now().no_value()
	expect("ABORT", "enough")
	add_now().give_up()
	print("EXPECT_ERROR a method that calls itself without end")
	for i in 3:  # each has to get the whole stack back
		check(add_now().deeper(0) == 0, "a method that calls itself without end is stopped")
	var poker := add_now()
	poker.connect("poked", Callable(other, "on_poked"))
	expect("POKED", "index 99 is out of bounds")
	poker.poke()
	check(poker.count == 50, "a mistake in a method that another script set off ends only that one")
	check(other.read(1) == 0, "which has stopped")

	same.speed = 3.0
	var path := "res://scripts/clumsy.mojo"
	var text := FileAccess.get_file_as_string(path)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text.replace("self.items[at]  # READ", "self.items[at % 3]"))
	file.close()
	check(GojoBuilder.new().build_and_wait(), "a new build")
	var end := Time.get_ticks_msec() + 5000
	while same.read(9) != 1 and Time.get_ticks_msec() < end:
		await process_frame
	check(same.read(9) == 1 and same.speed == 3.0, "starts it again, with its numbers: %s" % same.speed)
	print("TEST DONE")
	quit()


func add_now() -> Node:
	var node := Node2D.new()
	node.set_script(load("res://scripts/clumsy.mojo"))
	root.add_child(node)
	return node


func add() -> Node:
	var node := Node2D.new()
	node.set_script(load("res://scripts/clumsy.mojo"))
	root.add_child.call_deferred(node)
	return node


func expect(mark: String, text: String) -> void:
	var lines := Array(FileAccess.get_file_as_string("res://scripts/clumsy.mojo").split("\n"))
	print("EXPECT_ERROR res://scripts/clumsy.mojo:%d: %s" % [lines.find_custom(func(line): return line.ends_with("# " + mark)) + 1, text])


func check(ok: bool, what: String) -> void:
	print(("ok: " if ok else "FAILED: ") + what)
