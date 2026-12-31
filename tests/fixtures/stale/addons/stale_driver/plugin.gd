@tool
extends EditorPlugin
# The project was last built when its script had only the field speed. Its script and scene have
# changed since, as after pulling someone else's work.

const SCENE := "res://keeper.tscn"


func _enter_tree() -> void:
	run.call_deferred()


func run() -> void:
	if FileAccess.file_exists("res://broken"):
		await broken()
		print("TEST DONE")
		get_tree().quit()
		return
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


# The same with an error in the script: the new fields can't be built, but the scene must not lose them.
func broken() -> void:
	print("EXPECT_ERROR use of unknown declaration 'PainterNode'")
	while EditorInterface.get_resource_filesystem().is_scanning():
		await get_tree().process_frame
	for i in 10:
		await get_tree().process_frame
	EditorInterface.open_scene_from_path(SCENE)
	var keeper := EditorInterface.get_edited_scene_root()
	var painter := keeper.get_node("Painter")
	await get_tree().process_frame
	check("power" in shown(keeper) and "tint" in shown(painter) and not "_hidden" in shown(keeper), "fields are shown before they are built: %s %s" % [shown(keeper), shown(painter)])
	check(painter.get_meta("size", 0) == 3, "a tool script's older build runs")
	keep(keeper, painter)
	keeper.set("speed", 5.0)
	print("EXPECT_ERROR Parameter \"t\" is null")
	EditorInterface.save_scene()
	var saved := FileAccess.get_file_as_string(SCENE)
	for text in ["speed = 5.0", "power = 7", "lives = 0", 'label = NodePath("Title")', 'labels = [NodePath("Title")]', 'painter = NodePath("Painter")', '["a"]', "size = 3", "tint = Color(1, 0, 0, 1)", 'onto = [NodePath("../Title")]']:
		check(text in saved, "saving keeps %s" % text)
	check(not "bonus" in saved and not "width" in saved and not "null" in saved, "and adds nothing")
	var file := FileAccess.open("res://scripts/keeper.mojo", FileAccess.READ_WRITE)
	var text := file.get_as_text().replace("from godot import *\n", "from godot import *\nfrom game.nodes import PainterNode\n")
	file.store_string(text)
	file.close()
	EditorInterface.get_resource_filesystem().scan()
	var end := Time.get_ticks_msec() + 15000
	while keeper.get("bonus") != 5 and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	check(keeper.get("bonus") == 5 and painter.get("width") == 4, "once built, a field the scene doesn't have gets its default: %s %s" % [keeper.get("bonus"), painter.get("width")])
	keep(keeper, painter)
	if not EditorInterface.get_open_scenes().is_empty():
		print("EXPECT_ERROR Parameter \"t\" is null")
		EditorInterface.save_scene()
	check(FileAccess.get_file_as_string(SCENE) == saved, "and the scene stays as it was")


func keep(keeper: Node, painter: Node) -> void:
	var title := keeper.get_node("Title")
	check(keeper.get("power") == 7 and keeper.get("lives") == 0 and keeper.get("words") == ["a"], "values are kept: %s %s %s" % [keeper.get("power"), keeper.get("lives"), keeper.get("words")])
	check(keeper.get("label") == title and keeper.get("labels") == [title] and keeper.get("painter") == painter, "and nodes: %s %s %s" % [keeper.get("label"), keeper.get("labels"), keeper.get("painter")])
	check(painter.get("tint") == Color.RED and painter.get("onto") == [title], "and a tool script's: %s %s" % [painter.get("tint"), painter.get("onto")])


func shown(node: Node) -> Array:
	return node.get_property_list().filter(func(p): return p.usage & PROPERTY_USAGE_EDITOR and p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE).map(func(p): return str(p.name))


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FAILED: ", what)
