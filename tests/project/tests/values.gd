extends SceneTree
# Every kind of Godot value, in and out of Mojo.


func _initialize() -> void:
	var node := Node2D.new()
	node.set_script(load("res://scripts/values.mojo"))
	root.add_child(node)
	var inner := { "a": [1, { "b": Vector3.ONE }] }
	var plain := [true, 3, 2.5, "é", Vector2(1, 2), Vector2i(1, 2), Rect2(1, 2, 3, 4), Rect2i(1, 2, 3, 4), Vector3(1, 2, 3), Vector3i(1, 2, 3),
		Transform2D(0.5, Vector2(3, 4)), Vector4(1, 2, 3, 4), Vector4i(1, 2, 3, 4), Plane(0, 1, 0, 5), Quaternion(0, 0, 1, 0), AABB(Vector3.ONE, Vector3.ONE),
		Basis(Vector3.UP, 1.0), Transform3D(Basis(Vector3.UP, 1.0), Vector3.ONE), Projection.create_perspective(70, 1, 0.1, 10), Color(0.1, 0.2, 0.3, 0.4),
		node.get_canvas_item(), inner, Callable(node, "on_done")]
	for value in plain:
		var back = node.call("typed", value)
		check(typeof(back) == typeof(value) and back == value, "%s: %s" % [type_string(typeof(value)), back])
	for value in plain + [null, node, GradientTexture2D.new(), &"name", ^"a/b", [1, "a"], PackedVector2Array([Vector2.ONE])]:
		var back = node.call("echo", value)
		check(typeof(back) == typeof(value) and back == value, "%s as a Variant" % type_string(typeof(value)))

	check(node.call("whole", 2.0) == 2 and node.call("whole", "2") == -1 and node.call("whole", null) == -1, "get gives nothing for another type")
	check(node.call("text_in", ^"a/b") == "a/b" and node.call("text_in", &"name") == "name" and node.call("text_in", 3) == null, "names and paths are text to Mojo, but numbers aren't")
	check(node.call("is_nothing", null) and not node.call("is_nothing", 0), "null is null")
	check(node.call("node_in", node) == node and node.call("node_in", GradientTexture2D.new()) == null, "get checks an object's class")
	check(node.call("texts_in", ["a", "é"]) == ["a", "é"] and node.call("texts_in", ["a", 1]) == null, "and a list's elements")
	check(node.call("texts_in", PackedStringArray(["a"])) == ["a"], "which may be packed")

	var shared := {}
	var own := [1, 2]
	node.call("change", shared, own)
	check(shared == { "mojo": 3 } and own == [1, 2], "dictionaries are shared and lists copied: %s %s" % [shared, own])
	var looked = node.call("look", { "a": 5, "text": "x" })
	check(looked == "2 True False 5 7 8 1 text String", "a dictionary can be looked through: %s" % looked)
	var made: Dictionary = node.call("make")
	check(made == { "list": [1, "a", [2.5]], "nothing": null, 3: Vector2(1, 2), "me": node, "words": ["x", "é"], "inner": { "deep": true } }, "and filled: %s" % made)

	var places := PackedVector2Array()
	for i in 100000:
		places.append(Vector2(i, -i))
	var start := Time.get_ticks_usec()
	var back = node.call("big", places)
	var time := (Time.get_ticks_usec() - start) / 1000.0
	check(back.size() == 100000 and back[99999] == Vector2(99999, -99999), "a long list arrives whole")
	check(time < 40, "quickly: 100,000 in and out in %.1f ms" % time)
	var took: Array = node.call("carry", 300000)
	check(took[2] == 1, "300,000 points reach an engine method and come back")
	check(took[0] < 2 and took[1] < 2, "in one piece: %.2f ms there, %.2f ms back" % [took[0], took[1]])
	var packed: Array = node.call("packed")
	var wanted := [PackedByteArray([1, 255]), PackedInt32Array([1, -2]), PackedInt32Array([1, -2]), PackedInt64Array([1, -2]), PackedFloat32Array([0.5, -1.5]), PackedFloat32Array([0.5, -1.5]),
		PackedFloat64Array([0.5, -1.5]), PackedStringArray(["a", "é"]), PackedVector2Array([Vector2(1, 2)]), PackedVector3Array([Vector3(1, 2, 3)]), PackedVector4Array([Vector4(1, 2, 3, 4)]),
		PackedColorArray([Color.RED]), PackedVector3Array()]
	check(packed.size() == wanted.size(), "every kind of packed array can be made")
	for i in mini(packed.size(), wanted.size()):
		check(typeof(packed[i]) == typeof(wanted[i]) and packed[i] == wanted[i], "a %s: %s" % [type_string(typeof(wanted[i])), packed[i]])
	var sums: Array = node.call("sums", [PackedInt32Array([1, -5]), PackedInt64Array([1, -5]), PackedByteArray([1, 200]), PackedFloat32Array([0.5, 2]), PackedFloat64Array([0.5, 2]), [1, 2], PackedInt32Array()])
	check(sums == [-8.0, -8.0, 402.0, 5.0, 5.0, 6.0, 0.0], "and read, in any size: %s" % [sums])
	var mesh: ArrayMesh = node.call("surface")
	check(mesh.get_surface_count() == 1, "a mesh takes them")
	var fade: Gradient = node.call("fade")
	check(fade.offsets == PackedFloat32Array([0, 0.25, 1]) and fade.colors[1] == Color.GREEN, "and so do the methods that want packed arrays: %s" % fade.offsets)
	check(node.call("bytes", PackedByteArray([0, 200, 255])) == PackedByteArray([0, 200, 255]), "bytes stay bytes")
	check(node.call("nodes", [node, root]) == [node, root], "lists hold objects")

	var skin := GradientTexture2D.new()
	node.call("churn", {}, skin)
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	var memory := OS.get_static_memory_usage()
	node.call("churn", {}, skin)
	check(Performance.get_monitor(Performance.OBJECT_COUNT) == objects, "10,000 dictionaries leave no objects behind")
	check(OS.get_static_memory_usage() - memory < 100000, "nor memory: %d bytes" % (OS.get_static_memory_usage() - memory))
	check(skin.get_reference_count() == 1, "nor references: %d" % skin.get_reference_count())
	print("EXPECT_ERROR was emitted without a node")
	print("EXPECT_ERROR give_back was called on a node that doesn't exist")
	check(node.call("lost", skin) == 1, "a call that fails gives an empty dictionary to use")
	check(skin.get_reference_count() == 1, "and drops its arguments: %d" % skin.get_reference_count())
	var id := skin.get_instance_id()
	var held = node.call("hold", skin)
	skin = null
	check(is_instance_id_valid(id), "a dictionary keeps what is in it")
	held = null
	check(not is_instance_id_valid(id), "until it goes")

	var source := Node2D.new()
	source.add_user_signal("went", [{ "name": "path", "type": TYPE_NODE_PATH }])
	node.call("listen", source)
	source.emit_signal("went", ^"a/b")
	check(node.name == "a_b", "a signal's path arrives as text: %s" % node.name)
	source.free()
	node.call("later").call(4)
	check(node.get("log") == "done 4 ", "a Callable reaches the script: %s" % node.get("log"))
	var got := []
	node.connect("sent", func(a, b, c, d): got.append_array([a, b, c, d]))
	node.call("send")
	check(got == ["x", ["a", "b"], { "k": 1 }, Color(1, 0, 0, 1)], "signals send them: %s" % [got])
	node.free()
	print("TEST DONE")
	quit()


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FAILED: ", what)
