@tool
extends EditorPlugin
# Sets a breakpoint in the script editor and plays the game, in a real headless editor. The game is
# headless too, because of main_run_args in the project's settings.

const WALKER := "res://scripts/walker.mojo"
const CURRENT := "res://.godot/gojo/build/current"
const STAGED := "res://.godot/gojo/stage/game/scripts/walker.mojo"

var debugger := EditorDebuggerPlugin.new()


func _enter_tree() -> void:
	add_debugger_plugin(debugger)
	run.call_deferred()


func _exit_tree() -> void:
	remove_debugger_plugin(debugger)


func run() -> void:
	check("--headless" in ProjectSettings.get_setting("editor/run/main_run_args"), "the game opens no window")
	check(await until(func(): return current() > 0 and settled()), "the project is built")
	check(not stops(), "without calls for breakpoints")
	var code := await open()
	var line := Array(code.text.split("\n")).find_custom(func(text): return text.ends_with("# LOOP"))
	var before := current()
	code.set_line_as_breakpoint(line, true)
	check(await until(func(): return current() > before), "setting a breakpoint builds the scripts again")
	check(stops(), "with them")

	EditorInterface.play_main_scene()
	var session := debugger.get_session(0)
	check(await until(func(): return session.is_breaked()), "the game stops there")
	check(await until(func(): return "walker.mojo:%d" % (line + 1) in shown()), "the editor shows where: %s" % shown())
	check(await until(func(): return members().get("Members/steps") == 0), "and the script's fields: %s" % members())
	check(members().get("Members/title") == "walking", "as they are now: %s" % members())
	check("Members/self" in members(), "and its node")
	check(EditorInterface.get_script_editor().get_current_script().resource_path == WALKER, "in the script")
	session.send_message("next", [])
	check(await until(func(): return members().get("Members/steps") == 1), "Step Over runs a line: %s" % members())
	code.set_line_as_breakpoint(line, false)
	session.send_message("continue", [])
	check(await until(func(): return not EditorInterface.is_playing_scene()), "Continue goes on to the end")

	check(await until(func(): return not stops() and settled()), "without breakpoints the scripts are as fast as before")
	print("EXPECT_ERROR were leaked at exit")  # Godot's debugger does that, with GDScript too
	print("TEST DONE")
	get_tree().quit()


func open() -> CodeEdit:
	EditorInterface.edit_script(load(WALKER))
	var editor := EditorInterface.get_script_editor()
	await until(func(): return editor.get_current_script() and editor.get_current_script().resource_path == WALKER)
	return editor.get_current_editor().get_base_editor()


func current() -> int:
	return int(FileAccess.get_file_as_string(CURRENT)) if FileAccess.file_exists(CURRENT) else 0


func stops() -> bool:
	return "gojo_here" in FileAccess.get_file_as_string(STAGED)


var seen := 0
var since := 0


# Whether the newest build has been that for a second.
func settled() -> bool:
	if current() != seen:
		seen = current()
		since = Time.get_ticks_msec()
	return Time.get_ticks_msec() - since > 1000


# The texts in the debugger's lists.
func shown() -> String:
	var found := ""
	for tree: Tree in EditorInterface.get_base_control().find_children("*", "Tree", true, false):
		var item := tree.get_root()
		while item:
			if "walker.mojo" in item.get_text(0):
				found += item.get_text(0) + "\n"
			item = item.get_next_in_tree()
	return found


# The variables in the debugger.
func members() -> Dictionary:
	var found := {}
	for inspector: EditorInspector in EditorInterface.get_base_control().find_children("*", "EditorInspector", true, false):
		var object := inspector.get_edited_object()
		if object:
			for p in object.get_property_list():
				if p.name.begins_with("Members/"):
					found[p.name] = object.get(p.name)
	return found


func until(done: Callable, seconds := 12.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if done.call():
			return true
		await get_tree().create_timer(0.05).timeout
	return done.call()


func check(ok: bool, what: String) -> void:
	print(("ok: " if ok else "FAILED: ") + what)
