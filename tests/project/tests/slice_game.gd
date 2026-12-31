extends SceneTree
# The game half of tests/godot/slice.py: prints the player's position whenever it changes,
# and a line every half second to show that the game is running.


func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	var player: Sprite2D = main.get_node("Player")
	var last := INF
	var beat := 0
	while true:
		await process_frame
		if player.position.x != last:
			last = player.position.x
			print("x=%d" % last)
		if Time.get_ticks_msec() > beat:
			beat = Time.get_ticks_msec() + 500
			print("beat _time=%.2f" % player.get("_time"))
