@tool
extends EditorPlugin
# Runs inside a real headless editor. The project starts with no .godot/gojo, like a fresh clone.

const PLAYER := "res://scripts/player.mojo"
const CURRENT := "res://.godot/gojo/build/current"

var good := FileAccess.get_file_as_string(PLAYER)


func _enter_tree() -> void:
	run.call_deferred()


func run() -> void:
	EditorInterface.open_scene_from_path("res://main.tscn")
	var player := open_player()
	check(player.get("speed") == 3.0, "before the first build, the scene's values are kept: %s" % player.get("speed"))
	check(await until(func(): return current() == 1), "opening the project builds it")
	check(await until(func(): return "speed" in shown(player) and player.get_script().get_property_default_value("speed") != null), "then the Inspector shows speed: %s" % [shown(player)])
	check(not "_time" in shown(player), "but not _time")
	check(player.get("speed") == 3.0, "with the scene's value")
	check(player.get_script().get_property_default_value("speed") == 5.0, "and the script's default")

	player.set("speed", 9.0)
	print("EXPECT_ERROR Parameter \"t\" is null")  # headless Godot can't draw the scene's thumbnail
	EditorInterface.save_scene()
	check("speed = 9.0" in FileAccess.get_file_as_string("res://main.tscn"), "saving writes the new value")
	EditorInterface.reload_scene_from_path("res://main.tscn")
	player = open_player()
	check(player.get("speed") == 9.0, "reloading the scene keeps it")

	save(good.replace("    var _time: Float64\n", "    var lift: Float64\n    var _time: Float64\n").replace("        self._time = 0.0\n", "        self.lift = 0.5\n        self._time = 0.0\n"))
	check(await until(func(): return "lift" in shown(player) and player.get("lift") != null), "a new field appears by itself")
	check(player.get("lift") == 0.5, "with its default")
	check(player.get("speed") == 9.0, "and speed is kept")

	print("EXPECT_ERROR res://scripts/player.mojo:21:5: use of unknown declaration 'nope'")
	save(good + "\ndef unused():\n    nope()\n")
	await until(func(): return not validate_ok(), 6.0)
	check("lift" in shown(player) and player.get("speed") == 9.0, "a failed build changes no fields")
	check(not validate_ok(), "and marks the script")

	check(await until(has_flame, 2.0), "Mojo has its own icon")
	EditorInterface.get_editor_theme().clear_icon("GojoScript", "EditorIcons")  # as when Godot rebuilds its theme
	check(await until(has_flame, 2.0), "which comes back after the theme changes")

	EditorInterface.edit_resource(load(PLAYER))
	await get_tree().process_frame
	var page := EditorInterface.get_script_editor().get_current_editor()
	await until(func(): return not methods().is_empty(), 5.0)
	var written := []
	for line in FileAccess.get_file_as_string(PLAYER).split("\n"):
		if line.strip_edges().begins_with("def "):
			written.append(line.strip_edges().substr(4).get_slice("(", 0))
	written.erase("unused")  # the code doesn't build now, and until it does Godot keeps the list from before
	check(not written.is_empty() and methods() == written, "the list beside the code has the script's methods: %s, not %s" % [methods(), written])
	var code: CodeEdit = page.get_base_editor() if page else null
	check(code != null, "a script opens in the Script tab")
	if code:
		var highlighter := code.syntax_highlighter as EditorSyntaxHighlighter
		check(highlighter != null and highlighter.get_class() == "GojoHighlighter", "coloured as Mojo without being asked")
		code.text = "struct A:\n    \"\"\"One\n    if\n    \"\"\"\n    if\n"
		var string_color = EditorInterface.get_editor_settings().get_setting("text_editor/theme/highlighting/string_color")
		var in_string := highlighter.get_line_syntax_highlighting(2)
		check(in_string.size() == 1 and in_string.values()[0].color == string_color, "a long string is one colour: %s" % in_string)
		check(highlighter.get_line_syntax_highlighting(4).values()[0].color != string_color, "and ends where it should")
		code.text = code.text.replace("One", "One\"\"\"")
		check(highlighter.get_line_syntax_highlighting(2).values()[0].color != string_color, "and follows edits")

		var offered := suggest(code, good + "        self.node.set_pos")
		check("set_position(" in offered, "typing self.node.set_pos suggests set_position: %s" % [offered.slice(0, 5)])
		check("speed" in suggest(code, good + "        self."), "and self. suggests the script's own fields")
		check("split(" in suggest(code, good + "        var é = \"é\"\n        é."), "with letters outside English too")
		check("PlayerNode" in suggest(code, "from game.nodes import "), "the scripts themselves can be imported")
		var start := Time.get_ticks_usec()
		suggest(code, good + "        S")
		check(Time.get_ticks_usec() - start < 100000, "quickly: %.1f ms" % ((Time.get_ticks_usec() - start) / 1000.0))

	print("EXPECT_ERROR Parameter \"t\" is null")
	save(good.replace("    var _time: Float64\n", "    var _time: Float64\n    var hit: Signal[Node2D, Int]\n").replace("        self._time = 0.0\n", "        self._time = 0.0\n        self.hit = Signal[Node2D, Int]()\n") + "\n    def on_hit(mut self, by: Node2D, power: Int):\n        pass\n")
	check(await until(func(): return player.has_signal("hit")), "a script's signals are there to connect in the editor")
	var script: Script = player.get_script()
	var hit: Dictionary = script.get_script_signal_list()[0]
	check(hit.args.size() == 2 and hit.args[0].class_name == &"Node2D" and hit.args[1].type == TYPE_INT, "with their arguments: %s" % hit)
	var handlers := script.get_script_method_list().filter(func(m): return m.name == "on_hit")
	check(handlers.size() == 1 and handlers[0].args.size() == 2, "and so are its methods")
	check(player.has_method("on_hit"), "which the node has")
	player.connect("hit", Callable(player, "on_hit"), CONNECT_PERSIST)
	EditorInterface.save_scene()
	check('[connection signal="hit" from="Player" to="Player" method="on_hit"]' in FileAccess.get_file_as_string("res://main.tscn"), "a connection is saved")
	print("EXPECT_ERROR Parameter \"t\" is null")
	save(good.replace("    var _time: Float64\n", "    var _time: Float64\n    var label: Label\n    var skin: Texture2D\n    var made: PackedScene\n    var tween: Tween\n").replace("        self._time = 0.0\n", "        self._time = 0.0\n        self.label = Label()\n        self.skin = Texture2D()\n        self.made = PackedScene()\n        self.tween = Tween()\n"))
	check(await until(func(): return "made" in shown(player)), "fields for objects appear: %s" % [shown(player)])
	var hints := {}
	for p in player.get_property_list():
		hints[p.name] = [p.hint, p.hint_string]
	check(hints.label == [PROPERTY_HINT_NODE_TYPE, "Label"], "a node field offers nodes: %s" % [hints.label])
	check(hints.skin == [PROPERTY_HINT_RESOURCE_TYPE, "Texture2D"] and hints.made == [PROPERTY_HINT_RESOURCE_TYPE, "PackedScene"], "the others files")
	check(not "node" in shown(player) and not "tween" in shown(player), "and what the Inspector can't choose isn't shown")
	var title := Label.new()
	title.name = "Title"
	EditorInterface.get_edited_scene_root().add_child(title)
	title.owner = EditorInterface.get_edited_scene_root()
	player.set("label", title)
	player.set("skin", GradientTexture2D.new())
	EditorInterface.save_scene()
	check('label = NodePath("../Title")' in FileAccess.get_file_as_string("res://main.tscn"), "a chosen node is saved as its path")
	EditorInterface.reload_scene_from_path("res://main.tscn")
	player = open_player()
	check(player.get("label") == player.get_node("../Title") and player.get("skin") is GradientTexture2D, "and is there when the scene is opened again")

	print("EXPECT_ERROR Parameter \"t\" is null")
	save(good.replace("    var _time: Float64\n", "    var _time: Float64\n    var friends: List[Label]\n    var skins: List[Texture2D]\n    var numbers: List[Int]\n    var rows: List[List[Int]]\n    var tweens: List[Tween]\n    var stats: Dictionary\n    var tint: Color\n").replace("        self._time = 0.0\n", "        self._time = 0.0\n        self.friends = List[Label]()\n        self.skins = List[Texture2D]()\n        self.numbers = [1, 2]\n        self.rows = List[List[Int]]()\n        self.tweens = List[Tween]()\n        self.stats = Dictionary()\n        self.tint = Color(1, 0, 0, 1)\n"))
	check(await until(func(): return "friends" in shown(player) and player.get("tint") == Color.RED), "fields for lists appear: %s" % [shown(player)])
	for p in player.get_property_list():
		hints[p.name] = [p.type, p.hint, p.hint_string]
	check(hints.friends == [TYPE_ARRAY, PROPERTY_HINT_TYPE_STRING, "%d/%d:Label" % [TYPE_OBJECT, PROPERTY_HINT_NODE_TYPE]], "offering nodes: %s" % [hints.friends])
	check(hints.skins == [TYPE_ARRAY, PROPERTY_HINT_TYPE_STRING, "%d/%d:Texture2D" % [TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE]], "or files: %s" % [hints.skins])
	check(hints.numbers == [TYPE_ARRAY, PROPERTY_HINT_TYPE_STRING, "%d:" % TYPE_INT], "or numbers: %s" % [hints.numbers])
	check(hints.rows == [TYPE_ARRAY, PROPERTY_HINT_TYPE_STRING, "%d:%d:" % [TYPE_ARRAY, TYPE_INT]], "or lists: %s" % [hints.rows])
	check(hints.stats[0] == TYPE_DICTIONARY and hints.tint[0] == TYPE_COLOR and player.get("tint") == Color.RED, "dictionaries and colours show too")
	check(not "tweens" in shown(player), "and a list of what can't be chosen doesn't")
	EditorInterface.save_scene()
	check(not "numbers = " in FileAccess.get_file_as_string("res://main.tscn"), "a default isn't saved")
	var friends: Array[Label] = [player.get_node("../Title")]
	player.set("friends", friends)
	var numbers: Array[int] = [1, 2, 3]
	player.set("numbers", numbers)
	player.set("stats", { "hp": 3 })
	check(player.get_script().get_property_default_value("numbers") == [1, 2], "changing a list leaves its default alone")
	print("EXPECT_ERROR Parameter \"t\" is null")
	EditorInterface.save_scene()
	EditorInterface.reload_scene_from_path("res://main.tscn")
	player = open_player()
	check(player.get("friends") == [player.get_node("../Title")] and player.get("numbers") == [1, 2, 3] and player.get("stats") == { "hp": 3 }, "they are saved with the scene: %s %s %s" % [player.get("friends"), player.get("numbers"), player.get("stats")])

	var args := PackedStringArray(["area:Area2D", "from:int", "name:StringName", "x:float", "on:bool"])
	var made := "def on_x(mut self, area: Area2D, from_: Int, name: String, x: Float64, on: Bool):"
	check(GojoLanguage.make_handler("on_x", args, good) == "    %s\n        pass\n" % made, "Connect writes a method: %s" % GojoLanguage.make_handler("on_x", args, good))
	check(GojoLanguage.make_handler("on_x", args, "struct A(Script):\n\tvar node: Node\n") == "\t%s\n\t\tpass\n" % made, "indented like the file")
	check(GojoLanguage.find_function("process", "struct A(Script):\n    var node: Node\n\n    def process(mut self, delta: Float64):\n        pass\n") == 4, "or finds the one there is")
	check(GojoLanguage.find_function("process", good.replace("def process", "def other")) == -1, "if there is one")

	var output := []
	if OS.get_name() == "macOS":
		OS.execute("/usr/sbin/lsof", ["-a", "-p", str(OS.get_process_id()), "-d", "txt"], output)
	else:
		OS.execute("cat", ["/proc/%d/maps" % OS.get_process_id()], output)
	check("libgojo" in output[0] and not ".godot/gojo/build" in output[0], "the editor never loads a script library")
	await indents()
	print("TEST DONE")
	get_tree().quit()


# Whether the script editor would show the script without errors.
func validate_ok() -> bool:
	return GojoEditorPlugin.errors_in(PLAYER, FileAccess.get_file_as_string(PLAYER)).is_empty()


# What the script editor offers with the caret at the end of some text.
func suggest(code: CodeEdit, text: String) -> Array:
	code.cancel_code_completion()
	code.text = text
	code.set_caret_line(code.get_line_count() - 1)
	code.set_caret_column(code.get_line(code.get_line_count() - 1).length())
	code.request_code_completion(true)
	return code.get_code_completion_options().map(func(o): return o.insert_text)


func has_flame() -> bool:
	var theme := EditorInterface.get_editor_theme()
	if not theme.has_icon("GojoScript", "EditorIcons"):
		return false
	var image := theme.get_icon("GojoScript", "EditorIcons").get_image()
	var middle := image.get_pixel(image.get_width() / 2, image.get_height() / 2)
	return image.get_width() == roundi(16 * EditorInterface.get_editor_scale()) and middle.a > 0.9 and middle.r > 0.9 and image.get_pixel(0, 0).a == 0.0


# What Filter Methods filters.
func methods() -> Array:
	for list: ItemList in EditorInterface.get_script_editor().find_children("*", "ItemList", true, false):
		var names := range(list.item_count).map(func(i): return list.get_item_text(i))
		if "ready" in names or "process" in names or "physics_process" in names:
			return names
	return []


func open_player() -> Node:
	return EditorInterface.get_edited_scene_root().get_node("Player")


func shown(node: Node) -> Array:
	return node.get_property_list().filter(func(p): return p.usage & PROPERTY_USAGE_EDITOR and p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE).map(func(p): return str(p.name))


func current() -> int:
	return FileAccess.get_file_as_string(CURRENT).to_int() if FileAccess.file_exists(CURRENT) else 0


func save(text: String) -> void:
	var file := FileAccess.open(PLAYER, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func until(condition: Callable, seconds := 15.0) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000
	while Time.get_ticks_msec() < end:
		if condition.call():
			return true
		await get_tree().process_frame
	return false


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FAILED: ", what)


# When it saves, Godot changes the indents of every open script to tabs, or what its settings say, but
# not those of text in """. Mojo takes only one kind.
func indents() -> void:
	var editor := EditorInterface.get_script_editor()
	var text := "struct Words:\n    \"\"\"What it is for.\"\"\"\n\n    var x: Int\n\n    def a(self):\n        \"\"\"What it does.\"\"\"\n        pass\n"
	var pages := {}
	for path in ["res://scripts/one.mojo", "res://scripts/two.mojo"]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		EditorInterface.edit_script(load(path))
		await until(func(): return editor.get_current_script() and editor.get_current_script().resource_path == path)
		pages[path] = editor.get_current_editor().get_base_editor()
	for tabs in [true, false]:
		for code: CodeEdit in pages.values():
			code.indent_use_spaces = not tabs  # not in the settings, which are those of whoever runs this
		editor.save_all_scripts()
		var wanted := text.replace("    ", "\t") if tabs else text
		for path in pages:
			var saved := FileAccess.get_file_as_string(path)
			check(saved == wanted, "saving gives %s one kind of indents: %s" % [path, saved.c_escape()])
			check(pages[path].text == wanted, "also in the script editor: %s" % pages[path].text.c_escape())
			check(pages[path].get_version() == pages[path].get_saved_version(), "which has nothing left to save")
