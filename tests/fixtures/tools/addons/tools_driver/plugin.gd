@tool
extends EditorPlugin
# Runs inside a real headless editor, on a scene with a tool script and an ordinary one.

var ENDING := ".dylib" if OS.get_name() == "macOS" else ".so"
const GRID := "res://scripts/grid.mojo"
const PAIR := "res://scripts/pair.mojo"
const PLAIN := "res://scripts/plain.mojo"
const BUILDS := "res://.godot/gojo/build/"
const RUNNING := "res://.godot/gojo/tools_running"
const ITEM := "Run Mojo Tool Scripts"

var good := FileAccess.get_file_as_string(GRID)
var plain_text := FileAccess.get_file_as_string(PLAIN)
var after_crash := FileAccess.file_exists("res://after_crash")
var grid: Node
var plain: Node


func _enter_tree() -> void:
	run.call_deferred()


func run() -> void:
	# Opened any earlier, the scene ends up in a tab behind the one that Godot starts with.
	await until(func(): return not EditorInterface.get_resource_filesystem().is_scanning())
	for i in 10:
		await get_tree().process_frame
	# The node Wrong is a Timer, and its script is for a Node2D.
	if not after_crash:
		print("EXPECT_ERROR scripts/grid.mojo needs a Node2D, but was attached to a Timer")
	EditorInterface.open_scene_from_path("res://tools.tscn")
	grid = EditorInterface.get_edited_scene_root().get_node("Grid")
	plain = EditorInterface.get_edited_scene_root().get_node("Plain")
	if after_crash:
		await stays_off()
	else:
		await works()
	print("TEST DONE")
	get_tree().quit()


func works() -> void:
	var friend := grid.get_node("../Friend")
	check(await until(func(): return frames() > 2), "a tool script's process runs in the editor")
	check(grid.get_meta("readied", 0) == 1 and grid.get_meta("in_editor", false), "and its ready, once: %s" % grid.get_meta("readied", 0))
	check(grid.get_meta("entered", "") == "enter ", "after its enter_tree, once: %s" % grid.get_meta("entered", ""))
	check(grid.get_meta("drawn", 0) == 4, "and its draw, with the scene's value: %s" % grid.get_meta("drawn", 0))
	check(not plain.has_meta("readied") and not plain.has_meta("speed"), "an ordinary script doesn't")
	check(grid.get("size") == 4 and grid.get("friend") == friend, "its fields have their values: %s %s" % [grid.get("size"), grid.get("friend")])
	check(shown(grid) == ["size", "friend"], "and are in the Inspector: %s" % [shown(grid)])
	var wrong := grid.get_node("../Wrong")
	check(wrong.get("size") == 6 and not wrong.has_meta("readied"), "on the wrong kind of node it only keeps its values: %s" % wrong.get("size"))
	pairs()
	var pid := FileAccess.get_file_as_string(RUNNING)
	check(pid.to_int() == OS.get_process_id(), "a file says that tool scripts run: %s" % pid)

	var fresh := Node2D.new()
	grid.get_parent().add_child(fresh)
	fresh.set_script(load(GRID))
	check(await until(func(): return fresh.get_meta("frames", 0) > 2 and fresh.get_meta("readied", 0) == 1), "a script that is there already starts on a node it is given to: %s" % fresh.get_meta("frames", 0))
	check(fresh.get_meta("entered", "") == "enter ", "with its enter_tree first: %s" % fresh.get_meta("entered", ""))
	fresh.free()

	grid.set("size", 7)
	check(await until(func(): return grid.get_meta("drawn", 0) == 7), "a change in the Inspector is drawn at once")
	print("EXPECT_ERROR Parameter \"t\" is null")  # headless Godot can't draw the scene's thumbnail
	EditorInterface.save_scene()
	var saved := FileAccess.get_file_as_string("res://tools.tscn")
	check("size = 7" in saved and "size = 6" in saved and "speed = 2.0" in saved and 'friend = NodePath("../Friend")' in saved, "and saved")
	check(not "_frames" in saved, "but not what is hidden")

	var before := frames()
	var start := Time.get_ticks_msec()
	save(GRID, good.replace('"version", 1', '"version", 2'))
	check(await until(func(): return grid.get_meta("version", 0) == 2), "saving the script swaps it in")
	check(Time.get_ticks_msec() - start < 10000, "soon: %d ms" % (Time.get_ticks_msec() - start))  # beside other tests; alone it takes about 1500
	check(frames() >= before and grid.get("size") == 7 and grid.get("friend") == friend, "with its fields kept")
	check(grid.get_meta("readied") == 1, "without another ready")

	var told := [0]
	grid.property_list_changed.connect(func(): told[0] += 1)
	save(GRID, good.replace("    var _frames: Int\n", "    var _frames: Int\n    var extra: Int\n").replace("        self._frames = 0\n", "        self._frames = 0\n        self.extra = 5\n"))
	check(await until(func(): return grid.get("extra") == 5 and "extra" in shown(grid)), "a new field appears: %s" % [shown(grid)])
	check(told[0] > 0 and grid.get("extra") == 5, "and the Inspector is told")

	print("EXPECT_ERROR res://scripts/grid.mojo:32:5: use of unknown declaration 'nope'")
	save(GRID, good + "\ndef unused():\n    nope()\n")
	check(await until(func(): return not errors().is_empty()), "a save that doesn't build is reported")
	before = frames()
	check(await until(func(): return frames() > before + 2), "and the old one keeps running")

	var mistake := good.replace('        self.node.set_meta("version", 1)\n', '        var few: List[Int] = [1]\n        self.node.set_meta("version", few[self.size])\n')
	print("EXPECT_ERROR res://scripts/grid.mojo:%d: index 7 is out of bounds" % (Array(mistake.split("\n")).find_custom(func(line): return "few[self.size]" in line) + 1))
	save(GRID, mistake)
	check(await until(func(): before = frames(); await get_tree().process_frame; await get_tree().process_frame; return frames() == before), "a mistake stops a tool script, but not the editor")
	check(grid.get("size") == 7, "which still shows its fields: %s" % grid.get("size"))
	save(GRID, good)
	check(await until(func(): return frames() > before + 2), "and the next save starts it again")

	print("EXPECT_ERROR its script isn't a ToolScript")
	save(GRID, good.replace("from godot import *\n", "from godot import *\nfrom game.nodes import PlainNode\n").replace('        self.node.set_meta("version", 1)\n', '        if self._frames > 0 and not self.node.has_meta("called"):\n            self.node.set_meta("called", True)\n            self.node.get_node("../Plain").cast[PlainNode]().value().nudge()\n'))
	save(PLAIN, plain_text + "\n    def nudge(mut self):\n        self.speed += 1\n")
	check(await until(func(): return grid.has_meta("called")), "calling an ordinary script from a tool script is an error, not a crash")
	check(plain.get("speed") == 2.0, "and does nothing")
	save(GRID, good)

	var pair := FileAccess.get_file_as_string(PAIR)
	save(PAIR, pair.replace("(ToolScript)", "(Script)"))
	check(await until(func(): return not grid.get_node("../A").get_script().is_tool()), "two scripts stop being tool scripts")
	get_tree().remove_meta("order")
	for node in [grid.get_node("../A"), grid.get_node("../A/B")]:
		for name in ["greeted", "items"]:
			node.remove_meta(name)
	save(PAIR, pair)
	check(await until(func(): return grid.get_node("../A").has_meta("items") and grid.get_node("../A/B").has_meta("items")), "and start again together")
	pairs()

	save(PLAIN, plain_text.replace("(Script)", "(ToolScript)"))
	check(await until(func(): return plain.get_meta("speed", 0.0) == 2.0), "an ordinary script made a tool script starts, with the scene's value: %s" % plain.get_meta("speed", 0.0))
	check(plain.get_meta("readied", 0) == 1 and plain.get("friend") == friend, "with its ready, and its nodes")
	save(PLAIN, plain_text)
	check(await until(func(): plain.remove_meta("speed"); await get_tree().process_frame; await get_tree().process_frame; return not plain.has_meta("speed")), "and made ordinary again it stops")
	check(plain.get("speed") == 2.0 and plain.get("friend") == friend and shown(plain) == ["speed", "friend"], "keeping its values: %s %s" % [plain.get("speed"), plain.get("friend")])

	save(GRID, good.replace("self.size = 3", "self.size = 7"))
	check(await until(func(): return grid.get_script().get_property_default_value("size") == 7), "a default can change")
	await swapped()
	grid.set("size", 7)
	save(GRID, good.replace("self.size = 3", "self.size = 8"))
	var a := grid.get_node("../A")
	a.set("save", {})
	check(await until(func(): return grid.get("size") == 8), "and a value that was the default follows it: %s" % grid.get("size"))
	await swapped()

	check(a.get("save") == {}, "a dictionary emptied on purpose stays empty: %s" % a.get("save"))
	var number := current()
	for i in 3:  # the first ones make what is kept from then on
		await swap_to(number, number + i + 1)
	await get_tree().create_timer(0.5).timeout
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	for i in 50:
		await swap_to(number, number + i + 4)
	var after := Performance.get_monitor(Performance.OBJECT_COUNT)  # before any check, as each line in the Output panel is one
	check(loaded().ends_with("tools_%d%s" % [number + 53, ENDING]), "50 swaps end with the newest: %s" % loaded())
	check(after <= objects + 5, "and leave no objects: %d, %d" % [objects, after])

	save(PAIR, pair.replace("(ToolScript)", "(Script)"))
	save(GRID, good.replace("(ToolScript)", "(Script)"))
	check(await until(func(): return not "tools_" in loaded()), "without tool scripts the editor has no script library loaded")
	check(grid.get("size") == 8 or grid.get("size") == 3, "and the fields are still there: %s" % grid.get("size"))
	save(GRID, good)
	check(await until(func(): return "tools_" in loaded()), "until there is one again")


# Scripts that start together can call each other, children first, and have what their __init__ made.
func pairs() -> void:
	var a := grid.get_node("../A")
	var b := a.get_node("B")
	check(get_tree().get_meta("order", "") == "BA", "children are ready first: %s" % get_tree().get_meta("order", ""))
	check(a.get_meta("greeted", 0) == 1 and b.get_meta("greeted", 0) == 1, "both were called by the other: %s %s" % [a.get_meta("greeted", 0), b.get_meta("greeted", 0)])
	check(a.get_meta("items", 0) == 2, "and kept what __init__ put in their dictionaries: %s" % a.get_meta("items", 0))


# The file from an editor that didn't close normally was there.
func stays_off() -> void:
	check(await until(func(): return current() > 1), "the editor opens and builds")
	for i in 30:
		await get_tree().process_frame
	check(not grid.has_meta("frames") and not "tools_" in loaded(), "but runs no tool scripts")
	check(grid.get("size") == 4 and shown(grid) == ["size", "friend"], "their fields can still be edited: %s" % [shown(grid)])
	var menu: PopupMenu = null
	var index := -1
	for popup: PopupMenu in EditorInterface.get_base_control().find_children("*", "PopupMenu", true, false):
		for i in popup.item_count:
			if popup.get_item_text(i) == ITEM:
				menu = popup
				index = i
	check(menu != null, "the menu offers to run them")
	if not menu:
		return
	EditorInterface.open_scene_from_path("res://main.tscn")
	menu.index_pressed.emit(index)
	check(await until(func(): return "tools_" in loaded()), "which loads them")
	for i in 5:
		await get_tree().process_frame
	check(not grid.is_inside_tree() and not grid.has_meta("readied"), "but a script in another tab waits")
	EditorInterface.open_scene_from_path("res://tools.tscn")
	check(await until(func(): return frames() > 2 and grid.get_meta("drawn", 0) == 4), "and starts when that is opened: %d" % frames())
	check(FileAccess.get_file_as_string(RUNNING).to_int() == OS.get_process_id(), "and notes it")
	pairs()
	check(range(menu.item_count).all(func(i): return menu.get_item_text(i) != ITEM), "and then goes away")


# Makes a copy of a build the newest one, and waits until the editor uses it.
func swap_to(from: int, to: int) -> void:
	for file in ["tools_%d" + ENDING, "tools_%d.json", "game_%d.json"]:
		DirAccess.copy_absolute(BUILDS + file % from, BUILDS + file % to)
	write(BUILDS + "current", str(to))
	await swapped()


func swapped() -> void:
	if not await until(func(): return "tools_%d%s" % [current(), ENDING] in loaded(), 5.0):
		check(false, "build %d is loaded" % current())


func loaded() -> String:
	return GojoEditorPlugin.loaded_library()


func frames() -> int:
	return grid.get_meta("frames", 0)


func errors() -> Array:
	return GojoEditorPlugin.errors_in(GRID, FileAccess.get_file_as_string(GRID))


func shown(node: Node) -> Array:
	return node.get_property_list().filter(func(p): return p.usage & PROPERTY_USAGE_EDITOR and p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE).map(func(p): return str(p.name))


func current() -> int:
	return FileAccess.get_file_as_string(BUILDS + "current").to_int()


func save(path: String, text: String) -> void:
	write(path, text)


func write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func until(condition: Callable, seconds := 15.0) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000
	while Time.get_ticks_msec() < end:
		if await condition.call():
			return true
		await get_tree().process_frame
	return false


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FAILED: ", what)
