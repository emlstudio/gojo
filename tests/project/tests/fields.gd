extends SceneTree
# Fields that hold lists, dictionaries and Godot's other values.

const FIELDS := "res://scripts/fields.mojo"
const CURRENT := "res://.godot/gojo/build/current"


func _initialize() -> void:
	var source := FileAccess.get_file_as_string(FIELDS)
	var script: Script = load(FIELDS)
	var node := Node2D.new()
	node.set_script(script)
	root.add_child(node)
	var defaults := { "numbers": [1, 2], "words": ["a", "\"é\""], "places": [Vector2(1, 0.1)], "tints": [], "skins": [], "targets": [], "rows": [[3]],
		"data": PackedByteArray([7, 255]), "stats": {}, "tint": Color(0.1, 0.2, 0.3, 1), "cell": Vector2i(3, -4), "spot": Vector3(1, 2, 3),
		"area": Rect2(1, 2, 3, 4), "turn": Transform3D.IDENTITY }
	for field in defaults:
		var here = node.get(field)
		var default = script.get_property_default_value(field)
		check(typeof(here) == typeof(defaults[field]) and here == defaults[field], "%s starts as %s" % [field, here])
		check(typeof(default) == typeof(here) and default == here, "which is its default: %s" % [default])
		if here is Array:
			check(here.is_same_typed(default), "of the same type")
	check(node.get("skins").get_typed_class_name() == &"Texture2D", "a list of textures is an array of them")

	var skin := GradientTexture2D.new()
	var id := skin.get_instance_id()
	var boxed := GradientTexture2D.new()
	var boxed_id := boxed.get_instance_id()
	var other := Node2D.new()
	var given := { "numbers": [4, 5, 6], "words": PackedStringArray(["x"]), "tints": [Color.RED], "skins": [skin, null], "targets": [other, node], "rows": [[1], [2, 3]],
		"stats": { "wins": [1], "skin": boxed }, "tint": Color.BLUE, "cell": Vector2i(9, 9), "turn": Transform3D(Basis(Vector3.UP, 1), Vector3.ONE) }
	for field in given:
		node.set(field, given[field])
		check(Array(node.get(field)) == Array(given[field]) if given[field] is PackedStringArray else node.get(field) == given[field], "%s can be set: %s" % [field, node.get(field)])
	node.set("numbers", ["no"])
	check(node.get("numbers") == [4, 5, 6], "but not to something else")
	given.clear()
	skin = null
	node.call("fill")
	check(node.get("stats") == { "wins": [1], "skin": boxed, "hp": 3 }, "a dictionary is shared with the script")

	boxed = null

	# Reloads
	var file := FileAccess.open(FIELDS, FileAccess.READ_WRITE)
	file.seek_end()
	file.store_string("\n    def spare(self):\n        pass\n")
	file.close()
	var count := references(id)
	var boxed_count := references(boxed_id)
	GojoBuilder.new().build_and_wait()
	await wait()
	for i in 50:
		write(CURRENT, "1" if i % 2 == 0 else "2")
		await wait()
		if node.has_method("spare") != (i % 2 == 1):
			check(false, "reload %d" % i)
	check(references(id) == count, "50 reloads leave a listed texture's references as they were: %d, %d" % [count, references(id)])
	check(references(boxed_id) == boxed_count, "and one in a dictionary: %d, %d" % [boxed_count, references(boxed_id)])
	check(node.get("targets") == [other, node] and node.get("rows") == [[1], [2, 3]] and node.get("turn").origin == Vector3.ONE, "the others carry over too")
	check(node.call("seen") == 31, "hidden ones included: %d" % node.call("seen"))
	check(node.get("_any") == "kept" and node.get("_calls") == Callable(node, "fill"), "and Variants and Callables")
	other.free()
	var targets: Array = node.get("targets")
	check(targets.size() == 2 and targets[0] == null and targets[1] == node, "a freed node is null in a list: %s" % [targets])

	write(FIELDS, source.replace("var numbers: List[Int]", "var numbers: List[Float64]").replace("self.numbers = [1, 2]", "self.numbers = [0.5]"))
	GojoBuilder.new().build_and_wait()
	await wait()
	check(node.get("numbers") == [4.0, 5.0, 6.0] and typeof(node.get("numbers")[0]) == TYPE_FLOAT, "whole numbers become Float64s: %s" % [node.get("numbers")])
	write(FIELDS, source.replace("var numbers: List[Int]", "var numbers: List[String]").replace("self.numbers = [1, 2]", "self.numbers = [\"new\"]"))
	GojoBuilder.new().build_and_wait()
	await wait()
	check(node.get("numbers") == ["new"], "but not text: %s" % [node.get("numbers")])
	node.free()
	check(not is_instance_id_valid(id) and not is_instance_id_valid(boxed_id), "freeing the node frees what its lists and dictionaries held")
	print("TEST DONE")
	quit()


func references(id: int) -> int:
	return instance_from_id(id).get_reference_count()


func write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func wait() -> void:
	await create_timer(0.15).timeout


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FAILED: ", what)
