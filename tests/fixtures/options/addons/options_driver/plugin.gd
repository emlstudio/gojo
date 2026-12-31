@tool
extends EditorPlugin
# Runs inside a real headless editor, on a scene whose scripts say how the Inspector shows their fields.

const ENEMY := "res://scripts/enemy.mojo"
const WANTED := [
	["Movement", TYPE_NIL, PROPERTY_HINT_NONE, "", PROPERTY_USAGE_GROUP],
	["speed", TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,500,10,suffix:px/s", PROPERTY_USAGE_EDITOR],
	["Kind", TYPE_NIL, PROPERTY_HINT_NONE, "", PROPERTY_USAGE_SUBGROUP],
	["kind", TYPE_INT, PROPERTY_HINT_ENUM, "Walker,Flyer", PROPERTY_USAGE_EDITOR],
	["Things", TYPE_NIL, PROPERTY_HINT_NONE, "", PROPERTY_USAGE_CATEGORY],
	["pictures", TYPE_ARRAY, PROPERTY_HINT_TYPE_STRING, "4/13:*.png", PROPERTY_USAGE_EDITOR],
	["loot", TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "Loot", PROPERTY_USAGE_EDITOR],
	["all_loot", TYPE_ARRAY, PROPERTY_HINT_TYPE_STRING, "24/17:Loot", PROPERTY_USAGE_EDITOR],
]


func _enter_tree() -> void:
	run.call_deferred()


func run() -> void:
	while EditorInterface.get_resource_filesystem().is_scanning():
		await get_tree().process_frame
	for i in 10:
		await get_tree().process_frame
	var classes := {}
	for c in ProjectSettings.get_global_class_list():
		classes[str(c["class"])] = c
	check(classes.has("Enemy") and classes.has("Loot") and not classes.has("Turret"), "global classes are known: %s" % [classes.keys()])
	if classes.has("Enemy"):
		var c: Dictionary = classes["Enemy"]
		check(c.base == &"Node2D" and c.path == ENEMY and c.icon == "res://enemy.svg" and c.language == &"Mojo", "with all about them: %s" % c)
		check(classes["Loot"].base == &"Resource", "also resources")
	check(load(ENEMY).get_global_name() == &"Enemy" and load(ENEMY).get_instance_base_type() == &"Node2D", "and the script says so too")

	EditorInterface.open_scene_from_path("res://options.tscn")
	var enemy := EditorInterface.get_edited_scene_root()
	var turret := enemy.get_node("Turret")
	check(listed(enemy) == WANTED, "an ordinary script's fields have their options:\n%s\n%s" % [listed(enemy), WANTED])
	check(listed(turret) == WANTED, "and a tool script's:\n%s" % [listed(turret)])
	check(enemy.get("speed") == 40.0 and enemy.get("stored") == 9 and turret.get("kind") == 1, "with their values")
	var loot := Resource.new()
	loot.set_script(load("res://scripts/loot.mojo"))
	loot.set("coins", 5)
	enemy.set("loot", loot)
	print("EXPECT_ERROR Parameter \"t\" is null")
	EditorInterface.save_scene()
	var saved := FileAccess.get_file_as_string("res://options.tscn")
	check("stored = 9" in saved and "speed = 40.0" in saved and "coins = 5" in saved and "kind = 1" in saved, "and they are saved")
	check(not "Movement" in saved, "without the headings")

	var text := FileAccess.get_file_as_string(ENEMY).replace("0, 500, 10", "0, 900, 10")
	var file := FileAccess.open(ENEMY, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	EditorInterface.get_resource_filesystem().scan()
	var end := Time.get_ticks_msec() + 15000
	while listed(enemy)[1][3] != "0,900,10,suffix:px/s" and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	check(listed(enemy)[1][3] == "0,900,10,suffix:px/s", "a changed option is shown: %s" % listed(enemy)[1][3])
	print("TEST DONE")
	get_tree().quit()


func listed(node: Node) -> Array:
	var out := []
	var usages := PROPERTY_USAGE_GROUP | PROPERTY_USAGE_SUBGROUP | PROPERTY_USAGE_CATEGORY
	var inside := false
	for p in node.get_property_list():
		inside = inside or p.name == "Movement"
		if inside and (p.usage & usages or p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.usage & PROPERTY_USAGE_EDITOR):
			out.append([str(p.name), p.type, p.hint, p.hint_string, p.usage & usages if p.usage & usages else PROPERTY_USAGE_EDITOR])
	return out


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FAILED: ", what)
