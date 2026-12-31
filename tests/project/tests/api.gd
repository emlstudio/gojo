extends SceneTree


func _initialize() -> void:
	var probe := Node2D.new()
	probe.name = "Probe"
	probe.set_script(load("res://scripts/probe.mojo"))
	print("EXPECT_ERROR Node.get_name called on a freed object")
	root.add_child(probe)
	await process_frame
	check(probe.position == Vector2(6, 8), "sets and reads position: %s" % probe.position)
	check(probe.get_child(0).name == "Möwe 🌊", "text goes both ways: %s" % probe.get_child(0).name)
	check(probe.get("kids") == 1, "adds a child")
	check(probe.get("kid_is_sprite") and not probe.get("kid_is_timer"), "cast tells classes apart")
	check(probe.get("ticks") == 60, "calls a singleton")
	check(probe.get("path") == "/root/Probe", "NodePath comes back as text: %s" % probe.get("path"))
	check(probe.get("refs_before") == 1 and probe.get("refs_after") == 1, "1000 copies leave the reference count alone: %s, %s" % [probe.get("refs_before"), probe.get("refs_after")])
	check(probe.get("nearest") == INF, "a field can default to infinity")
	check(probe.get("bounds") == Vector2(-INF, 1), "in a vector too")
	check(probe.get("odd") == "bell \u0007 end", "and to text with odd characters")

	var spin := Node3D.new()
	spin.set_script(load("res://scripts/spin.mojo"))
	root.add_child(spin)
	check(spin.transform.basis.is_equal_approx(Basis(Vector3.UP, PI / 2)), "a basis made from its axes is the same basis: %s" % spin.transform.basis)
	check(spin.get("x_axis").is_equal_approx(Vector2(0, -1)), "basis.x() is Godot's basis.x: %s" % spin.get("x_axis"))
	check(spin.get_child(0).transform == Transform3D.IDENTITY, "an empty transform is the identity")
	spin.free()

	for i in 6:
		await process_frame
	check(probe.get_child_count() == 0, "free works")
	check(probe.get("name") == "", "a call on a freed node returns the default")

	var vanishers := []
	for i in 50:
		var v := Node2D.new()
		v.set_script(load("res://scripts/vanish.mojo"))
		root.add_child(v)  # this emits visibility_changed too, so connect afterwards
		v.visibility_changed.connect(func(): v.set_script(null))
		vanishers.append(v)
	await process_frame
	await process_frame
	check(vanishers.all(func(v): return v.get_script() == null and v.position.x == 2.0), "a script can lose its node while it runs")
	for v in vanishers:
		v.free()
	probe.free()
	print("TEST DONE")
	quit()


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FAILED: ", what)
