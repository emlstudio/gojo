extends SceneTree
# Scripts that call each other through game/nodes.mojo.

const MAIN := "res://scripts/main.mojo"


func _initialize() -> void:
	var ball := Area2D.new()
	ball.set_script(load("res://scripts/ball.mojo"))
	var main := Node2D.new()
	main.name = "Main"
	main.set_script(load(MAIN))
	root.add_child(ball)
	root.add_child(main)
	main.set("ball", ball)
	ball.set("main", main)
	main.call("play")
	check(ball.get("side") == 1, "one script calls another's method")
	check(ball.get("log") == "serve 1 2.5 Main 5.0 ", "with every argument: %s" % ball.get("log"))
	check(ball.position == Vector2(3, 4), "the same field has the node's own methods")
	check(main.get("log") == "7 ballé 64", "and results come back: %s" % main.get("log"))

	ball.set("log", "")
	print("EXPECT_ERROR hits was called while res://scripts/ball.mojo was busy")
	ball.call("ask")
	check(ball.get("log") == "ask asked serve 3 4.0 ", "a call to a busy script waits: %s" % ball.get("log"))
	check(main.get("log") == "0", "unless it has a result")

	main.set("log", "x")
	var read = main.call("fields")
	check(read == "8.0 2é 2.0 9 x 7", "one script uses another's fields: %s" % read)
	check(ball.get("speed") == 8.0 and ball.get("words") == ["a", "é"] and ball.get("home") == Vector2(1, 2), "and changes them")
	ball.call("let_change")
	check(ball.get("log") == "8.0 8.0 " and ball.get("speed") == 18.0, "after its method ends, if one is running: %s%s" % [ball.get("log"), ball.get("speed")])
	var took: float = main.call("time_fields", 100000)
	check(took < 2000, "quickly: %.0f ns to read one and set it" % took)

	var plain := Area2D.new()
	root.add_child(plain)
	main.set("ball", plain)
	print("EXPECT_ERROR This Area2D has no script with a method serve that takes (int, float)")
	main.call("serve")
	print("EXPECT_ERROR This Area2D has no script with a field speed")
	main.call("faster")
	print("EXPECT_ERROR This Area2D has no script with a field speed")
	plain.free()
	print("EXPECT_ERROR serve was called on a node that doesn't exist")
	main.call("serve")
	main.set("ball", null)
	print("EXPECT_ERROR serve was called on a node that doesn't exist")
	main.call("serve")

	print("EXPECT_ERROR speed of a node that doesn't exist was read")
	print("EXPECT_ERROR speed of a node that doesn't exist was set")
	main.call("faster")

	var source := FileAccess.get_file_as_string(MAIN)
	var builder := GojoBuilder.new()
	print("EXPECT_ERROR res://scripts/main.mojo:24:18: neither this node nor its script has a `serv` that other scripts can use")
	save(source.replace("self.ball.serve(2)", "self.ball.serv(2)"))
	check(not builder.build_and_wait(), "a misspelled method doesn't build")
	print("EXPECT_ERROR res://scripts/main.mojo:24:25: invalid call to 'serve'")
	save(source.replace("self.ball.serve(2)", "self.ball.serve(\"x\")"))
	check(not builder.build_and_wait(), "nor does a wrong argument")
	ball.free()
	main.free()
	print("TEST DONE")
	quit()


func save(text: String) -> void:
	var file := FileAccess.open(MAIN, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FAILED: ", what)
