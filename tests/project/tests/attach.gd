extends SceneTree


func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	var player: Sprite2D = main.get_node("Player")
	root.add_child(main)
	check(player.get_script() is GojoScript, "the script is a GojoScript")
	check(player.get("speed") == 3.0, "speed comes from the scene: %s" % player.get("speed"))

	var before := player.position.x
	for i in 10:
		await process_frame
	check(player.position.x != before, "process moves the node: %s" % player.position)

	var shown := []
	for p in player.get_property_list():
		if p.usage & PROPERTY_USAGE_EDITOR:
			shown.append(p.name)
	check("speed" in shown, "speed is shown")
	check(not "_time" in shown, "_time is hidden")

	var moved := GojoScript.new()
	moved.take_over_path("res://scripts/player.mojo")
	check(moved.get_property_default_value("speed") == 5.0, "a script is found by its current path, as after moving a file")

	var template := "struct _CLASS_(Script):\n    var node: _BASE_\n"
	check(GojoLanguage.fill_template(template, "sea_gull", "Node2D") == "struct SeaGull(Script):\n    var node: Node2D\n", "a new script is named after its file")
	check(GojoLanguage.fill_template(template, "label", "Label") == "struct LabelScript(Script):\n    var node: Label\n", "but not like a Godot class")

	print("EXPECT_ERROR needs a Sprite2D")
	var plain := Node.new()
	plain.set_script(load("res://scripts/player.mojo"))
	check(plain.get("speed") == null, "a plain Node gets no script instance")
	plain.free()
	main.free()
	print("TEST DONE")
	quit()


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FAILED: ", what)
