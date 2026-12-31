extends SceneTree
# Run by tests/godot/debug.py, which types the debugger's commands.


func _initialize() -> void:
	var node := Node2D.new()
	node.set_script(load("res://scripts/walker.mojo"))
	root.add_child.call_deferred(node)
	await process_frame
	await process_frame
	node.walk(3)
	print("AT ", node.position.x, " ", node.title)
	node.risky()
	print("THEN ", node.title)
	print("TEST DONE")
	quit()
