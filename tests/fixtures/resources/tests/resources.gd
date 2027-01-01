extends SceneTree
# Scripts on resources: what they keep alive, and how they are saved and loaded.

const FILE := "res://stats.tres"

var stats_script: Script = load("res://scripts/stats.mojo")


func _initialize() -> void:
	var stats := make(42)
	check(stats.get_reference_count() == 1, "a script doesn't keep its own resource: %d" % stats.get_reference_count())
	stats.title = "hi"
	stats.next = make(7)
	stats.bag = [stats.next]
	var got := []
	stats.changed.connect(func(): got.append("changed"))
	stats.connect("hurt", func(by): got.append(by))
	check(stats.damage(2) == 40 and got == [2, "changed"], "its methods and signals work: %s" % [got])
	check(ResourceSaver.save(stats, FILE) == OK, "it can be saved")
	var back := ResourceLoader.load(FILE, "", ResourceLoader.CACHE_MODE_IGNORE)
	check(back.health == 40 and back.title == "hi" and back.next.health == 7 and back.bag == [back.next], "and loaded, with what is in it")
	var copy := back.duplicate(true)
	check(copy.health == 40 and copy.next != back.next and copy.next.health == 7, "and copied")

	ResourceLoader.load_threaded_request(FILE, "", false, ResourceLoader.CACHE_MODE_IGNORE)
	while ResourceLoader.load_threaded_get_status(FILE) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await process_frame
	var threaded := ResourceLoader.load_threaded_get(FILE)
	check(threaded.has_method("damage") and threaded.damage(1) == 39, "on another thread too")
	check(threaded.next.health == 7 and threaded.bag == [threaded.next], "with what is in it")
	var thread := Thread.new()
	thread.start(func():
		var made := make(5)
		return [made, made.health])
	var made: Array = thread.wait_to_finish()
	check(made[1] == 5 and made[0].health == 5 and made[0].title == "none" and made[0].damage(1) == 4, "or made there: %s" % [made[1]])

	var hero := Node.new()
	hero.set_script(load("res://scripts/hero.mojo"))
	root.add_child(hero)
	var before := objects()
	hero.take(FILE)
	check(objects() == before + 2 and hero.hit() == 37, "another script keeps what it loads")
	var held: Resource = hero.stats
	check(hero.same(held) and held.get_reference_count() == 2, "once: %d" % held.get_reference_count())
	var id := held.get_instance_id()
	hero.keep_self_of(held)
	hero.stats = null
	held = null
	check(is_instance_id_valid(id), "a copy of a script's own resource keeps it")
	hero.drop()
	check(not is_instance_id_valid(id) and objects() == before, "until it goes")

	hero.take(FILE)
	hero.stats.connect("hurt", func(_by): hero.stats = null)
	check(hero.hit() == 37 and objects() == before, "a resource that is let go while its method runs goes after that")

	before = objects()
	for i in 1000:
		make(i).damage(1)
	check(objects() == before, "nothing is left behind: %d" % (objects() - before))
	hero.free()
	print("TEST DONE")
	quit()


func make(health: int) -> Resource:
	var stats := Resource.new()
	stats.set_script(stats_script)
	stats.set("health", health)
	return stats


func objects() -> int:
	return int(Performance.get_monitor(Performance.OBJECT_COUNT))


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FAILED: ", what)
