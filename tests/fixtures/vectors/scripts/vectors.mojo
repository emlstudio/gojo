from godot import *


struct Vectors(Script):
    var node: Node

    def floats2(self, a: Vector2, b: Vector2, c: Vector2, d: Vector2, n: Vector2, w: Float64) -> List[Float64]:
        return [
            a.angle(),
            a.length(),
            a.length_squared(),
            a.aspect(),
            a.angle_to(b),
            a.angle_to_point(b),
            a.distance_to(b),
            a.distance_squared_to(b),
            a.dot(b),
            a.cross(b),
        ]

    def vectors2(self, a: Vector2, b: Vector2, c: Vector2, d: Vector2, n: Vector2, w: Float64) -> List[Vector2]:
        return [
            a.normalized(),
            a.direction_to(b),
            a.limit_length(),
            a.limit_length(2.5),
            a.posmod(1.5),
            a.posmod(-1.5),
            a.posmodv(b),
            a.project(b),
            a.lerp(b, w),
            a.slerp(b, w),
            a.cubic_interpolate(b, c, d, w),
            a.cubic_interpolate_in_time(b, c, d, w, 0.7, -0.4, 1.6),
            a.bezier_interpolate(b, c, d, w),
            a.bezier_derivative(b, c, d, w),
            a.move_toward(b, 0.3),
            a.move_toward(b, 1000),
            a.floor(),
            a.ceil(),
            a.round(),
            a.slide(n),
            a.bounce(n),
            a.reflect(n),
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
            a.rotated(w),
            a.orthogonal(),
            a+b,
            a-b,
            a*b,
            a/b,
            a*w,
            a/2,
            a*3,
            2.0*a,
            -a,
            Vector2.from_angle(w),
            Vector2.ZERO,
            Vector2.ONE,
            Vector2.INF,
            Vector2.LEFT,
            Vector2.RIGHT,
            Vector2.UP,
            Vector2.DOWN,
        ]

    def ints2(self, a: Vector2, b: Vector2, c: Vector2, d: Vector2, n: Vector2, w: Float64) -> List[Int]:
        return [
            a.max_axis_index(),
            a.min_axis_index(),
        ]

    def bools2(self, a: Vector2, b: Vector2, c: Vector2, d: Vector2, n: Vector2, w: Float64) -> List[Bool]:
        return [
            a.is_normalized(),
            a.is_equal_approx(b),
            a.is_equal_approx(a),
            a.is_zero_approx(),
            a.is_finite(),
            n.is_normalized(),
            a==b,
            a==a,
            a!=b,
            a<b,
            a<=b,
            a>b,
            a>=b,
            a<=a,
        ]

    def steps2(self, a: Vector2, b: Vector2, c: Vector2, d: Vector2, n: Vector2, w: Float64) -> Vector2:
        var out = a
        out += b
        out -= c
        out *= w
        out *= d
        out /= n + Vector2.ONE
        out /= 2
        return out

    def floats3(self, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, w: Float64) -> List[Float64]:
        return [
            a.length(),
            a.length_squared(),
            a.angle_to(b),
            a.distance_to(b),
            a.distance_squared_to(b),
            a.dot(b),
            a.signed_angle_to(b, n),
            Float64(a.octahedron_encode().x),
            Float64(a.octahedron_encode().y),
        ]

    def vectors3(self, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, w: Float64) -> List[Vector3]:
        return [
            a.normalized(),
            a.direction_to(b),
            a.limit_length(),
            a.limit_length(2.5),
            a.posmod(1.5),
            a.posmod(-1.5),
            a.posmodv(b),
            a.project(b),
            a.lerp(b, w),
            a.slerp(b, w),
            a.cubic_interpolate(b, c, d, w),
            a.cubic_interpolate_in_time(b, c, d, w, 0.7, -0.4, 1.6),
            a.bezier_interpolate(b, c, d, w),
            a.bezier_derivative(b, c, d, w),
            a.move_toward(b, 0.3),
            a.move_toward(b, 1000),
            a.floor(),
            a.ceil(),
            a.round(),
            a.slide(n),
            a.bounce(n),
            a.reflect(n),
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
            a.rotated(n, w),
            a.cross(b),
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
            Vector3.octahedron_decode(Vector2(w, 0.3)),
            a.outer(b).x(),
            a.outer(b).y(),
            a.outer(b).z(),
            Vector3.ZERO,
            Vector3.ONE,
            Vector3.INF,
            Vector3.LEFT,
            Vector3.RIGHT,
            Vector3.UP,
            Vector3.DOWN,
            Vector3.FORWARD,
            Vector3.BACK,
            Vector3.MODEL_LEFT,
            Vector3.MODEL_RIGHT,
            Vector3.MODEL_TOP,
            Vector3.MODEL_BOTTOM,
            Vector3.MODEL_FRONT,
            Vector3.MODEL_REAR,
        ]

    def ints3(self, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, w: Float64) -> List[Int]:
        return [
            a.max_axis_index(),
            a.min_axis_index(),
        ]

    def bools3(self, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, w: Float64) -> List[Bool]:
        return [
            a.is_normalized(),
            a.is_equal_approx(b),
            a.is_equal_approx(a),
            a.is_zero_approx(),
            a.is_finite(),
            n.is_normalized(),
            a==b,
            a==a,
            a!=b,
            a<b,
            a<=b,
            a>b,
            a>=b,
            a<=a,
        ]

    def steps3(self, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, w: Float64) -> Vector3:
        var out = a
        out += b
        out -= c
        out *= w
        out *= d
        out /= n + Vector3.ONE
        out /= 2
        return out
