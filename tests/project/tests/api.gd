extends SceneTree


func _initialize() -> void:
	var probe := Node2D.new()
	probe.name = "Probe"
	probe.set_script(load("res://scripts/probe.mojo"))
	print("EXPECT_ERROR Node.get_name called on a freed object")
	root.add_child(probe)
	await process_frame
	check(probe.position == Vector2(6, 8), "sets and reads position: %s" % probe.position)
	check(probe.get_child(0).name == "Möwe 🌊", "text goes both ways: %s" % probe.get_child(0).name)
	check(probe.get("kids") == 1, "adds a child")
	check(probe.get("kid_is_sprite") and not probe.get("kid_is_timer"), "cast tells classes apart")
	check(probe.get("ticks") == 60, "calls a singleton")
	check(probe.get("path") == "/root/Probe", "NodePath comes back as text: %s" % probe.get("path"))
	check(probe.get("refs_before") == 1 and probe.get("refs_after") == 1, "1000 copies leave the reference count alone: %s, %s" % [probe.get("refs_before"), probe.get("refs_after")])
	check(probe.get("nearest") == INF, "a field can default to infinity")
	check(probe.get("bounds") == Vector2(-INF, 1), "in a vector too")
	check(probe.get("odd") == "bell \u0007 end", "and to text with odd characters")

	var spin := Node3D.new()
	spin.set_script(load("res://scripts/spin.mojo"))
	root.add_child(spin)
	check(spin.transform.basis.is_equal_approx(Basis(Vector3.UP, PI / 2)), "a basis made from its axes is the same basis: %s" % spin.transform.basis)
	check(spin.get("x_axis").is_equal_approx(Vector2(0, -1)), "basis.x() is Godot's basis.x: %s" % spin.get("x_axis"))
	check(spin.get_child(0).transform == Transform3D.IDENTITY, "an empty transform is the identity")
	spin.free()

	for i in 6:
		await process_frame
	check(probe.get_child_count() == 0, "free works")
	check(probe.get("name") == "", "a call on a freed node returns the default")

	var vanishers := []
	for i in 50:
		var v := Node2D.new()
		v.set_script(load("res://scripts/vanish.mojo"))
		root.add_child(v)  # this emits visibility_changed too, so connect afterwards
		v.visibility_changed.connect(func(): v.set_script(null))
		vanishers.append(v)
	await process_frame
	await process_frame
	check(vanishers.all(func(v): return v.get_script() == null and v.position.x == 2.0), "a script can lose its node while it runs")
	for v in vanishers:
		v.free()
	probe.free()
	await boxes()
	print("TEST DONE")
	quit()



func boxes() -> void:
	var node := Node2D.new()
	node.set_script(load("res://scripts/boxes.mojo"))
	var shape := Polygon2D.new()
	shape.name = "Shape"
	shape.add_to_group("things")
	node.add_child(shape)
	var label := Label.new()
	label.name = "Label"
	label.add_to_group("things")
	node.add_child(label)
	root.add_child(node)
	said(node, "look", ["Shape Label ", "2", "0"])
	said(node, "draw_shape", ["3 5.0"], [shape])
	check(shape.polygon == PackedVector2Array([Vector2(0, 0), Vector2(5, 0), Vector2(0, 5)]), "a packed array can be set: %s" % shape.polygon)
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = "shader_type canvas_item; uniform vec4 tint; uniform float amount;"
	node.call("shade", material)
	check(material.get_shader_parameter("tint") == Color.RED and material.get_shader_parameter("amount") == 0.5, "shader parameters can be set")
	print("EXPECT_ERROR Object.call: there is no such method")
	said(node, "calls", ["Renamed", str(node.get_index())])
	await process_frame
	check(node.get("log") == "deferred\n", "a call can wait for the end of the frame: %s" % node.get("log"))
	node.set("log", "")
	node.call("animate")
	await create_timer(0.3).timeout
	check(node.position == Vector2(10, 20) and node.get("log") == "tween done\n", "tweens run and call back: %s %s" % [node.position, node.get("log")])
	node.set("log", "")
	said(node, "json", ["3 2", '{"names":["a","b"],"wins":3.0}'])
	said(node, "find", ["bc c"])
	said(node, "mesh", ["1 13"])
	said(node, "paths", ["2 ../b"], [label])
	print("EXPECT_ERROR from a script")
	said(node, "functions", ["True", "a1(1.0, 2.0)", "2.0", "round", "True 2"])
	var other := Node2D.new()
	root.add_child(other)
	node.call("connect_to", other)
	node.set("log", "")
	other.visible = false
	check(node.get("log") == "tween done\n", "connect takes a Callable")
	node.call("churn")
	var memory := OS.get_static_memory_usage()
	node.call("churn")
	check(OS.get_static_memory_usage() - memory < 100000, "calls leave no memory behind: %d bytes" % (OS.get_static_memory_usage() - memory))
	other.free()
	node.free()


func said(node: Node, method: String, lines: Array, args := []) -> void:
	node.set("log", "")
	node.callv(method, args)
	var log: PackedStringArray = node.get("log").split("\n", false)
	node.set("log", "")
	check(Array(log) == lines, "%s: %s" % [method, log])


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FAILED: ", what)
