extends SceneTree
# The rest of Gojo's maths against Godot's own. Each line of maths is written in both languages.

const ALL_COLORS := "ALICE_BLUE ANTIQUE_WHITE AQUA AQUAMARINE AZURE BEIGE BISQUE BLACK BLANCHED_ALMOND BLUE BLUE_VIOLET BROWN BURLYWOOD CADET_BLUE CHARTREUSE CHOCOLATE CORAL CORNFLOWER_BLUE CORNSILK CRIMSON CYAN DARK_BLUE DARK_CYAN DARK_GOLDENROD DARK_GRAY DARK_GREEN DARK_KHAKI DARK_MAGENTA DARK_OLIVE_GREEN DARK_ORANGE DARK_ORCHID DARK_RED DARK_SALMON DARK_SEA_GREEN DARK_SLATE_BLUE DARK_SLATE_GRAY DARK_TURQUOISE DARK_VIOLET DEEP_PINK DEEP_SKY_BLUE DIM_GRAY DODGER_BLUE FIREBRICK FLORAL_WHITE FOREST_GREEN FUCHSIA GAINSBORO GHOST_WHITE GOLD GOLDENROD GRAY GREEN GREEN_YELLOW HONEYDEW HOT_PINK INDIAN_RED INDIGO IVORY KHAKI LAVENDER LAVENDER_BLUSH LAWN_GREEN LEMON_CHIFFON LIGHT_BLUE LIGHT_CORAL LIGHT_CYAN LIGHT_GOLDENROD LIGHT_GRAY LIGHT_GREEN LIGHT_PINK LIGHT_SALMON LIGHT_SEA_GREEN LIGHT_SKY_BLUE LIGHT_SLATE_GRAY LIGHT_STEEL_BLUE LIGHT_YELLOW LIME LIME_GREEN LINEN MAGENTA MAROON MEDIUM_AQUAMARINE MEDIUM_BLUE MEDIUM_ORCHID MEDIUM_PURPLE MEDIUM_SEA_GREEN MEDIUM_SLATE_BLUE MEDIUM_SPRING_GREEN MEDIUM_TURQUOISE MEDIUM_VIOLET_RED MIDNIGHT_BLUE MINT_CREAM MISTY_ROSE MOCCASIN NAVAJO_WHITE NAVY_BLUE OLD_LACE OLIVE OLIVE_DRAB ORANGE ORANGE_RED ORCHID PALE_GOLDENROD PALE_GREEN PALE_TURQUOISE PALE_VIOLET_RED PAPAYA_WHIP PEACH_PUFF PERU PINK PLUM POWDER_BLUE PURPLE REBECCA_PURPLE RED ROSY_BROWN ROYAL_BLUE SADDLE_BROWN SALMON SANDY_BROWN SEA_GREEN SEASHELL SIENNA SILVER SKY_BLUE SLATE_BLUE SLATE_GRAY SNOW SPRING_GREEN STEEL_BLUE TAN TEAL THISTLE TOMATO TRANSPARENT TURQUOISE VIOLET WEB_GRAY WEB_GREEN WEB_MAROON WEB_PURPLE WHEAT WHITE WHITE_SMOKE YELLOW YELLOW_GREEN"

var failed := 0
var random := RandomNumberGenerator.new()


func _initialize() -> void:
	var node := Node.new()
	node.set_script(load("res://scripts/maths.mojo"))
	root.add_child(node)
	await process_frame
	random.seed = 7
	for x in range(-4, 5):
		for y in range(-7, 8, 2):
			for z in [-3, 0, 5]:
				for b: Vector3i in [Vector3i(2, -3, 1), Vector3i(-5, 1, 4), Vector3i(7, 7, 7)]:
					try_vector3i(node, Vector3i(x, y, z), b, Vector3i(-2, -1, -3), Vector3i(3, 4, 2))
					try_vector4i(node, Vector4i(x, y, z, 2), Vector4i(b.x, b.y, b.z, x if x else 1), Vector4i(-2, -1, -3, 0), Vector4i(3, 4, 2, 1))
	var fours := [Vector4(), Vector4(1, 0, 0, 0), Vector4(0, -2, 0, -2), Vector4(2.5, -2.5, 0.5, 1.5)]
	for i in 12:
		fours.append(Vector4(part(), part(), part(), part()))
	for a in fours:
		for b in fours:
			try_vector4(node, a, b, Vector4(-1, -2, -3, 0), Vector4(3, 1, 2, 4), random.randf())

	var turns := [Basis(), Basis(Vector3.UP, 1.0), Basis(Vector3.RIGHT, -2.0), Basis(Vector3.BACK, PI), Basis(Vector3.RIGHT, PI / 2), Basis(Vector3.RIGHT, -PI / 2),
			Basis(Vector3.UP, PI / 2), Basis(Vector3.BACK, PI / 2)]
	for i in 12:
		turns.append(Basis(direction(), random.randf_range(-3, 3)))
	for i in turns.size():
		for j in 6:
			var turn: Basis = turns[i]
			var other: Basis = turns[(i * 7 + j * 3 + 1) % turns.size()]
			var v := Vector3(part(), part(), part())
			var n := direction()
			var w := random.randf()
			if j < 3:  # Godot complains about cubics between turns that aren't near each other
				try_quaternion(node, turn.get_rotation_quaternion(), other.get_rotation_quaternion(), Quaternion(n, w), Quaternion(n, 1.0), v, n, w)
			# Any size, also mirrored
			var a := turn.scaled_local(Vector3(2, 0.5, 1.5) * (1 if j % 2 else -1))
			var b := other.scaled(Vector3(0.7, 1.2, 3))
			try_basis(node, a, b, turn, v, n, w)
			try_transform3d(node, Transform3D(a, v), Transform3D(other, -v), Transform3D(turn, v), v * 2 + n, n, w)
	for i in 40:
		var at := Vector2(part(), part())
		var a := Transform2D(part(), Vector2(random.randf_range(0.5, 3), random.randf_range(0.5, 3) * (1 if i % 3 else -1)), random.randf_range(-0.5, 0.5), at)
		try_transform2d(node, a, Transform2D(part(), Vector2(2, 1), 0.1, -at), Transform2D(part(), at), Vector2(part(), part()), random.randf())
	try_shapes(node)
	print("ok: " if failed == 0 else "FAILED: ", "maths gives what Godot's give, except in ", failed)
	print("TEST DONE")
	quit()


func part() -> float:
	return random.randf_range(-9, 9)


func direction() -> Vector3:
	return Vector3(part(), part(), part()).normalized()


func try_shapes(node: Node) -> void:
	for i in 60:
		var at := Vector2(part(), part())
		var size := Vector2(absf(part()), absf(part()))
		try_rect2(node, Rect2(at, size), Rect2(at + Vector2(part(), part()), size * random.randf_range(0.2, 1.5)), Vector2(part(), part()))
		try_rect2i(node, Rect2i(Vector2i(at), Vector2i(size)), Rect2i(Vector2i(at + Vector2(part(), part())), Vector2i(size.ceil())), Vector2i(Vector2(part(), part())))
		var box := AABB(Vector3(at.x, at.y, part()), Vector3(size.x, size.y, absf(part())))
		var other := AABB(box.position + Vector3(part(), part(), part()) * 0.5, box.size * random.randf_range(0.2, 1.5))
		try_aabb(node, box, other, Plane(direction(), part()), Vector3(part(), part(), part()), direction())
		try_plane(node, Plane(direction(), part()), Plane(direction(), part()), Plane(direction(), part()), Vector3(part(), part(), part()), direction())
		var near := random.randf_range(0.05, 1)
		var wide := Projection.create_perspective(random.randf_range(30, 110), random.randf_range(0.5, 2), near, 50)
		var flat := Projection.create_orthogonal_aspect(random.randf_range(1, 20), random.randf_range(0.5, 2), near, 50)
		try_projection(node, wide, flat, Transform3D(Basis(direction(), part()), box.position), Vector4(part(), part(), part(), part()), random.randf_range(30, 110), random.randf_range(0.5, 2), near, 40)
		try_color(node, some_color(i), some_color(i * 3 + 1), random.randf())
	check_same(Rect2(0, 0, -2, 3).abs(), Rect2(Vector2(0, 0), Vector2(-2, 3)).abs(), "abs")
	try_rect2(node, Rect2(1, 2, 0, 3), Rect2(1, 2, 3, 3), Vector2(1, 3))
	try_colors(node)
	for color: String in ALL_COLORS.split(" "):
		check_same(node.named(color), Color(color), color)
	print("EXPECT_ERROR Invalid color: nonsense")
	check_same(node.named("nonsense"), Color(), "a name that isn't a color's")
	var one := PhysicsServer2D.circle_shape_create()
	var two := PhysicsServer2D.circle_shape_create()
	check_same(node.rids(one, two), [one.is_valid(), RID().is_valid(), one == two, one == one, one != two, one < two, one <= two, one > two, one >= two, one <= one], "comparing RIDs")
	check_same(node.rid_id(one), one.get_id(), "the ID of a RID")
	PhysicsServer2D.free_rid(one)
	PhysicsServer2D.free_rid(two)
	check_same(node.no_inverse(), Projection.ZERO, "a projection without a way back stays as it is")
	check_same(node.no_frustum(), Projection.IDENTITY, "a frustum without a width is none")
	check_same(node.maths_end(Vector2(7, 9)), Rect2(1, 2, 6, 7), "the end of a rectangle")
	check_same(node.cell_end(Vector2i(7, 9)), Rect2i(1, 2, 6, 7), "the end of cells")
	check_same(node.box_end(Vector3(7, 9, 11)), AABB(Vector3(1, 2, 3), Vector3(6, 7, 8)), "the end of a box")


func check_same(got: Variant, wanted: Variant, what: String) -> void:
	if not same(got, wanted):
		failed += 1
		print("FAILED: %s: %s, not %s" % [what, got, wanted])


# Black, white, greys and pure ones too, where colour spaces have their corners.
func some_color(i: int) -> Color:
	var few := [Color.BLACK, Color.WHITE, Color(0.5, 0.5, 0.5), Color.RED, Color.GREEN, Color.BLUE, Color.YELLOW, Color.CYAN, Color.MAGENTA, Color(0, 0, 0, 0)]
	return few[i] if i < few.size() else Color(random.randf(), random.randf(), random.randf(), random.randf())


func try_vector3i(node: Node, a: Vector3i, b: Vector3i, c: Vector3i, d: Vector3i) -> void:
	compare("vector3i_int", [a, b, c, d], node.vector3i_int(a, b, c, d), [
		["a.length_squared()", a.length_squared()],
		["a.distance_squared_to(b)", a.distance_squared_to(b)],
		["a.max_axis_index()", a.max_axis_index()],
		["a.min_axis_index()", a.min_axis_index()],
	])
	compare("vector3i_float64", [a, b, c, d], node.vector3i_float64(a, b, c, d), [
		["a.length()", a.length()],
		["a.distance_to(b)", a.distance_to(b)],
	])
	compare("vector3i_vector3i", [a, b, c, d], node.vector3i_vector3i(a, b, c, d), [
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
		["Vector3i(Vector3(a)*0.3)", Vector3i(Vector3(a)*0.3)],
		["Vector3i.ZERO", Vector3i.ZERO],
		["Vector3i.ONE", Vector3i.ONE],
		["Vector3i.MIN", Vector3i.MIN],
		["Vector3i.MAX", Vector3i.MAX],
		["Vector3i.LEFT", Vector3i.LEFT],
		["Vector3i.RIGHT", Vector3i.RIGHT],
		["Vector3i.UP", Vector3i.UP],
		["Vector3i.DOWN", Vector3i.DOWN],
		["Vector3i.FORWARD", Vector3i.FORWARD],
		["Vector3i.BACK", Vector3i.BACK],
	])
	compare("vector3i_bool", [a, b, c, d], node.vector3i_bool(a, b, c, d), [
		["a==b", a==b],
		["a==a", a==a],
		["a!=b", a!=b],
		["a<b", a<b],
		["a<=b", a<=b],
		["a>b", a>b],
		["a>=b", a>=b],
		["a<=a", a<=a],
	])
	compare("vector3i_vector3", [a, b, c, d], node.vector3i_vector3(a, b, c, d), [
		["a*0.5", a*0.5],
		["a/0.5", a/0.5],
		["Vector3(a)", Vector3(a)],
	])


func try_vector4i(node: Node, a: Vector4i, b: Vector4i, c: Vector4i, d: Vector4i) -> void:
	compare("vector4i_int", [a, b, c, d], node.vector4i_int(a, b, c, d), [
		["a.length_squared()", a.length_squared()],
		["a.distance_squared_to(b)", a.distance_squared_to(b)],
		["a.max_axis_index()", a.max_axis_index()],
		["a.min_axis_index()", a.min_axis_index()],
	])
	compare("vector4i_float64", [a, b, c, d], node.vector4i_float64(a, b, c, d), [
		["a.length()", a.length()],
		["a.distance_to(b)", a.distance_to(b)],
	])
	compare("vector4i_vector4i", [a, b, c, d], node.vector4i_vector4i(a, b, c, d), [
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
		["Vector4i(Vector4(a)*0.3)", Vector4i(Vector4(a)*0.3)],
		["Vector4i.ZERO", Vector4i.ZERO],
		["Vector4i.ONE", Vector4i.ONE],
		["Vector4i.MIN", Vector4i.MIN],
		["Vector4i.MAX", Vector4i.MAX],
	])
	compare("vector4i_bool", [a, b, c, d], node.vector4i_bool(a, b, c, d), [
		["a==b", a==b],
		["a==a", a==a],
		["a!=b", a!=b],
		["a<b", a<b],
		["a<=b", a<=b],
		["a>b", a>b],
		["a>=b", a>=b],
		["a<=a", a<=a],
	])
	compare("vector4i_vector4", [a, b, c, d], node.vector4i_vector4(a, b, c, d), [
		["a*0.5", a*0.5],
		["a/0.5", a/0.5],
		["Vector4(a)", Vector4(a)],
	])


func try_vector4(node: Node, a: Vector4, b: Vector4, c: Vector4, d: Vector4, w: float) -> void:
	compare("vector4_float64", [a, b, c, d, w], node.vector4_float64(a, b, c, d, w), [
		["a.length()", a.length()],
		["a.length_squared()", a.length_squared()],
		["a.distance_to(b)", a.distance_to(b)],
		["a.distance_squared_to(b)", a.distance_squared_to(b)],
		["a.dot(b)", a.dot(b)],
	])
	compare("vector4_vector4", [a, b, c, d, w], node.vector4_vector4(a, b, c, d, w), [
		["a.normalized()", a.normalized()],
		["a.direction_to(b)", a.direction_to(b)],
		["a.posmod(1.5)", a.posmod(1.5)],
		["a.posmod(-1.5)", a.posmod(-1.5)],
		["a.posmodv(b)", a.posmodv(b)],
		["a.lerp(b,w)", a.lerp(b, w)],
		["a.cubic_interpolate(b,c,d,w)", a.cubic_interpolate(b, c, d, w)],
		["a.cubic_interpolate_in_time(b,c,d,w,0.7,-0.4,1.6)", a.cubic_interpolate_in_time(b, c, d, w, 0.7, -0.4, 1.6)],
		["a.floor()", a.floor()],
		["a.ceil()", a.ceil()],
		["a.round()", a.round()],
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
		["Vector4.ZERO", Vector4.ZERO],
		["Vector4.ONE", Vector4.ONE],
		["Vector4.INF", Vector4.INF],
	])
	compare("vector4_int", [a, b, c, d, w], node.vector4_int(a, b, c, d, w), [
		["a.max_axis_index()", a.max_axis_index()],
		["a.min_axis_index()", a.min_axis_index()],
	])
	compare("vector4_bool", [a, b, c, d, w], node.vector4_bool(a, b, c, d, w), [
		["a.is_normalized()", a.is_normalized()],
		["a.is_equal_approx(b)", a.is_equal_approx(b)],
		["a.is_equal_approx(a)", a.is_equal_approx(a)],
		["a.is_zero_approx()", a.is_zero_approx()],
		["a.is_finite()", a.is_finite()],
		["a==b", a==b],
		["a==a", a==a],
		["a!=b", a!=b],
		["a<b", a<b],
		["a<=b", a<=b],
		["a>b", a>b],
		["a>=b", a>=b],
		["a<=a", a<=a],
	])


func try_quaternion(node: Node, a: Quaternion, b: Quaternion, c: Quaternion, d: Quaternion, v: Vector3, n: Vector3, w: float) -> void:
	compare("quaternion_float64", [a, b, c, d, v, n, w], node.quaternion_float64(a, b, c, d, v, n, w), [
		["a.length()", a.length()],
		["(a*2).length_squared()", (a*2).length_squared()],
		["a.angle_to(b)", a.angle_to(b)],
		["a.dot(b)", a.dot(b)],
		["a.get_angle()", a.get_angle()],
	])
	compare("quaternion_quaternion", [a, b, c, d, v, n, w], node.quaternion_quaternion(a, b, c, d, v, n, w), [
		["(a*3).normalized()", (a*3).normalized()],
		["a.inverse()", a.inverse()],
		["a.log()", a.log()],
		["a.log().exp()", a.log().exp()],
		["a.slerp(b,w)", a.slerp(b, w)],
		["a.slerp(-b,w)", a.slerp(-b, w)],
		["a.slerpni(b,w)", a.slerpni(b, w)],
		["a.spherical_cubic_interpolate(b,c,d,w)", a.spherical_cubic_interpolate(b, c, d, w)],
		["a.spherical_cubic_interpolate_in_time(b,c,d,w,0.7,-0.4,1.6)", a.spherical_cubic_interpolate_in_time(b, c, d, w, 0.7, -0.4, 1.6)],
		["Quaternion.from_euler(v)", Quaternion.from_euler(v)],
		["Quaternion(n,w)", Quaternion(n, w)],
		["Quaternion(v,n)", Quaternion(v, n)],
		["Quaternion(v,-v)", Quaternion(v, -v)],
		["Quaternion(v,v)", Quaternion(v, v)],
		["Quaternion(Basis(a))", Quaternion(Basis(a))],
		["a+b", a+b],
		["a-b", a-b],
		["a*b", a*b],
		["a*2", a*2],
		["a*w", a*w],
		["2.0*a", 2.0*a],
		["a/2", a/2],
		["-a", -a],
		["Quaternion()", Quaternion()],
		["Quaternion.IDENTITY", Quaternion.IDENTITY],
	])
	compare("quaternion_vector3", [a, b, c, d, v, n, w], node.quaternion_vector3(a, b, c, d, v, n, w), [
		["a.get_euler()", a.get_euler()],
		["a.get_euler(0)", a.get_euler(0)],
		["a.get_euler(1)", a.get_euler(1)],
		["a.get_euler(2)", a.get_euler(2)],
		["a.get_euler(3)", a.get_euler(3)],
		["a.get_euler(4)", a.get_euler(4)],
		["a.get_euler(5)", a.get_euler(5)],
		["a.get_axis()", a.get_axis()],
		["a*v", a*v],
		["v*a", v*a],
	])
	compare("quaternion_bool", [a, b, c, d, v, n, w], node.quaternion_bool(a, b, c, d, v, n, w), [
		["a.is_normalized()", a.is_normalized()],
		["(a*2).is_normalized()", (a*2).is_normalized()],
		["a.is_equal_approx(b)", a.is_equal_approx(b)],
		["a.is_equal_approx(a)", a.is_equal_approx(a)],
		["a.is_finite()", a.is_finite()],
		["a==b", a==b],
		["a==a", a==a],
		["a!=b", a!=b],
	])


func try_basis(node: Node, a: Basis, b: Basis, t: Basis, v: Vector3, n: Vector3, w: float) -> void:
	compare("basis_basis", [a, b, t, v, n, w], node.basis_basis(a, b, t, v, n, w), [
		["a.inverse()", a.inverse()],
		["a.transposed()", a.transposed()],
		["a.orthonormalized()", a.orthonormalized()],
		["a.rotated(n,w)", a.rotated(n, w)],
		["a.scaled(v)", a.scaled(v)],
		["a.scaled_local(v)", a.scaled_local(v)],
		["t.slerp(Basis(n,w),0.3)", t.slerp(Basis(n, w), 0.3)],
		["Basis.from_scale(v)", Basis.from_scale(v)],
		["Basis.looking_at(v)", Basis.looking_at(v)],
		["Basis.looking_at(v,n)", Basis.looking_at(v, n)],
		["Basis.looking_at(v,n,true)", Basis.looking_at(v, n, true)],
		["Basis.from_euler(v)", Basis.from_euler(v)],
		["Basis.from_euler(v,0)", Basis.from_euler(v, 0)],
		["Basis.from_euler(v,1)", Basis.from_euler(v, 1)],
		["Basis.from_euler(v,2)", Basis.from_euler(v, 2)],
		["Basis.from_euler(v,3)", Basis.from_euler(v, 3)],
		["Basis.from_euler(v,4)", Basis.from_euler(v, 4)],
		["Basis.from_euler(v,5)", Basis.from_euler(v, 5)],
		["a*b", a*b],
		["a*2", a*2],
		["a*w", a*w],
		["a/2", a/2],
		["Basis(n,w)", Basis(n, w)],
		["Basis(t.get_rotation_quaternion())", Basis(t.get_rotation_quaternion())],
		["Basis.IDENTITY", Basis.IDENTITY],
		["Basis.FLIP_X", Basis.FLIP_X],
		["Basis.FLIP_Y", Basis.FLIP_Y],
		["Basis.FLIP_Z", Basis.FLIP_Z],
	])
	compare("basis_vector3", [a, b, t, v, n, w], node.basis_vector3(a, b, t, v, n, w), [
		["a.get_scale()", a.get_scale()],
		["t.get_euler()", t.get_euler()],
		["t.get_euler(0)", t.get_euler(0)],
		["t.get_euler(1)", t.get_euler(1)],
		["t.get_euler(2)", t.get_euler(2)],
		["t.get_euler(3)", t.get_euler(3)],
		["t.get_euler(4)", t.get_euler(4)],
		["t.get_euler(5)", t.get_euler(5)],
		["a*v", a*v],
		["v*a", v*a],
	])
	compare("basis_float64", [a, b, t, v, n, w], node.basis_float64(a, b, t, v, n, w), [
		["a.determinant()", a.determinant()],
		["a.tdotx(v)", a.tdotx(v)],
		["a.tdoty(v)", a.tdoty(v)],
		["a.tdotz(v)", a.tdotz(v)],
	])
	compare("basis_quaternion", [a, b, t, v, n, w], node.basis_quaternion(a, b, t, v, n, w), [
		["a.get_rotation_quaternion()", a.get_rotation_quaternion()],
	])
	compare("basis_bool", [a, b, t, v, n, w], node.basis_bool(a, b, t, v, n, w), [
		["a.is_conformal()", a.is_conformal()],
		["t.is_conformal()", t.is_conformal()],
		["(t*2).is_conformal()", (t*2).is_conformal()],
		["a.is_orthonormal()", a.is_orthonormal()],
		["t.is_orthonormal()", t.is_orthonormal()],
		["a.is_equal_approx(b)", a.is_equal_approx(b)],
		["a.is_equal_approx(a)", a.is_equal_approx(a)],
		["a.is_finite()", a.is_finite()],
		["a==b", a==b],
		["a==a", a==a],
		["a!=b", a!=b],
	])


func try_transform3d(node: Node, a: Transform3D, b: Transform3D, t: Transform3D, v: Vector3, n: Vector3, w: float) -> void:
	compare("transform3d_transform3d", [a, b, t, v, n, w], node.transform3d_transform3d(a, b, t, v, n, w), [
		["t.inverse()", t.inverse()],
		["a.affine_inverse()", a.affine_inverse()],
		["a.orthonormalized()", a.orthonormalized()],
		["a.rotated(n,w)", a.rotated(n, w)],
		["a.rotated_local(n,w)", a.rotated_local(n, w)],
		["a.scaled(v)", a.scaled(v)],
		["a.scaled_local(v)", a.scaled_local(v)],
		["a.translated(v)", a.translated(v)],
		["a.translated_local(v)", a.translated_local(v)],
		["a.looking_at(v)", a.looking_at(v)],
		["a.looking_at(v,n)", a.looking_at(v, n)],
		["a.looking_at(v,n,true)", a.looking_at(v, n, true)],
		["a.interpolate_with(b,w)", a.interpolate_with(b, w)],
		["a*b", a*b],
		["a*2", a*2],
		["a*w", a*w],
		["a/2", a/2],
		["Transform3D(v,n,v.cross(n),v)", Transform3D(v, n, v.cross(n), v)],
		["Transform3D.IDENTITY", Transform3D.IDENTITY],
		["Transform3D.FLIP_X", Transform3D.FLIP_X],
		["Transform3D.FLIP_Y", Transform3D.FLIP_Y],
		["Transform3D.FLIP_Z", Transform3D.FLIP_Z],
	])
	compare("transform3d_vector3", [a, b, t, v, n, w], node.transform3d_vector3(a, b, t, v, n, w), [
		["a*v", a*v],
		["v*a", v*a],
		["(a*[v,n])[1]", (a*PackedVector3Array([v, n]))[1]],
	])
	compare("transform3d_aabb", [a, b, t, v, n, w], node.transform3d_aabb(a, b, t, v, n, w), [
		["a*AABB(v,n)", a*AABB(v, n)],
		["AABB(v,n)*a", AABB(v, n)*a],
	])
	compare("transform3d_plane", [a, b, t, v, n, w], node.transform3d_plane(a, b, t, v, n, w), [
		["a*Plane(n,w)", a*Plane(n, w)],
		["Plane(n,w)*a", Plane(n, w)*a],
	])
	compare("transform3d_bool", [a, b, t, v, n, w], node.transform3d_bool(a, b, t, v, n, w), [
		["a.is_equal_approx(b)", a.is_equal_approx(b)],
		["a.is_equal_approx(a)", a.is_equal_approx(a)],
		["a.is_finite()", a.is_finite()],
		["a==b", a==b],
		["a==a", a==a],
		["a!=b", a!=b],
	])


func try_transform2d(node: Node, a: Transform2D, b: Transform2D, t: Transform2D, v: Vector2, w: float) -> void:
	compare("transform2d_transform2d", [a, b, t, v, w], node.transform2d_transform2d(a, b, t, v, w), [
		["t.inverse()", t.inverse()],
		["a.affine_inverse()", a.affine_inverse()],
		["a.orthonormalized()", a.orthonormalized()],
		["a.rotated(w)", a.rotated(w)],
		["a.rotated_local(w)", a.rotated_local(w)],
		["a.scaled(v)", a.scaled(v)],
		["a.scaled_local(v)", a.scaled_local(v)],
		["a.translated(v)", a.translated(v)],
		["a.translated_local(v)", a.translated_local(v)],
		["a.interpolate_with(b,w)", a.interpolate_with(b, w)],
		["a.looking_at()", a.looking_at()],
		["a.looking_at(v)", a.looking_at(v)],
		["a*b", a*b],
		["a*2", a*2],
		["a*w", a*w],
		["a/2", a/2],
		["Transform2D(w,v)", Transform2D(w, v)],
		["Transform2D(w,Vector2(2,3),0.2,v)", Transform2D(w, Vector2(2, 3), 0.2, v)],
		["Transform2D.IDENTITY", Transform2D.IDENTITY],
		["Transform2D.FLIP_X", Transform2D.FLIP_X],
		["Transform2D.FLIP_Y", Transform2D.FLIP_Y],
	])
	compare("transform2d_vector2", [a, b, t, v, w], node.transform2d_vector2(a, b, t, v, w), [
		["a.get_origin()", a.get_origin()],
		["a.get_scale()", a.get_scale()],
		["a.basis_xform(v)", a.basis_xform(v)],
		["a.basis_xform_inv(v)", a.basis_xform_inv(v)],
		["a*v", a*v],
		["v*a", v*a],
		["(a*[v,v])[1]", (a*PackedVector2Array([v, v]))[1]],
	])
	compare("transform2d_float64", [a, b, t, v, w], node.transform2d_float64(a, b, t, v, w), [
		["a.get_rotation()", a.get_rotation()],
		["a.get_skew()", a.get_skew()],
		["a.determinant()", a.determinant()],
	])
	compare("transform2d_rect2", [a, b, t, v, w], node.transform2d_rect2(a, b, t, v, w), [
		["a*Rect2(v,Vector2(2,3))", a*Rect2(v, Vector2(2, 3))],
		["Rect2(v,Vector2(2,3))*a", Rect2(v, Vector2(2, 3))*a],
	])
	compare("transform2d_bool", [a, b, t, v, w], node.transform2d_bool(a, b, t, v, w), [
		["a.is_conformal()", a.is_conformal()],
		["t.is_conformal()", t.is_conformal()],
		["a.is_equal_approx(b)", a.is_equal_approx(b)],
		["a.is_equal_approx(a)", a.is_equal_approx(a)],
		["a.is_finite()", a.is_finite()],
		["a==b", a==b],
		["a==a", a==a],
		["a!=b", a!=b],
	])


func try_rect2(node: Node, a: Rect2, b: Rect2, v: Vector2) -> void:
	compare("rect2_rect2", [a, b, v], node.rect2_rect2(a, b, v), [
		["Rect2(a.position,a.size)", Rect2(a.position, a.size)],
		["a.abs()", a.abs()],
		["a.intersection(b)", a.intersection(b)],
		["a.merge(b)", a.merge(b)],
		["a.expand(v)", a.expand(v)],
		["a.grow(2)", a.grow(2)],
		["a.grow(-1)", a.grow(-1)],
		["a.grow_side(0,3)", a.grow_side(0, 3)],
		["a.grow_side(1,3)", a.grow_side(1, 3)],
		["a.grow_side(2,3)", a.grow_side(2, 3)],
		["a.grow_side(3,3)", a.grow_side(3, 3)],
		["a.grow_individual(1,2,3,4)", a.grow_individual(1, 2, 3, 4)],
		["Rect2(1,2,3,4)", Rect2(1, 2, 3, 4)],
		["Rect2()", Rect2()],
		["Rect2(Rect2i(1,-2,3,4))", Rect2(Rect2i(1, -2, 3, 4))],
	])
	compare("rect2_vector2", [a, b, v], node.rect2_vector2(a, b, v), [
		["a.get_center()", a.get_center()],
		["a.end", a.end],
		["a.get_support(v)", a.get_support(v)],
	])
	compare("rect2_float64", [a, b, v], node.rect2_float64(a, b, v), [
		["a.get_area()", a.get_area()],
	])
	compare("rect2_bool", [a, b, v], node.rect2_bool(a, b, v), [
		["a.has_area()", a.has_area()],
		["a.has_point(v)", a.has_point(v)],
		["a.has_point(a.position)", a.has_point(a.position)],
		["a.has_point(a.end)", a.has_point(a.end)],
		["a.intersects(b)", a.intersects(b)],
		["a.intersects(a)", a.intersects(a)],
		["a.encloses(b)", a.encloses(b)],
		["a.encloses(a)", a.encloses(a)],
		["a.grow(3).encloses(b)", a.grow(3).encloses(b)],
		["a==b", a==b],
		["a==a", a==a],
		["a!=b", a!=b],
		["a.is_equal_approx(b)", a.is_equal_approx(b)],
		["a.is_equal_approx(a)", a.is_equal_approx(a)],
		["a.is_finite()", a.is_finite()],
		["a.intersects(b,true)", a.intersects(b, true)],
		["Rect2(0,0,2,2).intersects(Rect2(2,0,1,1))", Rect2(0, 0, 2, 2).intersects(Rect2(2, 0, 1, 1))],
		["Rect2(0,0,2,2).intersects(Rect2(2,0,1,1),true)", Rect2(0, 0, 2, 2).intersects(Rect2(2, 0, 1, 1), true)],
	])


func try_rect2i(node: Node, a: Rect2i, b: Rect2i, v: Vector2i) -> void:
	compare("rect2i_rect2i", [a, b, v], node.rect2i_rect2i(a, b, v), [
		["Rect2i(a.position,a.size)", Rect2i(a.position, a.size)],
		["a.abs()", a.abs()],
		["a.intersection(b)", a.intersection(b)],
		["a.merge(b)", a.merge(b)],
		["a.expand(v)", a.expand(v)],
		["a.grow(2)", a.grow(2)],
		["a.grow(-1)", a.grow(-1)],
		["a.grow_side(0,3)", a.grow_side(0, 3)],
		["a.grow_side(1,3)", a.grow_side(1, 3)],
		["a.grow_side(2,3)", a.grow_side(2, 3)],
		["a.grow_side(3,3)", a.grow_side(3, 3)],
		["a.grow_individual(1,2,3,4)", a.grow_individual(1, 2, 3, 4)],
		["Rect2i(1,2,3,4)", Rect2i(1, 2, 3, 4)],
		["Rect2i()", Rect2i()],
		["Rect2i(Rect2(-1.5,2.5,3.7,4.2))", Rect2i(Rect2(-1.5, 2.5, 3.7, 4.2))],
	])
	compare("rect2i_vector2i", [a, b, v], node.rect2i_vector2i(a, b, v), [
		["a.get_center()", a.get_center()],
		["a.end", a.end],
	])
	compare("rect2i_int", [a, b, v], node.rect2i_int(a, b, v), [
		["a.get_area()", a.get_area()],
	])
	compare("rect2i_bool", [a, b, v], node.rect2i_bool(a, b, v), [
		["a.has_area()", a.has_area()],
		["a.has_point(v)", a.has_point(v)],
		["a.has_point(a.position)", a.has_point(a.position)],
		["a.has_point(a.end)", a.has_point(a.end)],
		["a.intersects(b)", a.intersects(b)],
		["a.intersects(a)", a.intersects(a)],
		["a.encloses(b)", a.encloses(b)],
		["a.encloses(a)", a.encloses(a)],
		["a.grow(3).encloses(b)", a.grow(3).encloses(b)],
		["a==b", a==b],
		["a==a", a==a],
		["a!=b", a!=b],
		["Rect2i(0,0,2,2).intersects(Rect2i(2,0,1,1))", Rect2i(0, 0, 2, 2).intersects(Rect2i(2, 0, 1, 1))],
	])


func try_aabb(node: Node, a: AABB, b: AABB, p: Plane, v: Vector3, n: Vector3) -> void:
	compare("aabb_aabb", [a, b, p, v, n], node.aabb_aabb(a, b, p, v, n), [
		["a.abs()", a.abs()],
		["a.intersection(b)", a.intersection(b)],
		["a.merge(b)", a.merge(b)],
		["a.expand(v)", a.expand(v)],
		["a.grow(1.5)", a.grow(1.5)],
		["AABB()", AABB()],
	])
	compare("aabb_vector3", [a, b, p, v, n], node.aabb_vector3(a, b, p, v, n), [
		["a.get_center()", a.get_center()],
		["a.end", a.end],
		["a.get_support(n)", a.get_support(n)],
		["a.get_longest_axis()", a.get_longest_axis()],
		["a.get_shortest_axis()", a.get_shortest_axis()],
		["a.get_endpoint(0)", a.get_endpoint(0)],
		["a.get_endpoint(1)", a.get_endpoint(1)],
		["a.get_endpoint(2)", a.get_endpoint(2)],
		["a.get_endpoint(3)", a.get_endpoint(3)],
		["a.get_endpoint(4)", a.get_endpoint(4)],
		["a.get_endpoint(5)", a.get_endpoint(5)],
		["a.get_endpoint(6)", a.get_endpoint(6)],
		["a.get_endpoint(7)", a.get_endpoint(7)],
		["or_none(a.intersects_segment(v,-v))", or_none(a.intersects_segment(v, -v))],
		["or_none(a.intersects_segment(v,v+n*9))", or_none(a.intersects_segment(v, v+n*9))],
		["or_none(a.intersects_segment(a.get_center(),v))", or_none(a.intersects_segment(a.get_center(), v))],
		["or_none(a.intersects_ray(v,n))", or_none(a.intersects_ray(v, n))],
		["or_none(a.intersects_ray(v,-v))", or_none(a.intersects_ray(v, -v))],
		["or_none(a.intersects_ray(a.get_center(),n))", or_none(a.intersects_ray(a.get_center(), n))],
		["or_none(a.intersects_ray(v,Vector3(0,1,0)))", or_none(a.intersects_ray(v, Vector3(0, 1, 0)))],
	])
	compare("aabb_float64", [a, b, p, v, n], node.aabb_float64(a, b, p, v, n), [
		["a.get_volume()", a.get_volume()],
		["a.get_longest_axis_size()", a.get_longest_axis_size()],
		["a.get_shortest_axis_size()", a.get_shortest_axis_size()],
	])
	compare("aabb_int", [a, b, p, v, n], node.aabb_int(a, b, p, v, n), [
		["a.get_longest_axis_index()", a.get_longest_axis_index()],
		["a.get_shortest_axis_index()", a.get_shortest_axis_index()],
	])
	compare("aabb_bool", [a, b, p, v, n], node.aabb_bool(a, b, p, v, n), [
		["a.has_volume()", a.has_volume()],
		["a.has_surface()", a.has_surface()],
		["AABB(v,Vector3(1,0,0)).has_surface()", AABB(v, Vector3(1, 0, 0)).has_surface()],
		["a.has_point(v)", a.has_point(v)],
		["a.has_point(a.position)", a.has_point(a.position)],
		["a.is_equal_approx(b)", a.is_equal_approx(b)],
		["a.is_equal_approx(a)", a.is_equal_approx(a)],
		["a.is_finite()", a.is_finite()],
		["a.intersects(b)", a.intersects(b)],
		["a.intersects(a)", a.intersects(a)],
		["a.encloses(b)", a.encloses(b)],
		["a.encloses(a)", a.encloses(a)],
		["a.grow(4).encloses(b)", a.grow(4).encloses(b)],
		["a.intersects_plane(p)", a.intersects_plane(p)],
		["a==b", a==b],
		["a==a", a==a],
		["a!=b", a!=b],
	])


func try_plane(node: Node, a: Plane, b: Plane, c: Plane, v: Vector3, n: Vector3) -> void:
	compare("plane_plane", [a, b, c, v, n], node.plane_plane(a, b, c, v, n), [
		["a.normalized()", a.normalized()],
		["Plane(v,3).normalized()", Plane(v, 3).normalized()],
		["-a", -a],
		["Plane()", Plane()],
		["Plane(n)", Plane(n)],
		["Plane(n,2)", Plane(n, 2)],
		["Plane(n,v)", Plane(n, v)],
		["Plane(v,n,v.cross(n))", Plane(v, n, v.cross(n))],
		["Plane(1,2,3,4)", Plane(1, 2, 3, 4)],
		["Plane.PLANE_YZ", Plane.PLANE_YZ],
		["Plane.PLANE_XZ", Plane.PLANE_XZ],
		["Plane.PLANE_XY", Plane.PLANE_XY],
		["Plane(Vector3(),3).normalized()", Plane(Vector3(), 3).normalized()],
	])
	compare("plane_vector3", [a, b, c, v, n], node.plane_vector3(a, b, c, v, n), [
		["a.get_center()", a.get_center()],
		["a.project(v)", a.project(v)],
		["or_none(a.intersect_3(b,c))", or_none(a.intersect_3(b, c))],
		["or_none(a.intersect_3(a,c))", or_none(a.intersect_3(a, c))],
		["or_none(a.intersects_ray(v,n))", or_none(a.intersects_ray(v, n))],
		["or_none(a.intersects_ray(v,-n))", or_none(a.intersects_ray(v, -n))],
		["or_none(a.intersects_segment(v,-v))", or_none(a.intersects_segment(v, -v))],
		["or_none(a.intersects_segment(v,v+n))", or_none(a.intersects_segment(v, v+n))],
	])
	compare("plane_float64", [a, b, c, v, n], node.plane_float64(a, b, c, v, n), [
		["a.distance_to(v)", a.distance_to(v)],
		["a.x", a.x],
	])
	compare("plane_bool", [a, b, c, v, n], node.plane_bool(a, b, c, v, n), [
		["a.is_equal_approx(b)", a.is_equal_approx(b)],
		["a.is_equal_approx(a)", a.is_equal_approx(a)],
		["a.is_finite()", a.is_finite()],
		["a.is_point_over(v)", a.is_point_over(v)],
		["a.has_point(v)", a.has_point(v)],
		["a.has_point(a.project(v),0.001)", a.has_point(a.project(v), 0.001)],
		["a.has_point(v,2)", a.has_point(v, 2)],
		["a==b", a==b],
		["a==a", a==a],
		["a!=b", a!=b],
	])


func try_projection(node: Node, p: Projection, q: Projection, t: Transform3D, v: Vector4, f: float, s: float, n: float, z: float) -> void:
	compare("projection_projection", [p, q, t, v, f, s, n, z], node.projection_projection(p, q, t, v, f, s, n, z), [
		["Projection.create_perspective(f,s,n,z)", Projection.create_perspective(f, s, n, z)],
		["Projection.create_perspective(f,s,n,z,true)", Projection.create_perspective(f, s, n, z, true)],
		["Projection.create_orthogonal(-2,3,-1,4,n,z)", Projection.create_orthogonal(-2, 3, -1, 4, n, z)],
		["Projection.create_orthogonal_aspect(f,s,n,z)", Projection.create_orthogonal_aspect(f, s, n, z)],
		["Projection.create_orthogonal_aspect(f,s,n,z,true)", Projection.create_orthogonal_aspect(f, s, n, z, true)],
		["Projection.create_frustum(-2,3,-1,4,n,z)", Projection.create_frustum(-2, 3, -1, 4, n, z)],
		["Projection.create_frustum_aspect(2,s,Vector2(0.1,-0.2),n,z)", Projection.create_frustum_aspect(2, s, Vector2(0.1, -0.2), n, z)],
		["Projection.create_frustum_aspect(2,s,Vector2(0.1,-0.2),n,z,true)", Projection.create_frustum_aspect(2, s, Vector2(0.1, -0.2), n, z, true)],
		["Projection.create_perspective_hmd(f,s,n,z,false,0,0.06,2)", Projection.create_perspective_hmd(f, s, n, z, false, 0, 0.06, 2)],
		["Projection.create_perspective_hmd(f,s,n,z,false,1,0.06,2)", Projection.create_perspective_hmd(f, s, n, z, false, 1, 0.06, 2)],
		["Projection.create_perspective_hmd(f,s,n,z,false,2,0.06,2)", Projection.create_perspective_hmd(f, s, n, z, false, 2, 0.06, 2)],
		["Projection.create_perspective_hmd(f,s,n,z,true,1,0.06,2)", Projection.create_perspective_hmd(f, s, n, z, true, 1, 0.06, 2)],
		["Projection.create_for_hmd(0,s,0.06,0.15,0.04,1.5,n,z)", Projection.create_for_hmd(0, s, 0.06, 0.15, 0.04, 1.5, n, z)],
		["Projection.create_for_hmd(1,s,0.06,0.15,0.04,1.5,n,z)", Projection.create_for_hmd(1, s, 0.06, 0.15, 0.04, 1.5, n, z)],
		["Projection.create_for_hmd(2,s,0.06,0.15,0.04,1.5,n,z)", Projection.create_for_hmd(2, s, 0.06, 0.15, 0.04, 1.5, n, z)],
		["Projection.create_depth_correction(true)", Projection.create_depth_correction(true)],
		["Projection.create_depth_correction(false)", Projection.create_depth_correction(false)],
		["Projection.create_light_atlas_rect(Rect2(0.1,0.2,0.3,0.4))", Projection.create_light_atlas_rect(Rect2(0.1, 0.2, 0.3, 0.4))],
		["Projection.create_fit_aabb(AABB(Vector3(1,2,3),Vector3(4,5,6)))", Projection.create_fit_aabb(AABB(Vector3(1, 2, 3), Vector3(4, 5, 6)))],
		["p.perspective_znear_adjusted(0.3)", p.perspective_znear_adjusted(0.3)],
		["p.flipped_y()", p.flipped_y()],
		["p.jitter_offseted(Vector2(0.1,0.2))", p.jitter_offseted(Vector2(0.1, 0.2))],
		["p.inverse()", p.inverse()],
		["q.inverse()", q.inverse()],
		["p*q", p*q],
		["q*p", q*p],
		["Projection()", Projection()],
		["Projection(t)", Projection(t)],
		["Projection(v,-v,v*2,v)", Projection(v, -v, v*2, v)],
		["Projection.IDENTITY", Projection.IDENTITY],
		["Projection.ZERO", Projection.ZERO],
		["Projection.create_perspective(f,0,n,z)", Projection.create_perspective(f, 0, n, z)],
	])
	compare("projection_transform3d", [p, q, t, v, f, s, n, z], node.projection_transform3d(p, q, t, v, f, s, n, z), [
		["Transform3D(p)", Transform3D(p)],
	])
	compare("projection_vector4", [p, q, t, v, f, s, n, z], node.projection_vector4(p, q, t, v, f, s, n, z), [
		["p*v", p*v],
		["v*p", v*p],
		["q*v", q*v],
		["p.x", p.x],
	])
	compare("projection_plane", [p, q, t, v, f, s, n, z], node.projection_plane(p, q, t, v, f, s, n, z), [
		["p.get_projection_plane(0)", p.get_projection_plane(0)],
		["p.get_projection_plane(1)", p.get_projection_plane(1)],
		["p.get_projection_plane(2)", p.get_projection_plane(2)],
		["p.get_projection_plane(3)", p.get_projection_plane(3)],
		["p.get_projection_plane(4)", p.get_projection_plane(4)],
		["p.get_projection_plane(5)", p.get_projection_plane(5)],
		["q.get_projection_plane(0)", q.get_projection_plane(0)],
		["q.get_projection_plane(1)", q.get_projection_plane(1)],
		["q.get_projection_plane(2)", q.get_projection_plane(2)],
		["q.get_projection_plane(3)", q.get_projection_plane(3)],
		["q.get_projection_plane(4)", q.get_projection_plane(4)],
		["q.get_projection_plane(5)", q.get_projection_plane(5)],
	])
	compare("projection_vector2", [p, q, t, v, f, s, n, z], node.projection_vector2(p, q, t, v, f, s, n, z), [
		["p.get_viewport_half_extents()", p.get_viewport_half_extents()],
		["p.get_far_plane_half_extents()", p.get_far_plane_half_extents()],
		["q.get_viewport_half_extents()", q.get_viewport_half_extents()],
	])
	compare("projection_float64", [p, q, t, v, f, s, n, z], node.projection_float64(p, q, t, v, f, s, n, z), [
		["p.determinant()", p.determinant()],
		["q.determinant()", q.determinant()],
		["p.get_z_far()", p.get_z_far()],
		["p.get_z_near()", p.get_z_near()],
		["q.get_z_far()", q.get_z_far()],
		["q.get_z_near()", q.get_z_near()],
		["p.get_aspect()", p.get_aspect()],
		["p.get_fov()", p.get_fov()],
		["Projection.create_frustum(-2,3,-1,4,n,z).get_fov()", Projection.create_frustum(-2, 3, -1, 4, n, z).get_fov()],
		["p.get_lod_multiplier()", p.get_lod_multiplier()],
		["Projection.get_fovy(f,s)", Projection.get_fovy(f, s)],
	])
	compare("projection_int", [p, q, t, v, f, s, n, z], node.projection_int(p, q, t, v, f, s, n, z), [
		["p.get_pixels_per_meter(1920)", p.get_pixels_per_meter(1920)],
	])
	compare("projection_bool", [p, q, t, v, f, s, n, z], node.projection_bool(p, q, t, v, f, s, n, z), [
		["p.is_orthogonal()", p.is_orthogonal()],
		["q.is_orthogonal()", q.is_orthogonal()],
		["p==q", p==q],
		["p==p", p==p],
		["p!=q", p!=q],
	])


func try_color(node: Node, a: Color, b: Color, w: float) -> void:
	compare("color_color", [a, b, w], node.color_color(a, b, w), [
		["a+b", a+b],
		["a-b", a-b],
		["a*b", a*b],
		["a/b", a/b],
		["a*w", a*w],
		["a*2", a*2],
		["2.0*a", 2.0*a],
		["a/2", a/2],
		["-a", -a],
		["a.clamp()", a.clamp()],
		["(a*2).clamp()", (a*2).clamp()],
		["a.clamp(Color(0.2,0.3,0.1,0),Color(0.6,0.5,0.9,0.5))", a.clamp(Color(0.2, 0.3, 0.1, 0), Color(0.6, 0.5, 0.9, 0.5))],
		["a.inverted()", a.inverted()],
		["a.lerp(b,w)", a.lerp(b, w)],
		["a.lightened(w)", a.lightened(w)],
		["a.darkened(w)", a.darkened(w)],
		["a.blend(b)", a.blend(b)],
		["a.blend(Color(1,0,0,0))", a.blend(Color(1, 0, 0, 0))],
		["Color(0,0,0,0).blend(Color(1,0,0,0))", Color(0, 0, 0, 0).blend(Color(1, 0, 0, 0))],
		["a.srgb_to_linear()", a.srgb_to_linear()],
		["a.linear_to_srgb()", a.linear_to_srgb()],
		["Color()", Color()],
		["Color(a,0.25)", Color(a, 0.25)],
		["Color(0.1,0.2,0.3)", Color(0.1, 0.2, 0.3)],
		["Color.hex(0xff8040c0)", Color.hex(0xff8040c0)],
		["Color.hex64(0x7fff80004000c000)", Color.hex64(0x7fff80004000c000)],
		["Color.html(\"#ff8040\")", Color.html("#ff8040")],
		["Color.html(\"f84\")", Color.html("f84")],
		["Color.html(\"F84c\")", Color.html("F84c")],
		["Color.html(\"ff8040c0\")", Color.html("ff8040c0")],
		["Color.from_string(\"sky blue\",a)", Color.from_string("sky blue", a)],
		["Color.from_string(\"Sky-Blue\",a)", Color.from_string("Sky-Blue", a)],
		["Color.from_string(\"nothing\",a)", Color.from_string("nothing", a)],
		["Color.from_string(\"#123\",a)", Color.from_string("#123", a)],
		["Color(\"red\")", Color("red")],
		["Color(\"#12345678\")", Color("#12345678")],
		["Color(\"light_slate_gray\",0.5)", Color("light_slate_gray", 0.5)],
		["Color.from_hsv(w,a.r,a.g)", Color.from_hsv(w, a.r, a.g)],
		["Color.from_hsv(a.r*3,a.g,a.b,0.5)", Color.from_hsv(a.r*3, a.g, a.b, 0.5)],
		["Color.from_hsv(w,0,0.5)", Color.from_hsv(w, 0, 0.5)],
		["Color.from_ok_hsl(w,a.r,a.g)", Color.from_ok_hsl(w, a.r, a.g)],
		["Color.from_ok_hsl(a.b,a.g,a.r,0.5)", Color.from_ok_hsl(a.b, a.g, a.r, 0.5)],
		["Color.from_rgbe9995(0x8a54b2c7)", Color.from_rgbe9995(0x8a54b2c7)],
		["Color.from_rgba8(10,20,30)", Color.from_rgba8(10, 20, 30)],
		["Color.from_rgba8(10,20,30,40)", Color.from_rgba8(10, 20, 30, 40)],
		["with_h(a,w)", with_h(a, w)],
		["with_s(a,w)", with_s(a, w)],
		["with_v(a,w)", with_v(a, w)],
		["with_ok_hsl_h(a,w)", with_ok_hsl_h(a, w)],
		["with_ok_hsl_s(a,w)", with_ok_hsl_s(a, w)],
		["with_ok_hsl_l(a,w)", with_ok_hsl_l(a, w)],
		["with_r8(a,77)", with_r8(a, 77)],
		["with_g8(a,77)", with_g8(a, 77)],
		["with_b8(a,77)", with_b8(a, 77)],
		["with_a8(a,77)", with_a8(a, 77)],
	])
	compare("color_int", [a, b, w], node.color_int(a, b, w), [
		["a.to_argb32()", a.to_argb32()],
		["a.to_argb64()", a.to_argb64()],
		["a.to_abgr32()", a.to_abgr32()],
		["a.to_abgr64()", a.to_abgr64()],
		["a.to_rgba32()", a.to_rgba32()],
		["a.to_rgba64()", a.to_rgba64()],
		["a.r8", a.r8],
		["a.g8", a.g8],
		["a.b8", a.b8],
		["a.a8", a.a8],
	])
	compare("color_float64", [a, b, w], node.color_float64(a, b, w), [
		["a.get_luminance()", a.get_luminance()],
		["a.h", a.h],
		["a.s", a.s],
		["a.v", a.v],
		["a.ok_hsl_h", a.ok_hsl_h],
		["a.ok_hsl_s", a.ok_hsl_s],
		["a.ok_hsl_l", a.ok_hsl_l],
	])
	compare("color_string", [a, b, w], node.color_string(a, b, w), [
		["a.to_html()", a.to_html()],
		["a.to_html(false)", a.to_html(false)],
		["(a*2).to_html()", (a*2).to_html()],
	])
	compare("color_bool", [a, b, w], node.color_bool(a, b, w), [
		["a.is_equal_approx(b)", a.is_equal_approx(b)],
		["a.is_equal_approx(a)", a.is_equal_approx(a)],
		["a==b", a==b],
		["a==a", a==a],
		["a!=b", a!=b],
		["Color.html_is_valid(\"#fff\")", Color.html_is_valid("#fff")],
		["Color.html_is_valid(\"ff8040c0\")", Color.html_is_valid("ff8040c0")],
		["Color.html_is_valid(\"fffff\")", Color.html_is_valid("fffff")],
		["Color.html_is_valid(\"ggg\")", Color.html_is_valid("ggg")],
		["Color.html_is_valid(\"\")", Color.html_is_valid("")],
		["Color.html_is_valid(\"#\")", Color.html_is_valid("#")],
	])


func try_colors(node: Node) -> void:
	compare("colors_color", [], node.colors_color(), [
		["Color.ALICE_BLUE", Color.ALICE_BLUE],
		["Color.ANTIQUE_WHITE", Color.ANTIQUE_WHITE],
		["Color.AQUA", Color.AQUA],
		["Color.AQUAMARINE", Color.AQUAMARINE],
		["Color.AZURE", Color.AZURE],
		["Color.BEIGE", Color.BEIGE],
		["Color.BISQUE", Color.BISQUE],
		["Color.BLACK", Color.BLACK],
		["Color.BLANCHED_ALMOND", Color.BLANCHED_ALMOND],
		["Color.BLUE", Color.BLUE],
		["Color.BLUE_VIOLET", Color.BLUE_VIOLET],
		["Color.BROWN", Color.BROWN],
		["Color.BURLYWOOD", Color.BURLYWOOD],
		["Color.CADET_BLUE", Color.CADET_BLUE],
		["Color.CHARTREUSE", Color.CHARTREUSE],
		["Color.CHOCOLATE", Color.CHOCOLATE],
		["Color.CORAL", Color.CORAL],
		["Color.CORNFLOWER_BLUE", Color.CORNFLOWER_BLUE],
		["Color.CORNSILK", Color.CORNSILK],
		["Color.CRIMSON", Color.CRIMSON],
		["Color.CYAN", Color.CYAN],
		["Color.DARK_BLUE", Color.DARK_BLUE],
		["Color.DARK_CYAN", Color.DARK_CYAN],
		["Color.DARK_GOLDENROD", Color.DARK_GOLDENROD],
		["Color.DARK_GRAY", Color.DARK_GRAY],
		["Color.DARK_GREEN", Color.DARK_GREEN],
		["Color.DARK_KHAKI", Color.DARK_KHAKI],
		["Color.DARK_MAGENTA", Color.DARK_MAGENTA],
		["Color.DARK_OLIVE_GREEN", Color.DARK_OLIVE_GREEN],
		["Color.DARK_ORANGE", Color.DARK_ORANGE],
		["Color.DARK_ORCHID", Color.DARK_ORCHID],
		["Color.DARK_RED", Color.DARK_RED],
		["Color.DARK_SALMON", Color.DARK_SALMON],
		["Color.DARK_SEA_GREEN", Color.DARK_SEA_GREEN],
		["Color.DARK_SLATE_BLUE", Color.DARK_SLATE_BLUE],
		["Color.DARK_SLATE_GRAY", Color.DARK_SLATE_GRAY],
		["Color.DARK_TURQUOISE", Color.DARK_TURQUOISE],
		["Color.DARK_VIOLET", Color.DARK_VIOLET],
		["Color.DEEP_PINK", Color.DEEP_PINK],
		["Color.DEEP_SKY_BLUE", Color.DEEP_SKY_BLUE],
		["Color.DIM_GRAY", Color.DIM_GRAY],
		["Color.DODGER_BLUE", Color.DODGER_BLUE],
		["Color.FIREBRICK", Color.FIREBRICK],
		["Color.FLORAL_WHITE", Color.FLORAL_WHITE],
		["Color.FOREST_GREEN", Color.FOREST_GREEN],
		["Color.FUCHSIA", Color.FUCHSIA],
		["Color.GAINSBORO", Color.GAINSBORO],
		["Color.GHOST_WHITE", Color.GHOST_WHITE],
		["Color.GOLD", Color.GOLD],
		["Color.GOLDENROD", Color.GOLDENROD],
		["Color.GRAY", Color.GRAY],
		["Color.GREEN", Color.GREEN],
		["Color.GREEN_YELLOW", Color.GREEN_YELLOW],
		["Color.HONEYDEW", Color.HONEYDEW],
		["Color.HOT_PINK", Color.HOT_PINK],
		["Color.INDIAN_RED", Color.INDIAN_RED],
		["Color.INDIGO", Color.INDIGO],
		["Color.IVORY", Color.IVORY],
		["Color.KHAKI", Color.KHAKI],
		["Color.LAVENDER", Color.LAVENDER],
		["Color.LAVENDER_BLUSH", Color.LAVENDER_BLUSH],
		["Color.LAWN_GREEN", Color.LAWN_GREEN],
		["Color.LEMON_CHIFFON", Color.LEMON_CHIFFON],
		["Color.LIGHT_BLUE", Color.LIGHT_BLUE],
		["Color.LIGHT_CORAL", Color.LIGHT_CORAL],
		["Color.LIGHT_CYAN", Color.LIGHT_CYAN],
		["Color.LIGHT_GOLDENROD", Color.LIGHT_GOLDENROD],
		["Color.LIGHT_GRAY", Color.LIGHT_GRAY],
		["Color.LIGHT_GREEN", Color.LIGHT_GREEN],
		["Color.LIGHT_PINK", Color.LIGHT_PINK],
		["Color.LIGHT_SALMON", Color.LIGHT_SALMON],
		["Color.LIGHT_SEA_GREEN", Color.LIGHT_SEA_GREEN],
		["Color.LIGHT_SKY_BLUE", Color.LIGHT_SKY_BLUE],
		["Color.LIGHT_SLATE_GRAY", Color.LIGHT_SLATE_GRAY],
		["Color.LIGHT_STEEL_BLUE", Color.LIGHT_STEEL_BLUE],
		["Color.LIGHT_YELLOW", Color.LIGHT_YELLOW],
		["Color.LIME", Color.LIME],
		["Color.LIME_GREEN", Color.LIME_GREEN],
		["Color.LINEN", Color.LINEN],
		["Color.MAGENTA", Color.MAGENTA],
		["Color.MAROON", Color.MAROON],
		["Color.MEDIUM_AQUAMARINE", Color.MEDIUM_AQUAMARINE],
		["Color.MEDIUM_BLUE", Color.MEDIUM_BLUE],
		["Color.MEDIUM_ORCHID", Color.MEDIUM_ORCHID],
		["Color.MEDIUM_PURPLE", Color.MEDIUM_PURPLE],
		["Color.MEDIUM_SEA_GREEN", Color.MEDIUM_SEA_GREEN],
		["Color.MEDIUM_SLATE_BLUE", Color.MEDIUM_SLATE_BLUE],
		["Color.MEDIUM_SPRING_GREEN", Color.MEDIUM_SPRING_GREEN],
		["Color.MEDIUM_TURQUOISE", Color.MEDIUM_TURQUOISE],
		["Color.MEDIUM_VIOLET_RED", Color.MEDIUM_VIOLET_RED],
		["Color.MIDNIGHT_BLUE", Color.MIDNIGHT_BLUE],
		["Color.MINT_CREAM", Color.MINT_CREAM],
		["Color.MISTY_ROSE", Color.MISTY_ROSE],
		["Color.MOCCASIN", Color.MOCCASIN],
		["Color.NAVAJO_WHITE", Color.NAVAJO_WHITE],
		["Color.NAVY_BLUE", Color.NAVY_BLUE],
		["Color.OLD_LACE", Color.OLD_LACE],
		["Color.OLIVE", Color.OLIVE],
		["Color.OLIVE_DRAB", Color.OLIVE_DRAB],
		["Color.ORANGE", Color.ORANGE],
		["Color.ORANGE_RED", Color.ORANGE_RED],
		["Color.ORCHID", Color.ORCHID],
		["Color.PALE_GOLDENROD", Color.PALE_GOLDENROD],
		["Color.PALE_GREEN", Color.PALE_GREEN],
		["Color.PALE_TURQUOISE", Color.PALE_TURQUOISE],
		["Color.PALE_VIOLET_RED", Color.PALE_VIOLET_RED],
		["Color.PAPAYA_WHIP", Color.PAPAYA_WHIP],
		["Color.PEACH_PUFF", Color.PEACH_PUFF],
		["Color.PERU", Color.PERU],
		["Color.PINK", Color.PINK],
		["Color.PLUM", Color.PLUM],
		["Color.POWDER_BLUE", Color.POWDER_BLUE],
		["Color.PURPLE", Color.PURPLE],
		["Color.REBECCA_PURPLE", Color.REBECCA_PURPLE],
		["Color.RED", Color.RED],
		["Color.ROSY_BROWN", Color.ROSY_BROWN],
		["Color.ROYAL_BLUE", Color.ROYAL_BLUE],
		["Color.SADDLE_BROWN", Color.SADDLE_BROWN],
		["Color.SALMON", Color.SALMON],
		["Color.SANDY_BROWN", Color.SANDY_BROWN],
		["Color.SEA_GREEN", Color.SEA_GREEN],
		["Color.SEASHELL", Color.SEASHELL],
		["Color.SIENNA", Color.SIENNA],
		["Color.SILVER", Color.SILVER],
		["Color.SKY_BLUE", Color.SKY_BLUE],
		["Color.SLATE_BLUE", Color.SLATE_BLUE],
		["Color.SLATE_GRAY", Color.SLATE_GRAY],
		["Color.SNOW", Color.SNOW],
		["Color.SPRING_GREEN", Color.SPRING_GREEN],
		["Color.STEEL_BLUE", Color.STEEL_BLUE],
		["Color.TAN", Color.TAN],
		["Color.TEAL", Color.TEAL],
		["Color.THISTLE", Color.THISTLE],
		["Color.TOMATO", Color.TOMATO],
		["Color.TRANSPARENT", Color.TRANSPARENT],
		["Color.TURQUOISE", Color.TURQUOISE],
		["Color.VIOLET", Color.VIOLET],
		["Color.WEB_GRAY", Color.WEB_GRAY],
		["Color.WEB_GREEN", Color.WEB_GREEN],
		["Color.WEB_MAROON", Color.WEB_MAROON],
		["Color.WEB_PURPLE", Color.WEB_PURPLE],
		["Color.WHEAT", Color.WHEAT],
		["Color.WHITE", Color.WHITE],
		["Color.WHITE_SMOKE", Color.WHITE_SMOKE],
		["Color.YELLOW", Color.YELLOW],
		["Color.YELLOW_GREEN", Color.YELLOW_GREEN],
	])


func with_h(color: Color, value: float) -> Color:
	color.h = value
	return color


func with_s(color: Color, value: float) -> Color:
	color.s = value
	return color


func with_v(color: Color, value: float) -> Color:
	color.v = value
	return color


func with_ok_hsl_h(color: Color, value: float) -> Color:
	color.ok_hsl_h = value
	return color


func with_ok_hsl_s(color: Color, value: float) -> Color:
	color.ok_hsl_s = value
	return color


func with_ok_hsl_l(color: Color, value: float) -> Color:
	color.ok_hsl_l = value
	return color


func with_r8(color: Color, value: int) -> Color:
	color.r8 = value
	return color


func with_g8(color: Color, value: int) -> Color:
	color.g8 = value
	return color


func with_b8(color: Color, value: int) -> Color:
	color.b8 = value
	return color


func with_a8(color: Color, value: int) -> Color:
	color.a8 = value
	return color


func or_none(answer: Variant) -> Vector3:
	return Vector3(99, 99, 99) if answer == null else answer


func compare(what: String, given: Array, got: Array, wanted: Array) -> void:
	if got.size() != wanted.size():
		failed += 1
		print("FAILED: %s has %d answers, not %d" % [what, got.size(), wanted.size()])
		return
	for i in got.size():
		if not same(got[i], wanted[i][1]):
			failed += 1
			if failed < 30:
				print("FAILED: %s %s: %s, Godot says %s, for %s" % [what, wanted[i][0], got[i], wanted[i][1], given])


func same(a: Variant, b: Variant) -> bool:
	if typeof(a) != typeof(b):
		return false
	match typeof(a):
		TYPE_FLOAT:
			return (is_nan(a) and is_nan(b)) or a == b or absf(a - b) <= 1e-3 * maxf(1, absf(b))
		TYPE_VECTOR2:
			return same(a.x, b.x) and same(a.y, b.y)
		TYPE_VECTOR3:
			return same(a.x, b.x) and same(a.y, b.y) and same(a.z, b.z)
		TYPE_VECTOR4, TYPE_QUATERNION:
			return same(a.x, b.x) and same(a.y, b.y) and same(a.z, b.z) and same(a.w, b.w)
		TYPE_BASIS:
			return same(a.x, b.x) and same(a.y, b.y) and same(a.z, b.z)
		TYPE_TRANSFORM3D:
			return same(a.basis, b.basis) and same(a.origin, b.origin)
		TYPE_TRANSFORM2D:
			return same(a.x, b.x) and same(a.y, b.y) and same(a.origin, b.origin)
		TYPE_RECT2, TYPE_AABB:
			return same(a.position, b.position) and same(a.size, b.size)
		TYPE_COLOR:
			return same(a.r, b.r) and same(a.g, b.g) and same(a.b, b.b) and same(a.a, b.a)
		TYPE_PROJECTION:
			return same(a.x, b.x) and same(a.y, b.y) and same(a.z, b.z) and same(a.w, b.w)
		TYPE_PLANE:
			return same(a.normal, b.normal) and same(a.d, b.d)
	return a == b
