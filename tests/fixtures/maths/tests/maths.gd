extends SceneTree
# The rest of Gojo's maths against Godot's own. Each line of maths is written in both languages.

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
	print("ok: " if failed == 0 else "FAILED: ", "turns and transforms give what Godot's give, except in ", failed)
	print("TEST DONE")
	quit()


func part() -> float:
	return random.randf_range(-9, 9)


func direction() -> Vector3:
	return Vector3(part(), part(), part()).normalized()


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
		TYPE_PLANE:
			return same(a.normal, b.normal) and same(a.d, b.d)
	return a == b
