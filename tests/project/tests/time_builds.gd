extends SceneTree
# Not a pass-or-fail test: prints how long saves take to become the current build.


func _initialize() -> void:
	var player := "res://scripts/player.mojo"
	var good := FileAccess.get_file_as_string(player)
	var builder := GojoBuilder.new()
	builder.build_and_wait()
	var times := []
	for i in 10:
		await create_timer(0.1 + 0.05 * i).timeout  # land anywhere between two polls
		var before := FileAccess.get_file_as_string("res://.godot/gojo/build/current")
		var file := FileAccess.open(player, FileAccess.WRITE)
		file.store_string(good.replace("self._time += delta", "self._time += delta * %d" % (i + 2)))
		file.close()
		var start := Time.get_ticks_msec()
		while FileAccess.get_file_as_string("res://.godot/gojo/build/current") == before:
			builder.poll()
			await process_frame
		times.append(Time.get_ticks_msec() - start)
	times.sort()
	print("save to built, ms: median %d, worst %d %s" % [times[5], times[-1], times])
	print("TEST DONE")
	quit()
