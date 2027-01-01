extends SceneTree
# Drives GojoBuilder the way the editor does.

const PLAYER := "res://scripts/player.mojo"
const CURRENT := "res://.godot/gojo/build/current"

var good := FileAccess.get_file_as_string(PLAYER)


func _initialize() -> void:
	var builder := GojoBuilder.new()
	check(builder.build_and_wait(), "a good script builds")
	check(current() == 1, "it is build 1")
	check(builder.get_errors().is_empty(), "without errors")
	check(builder.build_and_wait() and current() == 1, "nothing changed, so nothing is built")

	print("EXPECT_ERROR res://scripts/player.mojo:21:5: use of unknown declaration 'nope'")
	save(good + "\ndef unused():\n    nope()\n")
	check(not builder.build_and_wait(), "a mistake in unused code fails the build")
	var errors: Array = builder.get_errors()
	check(errors.size() == 1 and errors[0].path == "res://scripts/player.mojo" and errors[0].line == 21, "the error has its place: %s" % [errors])
	check(current() == 1, "the last good build stays current")
	print("EXPECT_ERROR res://scripts/player.mojo:21:5: use of unknown declaration 'nope'")
	check(not builder.build_and_wait(), "asking again fails again, and shows the error again")

	save(good + "\n# one\n")
	builder.poll()
	check(builder.is_building(), "poll starts a build")
	for text in ["two", "three", "four"]:
		save(good + "\n# %s\n" % text)
		builder.poll()
	await idle(builder)
	check(current() == 3, "three saves during a build make one more build: %d" % current())
	check("# four" in FileAccess.get_file_as_string("res://.godot/gojo/stage/game/scripts/player.mojo"), "with the latest text")

	print("EXPECT_ERROR res://my-player.mojo:1:1: file and folder names must be valid Mojo names")
	var odd := FileAccess.open("res://my-player.mojo", FileAccess.WRITE)
	odd.store_string(good)
	odd.close()
	check(builder.build_and_wait() and current() == 4, "a badly named file doesn't stop the others")
	DirAccess.remove_absolute("res://my-player.mojo")

	print("EXPECT_ERROR can't find Mojo at /nowhere/mojo. Install it with pixi")
	ProjectSettings.set_setting("gojo/toolchain/mojo_path", "/nowhere/mojo")
	save(good)
	check(not builder.build_and_wait(), "a missing compiler fails the build")
	check(builder.get_errors().size() == 1, "with one error")
	ProjectSettings.set_setting("gojo/toolchain/mojo_path", "")
	check(builder.build_and_wait(), "correcting the path is enough to build again")
	print("EXPECT_ERROR can't find Mojo at /nowhere/mojo. Install it with pixi")
	ProjectSettings.set_setting("gojo/toolchain/mojo_path", "/nowhere/mojo")
	await idle(builder)
	check(not builder.get_errors().is_empty(), "polling notices a changed path")
	ProjectSettings.set_setting("gojo/toolchain/mojo_path", "")
	await idle(builder)
	check(builder.get_errors().is_empty(), "and a corrected one")

	builder.set_breakpoints(true)
	check(builder.build_and_wait() and stops(), "with a breakpoint, the scripts are built so that they can stop")
	check(builder.build_to_export() and not stops(), "but not for an export")
	await idle(builder)
	check(stops(), "after which they can again")
	print("EXPECT_ERROR res://scripts/player.mojo:21:5: use of unknown declaration 'nope'")
	save(good + "\ndef unused():\n    nope()\n")
	check(not builder.build_and_wait(), "mistakes have the right line")
	save(good)
	builder.set_breakpoints(false)
	check(builder.build_and_wait() and not stops(), "without breakpoints they are as fast as before")

	var sums := FileAccess.open("res://scripts/sums.mojo", FileAccess.WRITE)
	sums.store_string("from godot import *\n\n\nstruct Sums(Script):\n    var node: Node\n\n    def sum(self, a: Float64, b: Float64, c: Float64) -> Float64:\n        return a * b + c\n")
	sums.close()
	check(builder.build_and_wait() and not await rounds_alike(), "Mojo multiplies and adds in one go, without rounding in between")
	var number := current()
	ProjectSettings.set_setting("gojo/toolchain/exact_rounding", true)
	await idle(builder)
	check(current() == number + 1 and await rounds_alike(), "but rounds as GDScript does with exact_rounding, which polling notices")
	ProjectSettings.set_setting("gojo/toolchain/exact_rounding", false)
	check(builder.build_and_wait() and not await rounds_alike(), "and not without it")
	summer.free()
	print("TEST DONE")
	quit()


var summer: Node


# In the newest build, which a game only looks for while it has scripts.
func rounds_alike() -> bool:
	if not summer:
		summer = Node.new()
		summer.set_script(load("res://scripts/sums.mojo"))
	await create_timer(0.3).timeout
	var a := 0.1
	return summer.call("sum", a, a, -0.01) == a * a + -0.01


func current() -> int:
	return FileAccess.get_file_as_string(CURRENT).to_int()


func stops() -> bool:
	return "gojo_here" in FileAccess.get_file_as_string("res://.godot/gojo/stage/game/scripts/player.mojo")


func save(text: String) -> void:
	var file := FileAccess.open(PLAYER, FileAccess.WRITE)
	file.store_string(text)
	file.close()


# Polls until no build is running and none is due.
func idle(builder: GojoBuilder) -> void:
	var quiet := 0
	while quiet < 60:
		await process_frame
		builder.poll()
		quiet = 0 if builder.is_building() else quiet + 1


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FAILED: ", what)
