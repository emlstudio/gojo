@tool
extends EditorPlugin
# The project was last built when its script had only the field speed. Its script and scene have
# changed since, as after pulling someone else's work.

const SCENE := "res://keeper.tscn"


func _enter_tree() -> void:
	run.call_deferred()


func run() -> void:
	EditorInterface.open_scene_from_path(SCENE)
	var keeper := EditorInterface.get_edited_scene_root()
	var end := Time.get_ticks_msec() + 15000
	while not "label" in shown(keeper) and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	check("label" in shown(keeper), "the new build's fields appear: %s" % [shown(keeper)])
	var title := keeper.get_node("Title")
	check(keeper.get("speed") == 4.0 and keeper.get("power") == 7, "numbers are kept: %s %s" % [keeper.get("speed"), keeper.get("power")])
	check(keeper.get("words") == ["a"], "and lists: %s" % [keeper.get("words")])
	check(keeper.get("label") == title, "and nodes: %s" % keeper.get("label"))
	check(keeper.get("labels") == [title], "and lists of nodes: %s" % [keeper.get("labels")])
	print("EXPECT_ERROR Parameter \"t\" is null")
	keeper.set("speed", 5.0)  # so that the file shows whether it was really saved
	EditorInterface.save_scene()
	var saved := FileAccess.get_file_as_string(SCENE)
	for text in ["speed = 5.0", "power = 7", 'label = NodePath("Title")', '[NodePath("Title")]', '["a"]']:
		check(text in saved, "saving keeps %s" % text)
	print("TEST DONE")
	get_tree().quit()


func shown(node: Node) -> Array:
	return node.get_property_list().filter(func(p): return p.usage & PROPERTY_USAGE_EDITOR and p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE).map(func(p): return str(p.name))


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FAILED: ", what)
