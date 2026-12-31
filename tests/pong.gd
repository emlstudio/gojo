extends SceneTree
# Plays pong/, as fast as the computer can: run it with --fixed-fps 60.

const BALL := "res://scripts/ball.mojo"
const RECORD := "user://pong.json"
const MIDDLE := Vector2(576, 324)

var main: Node
var ball: Area2D
var left: Area2D
var right: Area2D


func _initialize() -> void:
	if not OS.get_user_data_dir().ends_with("Gojo test of pong"):
		print("FAILED: this would overwrite the record in ", OS.get_user_data_dir())
		quit()
		return
	DirAccess.remove_absolute(RECORD)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await steps(3)
	ball = main.get_node("Ball")
	left = main.get_node("Left")
	right = main.get_node("Right")
	await steps(20)
	check(ball.position == MIDDLE, "the ball waits in the middle")
	check(main.get_node("Court").get("dash") == 16.0, "on a court with a line down the middle")
	check(text("Message") != "", "and a message says what to do")
	check(text("Record") == "Wins 0, losses 0", "so does the record: %s" % text("Record"))
	await tap(KEY_SPACE)
	await steps(5)
	check(text("Record") == "", "which goes while playing")
	check(ball.position != MIDDLE and text("Message") == "", "Space serves")
	check(is_equal_approx(speed(), 400), "at 400: %s" % speed())

	place(Vector2(576, 30), Vector2(100, -400))
	await steps(6)
	check(ball.get("_velocity").y > 0 and ball.position.y >= 8, "the ball bounces off the top")
	place(Vector2(576, 620), Vector2(100, 400))
	await steps(6)
	check(ball.get("_velocity").y < 0 and ball.position.y <= 640, "and the bottom")

	ball.set("_pace", 400.0)
	await hit(0)
	check(ball.get("_velocity").x > 0 and absf(ball.get("_velocity").y) < 1, "the middle of a paddle sends it straight back: %s" % ball.get("_velocity"))
	check(is_equal_approx(speed(), 420), "1.05 times faster: %s" % speed())
	await hit(48)
	check(absf(rad_to_deg(ball.get("_velocity").angle()) - 60) < 1, "its end at 60 degrees: %s" % ball.get("_velocity"))
	for i in 60:
		await hit(0)
	check(is_equal_approx(speed(), 900), "it never gets faster than 900: %s" % speed())
	var missed := 0
	for i in 200:
		await hit(i % 101 - 50, i % 15)
		if ball.get("_velocity").x <= 0:
			missed += 1
	check(missed == 0, "and never goes through a paddle: %d of 200" % missed)

	place(Vector2(1000, 20), Vector2(900, 0))
	var label: Label = main.get_node("LeftScore")
	while label.text == "0":
		await physics_frame
	check(label.scale.x > 1.4 and label.scale.x <= 1.5, "a point makes the score jump: %s" % label.scale)
	await steps(9)
	check(label.scale.x > 1.0 and label.scale.x < 1.5, "and shrink: %s" % label.scale)
	await steps(11)
	check(label.scale == Vector2.ONE and main.get_node("RightScore").scale == Vector2.ONE, "back to its size within 0.3 s: %s" % label.scale)
	check(text("LeftScore") == "1" and text("RightScore") == "0", "leaving on the right is the player's point")
	check(ball.position == MIDDLE and speed() == 0, "and the ball is back in the middle")
	await tap(KEY_SPACE)
	place(Vector2(100, 20), Vector2(-900, 0))
	await steps(20)
	check(text("LeftScore") == "1" and text("RightScore") == "1", "leaving on the left is the computer's")

	var before := left.position.y
	key(KEY_W, true)
	await steps(6)
	check(absf(before - left.position.y - 45) < 8, "W moves the player up, at 450: %s" % (before - left.position.y))
	await steps(120)
	key(KEY_W, false)
	check(left.position.y == 48, "to the edge: %s" % left.position.y)
	key(KEY_DOWN, true)
	await steps(150)
	key(KEY_DOWN, false)
	check(left.position.y == 600, "and Down moves it to the other: %s" % left.position.y)
	await tap(KEY_SPACE)
	var fastest := 0.0
	var start := right.position.y
	for i in 60:
		place(Vector2(576, 640), Vector2(1, 0))
		var y := right.position.y
		await physics_frame
		fastest = maxf(fastest, absf(right.position.y - y))
	check(right.position.y > start + 100 and fastest <= 320.0 / 60 + 0.01, "the computer follows the ball, at 320: %s" % (fastest * 60))

	await tap(KEY_ESCAPE)
	var there := ball.position
	place(there, Vector2(300, 0))
	await steps(10)
	check(ball.position == there and text("Message") != "", "Esc pauses")
	await tap(KEY_ESCAPE)
	await steps(10)
	check(ball.position != there and text("Message") == "", "and goes on")

	var source := FileAccess.get_file_as_string(BALL)
	var file := FileAccess.open(BALL, FileAccess.WRITE)
	file.store_string(source.replace("1.05", "1.5"))
	file.close()
	check(source.contains("1.05") and GojoBuilder.new().build_and_wait(), "a changed ball builds")
	OS.delay_msec(150)
	await steps(3)
	check(text("LeftScore") == "1", "the score is kept")
	left.position.y = 324
	ball.set("_pace", 400.0)
	await hit(0)
	check(is_equal_approx(speed(), 600), "the new ball is in play, and a hit counts once: %s" % speed())

	for i in 10:
		await tap(KEY_SPACE)
		place(Vector2(1000, 20), Vector2(900, 0))
		await steps(20)
	check(text("LeftScore") == "11" and "win" in text("Message"), "11 points win: %s" % text("Message"))
	check(text("Record") == "Wins 1, losses 0", "and are counted: %s" % text("Record"))
	await tap(KEY_SPACE)
	check(text("LeftScore") == "0" and text("RightScore") == "0" and ball.position == MIDDLE, "Space starts over")
	await tap(KEY_SPACE)
	await steps(3)
	check(ball.position != MIDDLE, "and serves again")
	main.set("_right", 10)
	place(Vector2(100, 20), Vector2(-900, 0))
	await steps(20)
	check(text("Record") == "Wins 1, losses 1", "so are losses: %s" % text("Record"))
	check(await restarted() == "Wins 1, losses 1", "a new game remembers them: %s" % text("Record"))
	for damaged in ["{\"wins\": 3", "[1, 2]", "", "{\"wins\": \"many\"}"]:
		var broken := FileAccess.open(RECORD, FileAccess.WRITE)
		broken.store_string(damaged)
		broken.close()
		check(await restarted() == "Wins 0, losses 0", "a damaged record counts as none: %s" % damaged)
	main.free()
	DirAccess.remove_absolute(RECORD)
	print("TEST DONE")
	quit()


# The record that a fresh start of the game shows.
func restarted() -> String:
	main.free()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await steps(3)
	ball = main.get_node("Ball")
	return text("Record")


func text(node: String) -> String:
	return main.get_node(node).text if main.has_node(node) else "no such label"


func speed() -> float:
	return ball.get("_velocity").length()


func place(position: Vector2, velocity: Vector2) -> void:
	ball.position = position
	ball.set("_velocity", velocity)


# Sends the ball at the left paddle, `height` from its middle, at the speed it had.
func hit(height: float, back := 0) -> void:
	place(Vector2(100 + back, left.position.y + height), Vector2(-maxf(ball.get("_pace"), 400), 0))
	for i in 20:
		await physics_frame
		if ball.get("_velocity").x > 0:
			return


func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func tap(code: Key) -> void:
	key(code, true)
	key(code, false)
	await physics_frame


func steps(count: int) -> void:
	for i in count:
		await physics_frame


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FAILED: ", what)
