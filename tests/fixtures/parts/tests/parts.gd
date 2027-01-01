extends SceneTree
# The fields of a script's own structs.


func _initialize() -> void:
	var node := Node2D.new()
	node.set_script(load("res://scripts/hero.mojo"))
	root.add_child(node)
	var shown := []
	for p in node.get_property_list():
		if p.usage & PROPERTY_USAGE_EDITOR and p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			shown.append(p.name)
	check(shown == ["stats/health", "stats/title", "stats/spots", "stats/armor/weight", "speed"], "in the Inspector: %s" % [shown])
	check(node.get("stats/health") == 100 and node.get("stats/armor/weight") == 2.5, "with the values from __init__")
	check(node.total() == 100 + 1 + 7 + 2.5, "as the script has them")
	node.set("stats/health", 40)
	node.set("stats/spots", [1, 2, 3])
	node.set("stats/armor/weight", 0.5)
	node.set("stats/title", "old")
	check(node.total() == 40 + 3 + 7 + 0.5, "changes reach the script: %s" % node.total())
	check(node.get_script().get_property_default_value("stats/health") == 100, "and the Inspector can go back to the first value")

	var packed := PackedScene.new()
	packed.pack(node)
	ResourceSaver.save(packed, "res://hero.tscn")
	var text := FileAccess.get_file_as_string("res://hero.tscn")
	check("stats/health = 40" in text and "stats/armor/weight = 0.5" in text and not "_seen" in text and not "speed" in text, "saved in the scene: " + text)
	var copy: Node = load("res://hero.tscn").instantiate()
	check(copy.total() == 40 + 3 + 7 + 0.5, "and loaded from it: %s" % copy.total())
	copy.free()

	node.hit()
	change("res://scripts/stats.mojo", "    var title: String\n", "    var power: Int\n")
	change("res://scripts/stats.mojo", "        self.title = \"new\"\n", "        self.power = 3\n")
	change("res://scripts/stats.mojo", "self._seen = 7", "self._seen = 0")
	check(GojoBuilder.new().build_and_wait(), "a new build")
	var end := Time.get_ticks_msec() + 5000
	while node.get("stats/power") != 3 and Time.get_ticks_msec() < end:
		await process_frame
	check(node.get("stats/power") == 3 and node.get("stats/title") == null, "the struct may change")
	check(node.total() == 39 + 3 + 8 + 0.5, "what it still has keeps its value: %s" % node.total())
	print("TEST DONE")
	quit()


func change(path: String, from: String, to: String) -> void:
	var text := FileAccess.get_file_as_string(path)
	check(from in text, "there is something to change")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text.replace(from, to))


func check(ok: bool, what: String) -> void:
	print(("ok: " if ok else "FAILED: ") + what)
