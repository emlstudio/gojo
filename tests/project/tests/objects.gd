extends SceneTree
# Fields that hold nodes, scenes and resources.

const HOLDER := "res://scripts/holder.mojo"
const CURRENT := "res://.godot/gojo/build/current"


func _initialize() -> void:
	var holder: Node2D = load("res://holder.tscn").instantiate()
	root.add_child(holder)
	await process_frame
	check(holder.get("log") == "True True True False", "ready finds what the scene gave: %s" % holder.get("log"))
	var title: Label = holder.get_node("Title")
	check(title.text == "Made" and holder.has_node("Made"), "a scene in a field makes nodes")
	check(holder.get("label") == title, "Godot reads the node back")

	print("EXPECT_ERROR label of res://scripts/holder.mojo takes a Label, not a Node2D")
	holder.set("label", holder)
	check(holder.get("label") == title, "a node of the wrong class changes nothing")
	print("EXPECT_ERROR skin of res://scripts/holder.mojo takes a Texture2D, not a int")
	holder.set("skin", 3)

	var texture := GradientTexture2D.new()
	var id := texture.get_instance_id()
	holder.set("skin", texture)
	texture = null
	check(is_instance_id_valid(id), "a field keeps a resource")
	var other := Node.new()
	holder.set("other", other)
	var tween := create_tween()
	tween.tween_interval(1000)
	holder.set("tween", tween)
	var file := FileAccess.open(HOLDER, FileAccess.READ_WRITE)
	file.seek_end()
	file.store_string("\n    def spare(self):\n        pass\n")
	file.close()
	var count := references(id)
	GojoBuilder.new().build_and_wait()
	await wait()
	for i in 50:
		write(CURRENT, "1" if i % 2 == 0 else "2")
		await wait()
		if holder.has_method("spare") != (i % 2 == 1):
			check(false, "reload %d" % i)
	check(references(id) == count, "50 reloads leave its references as they were: %d, %d" % [count, references(id)])
	check(holder.get("label") == title and holder.get("other") == other and holder.get("tween") is Tween, "the other fields carry over too")
	tween.kill()
	other.free()
	holder.call("look")
	check(holder.get("log") == "True True True False", "a freed node isn't valid: %s" % holder.get("log"))
	check(holder.get("other") == null, "nor is it there for Godot")
	holder.set("skin", null)
	check(not is_instance_id_valid(id), "emptying the field frees the resource")

	var held := GradientTexture2D.new()
	id = held.get_instance_id()
	holder.set("skin", held)
	held = null
	holder.free()
	check(not is_instance_id_valid(id), "and so does freeing the node")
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
