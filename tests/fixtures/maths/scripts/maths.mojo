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

    def rect2_rect2(self, a: Rect2, b: Rect2, v: Vector2) -> List[Rect2]:
        return [
            Rect2(a.position, a.size),
            a.abs(),
            a.intersection(b),
            a.merge(b),
            a.expand(v),
            a.grow(2),
            a.grow(-1),
            a.grow_side(0, 3),
            a.grow_side(1, 3),
            a.grow_side(2, 3),
            a.grow_side(3, 3),
            a.grow_individual(1, 2, 3, 4),
            Rect2(1, 2, 3, 4),
            Rect2(),
            Rect2(Rect2i(1, -2, 3, 4)),
        ]

    def rect2_vector2(self, a: Rect2, b: Rect2, v: Vector2) -> List[Vector2]:
        return [
            a.get_center(),
            a.end(),
            a.get_support(v),
        ]

    def rect2_float64(self, a: Rect2, b: Rect2, v: Vector2) -> List[Float64]:
        return [
            a.get_area(),
        ]

    def rect2_bool(self, a: Rect2, b: Rect2, v: Vector2) -> List[Bool]:
        return [
            a.has_area(),
            a.has_point(v),
            a.has_point(a.position),
            a.has_point(a.end()),
            a.intersects(b),
            a.intersects(a),
            a.encloses(b),
            a.encloses(a),
            a.grow(3).encloses(b),
            a==b,
            a==a,
            a!=b,
            a.is_equal_approx(b),
            a.is_equal_approx(a),
            a.is_finite(),
            a.intersects(b, True),
            Rect2(0, 0, 2, 2).intersects(Rect2(2, 0, 1, 1)),
            Rect2(0, 0, 2, 2).intersects(Rect2(2, 0, 1, 1), True),
        ]

    def rect2i_rect2i(self, a: Rect2i, b: Rect2i, v: Vector2i) -> List[Rect2i]:
        return [
            Rect2i(a.position, a.size),
            a.abs(),
            a.intersection(b),
            a.merge(b),
            a.expand(v),
            a.grow(2),
            a.grow(-1),
            a.grow_side(0, 3),
            a.grow_side(1, 3),
            a.grow_side(2, 3),
            a.grow_side(3, 3),
            a.grow_individual(1, 2, 3, 4),
            Rect2i(1, 2, 3, 4),
            Rect2i(),
            Rect2i(Rect2(-1.5, 2.5, 3.7, 4.2)),
        ]

    def rect2i_vector2i(self, a: Rect2i, b: Rect2i, v: Vector2i) -> List[Vector2i]:
        return [
            a.get_center(),
            a.end(),
        ]

    def rect2i_int(self, a: Rect2i, b: Rect2i, v: Vector2i) -> List[Int]:
        return [
            a.get_area(),
        ]

    def rect2i_bool(self, a: Rect2i, b: Rect2i, v: Vector2i) -> List[Bool]:
        return [
            a.has_area(),
            a.has_point(v),
            a.has_point(a.position),
            a.has_point(a.end()),
            a.intersects(b),
            a.intersects(a),
            a.encloses(b),
            a.encloses(a),
            a.grow(3).encloses(b),
            a==b,
            a==a,
            a!=b,
            Rect2i(0, 0, 2, 2).intersects(Rect2i(2, 0, 1, 1)),
        ]

    def aabb_aabb(self, a: AABB, b: AABB, p: Plane, v: Vector3, n: Vector3) -> List[AABB]:
        return [
            a.abs(),
            a.intersection(b),
            a.merge(b),
            a.expand(v),
            a.grow(1.5),
            AABB(),
        ]

    def aabb_vector3(self, a: AABB, b: AABB, p: Plane, v: Vector3, n: Vector3) -> List[Vector3]:
        return [
            a.get_center(),
            a.end(),
            a.get_support(n),
            a.get_longest_axis(),
            a.get_shortest_axis(),
            a.get_endpoint(0),
            a.get_endpoint(1),
            a.get_endpoint(2),
            a.get_endpoint(3),
            a.get_endpoint(4),
            a.get_endpoint(5),
            a.get_endpoint(6),
            a.get_endpoint(7),
            a.intersects_segment(v, -v).or_else(Vector3(99, 99, 99)),
            a.intersects_segment(v, v+n*9).or_else(Vector3(99, 99, 99)),
            a.intersects_segment(a.get_center(), v).or_else(Vector3(99, 99, 99)),
            a.intersects_ray(v, n).or_else(Vector3(99, 99, 99)),
            a.intersects_ray(v, -v).or_else(Vector3(99, 99, 99)),
            a.intersects_ray(a.get_center(), n).or_else(Vector3(99, 99, 99)),
            a.intersects_ray(v, Vector3(0, 1, 0)).or_else(Vector3(99, 99, 99)),
        ]

    def aabb_float64(self, a: AABB, b: AABB, p: Plane, v: Vector3, n: Vector3) -> List[Float64]:
        return [
            a.get_volume(),
            a.get_longest_axis_size(),
            a.get_shortest_axis_size(),
        ]

    def aabb_int(self, a: AABB, b: AABB, p: Plane, v: Vector3, n: Vector3) -> List[Int]:
        return [
            a.get_longest_axis_index(),
            a.get_shortest_axis_index(),
        ]

    def aabb_bool(self, a: AABB, b: AABB, p: Plane, v: Vector3, n: Vector3) -> List[Bool]:
        return [
            a.has_volume(),
            a.has_surface(),
            AABB(v, Vector3(1, 0, 0)).has_surface(),
            a.has_point(v),
            a.has_point(a.position),
            a.is_equal_approx(b),
            a.is_equal_approx(a),
            a.is_finite(),
            a.intersects(b),
            a.intersects(a),
            a.encloses(b),
            a.encloses(a),
            a.grow(4).encloses(b),
            a.intersects_plane(p),
            a==b,
            a==a,
            a!=b,
        ]

    def plane_plane(self, a: Plane, b: Plane, c: Plane, v: Vector3, n: Vector3) -> List[Plane]:
        return [
            a.normalized(),
            Plane(v, 3).normalized(),
            -a,
            Plane(),
            Plane(n),
            Plane(n, 2),
            Plane(n, v),
            Plane(v, n, v.cross(n)),
            Plane(1, 2, 3, 4),
            Plane.PLANE_YZ,
            Plane.PLANE_XZ,
            Plane.PLANE_XY,
            Plane(Vector3(), 3).normalized(),
        ]

    def plane_vector3(self, a: Plane, b: Plane, c: Plane, v: Vector3, n: Vector3) -> List[Vector3]:
        return [
            a.get_center(),
            a.project(v),
            a.intersect_3(b, c).or_else(Vector3(99, 99, 99)),
            a.intersect_3(a, c).or_else(Vector3(99, 99, 99)),
            a.intersects_ray(v, n).or_else(Vector3(99, 99, 99)),
            a.intersects_ray(v, -n).or_else(Vector3(99, 99, 99)),
            a.intersects_segment(v, -v).or_else(Vector3(99, 99, 99)),
            a.intersects_segment(v, v+n).or_else(Vector3(99, 99, 99)),
        ]

    def plane_float64(self, a: Plane, b: Plane, c: Plane, v: Vector3, n: Vector3) -> List[Float64]:
        return [
            a.distance_to(v),
            Float64(a.normal.x),
        ]

    def plane_bool(self, a: Plane, b: Plane, c: Plane, v: Vector3, n: Vector3) -> List[Bool]:
        return [
            a.is_equal_approx(b),
            a.is_equal_approx(a),
            a.is_finite(),
            a.is_point_over(v),
            a.has_point(v),
            a.has_point(a.project(v), 0.001),
            a.has_point(v, 2),
            a==b,
            a==a,
            a!=b,
        ]

    def projection_projection(self, p: Projection, q: Projection, t: Transform3D, v: Vector4, f: Float64, s: Float64, n: Float64, z: Float64) -> List[Projection]:
        return [
            Projection.create_perspective(f, s, n, z),
            Projection.create_perspective(f, s, n, z, True),
            Projection.create_orthogonal(-2, 3, -1, 4, n, z),
            Projection.create_orthogonal_aspect(f, s, n, z),
            Projection.create_orthogonal_aspect(f, s, n, z, True),
            Projection.create_frustum(-2, 3, -1, 4, n, z),
            Projection.create_frustum_aspect(2, s, Vector2(0.1, -0.2), n, z),
            Projection.create_frustum_aspect(2, s, Vector2(0.1, -0.2), n, z, True),
            Projection.create_perspective_hmd(f, s, n, z, False, 0, 0.06, 2),
            Projection.create_perspective_hmd(f, s, n, z, False, 1, 0.06, 2),
            Projection.create_perspective_hmd(f, s, n, z, False, 2, 0.06, 2),
            Projection.create_perspective_hmd(f, s, n, z, True, 1, 0.06, 2),
            Projection.create_for_hmd(0, s, 0.06, 0.15, 0.04, 1.5, n, z),
            Projection.create_for_hmd(1, s, 0.06, 0.15, 0.04, 1.5, n, z),
            Projection.create_for_hmd(2, s, 0.06, 0.15, 0.04, 1.5, n, z),
            Projection.create_depth_correction(True),
            Projection.create_depth_correction(False),
            Projection.create_light_atlas_rect(Rect2(0.1, 0.2, 0.3, 0.4)),
            Projection.create_fit_aabb(AABB(Vector3(1, 2, 3), Vector3(4, 5, 6))),
            p.perspective_znear_adjusted(0.3),
            p.flipped_y(),
            p.jitter_offseted(Vector2(0.1, 0.2)),
            p.inverse(),
            q.inverse(),
            p*q,
            q*p,
            Projection(),
            Projection(t),
            Projection(v, -v, v*2, v),
            Projection.IDENTITY,
            Projection.ZERO,
            Projection.create_perspective(f, 0, n, z),
        ]

    def projection_transform3d(self, p: Projection, q: Projection, t: Transform3D, v: Vector4, f: Float64, s: Float64, n: Float64, z: Float64) -> List[Transform3D]:
        return [
            Transform3D(p),
        ]

    def projection_vector4(self, p: Projection, q: Projection, t: Transform3D, v: Vector4, f: Float64, s: Float64, n: Float64, z: Float64) -> List[Vector4]:
        return [
            p*v,
            v*p,
            q*v,
            p.x,
        ]

    def projection_plane(self, p: Projection, q: Projection, t: Transform3D, v: Vector4, f: Float64, s: Float64, n: Float64, z: Float64) -> List[Plane]:
        return [
            p.get_projection_plane(0),
            p.get_projection_plane(1),
            p.get_projection_plane(2),
            p.get_projection_plane(3),
            p.get_projection_plane(4),
            p.get_projection_plane(5),
            q.get_projection_plane(0),
            q.get_projection_plane(1),
            q.get_projection_plane(2),
            q.get_projection_plane(3),
            q.get_projection_plane(4),
            q.get_projection_plane(5),
        ]

    def projection_vector2(self, p: Projection, q: Projection, t: Transform3D, v: Vector4, f: Float64, s: Float64, n: Float64, z: Float64) -> List[Vector2]:
        return [
            p.get_viewport_half_extents(),
            p.get_far_plane_half_extents(),
            q.get_viewport_half_extents(),
        ]

    def projection_float64(self, p: Projection, q: Projection, t: Transform3D, v: Vector4, f: Float64, s: Float64, n: Float64, z: Float64) -> List[Float64]:
        return [
            p.determinant(),
            q.determinant(),
            p.get_z_far(),
            p.get_z_near(),
            q.get_z_far(),
            q.get_z_near(),
            p.get_aspect(),
            p.get_fov(),
            Projection.create_frustum(-2, 3, -1, 4, n, z).get_fov(),
            p.get_lod_multiplier(),
            Projection.get_fovy(f, s),
        ]

    def projection_int(self, p: Projection, q: Projection, t: Transform3D, v: Vector4, f: Float64, s: Float64, n: Float64, z: Float64) -> List[Int]:
        return [
            p.get_pixels_per_meter(1920),
        ]

    def projection_bool(self, p: Projection, q: Projection, t: Transform3D, v: Vector4, f: Float64, s: Float64, n: Float64, z: Float64) -> List[Bool]:
        return [
            p.is_orthogonal(),
            q.is_orthogonal(),
            p==q,
            p==p,
            p!=q,
        ]

    def color_color(self, a: Color, b: Color, w: Float64) -> List[Color]:
        return [
            a+b,
            a-b,
            a*b,
            a/b,
            a*w,
            a*2,
            2.0*a,
            a/2,
            -a,
            a.clamp(),
            (a*2).clamp(),
            a.clamp(Color(0.2, 0.3, 0.1, 0), Color(0.6, 0.5, 0.9, 0.5)),
            a.inverted(),
            a.lerp(b, w),
            a.lightened(w),
            a.darkened(w),
            a.blend(b),
            a.blend(Color(1, 0, 0, 0)),
            Color(0, 0, 0, 0).blend(Color(1, 0, 0, 0)),
            a.srgb_to_linear(),
            a.linear_to_srgb(),
            Color(),
            Color(a, 0.25),
            Color(0.1, 0.2, 0.3),
            Color.hex(0xff8040c0),
            Color.hex64(0x7fff80004000c000),
            Color.html("#ff8040"),
            Color.html("f84"),
            Color.html("F84c"),
            Color.html("ff8040c0"),
            Color.from_string("sky blue", a),
            Color.from_string("Sky-Blue", a),
            Color.from_string("nothing", a),
            Color.from_string("#123", a),
            Color("red"),
            Color("#12345678"),
            Color("light_slate_gray", 0.5),
            Color.from_hsv(w, a.r, a.g),
            Color.from_hsv(a.r*3, a.g, a.b, 0.5),
            Color.from_hsv(w, 0, 0.5),
            Color.from_ok_hsl(w, a.r, a.g),
            Color.from_ok_hsl(a.b, a.g, a.r, 0.5),
            Color.from_rgbe9995(0x8a54b2c7),
            Color.from_rgba8(10, 20, 30),
            Color.from_rgba8(10, 20, 30, 40),
            with_h(a, w),
            with_s(a, w),
            with_v(a, w),
            with_ok_hsl_h(a, w),
            with_ok_hsl_s(a, w),
            with_ok_hsl_l(a, w),
            with_r8(a, 77),
            with_g8(a, 77),
            with_b8(a, 77),
            with_a8(a, 77),
        ]

    def color_int(self, a: Color, b: Color, w: Float64) -> List[Int]:
        return [
            a.to_argb32(),
            a.to_argb64(),
            a.to_abgr32(),
            a.to_abgr64(),
            a.to_rgba32(),
            a.to_rgba64(),
            a.r8(),
            a.g8(),
            a.b8(),
            a.a8(),
        ]

    def color_float64(self, a: Color, b: Color, w: Float64) -> List[Float64]:
        return [
            a.get_luminance(),
            a.h(),
            a.s(),
            a.v(),
            a.ok_hsl_h(),
            a.ok_hsl_s(),
            a.ok_hsl_l(),
        ]

    def color_string(self, a: Color, b: Color, w: Float64) -> List[String]:
        return [
            a.to_html(),
            a.to_html(False),
            (a*2).to_html(),
        ]

    def color_bool(self, a: Color, b: Color, w: Float64) -> List[Bool]:
        return [
            a.is_equal_approx(b),
            a.is_equal_approx(a),
            a==b,
            a==a,
            a!=b,
            Color.html_is_valid("#fff"),
            Color.html_is_valid("ff8040c0"),
            Color.html_is_valid("fffff"),
            Color.html_is_valid("ggg"),
            Color.html_is_valid(""),
            Color.html_is_valid("#"),
        ]

    def colors_color(self) -> List[Color]:
        return [
            Color.ALICE_BLUE,
            Color.ANTIQUE_WHITE,
            Color.AQUA,
            Color.AQUAMARINE,
            Color.AZURE,
            Color.BEIGE,
            Color.BISQUE,
            Color.BLACK,
            Color.BLANCHED_ALMOND,
            Color.BLUE,
            Color.BLUE_VIOLET,
            Color.BROWN,
            Color.BURLYWOOD,
            Color.CADET_BLUE,
            Color.CHARTREUSE,
            Color.CHOCOLATE,
            Color.CORAL,
            Color.CORNFLOWER_BLUE,
            Color.CORNSILK,
            Color.CRIMSON,
            Color.CYAN,
            Color.DARK_BLUE,
            Color.DARK_CYAN,
            Color.DARK_GOLDENROD,
            Color.DARK_GRAY,
            Color.DARK_GREEN,
            Color.DARK_KHAKI,
            Color.DARK_MAGENTA,
            Color.DARK_OLIVE_GREEN,
            Color.DARK_ORANGE,
            Color.DARK_ORCHID,
            Color.DARK_RED,
            Color.DARK_SALMON,
            Color.DARK_SEA_GREEN,
            Color.DARK_SLATE_BLUE,
            Color.DARK_SLATE_GRAY,
            Color.DARK_TURQUOISE,
            Color.DARK_VIOLET,
            Color.DEEP_PINK,
            Color.DEEP_SKY_BLUE,
            Color.DIM_GRAY,
            Color.DODGER_BLUE,
            Color.FIREBRICK,
            Color.FLORAL_WHITE,
            Color.FOREST_GREEN,
            Color.FUCHSIA,
            Color.GAINSBORO,
            Color.GHOST_WHITE,
            Color.GOLD,
            Color.GOLDENROD,
            Color.GRAY,
            Color.GREEN,
            Color.GREEN_YELLOW,
            Color.HONEYDEW,
            Color.HOT_PINK,
            Color.INDIAN_RED,
            Color.INDIGO,
            Color.IVORY,
            Color.KHAKI,
            Color.LAVENDER,
            Color.LAVENDER_BLUSH,
            Color.LAWN_GREEN,
            Color.LEMON_CHIFFON,
            Color.LIGHT_BLUE,
            Color.LIGHT_CORAL,
            Color.LIGHT_CYAN,
            Color.LIGHT_GOLDENROD,
            Color.LIGHT_GRAY,
            Color.LIGHT_GREEN,
            Color.LIGHT_PINK,
            Color.LIGHT_SALMON,
            Color.LIGHT_SEA_GREEN,
            Color.LIGHT_SKY_BLUE,
            Color.LIGHT_SLATE_GRAY,
            Color.LIGHT_STEEL_BLUE,
            Color.LIGHT_YELLOW,
            Color.LIME,
            Color.LIME_GREEN,
            Color.LINEN,
            Color.MAGENTA,
            Color.MAROON,
            Color.MEDIUM_AQUAMARINE,
            Color.MEDIUM_BLUE,
            Color.MEDIUM_ORCHID,
            Color.MEDIUM_PURPLE,
            Color.MEDIUM_SEA_GREEN,
            Color.MEDIUM_SLATE_BLUE,
            Color.MEDIUM_SPRING_GREEN,
            Color.MEDIUM_TURQUOISE,
            Color.MEDIUM_VIOLET_RED,
            Color.MIDNIGHT_BLUE,
            Color.MINT_CREAM,
            Color.MISTY_ROSE,
            Color.MOCCASIN,
            Color.NAVAJO_WHITE,
            Color.NAVY_BLUE,
            Color.OLD_LACE,
            Color.OLIVE,
            Color.OLIVE_DRAB,
            Color.ORANGE,
            Color.ORANGE_RED,
            Color.ORCHID,
            Color.PALE_GOLDENROD,
            Color.PALE_GREEN,
            Color.PALE_TURQUOISE,
            Color.PALE_VIOLET_RED,
            Color.PAPAYA_WHIP,
            Color.PEACH_PUFF,
            Color.PERU,
            Color.PINK,
            Color.PLUM,
            Color.POWDER_BLUE,
            Color.PURPLE,
            Color.REBECCA_PURPLE,
            Color.RED,
            Color.ROSY_BROWN,
            Color.ROYAL_BLUE,
            Color.SADDLE_BROWN,
            Color.SALMON,
            Color.SANDY_BROWN,
            Color.SEA_GREEN,
            Color.SEASHELL,
            Color.SIENNA,
            Color.SILVER,
            Color.SKY_BLUE,
            Color.SLATE_BLUE,
            Color.SLATE_GRAY,
            Color.SNOW,
            Color.SPRING_GREEN,
            Color.STEEL_BLUE,
            Color.TAN,
            Color.TEAL,
            Color.THISTLE,
            Color.TOMATO,
            Color.TRANSPARENT,
            Color.TURQUOISE,
            Color.VIOLET,
            Color.WEB_GRAY,
            Color.WEB_GREEN,
            Color.WEB_MAROON,
            Color.WEB_PURPLE,
            Color.WHEAT,
            Color.WHITE,
            Color.WHITE_SMOKE,
            Color.YELLOW,
            Color.YELLOW_GREEN,
        ]

    def named(self, name: String) -> Color:
        return Color(name)

    def rids(self, a: RID, b: RID) -> List[Bool]:
        return [a.is_valid(), RID().is_valid(), a == b, a == a, a != b, a < b, a <= b, a > b, a >= b, a <= a]

    def rid_id(self, a: RID) -> Int:
        return a.get_id()

    def no_inverse(self) -> Projection:
        return Projection.ZERO.inverse()

    def no_frustum(self) -> Projection:
        return Projection.create_frustum(1, 1, 0, 1, 1, 10)

    def maths_end(self, at: Vector2) -> Rect2:
        var rect = Rect2(1, 2, 3, 4)
        rect.set_end(at)
        return rect

    def box_end(self, at: Vector3) -> AABB:
        var box = AABB(Vector3(1, 2, 3), Vector3(4, 5, 6))
        box.set_end(at)
        return box

    def cell_end(self, at: Vector2i) -> Rect2i:
        var rect = Rect2i(1, 2, 3, 4)
        rect.set_end(at)
        return rect


def with_h(color: Color, value: Float64) -> Color:
    var out = color
    out.set_h(value)
    return out


def with_s(color: Color, value: Float64) -> Color:
    var out = color
    out.set_s(value)
    return out


def with_v(color: Color, value: Float64) -> Color:
    var out = color
    out.set_v(value)
    return out


def with_ok_hsl_h(color: Color, value: Float64) -> Color:
    var out = color
    out.set_ok_hsl_h(value)
    return out


def with_ok_hsl_s(color: Color, value: Float64) -> Color:
    var out = color
    out.set_ok_hsl_s(value)
    return out


def with_ok_hsl_l(color: Color, value: Float64) -> Color:
    var out = color
    out.set_ok_hsl_l(value)
    return out


def with_r8(color: Color, value: Int) -> Color:
    var out = color
    out.set_r8(value)
    return out


def with_g8(color: Color, value: Int) -> Color:
    var out = color
    out.set_g8(value)
    return out


def with_b8(color: Color, value: Int) -> Color:
    var out = color
    out.set_b8(value)
    return out


def with_a8(color: Color, value: Int) -> Color:
    var out = color
    out.set_a8(value)
    return out
