extends SceneTree
# Gojo's vectors against Godot's own. Each line of maths is written in both languages.

var failed := 0


func _initialize() -> void:
	var node := Node.new()
	node.set_script(load("res://scripts/vectors.mojo"))
	root.add_child(node)
	await process_frame
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var some2 := [Vector2(), Vector2(1, 0), Vector2(0, -2), Vector2(2.5, -2.5), Vector2(-0.5, 1.5)]
	var some3 := [Vector3(), Vector3(1, 0, 0), Vector3(0, -2, 0), Vector3(2.5, -2.5, 0.5), Vector3(-0.5, 1.5, -1.5)]
	for i in 15:
		some2.append(Vector2(random.randf_range(-9, 9), random.randf_range(-9, 9)))
		some3.append(Vector3(random.randf_range(-9, 9), random.randf_range(-9, 9), random.randf_range(-9, 9)))
	for a in some2:
		for b in some2:
			var n: Vector2 = Vector2(0.6, 0.8)
			try2(node, a, b, Vector2(-1, -2), Vector2(3, 1), n, random.randf())
	for a in some3:
		for b in some3:
			try3(node, a, b, Vector3(-1, -2, -3), Vector3(3, 1, 2), Vector3(0.6, 0, 0.8), random.randf())
	for x in range(-4, 5):
		for y in range(-7, 8, 2):
			for b: Vector2i in [Vector2i(2, -3), Vector2i(-5, 1), Vector2i(x if x else 1, y), Vector2i(7, 7)]:
				try2i(node, Vector2i(x, y), b, Vector2i(-2, -1), Vector2i(3, 4))
	print("ok: " if failed == 0 else "FAILED: ", "vectors give what Godot's give, except in ", failed)
	print("TEST DONE")
	quit()


func try2(node: Node, a: Vector2, b: Vector2, c: Vector2, d: Vector2, n: Vector2, w: float) -> void:
	compare("floats2 %s %s %s" % [a, b, w], node.floats2(a, b, c, d, n, w), [
		["a.angle()", a.angle()],
		["a.length()", a.length()],
		["a.length_squared()", a.length_squared()],
		["a.aspect()", a.aspect()],
		["a.angle_to(b)", a.angle_to(b)],
		["a.angle_to_point(b)", a.angle_to_point(b)],
		["a.distance_to(b)", a.distance_to(b)],
		["a.distance_squared_to(b)", a.distance_squared_to(b)],
		["a.dot(b)", a.dot(b)],
		["a.cross(b)", a.cross(b)],
	])
	compare("vectors2 %s %s %s" % [a, b, w], node.vectors2(a, b, c, d, n, w), [
		["a.normalized()", a.normalized()],
		["a.direction_to(b)", a.direction_to(b)],
		["a.limit_length()", a.limit_length()],
		["a.limit_length(2.5)", a.limit_length(2.5)],
		["a.posmod(1.5)", a.posmod(1.5)],
		["a.posmod(-1.5)", a.posmod(-1.5)],
		["a.posmodv(b)", a.posmodv(b)],
		["a.project(b)", a.project(b)],
		["a.lerp(b,w)", a.lerp(b, w)],
		["a.slerp(b,w)", a.slerp(b, w)],
		["a.cubic_interpolate(b,c,d,w)", a.cubic_interpolate(b, c, d, w)],
		["a.cubic_interpolate_in_time(b,c,d,w,0.7,-0.4,1.6)", a.cubic_interpolate_in_time(b, c, d, w, 0.7, -0.4, 1.6)],
		["a.bezier_interpolate(b,c,d,w)", a.bezier_interpolate(b, c, d, w)],
		["a.bezier_derivative(b,c,d,w)", a.bezier_derivative(b, c, d, w)],
		["a.move_toward(b,0.3)", a.move_toward(b, 0.3)],
		["a.move_toward(b,1000)", a.move_toward(b, 1000)],
		["a.floor()", a.floor()],
		["a.ceil()", a.ceil()],
		["a.round()", a.round()],
		["a.slide(n)", a.slide(n)],
		["a.bounce(n)", a.bounce(n)],
		["a.reflect(n)", a.reflect(n)],
		["a.abs()", a.abs()],
		["a.sign()", a.sign()],
		["a.clamp(c,d)", a.clamp(c, d)],
		["a.clampf(-1,1.5)", a.clampf(-1, 1.5)],
		["a.snapped(b)", a.snapped(b)],
		["a.snappedf(0.25)", a.snappedf(0.25)],
		["a.min(b)", a.min(b)],
		["a.minf(0.5)", a.minf(0.5)],
		["a.max(b)", a.max(b)],
		["a.maxf(0.5)", a.maxf(0.5)],
		["a.rotated(w)", a.rotated(w)],
		["a.orthogonal()", a.orthogonal()],
		["a+b", a+b],
		["a-b", a-b],
		["a*b", a*b],
		["a/b", a/b],
		["a*w", a*w],
		["a/2", a/2],
		["a*3", a*3],
		["2.0*a", 2.0*a],
		["-a", -a],
		["Vector2.from_angle(w)", Vector2.from_angle(w)],
		["Vector2.ZERO", Vector2.ZERO],
		["Vector2.ONE", Vector2.ONE],
		["Vector2.INF", Vector2.INF],
		["Vector2.LEFT", Vector2.LEFT],
		["Vector2.RIGHT", Vector2.RIGHT],
		["Vector2.UP", Vector2.UP],
		["Vector2.DOWN", Vector2.DOWN],
	])
	compare("ints2 %s %s %s" % [a, b, w], node.ints2(a, b, c, d, n, w), [
		["a.max_axis_index()", a.max_axis_index()],
		["a.min_axis_index()", a.min_axis_index()],
	])
	compare("bools2 %s %s %s" % [a, b, w], node.bools2(a, b, c, d, n, w), [
		["a.is_normalized()", a.is_normalized()],
		["a.is_equal_approx(b)", a.is_equal_approx(b)],
		["a.is_equal_approx(a)", a.is_equal_approx(a)],
		["a.is_zero_approx()", a.is_zero_approx()],
		["a.is_finite()", a.is_finite()],
		["n.is_normalized()", n.is_normalized()],
		["a==b", a==b],
		["a==a", a==a],
		["a!=b", a!=b],
		["a<b", a<b],
		["a<=b", a<=b],
		["a>b", a>b],
		["a>=b", a>=b],
		["a<=a", a<=a],
	])
	compare("steps2", [node.steps2(a, b, c, d, n, w)], [["steps", (a + b - c) * w * d / (n + Vector2.ONE) / 2]])


func try3(node: Node, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, w: float) -> void:
	compare("floats3 %s %s %s" % [a, b, w], node.floats3(a, b, c, d, n, w), [
		["a.length()", a.length()],
		["a.length_squared()", a.length_squared()],
		["a.angle_to(b)", a.angle_to(b)],
		["a.distance_to(b)", a.distance_to(b)],
		["a.distance_squared_to(b)", a.distance_squared_to(b)],
		["a.dot(b)", a.dot(b)],
		["a.signed_angle_to(b,n)", a.signed_angle_to(b, n)],
		["a.octahedron_encode().x", a.octahedron_encode().x],
		["a.octahedron_encode().y", a.octahedron_encode().y],
	])
	compare("vectors3 %s %s %s" % [a, b, w], node.vectors3(a, b, c, d, n, w), [
		["a.normalized()", a.normalized()],
		["a.direction_to(b)", a.direction_to(b)],
		["a.limit_length()", a.limit_length()],
		["a.limit_length(2.5)", a.limit_length(2.5)],
		["a.posmod(1.5)", a.posmod(1.5)],
		["a.posmod(-1.5)", a.posmod(-1.5)],
		["a.posmodv(b)", a.posmodv(b)],
		["a.project(b)", a.project(b)],
		["a.lerp(b,w)", a.lerp(b, w)],
		["a.slerp(b,w)", a.slerp(b, w)],
		["a.cubic_interpolate(b,c,d,w)", a.cubic_interpolate(b, c, d, w)],
		["a.cubic_interpolate_in_time(b,c,d,w,0.7,-0.4,1.6)", a.cubic_interpolate_in_time(b, c, d, w, 0.7, -0.4, 1.6)],
		["a.bezier_interpolate(b,c,d,w)", a.bezier_interpolate(b, c, d, w)],
		["a.bezier_derivative(b,c,d,w)", a.bezier_derivative(b, c, d, w)],
		["a.move_toward(b,0.3)", a.move_toward(b, 0.3)],
		["a.move_toward(b,1000)", a.move_toward(b, 1000)],
		["a.floor()", a.floor()],
		["a.ceil()", a.ceil()],
		["a.round()", a.round()],
		["a.slide(n)", a.slide(n)],
		["a.bounce(n)", a.bounce(n)],
		["a.reflect(n)", a.reflect(n)],
		["a.abs()", a.abs()],
		["a.sign()", a.sign()],
		["a.clamp(c,d)", a.clamp(c, d)],
		["a.clampf(-1,1.5)", a.clampf(-1, 1.5)],
		["a.snapped(b)", a.snapped(b)],
		["a.snappedf(0.25)", a.snappedf(0.25)],
		["a.min(b)", a.min(b)],
		["a.minf(0.5)", a.minf(0.5)],
		["a.max(b)", a.max(b)],
		["a.maxf(0.5)", a.maxf(0.5)],
		["a.rotated(n,w)", a.rotated(n, w)],
		["a.cross(b)", a.cross(b)],
		["a.inverse()", a.inverse()],
		["a+b", a+b],
		["a-b", a-b],
		["a*b", a*b],
		["a/b", a/b],
		["a*w", a*w],
		["a/2", a/2],
		["a*3", a*3],
		["2.0*a", 2.0*a],
		["-a", -a],
		["Vector3.octahedron_decode(Vector2(w,0.3))", Vector3.octahedron_decode(Vector2(w, 0.3))],
		["a.outer(b).x", a.outer(b).x],
		["a.outer(b).y", a.outer(b).y],
		["a.outer(b).z", a.outer(b).z],
		["Vector3.ZERO", Vector3.ZERO],
		["Vector3.ONE", Vector3.ONE],
		["Vector3.INF", Vector3.INF],
		["Vector3.LEFT", Vector3.LEFT],
		["Vector3.RIGHT", Vector3.RIGHT],
		["Vector3.UP", Vector3.UP],
		["Vector3.DOWN", Vector3.DOWN],
		["Vector3.FORWARD", Vector3.FORWARD],
		["Vector3.BACK", Vector3.BACK],
		["Vector3.MODEL_LEFT", Vector3.MODEL_LEFT],
		["Vector3.MODEL_RIGHT", Vector3.MODEL_RIGHT],
		["Vector3.MODEL_TOP", Vector3.MODEL_TOP],
		["Vector3.MODEL_BOTTOM", Vector3.MODEL_BOTTOM],
		["Vector3.MODEL_FRONT", Vector3.MODEL_FRONT],
		["Vector3.MODEL_REAR", Vector3.MODEL_REAR],
	])
	compare("ints3 %s %s %s" % [a, b, w], node.ints3(a, b, c, d, n, w), [
		["a.max_axis_index()", a.max_axis_index()],
		["a.min_axis_index()", a.min_axis_index()],
	])
	compare("bools3 %s %s %s" % [a, b, w], node.bools3(a, b, c, d, n, w), [
		["a.is_normalized()", a.is_normalized()],
		["a.is_equal_approx(b)", a.is_equal_approx(b)],
		["a.is_equal_approx(a)", a.is_equal_approx(a)],
		["a.is_zero_approx()", a.is_zero_approx()],
		["a.is_finite()", a.is_finite()],
		["n.is_normalized()", n.is_normalized()],
		["a==b", a==b],
		["a==a", a==a],
		["a!=b", a!=b],
		["a<b", a<b],
		["a<=b", a<=b],
		["a>b", a>b],
		["a>=b", a>=b],
		["a<=a", a<=a],
	])
	compare("steps3", [node.steps3(a, b, c, d, n, w)], [["steps", (a + b - c) * w * d / (n + Vector3.ONE) / 2]])


func try2i(node: Node, a: Vector2i, b: Vector2i, c: Vector2i, d: Vector2i) -> void:
	compare("whole2i %s %s" % [a, b], node.whole2i(a, b, c, d), [
		["a.length_squared()", a.length_squared()],
		["a.distance_squared_to(b)", a.distance_squared_to(b)],
		["a.max_axis_index()", a.max_axis_index()],
		["a.min_axis_index()", a.min_axis_index()],
	])
	compare("parts2i %s %s" % [a, b], node.parts2i(a, b, c, d), [
		["a.length()", a.length()],
		["a.distance_to(b)", a.distance_to(b)],
		["a.aspect()", a.aspect()],
	])
	compare("cells2i %s %s" % [a, b], node.cells2i(a, b, c, d), [
		["a.sign()", a.sign()],
		["a.abs()", a.abs()],
		["a.clamp(c,d)", a.clamp(c, d)],
		["a.clampi(-2,3)", a.clampi(-2, 3)],
		["a.snapped(b)", a.snapped(b)],
		["a.snappedi(3)", a.snappedi(3)],
		["a.min(b)", a.min(b)],
		["a.mini(1)", a.mini(1)],
		["a.max(b)", a.max(b)],
		["a.maxi(1)", a.maxi(1)],
		["a+b", a+b],
		["a-b", a-b],
		["a*b", a*b],
		["a/b", a/b],
		["a%b", a%b],
		["a*3", a*3],
		["3*a", 3*a],
		["a/2", a/2],
		["a%4", a%4],
		["-a", -a],
		["Vector2i(Vector2(a)*0.3)", Vector2i(Vector2(a)*0.3)],
		["Vector2i.ZERO", Vector2i.ZERO],
		["Vector2i.ONE", Vector2i.ONE],
		["Vector2i.MIN", Vector2i.MIN],
		["Vector2i.MAX", Vector2i.MAX],
		["Vector2i.LEFT", Vector2i.LEFT],
		["Vector2i.RIGHT", Vector2i.RIGHT],
		["Vector2i.UP", Vector2i.UP],
		["Vector2i.DOWN", Vector2i.DOWN],
	])
	compare("tests2i %s %s" % [a, b], node.tests2i(a, b, c, d), [
		["a==b", a==b],
		["a==a", a==a],
		["a!=b", a!=b],
		["a<b", a<b],
		["a<=b", a<=b],
		["a>b", a>b],
		["a>=b", a>=b],
	])
	compare("points2i %s %s" % [a, b], node.points2i(a, b, c, d), [
		["a*0.5", a*0.5],
		["a/0.5", a/0.5],
		["Vector2(a)", Vector2(a)],
	])
	compare("steps2i", [node.steps2i(a, b)], [["steps", ((a + b) * b - a) * 2 / 3 / b]])


func compare(what: String, got: Array, wanted: Array) -> void:
	if got.size() != wanted.size():
		failed += 1
		print("FAILED: %s has %d answers, not %d" % [what, got.size(), wanted.size()])
		return
	for i in got.size():
		if not same(got[i], wanted[i][1]):
			failed += 1
			if failed < 30:
				print("FAILED: %s %s: %s, Godot says %s" % [what, wanted[i][0], got[i], wanted[i][1]])


func same(a: Variant, b: Variant) -> bool:
	if a is Vector2:
		return same(a.x, b.x) and same(a.y, b.y)
	if a is Vector3:
		return same(a.x, b.x) and same(a.y, b.y) and same(a.z, b.z)
	if a is float:
		return (is_nan(a) and is_nan(b)) or a == b or absf(a - b) <= 2e-4 * maxf(1, absf(b))
	return a == b
