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
	check(await until(func(): return "speed" in shown(player)), "then the Inspector shows speed: %s" % [shown(player)])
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
	check(await until(func(): return "lift" in shown(player)), "a new field appears by itself")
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
		var start := Time.get_ticks_usec()
		suggest(code, good + "        S")
		check(Time.get_ticks_usec() - start < 100000, "quickly: %.1f ms" % ((Time.get_ticks_usec() - start) / 1000.0))

	var output := []
	OS.execute("/usr/sbin/lsof", ["-a", "-p", str(OS.get_process_id()), "-d", "txt"], output)
	check("libgojo" in output[0] and not ".godot/gojo/build" in output[0], "the editor never loads a script library")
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
