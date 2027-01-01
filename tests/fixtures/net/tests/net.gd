extends SceneTree
# One of two games that talk to each other, started by tests/godot/net.py: -- server|client <port>

var peer := Node.new()


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	peer.name = "Peer"
	peer.set_script(load("res://scripts/peer.mojo"))
	root.add_child.call_deferred(peer)
	await process_frame
	await process_frame
	var port := int(args[1])
	check(peer.call("host" if args[0] == "server" else "join", port) == OK, "the connection is made")
	await call(args[0])
	print("LOG ", peer.get("log"))
	print("TEST DONE")
	quit()


func server() -> void:
	print("EXPECT_ERROR RPC 'order' is not allowed on node /root/Peer from")
	check(await until(func(): return "bye" in log_text()), "the client's last call arrives")
	var id := str(root.multiplayer.get_peers()[0])
	check("heard 7 é 2.0 from %s " % id in log_text(), "with what was sent and who sent it: %s" % log_text())
	check("whisper from %s " % id in log_text(), "and without arguments")
	check(not "ordered" in log_text(), "but only the server may order")
	peer.rpc("bye")
	await create_timer(0.5).timeout


func client() -> void:
	check(await until(func(): return root.multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED), "it connects")
	peer.call("shout")
	check(log_text() == "shouted heard 7 é 2.0 from me ", "call_local calls it here too, when the script is done, and knows who: %s" % log_text())
	check(await until(func(): return "ordered" in log_text()), "the server calls back")
	check(log_text().ends_with("ordered 3 by server "), "with a list: %s" % log_text())
	check(not "whisper" in log_text(), "without call_local it isn't called here")
	peer.rpc("order", [1])
	print("EXPECT_ERROR Unable to get the RPC configuration for the function \"secret\"")
	peer.rpc("secret")
	# The first is unreliable, so it may get lost.
	check(await until(func(): peer.rpc("bye"); return "bye" in log_text()), "each option of @rpc works: %s" % log_text())


func log_text() -> String:
	return str(peer.get("log"))


func until(done: Callable, seconds := 10.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if done.call():
			return true
		await create_timer(0.05).timeout
	return done.call()


func check(ok: bool, what: String) -> void:
	print(("ok: " if ok else "FAILED: ") + what)
