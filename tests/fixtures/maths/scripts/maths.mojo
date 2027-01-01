from godot import *


struct Maths(Script):
    var node: Node

    def vector3i_int(self, a: Vector3i, b: Vector3i, c: Vector3i, d: Vector3i) -> List[Int]:
        return [
            a.length_squared(),
            a.distance_squared_to(b),
            a.max_axis_index(),
            a.min_axis_index(),
        ]

    def vector3i_float64(self, a: Vector3i, b: Vector3i, c: Vector3i, d: Vector3i) -> List[Float64]:
        return [
            a.length(),
            a.distance_to(b),
        ]

    def vector3i_vector3i(self, a: Vector3i, b: Vector3i, c: Vector3i, d: Vector3i) -> List[Vector3i]:
        return [
            a.sign(),
            a.abs(),
            a.clamp(c, d),
            a.clampi(-2, 3),
            a.snapped(b),
            a.snappedi(3),
            a.min(b),
            a.mini(1),
            a.max(b),
            a.maxi(1),
            a+b,
            a-b,
            a*b,
            a/b,
            a%b,
            a*3,
            3*a,
            a/2,
            a%4,
            -a,
            Vector3i(Vector3(a)*0.3),
            Vector3i.ZERO,
            Vector3i.ONE,
            Vector3i.MIN,
            Vector3i.MAX,
            Vector3i.LEFT,
            Vector3i.RIGHT,
            Vector3i.UP,
            Vector3i.DOWN,
            Vector3i.FORWARD,
            Vector3i.BACK,
        ]

    def vector3i_bool(self, a: Vector3i, b: Vector3i, c: Vector3i, d: Vector3i) -> List[Bool]:
        return [
            a==b,
            a==a,
            a!=b,
            a<b,
            a<=b,
            a>b,
            a>=b,
            a<=a,
        ]

    def vector3i_vector3(self, a: Vector3i, b: Vector3i, c: Vector3i, d: Vector3i) -> List[Vector3]:
        return [
            a*0.5,
            a/0.5,
            Vector3(a),
        ]

    def vector4i_int(self, a: Vector4i, b: Vector4i, c: Vector4i, d: Vector4i) -> List[Int]:
        return [
            a.length_squared(),
            a.distance_squared_to(b),
            a.max_axis_index(),
            a.min_axis_index(),
        ]

    def vector4i_float64(self, a: Vector4i, b: Vector4i, c: Vector4i, d: Vector4i) -> List[Float64]:
        return [
            a.length(),
            a.distance_to(b),
        ]

    def vector4i_vector4i(self, a: Vector4i, b: Vector4i, c: Vector4i, d: Vector4i) -> List[Vector4i]:
        return [
            a.sign(),
            a.abs(),
            a.clamp(c, d),
            a.clampi(-2, 3),
            a.snapped(b),
            a.snappedi(3),
            a.min(b),
            a.mini(1),
            a.max(b),
            a.maxi(1),
            a+b,
            a-b,
            a*b,
            a/b,
            a%b,
            a*3,
            3*a,
            a/2,
            a%4,
            -a,
            Vector4i(Vector4(a)*0.3),
            Vector4i.ZERO,
            Vector4i.ONE,
            Vector4i.MIN,
            Vector4i.MAX,
        ]

    def vector4i_bool(self, a: Vector4i, b: Vector4i, c: Vector4i, d: Vector4i) -> List[Bool]:
        return [
            a==b,
            a==a,
            a!=b,
            a<b,
            a<=b,
            a>b,
            a>=b,
            a<=a,
        ]

    def vector4i_vector4(self, a: Vector4i, b: Vector4i, c: Vector4i, d: Vector4i) -> List[Vector4]:
        return [
            a*0.5,
            a/0.5,
            Vector4(a),
        ]

    def vector4_float64(self, a: Vector4, b: Vector4, c: Vector4, d: Vector4, w: Float64) -> List[Float64]:
        return [
            a.length(),
            a.length_squared(),
            a.distance_to(b),
            a.distance_squared_to(b),
            a.dot(b),
        ]

    def vector4_vector4(self, a: Vector4, b: Vector4, c: Vector4, d: Vector4, w: Float64) -> List[Vector4]:
        return [
            a.normalized(),
            a.direction_to(b),
            a.posmod(1.5),
            a.posmod(-1.5),
            a.posmodv(b),
            a.lerp(b, w),
            a.cubic_interpolate(b, c, d, w),
            a.cubic_interpolate_in_time(b, c, d, w, 0.7, -0.4, 1.6),
            a.floor(),
            a.ceil(),
            a.round(),
            a.abs(),
            a.sign(),
            a.clamp(c, d),
            a.clampf(-1, 1.5),
            a.snapped(b),
            a.snappedf(0.25),
            a.min(b),
            a.minf(0.5),
            a.max(b),
            a.maxf(0.5),
            a.inverse(),
            a+b,
            a-b,
            a*b,
            a/b,
            a*w,
            a/2,
            a*3,
            2.0*a,
            -a,
            Vector4.ZERO,
            Vector4.ONE,
            Vector4.INF,
        ]

    def vector4_int(self, a: Vector4, b: Vector4, c: Vector4, d: Vector4, w: Float64) -> List[Int]:
        return [
            a.max_axis_index(),
            a.min_axis_index(),
        ]

    def vector4_bool(self, a: Vector4, b: Vector4, c: Vector4, d: Vector4, w: Float64) -> List[Bool]:
        return [
            a.is_normalized(),
            a.is_equal_approx(b),
            a.is_equal_approx(a),
            a.is_zero_approx(),
            a.is_finite(),
            a==b,
            a==a,
            a!=b,
            a<b,
            a<=b,
            a>b,
            a>=b,
            a<=a,
        ]

    def quaternion_float64(self, a: Quaternion, b: Quaternion, c: Quaternion, d: Quaternion, v: Vector3, n: Vector3, w: Float64) -> List[Float64]:
        return [
            a.length(),
            (a*2).length_squared(),
            a.angle_to(b),
            a.dot(b),
            a.get_angle(),
        ]

    def quaternion_quaternion(self, a: Quaternion, b: Quaternion, c: Quaternion, d: Quaternion, v: Vector3, n: Vector3, w: Float64) -> List[Quaternion]:
        return [
            (a*3).normalized(),
            a.inverse(),
            a.log(),
            a.log().exp(),
            a.slerp(b, w),
            a.slerp(-b, w),
            a.slerpni(b, w),
            a.spherical_cubic_interpolate(b, c, d, w),
            a.spherical_cubic_interpolate_in_time(b, c, d, w, 0.7, -0.4, 1.6),
            Quaternion.from_euler(v),
            Quaternion(n, w),
            Quaternion(v, n),
            Quaternion(v, -v),
            Quaternion(v, v),
            Quaternion(Basis(a)),
            a+b,
            a-b,
            a*b,
            a*2,
            a*w,
            2.0*a,
            a/2,
            -a,
            Quaternion(),
            Quaternion.IDENTITY,
        ]

    def quaternion_vector3(self, a: Quaternion, b: Quaternion, c: Quaternion, d: Quaternion, v: Vector3, n: Vector3, w: Float64) -> List[Vector3]:
        return [
            a.get_euler(),
            a.get_euler(0),
            a.get_euler(1),
            a.get_euler(2),
            a.get_euler(3),
            a.get_euler(4),
            a.get_euler(5),
            a.get_axis(),
            a*v,
            v*a,
        ]

    def quaternion_bool(self, a: Quaternion, b: Quaternion, c: Quaternion, d: Quaternion, v: Vector3, n: Vector3, w: Float64) -> List[Bool]:
        return [
            a.is_normalized(),
            (a*2).is_normalized(),
            a.is_equal_approx(b),
            a.is_equal_approx(a),
            a.is_finite(),
            a==b,
            a==a,
            a!=b,
        ]

    def basis_basis(self, a: Basis, b: Basis, t: Basis, v: Vector3, n: Vector3, w: Float64) -> List[Basis]:
        return [
            a.inverse(),
            a.transposed(),
            a.orthonormalized(),
            a.rotated(n, w),
            a.scaled(v),
            a.scaled_local(v),
            t.slerp(Basis(n, w), 0.3),
            Basis.from_scale(v),
            Basis.looking_at(v),
            Basis.looking_at(v, n),
            Basis.looking_at(v, n, True),
            Basis.from_euler(v),
            Basis.from_euler(v, 0),
            Basis.from_euler(v, 1),
            Basis.from_euler(v, 2),
            Basis.from_euler(v, 3),
            Basis.from_euler(v, 4),
            Basis.from_euler(v, 5),
            a*b,
            a*2,
            a*w,
            a/2,
            Basis(n, w),
            Basis(t.get_rotation_quaternion()),
            Basis.IDENTITY,
            Basis.FLIP_X,
            Basis.FLIP_Y,
            Basis.FLIP_Z,
        ]

    def basis_vector3(self, a: Basis, b: Basis, t: Basis, v: Vector3, n: Vector3, w: Float64) -> List[Vector3]:
        return [
            a.get_scale(),
            t.get_euler(),
            t.get_euler(0),
            t.get_euler(1),
            t.get_euler(2),
            t.get_euler(3),
            t.get_euler(4),
            t.get_euler(5),
            a*v,
            v*a,
        ]

    def basis_float64(self, a: Basis, b: Basis, t: Basis, v: Vector3, n: Vector3, w: Float64) -> List[Float64]:
        return [
            a.determinant(),
            a.tdotx(v),
            a.tdoty(v),
            a.tdotz(v),
        ]

    def basis_quaternion(self, a: Basis, b: Basis, t: Basis, v: Vector3, n: Vector3, w: Float64) -> List[Quaternion]:
        return [
            a.get_rotation_quaternion(),
        ]

    def basis_bool(self, a: Basis, b: Basis, t: Basis, v: Vector3, n: Vector3, w: Float64) -> List[Bool]:
        return [
            a.is_conformal(),
            t.is_conformal(),
            (t*2).is_conformal(),
            a.is_orthonormal(),
            t.is_orthonormal(),
            a.is_equal_approx(b),
            a.is_equal_approx(a),
            a.is_finite(),
            a==b,
            a==a,
            a!=b,
        ]

    def transform3d_transform3d(self, a: Transform3D, b: Transform3D, t: Transform3D, v: Vector3, n: Vector3, w: Float64) -> List[Transform3D]:
        return [
            t.inverse(),
            a.affine_inverse(),
            a.orthonormalized(),
            a.rotated(n, w),
            a.rotated_local(n, w),
            a.scaled(v),
            a.scaled_local(v),
            a.translated(v),
            a.translated_local(v),
            a.looking_at(v),
            a.looking_at(v, n),
            a.looking_at(v, n, True),
            a.interpolate_with(b, w),
            a*b,
            a*2,
            a*w,
            a/2,
            Transform3D(v, n, v.cross(n), v),
            Transform3D.IDENTITY,
            Transform3D.FLIP_X,
            Transform3D.FLIP_Y,
            Transform3D.FLIP_Z,
        ]

    def transform3d_vector3(self, a: Transform3D, b: Transform3D, t: Transform3D, v: Vector3, n: Vector3, w: Float64) -> List[Vector3]:
        return [
            a*v,
            v*a,
            (a*List[Vector3]([v, n]))[1],
        ]

    def transform3d_aabb(self, a: Transform3D, b: Transform3D, t: Transform3D, v: Vector3, n: Vector3, w: Float64) -> List[AABB]:
        return [
            a*AABB(v, n),
            AABB(v, n)*a,
        ]

    def transform3d_plane(self, a: Transform3D, b: Transform3D, t: Transform3D, v: Vector3, n: Vector3, w: Float64) -> List[Plane]:
        return [
            a*Plane(n, w),
            Plane(n, w)*a,
        ]

    def transform3d_bool(self, a: Transform3D, b: Transform3D, t: Transform3D, v: Vector3, n: Vector3, w: Float64) -> List[Bool]:
        return [
            a.is_equal_approx(b),
            a.is_equal_approx(a),
            a.is_finite(),
            a==b,
            a==a,
            a!=b,
        ]

    def transform2d_transform2d(self, a: Transform2D, b: Transform2D, t: Transform2D, v: Vector2, w: Float64) -> List[Transform2D]:
        return [
            t.inverse(),
            a.affine_inverse(),
            a.orthonormalized(),
            a.rotated(w),
            a.rotated_local(w),
            a.scaled(v),
            a.scaled_local(v),
            a.translated(v),
            a.translated_local(v),
            a.interpolate_with(b, w),
            a.looking_at(),
            a.looking_at(v),
            a*b,
            a*2,
            a*w,
            a/2,
            Transform2D(w, v),
            Transform2D(w, Vector2(2, 3), 0.2, v),
            Transform2D.IDENTITY,
            Transform2D.FLIP_X,
            Transform2D.FLIP_Y,
        ]

    def transform2d_vector2(self, a: Transform2D, b: Transform2D, t: Transform2D, v: Vector2, w: Float64) -> List[Vector2]:
        return [
            a.get_origin(),
            a.get_scale(),
            a.basis_xform(v),
            a.basis_xform_inv(v),
            a*v,
            v*a,
            (a*List[Vector2]([v, v]))[1],
        ]

    def transform2d_float64(self, a: Transform2D, b: Transform2D, t: Transform2D, v: Vector2, w: Float64) -> List[Float64]:
        return [
            a.get_rotation(),
            a.get_skew(),
            a.determinant(),
        ]

    def transform2d_rect2(self, a: Transform2D, b: Transform2D, t: Transform2D, v: Vector2, w: Float64) -> List[Rect2]:
        return [
            a*Rect2(v, Vector2(2, 3)),
            Rect2(v, Vector2(2, 3))*a,
        ]

    def transform2d_bool(self, a: Transform2D, b: Transform2D, t: Transform2D, v: Vector2, w: Float64) -> List[Bool]:
        return [
            a.is_conformal(),
            t.is_conformal(),
            a.is_equal_approx(b),
            a.is_equal_approx(a),
            a.is_finite(),
            a==b,
            a==a,
            a!=b,
        ]
