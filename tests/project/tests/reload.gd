extends SceneTree
# Builds 1 to 4 are tests/fixtures/reload's a, b, renamed and gone. Build 5 is not a library.

const CURRENT := "res://.godot/gojo/build/current"


var waits: Array[int] = []


func _initialize() -> void:
	var players: Array[Sprite2D] = []
	for i in 50:
		var p := Sprite2D.new()
		p.set_script(load("res://scripts/player.mojo"))
		p.set("speed", float(i))
		p.set("title", "gull %d" % i)
		root.add_child(p)
		players.append(p)
	var enemy := Node2D.new()
	enemy.set_script(load("res://scripts/enemy.mojo"))
	root.add_child(enemy)
	await frames(3)
	check(players[0].position.x == 1.0, "build 1 runs")

	var late := 0
	var lost := 0
	for swap in 100:
		var time: float = players[7].get("_time")
		var build := 2 if swap % 2 == 0 else 1
		if not await switched(build, players[0], float(build)):
			late += 1
		for i in 50:
			if players[i].get("speed") != float(i) or players[i].get("title") != "gull %d" % i:
				lost += 1
		if players[7].get("_time") <= time:
			lost += 1
	waits.sort()
	print("swap waits in ms: median %d, 98th %d, worst %d" % [waits[50], waits[97], waits[-1]])
	check(late == 0, "100 swaps all take effect within 2 s: %d late" % late)
	check(waits[50] <= 150, "a swap usually takes effect by the next 100 ms check")
	check(lost == 0, "fields carry over: %d lost" % lost)
	check(players.all(func(p): return p.get("_readies") == 1), "ready ran once per node")

	var before: float = players[7].get("_time")
	await switched(3, players[0], 3.0)
	check(players[7].get("pace") == 7.0, "a renamed field takes its default")
	check(str(players[7].get("title")) == "3", "a retyped field takes its default")
	check(players[7].get("speed") == null, "the old field is gone")
	check(players[7].get("_time") > before, "other fields still carry over")

	print("EXPECT_ERROR scripts/enemy.mojo")
	await switched(4, players[0], 4.0)
	var stopped := enemy.position.x
	await frames(5)
	check(enemy.position.x == stopped, "nodes of a removed script stop")
	enemy.position.y = 50.0
	check(enemy.position.y == 50.0, "their own properties still work")
	players[0].position.x = 0
	await frames(2)
	check(players[0].position.x == 4.0, "other scripts keep running")
	await switched(1, players[0], 1.0)
	await frames(2)
	check(enemy.position.x > stopped, "they run again when the script returns")

	print("EXPECT_ERROR game_5")
	write(5)
	await create_timer(0.5).timeout
	players[0].position.x = 0
	await frames(2)
	check(players[0].position.x == 1.0, "a bad library leaves the old code running")
	write(1)

	var quitters := []
	for i in 100:
		var q := Node2D.new()
		q.set_script(load("res://scripts/quitter.mojo"))
		root.add_child(q)
		quitters.append(q)
	await frames(5)
	check(quitters.all(func(q): return not is_instance_valid(q)), "a node can free itself in process")

	for p in players:
		p.free()
	enemy.free()
	print("TEST DONE")
	quit()


func write(build: int) -> void:
	var file := FileAccess.open(CURRENT, FileAccess.WRITE)
	file.store_string(str(build))


# Switches builds and waits for the node to show the new build's position.
func switched(build: int, node: Node2D, x: float) -> bool:
	write(build)
	var start := Time.get_ticks_msec()
	while node.position.x != x:
		if Time.get_ticks_msec() - start > 2000:
			return false
		await process_frame
	waits.append(Time.get_ticks_msec() - start)
	return true


func frames(count: int) -> void:
	for i in count:
		await process_frame


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FAILED: ", what)
