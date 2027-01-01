# Godot's plain values. Each has the same layout in memory as in Godot.
from std.ffi import external_call
from std.math import acos, asin, atan, atan2, ceil, cos, floor, isfinite, pi, sin, sqrt, tan
from std.memory import Pointer
from std.reflection import reflect
from std.sys import size_of

from .host import GodotValue, Text, ptr


trait PlainValue(Defaultable, GodotValue):
    @staticmethod
    def _type_name() -> String:
        return String(reflect[Self].base_name())

    @staticmethod
    def _item_size() -> Int:
        return size_of[Self]()

    def _store(self) -> Text:
        var out = Text()
        out.type = -1
        out.bits = external_call["gojo_host_box_plain", UInt64](Self._godot_type(), Pointer(to=self))
        return out

    def _json(self) -> String:
        """Its bytes, as 32-bit numbers: exact, and the same for all these types."""
        var words = Pointer(to=self).unsafe_bitcast[UInt32]()
        var out = String("[")
        for i in range(size_of[Self]() // 4):
            out += ("" if i == 0 else ", ") + String(words.unsafe_offset(i)[])
        return out + "]"

    @staticmethod
    def _load(value: Text) -> Self:
        var out = Self()
        external_call["gojo_host_unbox_plain", NoneType](value.bits, Self._godot_type(), ptr(out))
        external_call["gojo_host_box_free", NoneType](value.bits)
        return out^


struct Real(ImplicitlyCopyable, Movable):
    """Lets constructors take any mix of whole numbers, Float32 and Float64."""

    var value: Float32

    @implicit
    def __init__(out self, value: Float32):
        self.value = value

    @implicit
    def __init__(out self, value: Float64):
        self.value = Float32(value)

    @implicit
    def __init__(out self, value: Int):
        self.value = Float32(value)

    @implicit
    def __init__(out self, value: IntLiteral):
        self.value = Float32(value)

    @implicit
    def __init__(out self, value: FloatLiteral):
        self.value = Float32(value)


comptime INFINITY = Float32(FloatLiteral.infinity)
comptime CLOSE = 0.00001  # how near two numbers are for Godot to call them equal


def near(a: Float32, b: Float32) -> Bool:
    return a == b or Float64(abs(a - b)) < max(CLOSE, CLOSE * Float64(abs(a)))


def sign_of(a: Float32) -> Float32:
    return Float32(1) if a > 0 else Float32(-1) if a < 0 else Float32(0)


def rounded(a: Float32) -> Float32:
    """Halves go away from zero, unlike with Mojo's round."""
    var whole = floor(abs(a))
    return sign_of(a) * (whole + 1 if abs(a) - whole >= 0.5 else whole)


def clamped(a: Float32, low: Float32, high: Float32) -> Float32:
    return low if a < low else high if a > high else a


def snapped_to(a: Float32, step: Float32) -> Float32:
    return a if step == 0 else floor(a / step + 0.5) * step


def positive_mod(a: Float32, b: Float32) -> Float32:
    """What is left after dividing, with the sign of `b`."""
    return a - floor(a / b) * b


def arc_cos(a: Float64) -> Float64:
    return acos(max(min(a, 1), -1))


def arc_sin(a: Float32) -> Float32:
    return asin(max(min(a, 1), -1))


def angle_between(a: Float64, b: Float64, weight: Real) -> Float64:
    """Part of the way from one angle to the other, by the shortest way."""
    var turn = (b - a) % (2 * pi)
    return a + (turn - 2 * pi if turn > pi else turn) * Float64(weight.value)


def report(problem: String):
    """Shows an error in Godot."""
    from .functions import Godot

    Godot.push_error(problem)


def any_perpendicular(v: Vector3) -> Vector3:
    var other = Vector3(1, 0, 0) if abs(v.x) <= abs(v.y) and abs(v.x) <= abs(v.z) else Vector3(0, 1, 0)
    return v.cross(other).normalized()


struct Vector2(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    comptime ZERO = Self(0, 0)
    comptime ONE = Self(1, 1)
    comptime INF = Self(INFINITY, INFINITY)
    comptime LEFT = Self(-1, 0)
    comptime RIGHT = Self(1, 0)
    comptime UP = Self(0, -1)
    comptime DOWN = Self(0, 1)

    var x: Float32
    var y: Float32

    def __init__(out self):
        self.x = 0
        self.y = 0

    def __init__(out self, x: Real, y: Real):
        self.x = x.value
        self.y = y.value

    def __init__(out self, cell: Vector2i):
        self.x = Float32(cell.x)
        self.y = Float32(cell.y)

    def __add__(self, other: Self) -> Self:
        return Self(self.x + other.x, self.y + other.y)

    def __iadd__(mut self, other: Self):
        self = self + other

    def __sub__(self, other: Self) -> Self:
        return Self(self.x - other.x, self.y - other.y)

    def __isub__(mut self, other: Self):
        self = self - other

    def __mul__(self, other: Self) -> Self:
        return Self(self.x * other.x, self.y * other.y)

    def __mul__(self, scale: Real) -> Self:
        return Self(self.x * scale.value, self.y * scale.value)

    def __imul__(mut self, other: Self):
        self = self * other

    def __imul__(mut self, scale: Real):
        self = self * scale

    def __truediv__(self, other: Self) -> Self:
        return Self(self.x / other.x, self.y / other.y)

    def __truediv__(self, scale: Real) -> Self:
        return Self(self.x / scale.value, self.y / scale.value)

    def __itruediv__(mut self, other: Self):
        self = self / other

    def __itruediv__(mut self, scale: Real):
        self = self / scale

    def __rmul__(self, scale: Real) -> Self:
        return self * scale

    def __neg__(self) -> Self:
        return Self(-self.x, -self.y)

    def __eq__(self, other: Self) -> Bool:
        return self.x == other.x and self.y == other.y

    def __ne__(self, other: Self) -> Bool:
        return not self == other

    def __lt__(self, other: Self) -> Bool:
        """By x, and then by y, as Godot sorts them."""
        return self.y < other.y if self.x == other.x else self.x < other.x

    def __le__(self, other: Self) -> Bool:
        return self < other or self == other

    def __gt__(self, other: Self) -> Bool:
        return other < self

    def __ge__(self, other: Self) -> Bool:
        return other <= self

    def length_squared(self) -> Float64:
        return self.dot(self)

    def length(self) -> Float64:
        return sqrt(self.length_squared())

    def dot(self, with_: Self) -> Float64:
        return Float64(self.x * with_.x + self.y * with_.y)

    def distance_to(self, to: Self) -> Float64:
        return (to - self).length()

    def distance_squared_to(self, to: Self) -> Float64:
        return (to - self).length_squared()

    def direction_to(self, to: Self) -> Self:
        return (to - self).normalized()

    def normalized(self) -> Self:
        """The same direction with length 1, or zero if there is none."""
        var length = self.length()
        return self / length if length > 0 else Self()

    def is_normalized(self) -> Bool:
        return abs(self.length_squared() - 1) < 0.001

    def is_equal_approx(self, to: Self) -> Bool:
        return near(self.x, to.x) and near(self.y, to.y)

    def is_zero_approx(self) -> Bool:
        return abs(self.x) < CLOSE and abs(self.y) < CLOSE

    def is_finite(self) -> Bool:
        return isfinite(self.x) and isfinite(self.y)

    def limit_length(self, length: Real = 1.0) -> Self:
        var now = self.length()
        return self / now * length if now > 0 and Float64(length.value) < now else self

    @staticmethod
    def from_angle(angle: Real) -> Self:
        return Self(cos(angle.value), sin(angle.value))

    def angle(self) -> Float64:
        """In radians; 0 points right, and turning goes clockwise on the screen."""
        return Float64(atan2(self.y, self.x))

    def cross(self, with_: Self) -> Float64:
        return Float64(self.x * with_.y - self.y * with_.x)

    def angle_to(self, to: Self) -> Float64:
        return atan2(self.cross(to), self.dot(to))

    def angle_to_point(self, to: Self) -> Float64:
        return (to - self).angle()

    def rotated(self, angle: Real) -> Self:
        var s = sin(angle.value)
        var c = cos(angle.value)
        return Self(self.x * c - self.y * s, self.x * s + self.y * c)

    def orthogonal(self) -> Self:
        return Self(self.y, -self.x)

    def aspect(self) -> Float64:
        return Float64(self.x / self.y)

    def max_axis_index(self) -> Int:
        return 1 if self.x < self.y else 0

    def min_axis_index(self) -> Int:
        return 0 if self.x < self.y else 1

    def lerp(self, to: Self, weight: Real) -> Self:
        return self + (to - self) * weight

    def slerp(self, to: Self, weight: Real) -> Self:
        """Turns from one direction to the other, where `lerp` goes straight."""
        var start = self.length()
        var end = to.length()
        if start == 0 or end == 0:
            return self.lerp(to, weight)
        return self.rotated(self.angle_to(to) * Float64(weight.value)) * ((start + (end - start) * Float64(weight.value)) / start)

    def cubic_interpolate(self, b: Self, pre_a: Self, post_b: Self, weight: Real) -> Self:
        var t = weight.value
        return (self * 2 + (b - pre_a) * t + (pre_a * 2 - self * 5 + b * 4 - post_b) * (t * t) + (self * 3 - pre_a - b * 3 + post_b) * (t * t * t)) * 0.5

    def cubic_interpolate_in_time(self, b: Self, pre_a: Self, post_b: Self, weight: Real, b_t: Real, pre_a_t: Real, post_b_t: Real) -> Self:
        var end = b_t.value
        var before = pre_a_t.value
        var after = post_b_t.value
        var t = end * weight.value
        var middle = Float32(0.5) if end == 0 else t / end
        var a1 = pre_a.lerp(self, Float32(0) if before == 0 else (t - before) / -before)
        var a2 = self.lerp(b, middle)
        var a3 = b.lerp(post_b, Float32(1) if after == end else (t - end) / (after - end))
        var b1 = a1.lerp(a2, Float32(0) if end == before else (t - before) / (end - before))
        var b2 = a2.lerp(a3, Float32(1) if after == 0 else t / after)
        return b1.lerp(b2, middle)

    def bezier_interpolate(self, control_1: Self, control_2: Self, end: Self, t: Real) -> Self:
        var u = t.value
        var v = 1 - u
        return self * (v * v * v) + control_1 * (v * v * u * 3) + control_2 * (v * u * u * 3) + end * (u * u * u)

    def bezier_derivative(self, control_1: Self, control_2: Self, end: Self, t: Real) -> Self:
        var u = t.value
        var v = 1 - u
        return (control_1 - self) * (3 * v * v) + (control_2 - control_1) * (6 * v * u) + (end - control_2) * (3 * u * u)

    def move_toward(self, to: Self, delta: Real) -> Self:
        var way = to - self
        var length = way.length()
        if length <= Float64(delta.value) or length < CLOSE:
            return to
        return self + way / length * delta

    def project(self, b: Self) -> Self:
        return b * (self.dot(b) / b.length_squared())

    def slide(self, n: Self) -> Self:
        return self - n * self.dot(n)

    def reflect(self, line: Self) -> Self:
        return line * (2 * self.dot(line)) - self

    def bounce(self, n: Self) -> Self:
        return -self.reflect(n)

    def abs(self) -> Self:
        return Self(abs(self.x), abs(self.y))

    def floor(self) -> Self:
        return Self(floor(self.x), floor(self.y))

    def ceil(self) -> Self:
        return Self(ceil(self.x), ceil(self.y))

    def round(self) -> Self:
        return Self(rounded(self.x), rounded(self.y))

    def sign(self) -> Self:
        return Self(sign_of(self.x), sign_of(self.y))

    def min(self, with_: Self) -> Self:
        return Self(min(self.x, with_.x), min(self.y, with_.y))

    def minf(self, with_: Real) -> Self:
        return Self(min(self.x, with_.value), min(self.y, with_.value))

    def max(self, with_: Self) -> Self:
        return Self(max(self.x, with_.x), max(self.y, with_.y))

    def maxf(self, with_: Real) -> Self:
        return Self(max(self.x, with_.value), max(self.y, with_.value))

    def clamp(self, min_: Self, max_: Self) -> Self:
        return Self(clamped(self.x, min_.x, max_.x), clamped(self.y, min_.y, max_.y))

    def clampf(self, min_: Real, max_: Real) -> Self:
        return Self(clamped(self.x, min_.value, max_.value), clamped(self.y, min_.value, max_.value))

    def snapped(self, step: Self) -> Self:
        return Self(snapped_to(self.x, step.x), snapped_to(self.y, step.y))

    def snappedf(self, step: Real) -> Self:
        return Self(snapped_to(self.x, step.value), snapped_to(self.y, step.value))

    def posmod(self, mod: Real) -> Self:
        return Self(positive_mod(self.x, mod.value), positive_mod(self.y, mod.value))

    def posmodv(self, modv: Self) -> Self:
        return Self(positive_mod(self.x, modv.x), positive_mod(self.y, modv.y))

    @staticmethod
    def _godot_type() -> Int32:
        return 5

    def _store(self) -> Text:  # small enough to go without a box
        var out = Text()
        out.type = 5
        out.bits = Pointer(to=self).unsafe_bitcast[UInt64]()[]
        return out

    @staticmethod
    def _load(value: Text) -> Self:
        var bits = value.bits
        return Pointer(to=bits).unsafe_bitcast[Self]()[]


struct Vector3(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    comptime ZERO = Self(0, 0, 0)
    comptime ONE = Self(1, 1, 1)
    comptime INF = Self(INFINITY, INFINITY, INFINITY)
    comptime LEFT = Self(-1, 0, 0)
    comptime RIGHT = Self(1, 0, 0)
    comptime UP = Self(0, 1, 0)
    comptime DOWN = Self(0, -1, 0)
    comptime FORWARD = Self(0, 0, -1)
    comptime BACK = Self(0, 0, 1)
    comptime MODEL_LEFT = Self(1, 0, 0)
    comptime MODEL_RIGHT = Self(-1, 0, 0)
    comptime MODEL_TOP = Self(0, 1, 0)
    comptime MODEL_BOTTOM = Self(0, -1, 0)
    comptime MODEL_FRONT = Self(0, 0, 1)
    comptime MODEL_REAR = Self(0, 0, -1)

    var x: Float32
    var y: Float32
    var z: Float32

    def __init__(out self):
        self.x = 0
        self.y = 0
        self.z = 0

    def __init__(out self, x: Real, y: Real, z: Real):
        self.x = x.value
        self.y = y.value
        self.z = z.value

    def __init__(out self, cell: Vector3i):
        self.x = Float32(cell.x)
        self.y = Float32(cell.y)
        self.z = Float32(cell.z)

    def __add__(self, other: Self) -> Self:
        return Self(self.x + other.x, self.y + other.y, self.z + other.z)

    def __iadd__(mut self, other: Self):
        self = self + other

    def __sub__(self, other: Self) -> Self:
        return Self(self.x - other.x, self.y - other.y, self.z - other.z)

    def __isub__(mut self, other: Self):
        self = self - other

    def __mul__(self, other: Self) -> Self:
        return Self(self.x * other.x, self.y * other.y, self.z * other.z)

    def __mul__(self, scale: Real) -> Self:
        return Self(self.x * scale.value, self.y * scale.value, self.z * scale.value)

    def __imul__(mut self, other: Self):
        self = self * other

    def __imul__(mut self, scale: Real):
        self = self * scale

    def __truediv__(self, other: Self) -> Self:
        return Self(self.x / other.x, self.y / other.y, self.z / other.z)

    def __truediv__(self, scale: Real) -> Self:
        return Self(self.x / scale.value, self.y / scale.value, self.z / scale.value)

    def __itruediv__(mut self, other: Self):
        self = self / other

    def __itruediv__(mut self, scale: Real):
        self = self / scale

    def __rmul__(self, scale: Real) -> Self:
        return self * scale

    def __neg__(self) -> Self:
        return Self(-self.x, -self.y, -self.z)

    def __eq__(self, other: Self) -> Bool:
        return self.x == other.x and self.y == other.y and self.z == other.z

    def __ne__(self, other: Self) -> Bool:
        return not self == other

    def __lt__(self, other: Self) -> Bool:
        """By x, and then by y and z, as Godot sorts them."""
        if self.x != other.x:
            return self.x < other.x
        return self.z < other.z if self.y == other.y else self.y < other.y

    def __le__(self, other: Self) -> Bool:
        return self < other or self == other

    def __gt__(self, other: Self) -> Bool:
        return other < self

    def __ge__(self, other: Self) -> Bool:
        return other <= self

    def length_squared(self) -> Float64:
        return self.dot(self)

    def length(self) -> Float64:
        return sqrt(self.length_squared())

    def dot(self, with_: Self) -> Float64:
        return Float64(self.x * with_.x + self.y * with_.y + self.z * with_.z)

    def distance_to(self, to: Self) -> Float64:
        return (to - self).length()

    def distance_squared_to(self, to: Self) -> Float64:
        return (to - self).length_squared()

    def direction_to(self, to: Self) -> Self:
        return (to - self).normalized()

    def normalized(self) -> Self:
        """The same direction with length 1, or zero if there is none."""
        var length = self.length()
        return self / length if length > 0 else Self()

    def is_normalized(self) -> Bool:
        return abs(self.length_squared() - 1) < 0.001

    def is_equal_approx(self, to: Self) -> Bool:
        return near(self.x, to.x) and near(self.y, to.y) and near(self.z, to.z)

    def is_zero_approx(self) -> Bool:
        return abs(self.x) < CLOSE and abs(self.y) < CLOSE and abs(self.z) < CLOSE

    def is_finite(self) -> Bool:
        return isfinite(self.x) and isfinite(self.y) and isfinite(self.z)

    def limit_length(self, length: Real = 1.0) -> Self:
        var now = self.length()
        return self / now * length if now > 0 and Float64(length.value) < now else self

    def cross(self, with_: Self) -> Self:
        return Self(self.y * with_.z - self.z * with_.y, self.z * with_.x - self.x * with_.z, self.x * with_.y - self.y * with_.x)

    def angle_to(self, to: Self) -> Float64:
        return atan2(self.cross(to).length(), self.dot(to))

    def signed_angle_to(self, to: Self, axis: Self) -> Float64:
        var angle = self.angle_to(to)
        return -angle if self.cross(to).dot(axis) < 0 else angle

    def rotated(self, axis: Self, angle: Real) -> Self:
        """Around an axis, which has to have length 1."""
        var c = Float64(cos(angle.value))
        return self * c + axis.cross(self) * sin(angle.value) + axis * (axis.dot(self) * (1 - c))

    def inverse(self) -> Self:
        return Self(1 / self.x, 1 / self.y, 1 / self.z)

    def outer(self, with_: Self) -> Basis:
        return Basis(self * with_.x, self * with_.y, self * with_.z)

    def octahedron_encode(self) -> Vector2:
        var n = self / (abs(self.x) + abs(self.y) + abs(self.z))
        var x = n.x
        var y = n.y
        if n.z < 0:
            x = (1 - abs(n.y)) * (Float32(1) if n.x >= 0 else Float32(-1))
            y = (1 - abs(n.x)) * (Float32(1) if n.y >= 0 else Float32(-1))
        return Vector2(x * 0.5 + 0.5, y * 0.5 + 0.5)

    @staticmethod
    def octahedron_decode(uv: Vector2) -> Self:
        var x = uv.x * 2 - 1
        var y = uv.y * 2 - 1
        var z = 1 - abs(x) - abs(y)
        var t = max(min(-z, Float32(1)), Float32(0))
        return Self(x + (-t if x >= 0 else t), y + (-t if y >= 0 else t), z).normalized()

    def max_axis_index(self) -> Int:
        if self.x < self.y:
            return 2 if self.y < self.z else 1
        return 2 if self.x < self.z else 0

    def min_axis_index(self) -> Int:
        if self.x < self.y:
            return 0 if self.x < self.z else 2
        return 1 if self.y < self.z else 2

    def lerp(self, to: Self, weight: Real) -> Self:
        return self + (to - self) * weight

    def slerp(self, to: Self, weight: Real) -> Self:
        """Turns from one direction to the other, where `lerp` goes straight."""
        var start = self.length()
        var end = to.length()
        if start == 0 or end == 0:
            return self.lerp(to, weight)
        var axis = self.cross(to)
        if axis.length_squared() == 0:
            return self.lerp(to, weight)
        return self.rotated(axis.normalized(), self.angle_to(to) * Float64(weight.value)) * ((start + (end - start) * Float64(weight.value)) / start)

    def cubic_interpolate(self, b: Self, pre_a: Self, post_b: Self, weight: Real) -> Self:
        var t = weight.value
        return (self * 2 + (b - pre_a) * t + (pre_a * 2 - self * 5 + b * 4 - post_b) * (t * t) + (self * 3 - pre_a - b * 3 + post_b) * (t * t * t)) * 0.5

    def cubic_interpolate_in_time(self, b: Self, pre_a: Self, post_b: Self, weight: Real, b_t: Real, pre_a_t: Real, post_b_t: Real) -> Self:
        var end = b_t.value
        var before = pre_a_t.value
        var after = post_b_t.value
        var t = end * weight.value
        var middle = Float32(0.5) if end == 0 else t / end
        var a1 = pre_a.lerp(self, Float32(0) if before == 0 else (t - before) / -before)
        var a2 = self.lerp(b, middle)
        var a3 = b.lerp(post_b, Float32(1) if after == end else (t - end) / (after - end))
        var b1 = a1.lerp(a2, Float32(0) if end == before else (t - before) / (end - before))
        var b2 = a2.lerp(a3, Float32(1) if after == 0 else t / after)
        return b1.lerp(b2, middle)

    def bezier_interpolate(self, control_1: Self, control_2: Self, end: Self, t: Real) -> Self:
        var u = t.value
        var v = 1 - u
        return self * (v * v * v) + control_1 * (v * v * u * 3) + control_2 * (v * u * u * 3) + end * (u * u * u)

    def bezier_derivative(self, control_1: Self, control_2: Self, end: Self, t: Real) -> Self:
        var u = t.value
        var v = 1 - u
        return (control_1 - self) * (3 * v * v) + (control_2 - control_1) * (6 * v * u) + (end - control_2) * (3 * u * u)

    def move_toward(self, to: Self, delta: Real) -> Self:
        var way = to - self
        var length = way.length()
        if length <= Float64(delta.value) or length < CLOSE:
            return to
        return self + way / length * delta

    def project(self, b: Self) -> Self:
        return b * (self.dot(b) / b.length_squared())

    def slide(self, n: Self) -> Self:
        return self - n * self.dot(n)

    def reflect(self, n: Self) -> Self:
        return n * (2 * self.dot(n)) - self

    def bounce(self, n: Self) -> Self:
        return -self.reflect(n)

    def abs(self) -> Self:
        return Self(abs(self.x), abs(self.y), abs(self.z))

    def floor(self) -> Self:
        return Self(floor(self.x), floor(self.y), floor(self.z))

    def ceil(self) -> Self:
        return Self(ceil(self.x), ceil(self.y), ceil(self.z))

    def round(self) -> Self:
        return Self(rounded(self.x), rounded(self.y), rounded(self.z))

    def sign(self) -> Self:
        return Self(sign_of(self.x), sign_of(self.y), sign_of(self.z))

    def min(self, with_: Self) -> Self:
        return Self(min(self.x, with_.x), min(self.y, with_.y), min(self.z, with_.z))

    def minf(self, with_: Real) -> Self:
        return Self(min(self.x, with_.value), min(self.y, with_.value), min(self.z, with_.value))

    def max(self, with_: Self) -> Self:
        return Self(max(self.x, with_.x), max(self.y, with_.y), max(self.z, with_.z))

    def maxf(self, with_: Real) -> Self:
        return Self(max(self.x, with_.value), max(self.y, with_.value), max(self.z, with_.value))

    def clamp(self, min_: Self, max_: Self) -> Self:
        return Self(clamped(self.x, min_.x, max_.x), clamped(self.y, min_.y, max_.y), clamped(self.z, min_.z, max_.z))

    def clampf(self, min_: Real, max_: Real) -> Self:
        return Self(clamped(self.x, min_.value, max_.value), clamped(self.y, min_.value, max_.value), clamped(self.z, min_.value, max_.value))

    def snapped(self, step: Self) -> Self:
        return Self(snapped_to(self.x, step.x), snapped_to(self.y, step.y), snapped_to(self.z, step.z))

    def snappedf(self, step: Real) -> Self:
        return Self(snapped_to(self.x, step.value), snapped_to(self.y, step.value), snapped_to(self.z, step.value))

    def posmod(self, mod: Real) -> Self:
        return Self(positive_mod(self.x, mod.value), positive_mod(self.y, mod.value), positive_mod(self.z, mod.value))

    def posmodv(self, modv: Self) -> Self:
        return Self(positive_mod(self.x, modv.x), positive_mod(self.y, modv.y), positive_mod(self.z, modv.z))

    @staticmethod
    def _godot_type() -> Int32:
        return 9


def divided(a: Int, b: Int) -> Int:
    """Without what is after the point."""
    var whole = abs(a) // abs(b)
    return whole if (a < 0) == (b < 0) else -whole


def snapped_int(a: Int, step: Int) -> Int:
    return a if step == 0 else Int(floor(Float64(a) / Float64(step) + 0.5)) * step


struct Vector2i(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    comptime ZERO = Self(0, 0)
    comptime ONE = Self(1, 1)
    comptime MIN = Self(-2147483648, -2147483648)
    comptime MAX = Self(2147483647, 2147483647)
    comptime LEFT = Self(-1, 0)
    comptime RIGHT = Self(1, 0)
    comptime UP = Self(0, -1)
    comptime DOWN = Self(0, 1)

    var x: Int32
    var y: Int32

    def __init__(out self):
        self.x = 0
        self.y = 0

    def __init__(out self, x: Int, y: Int):
        self.x = Int32(x)
        self.y = Int32(y)

    def __init__(out self, point: Vector2):
        """Cuts off what is after the point, as Godot does."""
        self.x = Int32(point.x)
        self.y = Int32(point.y)

    def __add__(self, other: Self) -> Self:
        return Self(Int(self.x) + Int(other.x), Int(self.y) + Int(other.y))

    def __iadd__(mut self, other: Self):
        self = self + other

    def __sub__(self, other: Self) -> Self:
        return Self(Int(self.x) - Int(other.x), Int(self.y) - Int(other.y))

    def __isub__(mut self, other: Self):
        self = self - other

    def __mul__(self, other: Self) -> Self:
        return Self(Int(self.x) * Int(other.x), Int(self.y) * Int(other.y))

    def __imul__(mut self, other: Self):
        self = self * other

    def __mul__(self, scale: Int) -> Self:
        return Self(Int(self.x) * scale, Int(self.y) * scale)

    def __rmul__(self, scale: Int) -> Self:
        return self * scale

    def __imul__(mut self, scale: Int):
        self = self * scale

    def __mul__(self, scale: Float64) -> Vector2:
        return Vector2(self) * scale

    def __truediv__(self, other: Self) -> Self:
        """Towards zero, unlike Mojo's `//`."""
        return Self(divided(Int(self.x), Int(other.x)), divided(Int(self.y), Int(other.y)))

    def __truediv__(self, by: Int) -> Self:
        return self / Self(by, by)

    def __truediv__(self, by: Float64) -> Vector2:
        return Vector2(self) / by

    def __itruediv__(mut self, other: Self):
        self = self / other

    def __itruediv__(mut self, by: Int):
        self = self / by

    def __mod__(self, other: Self) -> Self:
        """With the sign of this vector, unlike Mojo's `%` for numbers."""
        return self - self / other * other

    def __mod__(self, by: Int) -> Self:
        return self % Self(by, by)

    def __neg__(self) -> Self:
        return Self(-Int(self.x), -Int(self.y))

    def __eq__(self, other: Self) -> Bool:
        return self.x == other.x and self.y == other.y

    def __ne__(self, other: Self) -> Bool:
        return not self == other

    def __lt__(self, other: Self) -> Bool:
        """By x, and then by y, as Godot sorts them."""
        return self.y < other.y if self.x == other.x else self.x < other.x

    def __le__(self, other: Self) -> Bool:
        return self < other or self == other

    def __gt__(self, other: Self) -> Bool:
        return other < self

    def __ge__(self, other: Self) -> Bool:
        return other <= self

    def length_squared(self) -> Int:
        return Int(self.x) * Int(self.x) + Int(self.y) * Int(self.y)

    def length(self) -> Float64:
        return sqrt(Float64(self.length_squared()))

    def distance_squared_to(self, to: Self) -> Int:
        return (to - self).length_squared()

    def distance_to(self, to: Self) -> Float64:
        return (to - self).length()

    def aspect(self) -> Float64:
        return Float64(self.x) / Float64(self.y)

    def max_axis_index(self) -> Int:
        return 1 if self.x < self.y else 0

    def min_axis_index(self) -> Int:
        return 0 if self.x < self.y else 1

    def abs(self) -> Self:
        return Self(abs(Int(self.x)), abs(Int(self.y)))

    def sign(self) -> Self:
        return Self((1 if self.x > 0 else -1 if self.x < 0 else 0), (1 if self.y > 0 else -1 if self.y < 0 else 0))

    def min(self, with_: Self) -> Self:
        return Self(min(Int(self.x), Int(with_.x)), min(Int(self.y), Int(with_.y)))

    def mini(self, with_: Int) -> Self:
        return Self(min(Int(self.x), with_), min(Int(self.y), with_))

    def max(self, with_: Self) -> Self:
        return Self(max(Int(self.x), Int(with_.x)), max(Int(self.y), Int(with_.y)))

    def maxi(self, with_: Int) -> Self:
        return Self(max(Int(self.x), with_), max(Int(self.y), with_))

    def clamp(self, min_: Self, max_: Self) -> Self:
        return self.max(min_).min(max_)

    def clampi(self, min_: Int, max_: Int) -> Self:
        return self.maxi(min_).mini(max_)

    def snapped(self, step: Self) -> Self:
        return Self(snapped_int(Int(self.x), Int(step.x)), snapped_int(Int(self.y), Int(step.y)))

    def snappedi(self, step: Int) -> Self:
        return Self(snapped_int(Int(self.x), step), snapped_int(Int(self.y), step))

    @staticmethod
    def _godot_type() -> Int32:
        return 6


struct Vector3i(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    comptime ZERO = Self(0, 0, 0)
    comptime ONE = Self(1, 1, 1)
    comptime MIN = Self(-2147483648, -2147483648, -2147483648)
    comptime MAX = Self(2147483647, 2147483647, 2147483647)
    comptime LEFT = Self(-1, 0, 0)
    comptime RIGHT = Self(1, 0, 0)
    comptime UP = Self(0, 1, 0)
    comptime DOWN = Self(0, -1, 0)
    comptime FORWARD = Self(0, 0, -1)
    comptime BACK = Self(0, 0, 1)

    var x: Int32
    var y: Int32
    var z: Int32

    def __init__(out self):
        self.x = 0
        self.y = 0
        self.z = 0

    def __init__(out self, x: Int, y: Int, z: Int):
        self.x = Int32(x)
        self.y = Int32(y)
        self.z = Int32(z)

    def __init__(out self, point: Vector3):
        """Cuts off what is after the point, as Godot does."""
        self.x = Int32(point.x)
        self.y = Int32(point.y)
        self.z = Int32(point.z)

    def __add__(self, other: Self) -> Self:
        return Self(Int(self.x) + Int(other.x), Int(self.y) + Int(other.y), Int(self.z) + Int(other.z))

    def __iadd__(mut self, other: Self):
        self = self + other

    def __sub__(self, other: Self) -> Self:
        return Self(Int(self.x) - Int(other.x), Int(self.y) - Int(other.y), Int(self.z) - Int(other.z))

    def __isub__(mut self, other: Self):
        self = self - other

    def __mul__(self, other: Self) -> Self:
        return Self(Int(self.x) * Int(other.x), Int(self.y) * Int(other.y), Int(self.z) * Int(other.z))

    def __imul__(mut self, other: Self):
        self = self * other

    def __mul__(self, scale: Int) -> Self:
        return Self(Int(self.x) * scale, Int(self.y) * scale, Int(self.z) * scale)

    def __imul__(mut self, scale: Int):
        self = self * scale

    def __rmul__(self, scale: Int) -> Self:
        return self * scale

    def __mul__(self, scale: Float64) -> Vector3:
        return Vector3(self) * scale

    def __truediv__(self, other: Self) -> Self:
        """Towards zero, unlike Mojo's `//`."""
        return Self(divided(Int(self.x), Int(other.x)), divided(Int(self.y), Int(other.y)), divided(Int(self.z), Int(other.z)))

    def __truediv__(self, by: Int) -> Self:
        return self / Self(by, by, by)

    def __truediv__(self, by: Float64) -> Vector3:
        return Vector3(self) / by

    def __itruediv__(mut self, other: Self):
        self = self / other

    def __itruediv__(mut self, by: Int):
        self = self / by

    def __mod__(self, other: Self) -> Self:
        """With the sign of this vector, unlike Mojo's `%` for numbers."""
        return self - self / other * other

    def __mod__(self, by: Int) -> Self:
        return self % Self(by, by, by)

    def __neg__(self) -> Self:
        return Self(-Int(self.x), -Int(self.y), -Int(self.z))

    def __eq__(self, other: Self) -> Bool:
        return self.x == other.x and self.y == other.y and self.z == other.z

    def __ne__(self, other: Self) -> Bool:
        return not self == other

    def __lt__(self, other: Self) -> Bool:
        """By x, then y and so on, as Godot sorts them."""
        if self.x != other.x:
            return self.x < other.x
        if self.y != other.y:
            return self.y < other.y
        return self.z < other.z

    def __le__(self, other: Self) -> Bool:
        return self < other or self == other

    def __gt__(self, other: Self) -> Bool:
        return other < self

    def __ge__(self, other: Self) -> Bool:
        return other <= self

    def length_squared(self) -> Int:
        return Int(self.x) * Int(self.x) + Int(self.y) * Int(self.y) + Int(self.z) * Int(self.z)

    def length(self) -> Float64:
        return sqrt(Float64(self.length_squared()))

    def distance_squared_to(self, to: Self) -> Int:
        return (to - self).length_squared()

    def distance_to(self, to: Self) -> Float64:
        return (to - self).length()

    def max_axis_index(self) -> Int:
        if self.x < self.y:
            return 2 if self.y < self.z else 1
        return 2 if self.x < self.z else 0

    def min_axis_index(self) -> Int:
        if self.x < self.y:
            return 0 if self.x < self.z else 2
        return 1 if self.y < self.z else 2

    def abs(self) -> Self:
        return Self(abs(Int(self.x)), abs(Int(self.y)), abs(Int(self.z)))

    def sign(self) -> Self:
        return Self((1 if self.x > 0 else -1 if self.x < 0 else 0), (1 if self.y > 0 else -1 if self.y < 0 else 0), (1 if self.z > 0 else -1 if self.z < 0 else 0))

    def min(self, with_: Self) -> Self:
        return Self(min(Int(self.x), Int(with_.x)), min(Int(self.y), Int(with_.y)), min(Int(self.z), Int(with_.z)))

    def mini(self, with_: Int) -> Self:
        return Self(min(Int(self.x), with_), min(Int(self.y), with_), min(Int(self.z), with_))

    def max(self, with_: Self) -> Self:
        return Self(max(Int(self.x), Int(with_.x)), max(Int(self.y), Int(with_.y)), max(Int(self.z), Int(with_.z)))

    def maxi(self, with_: Int) -> Self:
        return Self(max(Int(self.x), with_), max(Int(self.y), with_), max(Int(self.z), with_))

    def clamp(self, min_: Self, max_: Self) -> Self:
        return self.max(min_).min(max_)

    def clampi(self, min_: Int, max_: Int) -> Self:
        return self.maxi(min_).mini(max_)

    def snapped(self, step: Self) -> Self:
        return Self(snapped_int(Int(self.x), Int(step.x)), snapped_int(Int(self.y), Int(step.y)), snapped_int(Int(self.z), Int(step.z)))

    def snappedi(self, step: Int) -> Self:
        return Self(snapped_int(Int(self.x), step), snapped_int(Int(self.y), step), snapped_int(Int(self.z), step))

    @staticmethod
    def _godot_type() -> Int32:
        return 10


struct Vector4(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    comptime ZERO = Self(0, 0, 0, 0)
    comptime ONE = Self(1, 1, 1, 1)
    comptime INF = Self(INFINITY, INFINITY, INFINITY, INFINITY)

    var x: Float32
    var y: Float32
    var z: Float32
    var w: Float32

    def __init__(out self):
        self.x = 0
        self.y = 0
        self.z = 0
        self.w = 0

    def __init__(out self, x: Real, y: Real, z: Real, w: Real):
        self.x = x.value
        self.y = y.value
        self.z = z.value
        self.w = w.value

    def __init__(out self, cell: Vector4i):
        self.x = Float32(cell.x)
        self.y = Float32(cell.y)
        self.z = Float32(cell.z)
        self.w = Float32(cell.w)

    def __add__(self, other: Self) -> Self:
        return Self(self.x + other.x, self.y + other.y, self.z + other.z, self.w + other.w)

    def __iadd__(mut self, other: Self):
        self = self + other

    def __sub__(self, other: Self) -> Self:
        return Self(self.x - other.x, self.y - other.y, self.z - other.z, self.w - other.w)

    def __isub__(mut self, other: Self):
        self = self - other

    def __mul__(self, other: Self) -> Self:
        return Self(self.x * other.x, self.y * other.y, self.z * other.z, self.w * other.w)

    def __imul__(mut self, other: Self):
        self = self * other

    def __mul__(self, scale: Real) -> Self:
        return Self(self.x * scale.value, self.y * scale.value, self.z * scale.value, self.w * scale.value)

    def __imul__(mut self, scale: Real):
        self = self * scale

    def __rmul__(self, scale: Real) -> Self:
        return self * scale

    def __truediv__(self, other: Self) -> Self:
        return Self(self.x / other.x, self.y / other.y, self.z / other.z, self.w / other.w)

    def __truediv__(self, by: Real) -> Self:
        return Self(self.x / by.value, self.y / by.value, self.z / by.value, self.w / by.value)

    def __itruediv__(mut self, other: Self):
        self = self / other

    def __itruediv__(mut self, by: Real):
        self = self / by

    def __neg__(self) -> Self:
        return Self(-self.x, -self.y, -self.z, -self.w)

    def __eq__(self, other: Self) -> Bool:
        return self.x == other.x and self.y == other.y and self.z == other.z and self.w == other.w

    def __ne__(self, other: Self) -> Bool:
        return not self == other

    def __lt__(self, other: Self) -> Bool:
        """By x, then y and so on, as Godot sorts them."""
        if self.x != other.x:
            return self.x < other.x
        if self.y != other.y:
            return self.y < other.y
        if self.z != other.z:
            return self.z < other.z
        return self.w < other.w

    def __le__(self, other: Self) -> Bool:
        return self < other or self == other

    def __gt__(self, other: Self) -> Bool:
        return other < self

    def __ge__(self, other: Self) -> Bool:
        return other <= self

    def length_squared(self) -> Float64:
        return self.dot(self)

    def length(self) -> Float64:
        return sqrt(self.length_squared())

    def dot(self, with_: Self) -> Float64:
        return Float64(self.x * with_.x + self.y * with_.y + self.z * with_.z + self.w * with_.w)

    def distance_squared_to(self, to: Self) -> Float64:
        return (to - self).length_squared()

    def distance_to(self, to: Self) -> Float64:
        return (to - self).length()

    def direction_to(self, to: Self) -> Self:
        return (to - self).normalized()

    def normalized(self) -> Self:
        """The same direction with length 1, or zero if there is none."""
        var length = self.length()
        return self / length if length > 0 else Self()

    def is_normalized(self) -> Bool:
        return abs(self.length_squared() - 1) < 0.001

    def is_equal_approx(self, to: Self) -> Bool:
        return near(self.x, to.x) and near(self.y, to.y) and near(self.z, to.z) and near(self.w, to.w)

    def is_zero_approx(self) -> Bool:
        return abs(self.x) < CLOSE and abs(self.y) < CLOSE and abs(self.z) < CLOSE and abs(self.w) < CLOSE

    def is_finite(self) -> Bool:
        return isfinite(self.x) and isfinite(self.y) and isfinite(self.z) and isfinite(self.w)

    def inverse(self) -> Self:
        return Self(1 / self.x, 1 / self.y, 1 / self.z, 1 / self.w)

    def lerp(self, to: Self, weight: Real) -> Self:
        return self + (to - self) * weight

    def cubic_interpolate(self, b: Self, pre_a: Self, post_b: Self, weight: Real) -> Self:
        var t = weight.value
        return (self * 2 + (b - pre_a) * t + (pre_a * 2 - self * 5 + b * 4 - post_b) * (t * t) + (self * 3 - pre_a - b * 3 + post_b) * (t * t * t)) * 0.5

    def cubic_interpolate_in_time(self, b: Self, pre_a: Self, post_b: Self, weight: Real, b_t: Real, pre_a_t: Real, post_b_t: Real) -> Self:
        var end = b_t.value
        var before = pre_a_t.value
        var after = post_b_t.value
        var t = end * weight.value
        var middle = Float32(0.5) if end == 0 else t / end
        var a1 = pre_a.lerp(self, Float32(0) if before == 0 else (t - before) / -before)
        var a2 = self.lerp(b, middle)
        var a3 = b.lerp(post_b, Float32(1) if after == end else (t - end) / (after - end))
        var b1 = a1.lerp(a2, Float32(0) if end == before else (t - before) / (end - before))
        var b2 = a2.lerp(a3, Float32(1) if after == 0 else t / after)
        return b1.lerp(b2, middle)

    def max_axis_index(self) -> Int:
        var best = self.x
        var index = 0
        if self.y > best:
            best = self.y
            index = 1
        if self.z > best:
            best = self.z
            index = 2
        if self.w > best:
            best = self.w
            index = 3
        return index

    def min_axis_index(self) -> Int:
        var best = self.x
        var index = 0
        if self.y <= best:
            best = self.y
            index = 1
        if self.z <= best:
            best = self.z
            index = 2
        if self.w <= best:
            best = self.w
            index = 3
        return index

    def abs(self) -> Self:
        return Self(abs(self.x), abs(self.y), abs(self.z), abs(self.w))

    def floor(self) -> Self:
        return Self(floor(self.x), floor(self.y), floor(self.z), floor(self.w))

    def ceil(self) -> Self:
        return Self(ceil(self.x), ceil(self.y), ceil(self.z), ceil(self.w))

    def round(self) -> Self:
        return Self(rounded(self.x), rounded(self.y), rounded(self.z), rounded(self.w))

    def sign(self) -> Self:
        return Self(sign_of(self.x), sign_of(self.y), sign_of(self.z), sign_of(self.w))

    def min(self, with_: Self) -> Self:
        return Self(min(self.x, with_.x), min(self.y, with_.y), min(self.z, with_.z), min(self.w, with_.w))

    def minf(self, with_: Real) -> Self:
        return Self(min(self.x, with_.value), min(self.y, with_.value), min(self.z, with_.value), min(self.w, with_.value))

    def max(self, with_: Self) -> Self:
        return Self(max(self.x, with_.x), max(self.y, with_.y), max(self.z, with_.z), max(self.w, with_.w))

    def maxf(self, with_: Real) -> Self:
        return Self(max(self.x, with_.value), max(self.y, with_.value), max(self.z, with_.value), max(self.w, with_.value))

    def clamp(self, min_: Self, max_: Self) -> Self:
        return Self(clamped(self.x, min_.x, max_.x), clamped(self.y, min_.y, max_.y), clamped(self.z, min_.z, max_.z), clamped(self.w, min_.w, max_.w))

    def clampf(self, min_: Real, max_: Real) -> Self:
        return Self(clamped(self.x, min_.value, max_.value), clamped(self.y, min_.value, max_.value), clamped(self.z, min_.value, max_.value), clamped(self.w, min_.value, max_.value))

    def snapped(self, step: Self) -> Self:
        return Self(snapped_to(self.x, step.x), snapped_to(self.y, step.y), snapped_to(self.z, step.z), snapped_to(self.w, step.w))

    def snappedf(self, step: Real) -> Self:
        return Self(snapped_to(self.x, step.value), snapped_to(self.y, step.value), snapped_to(self.z, step.value), snapped_to(self.w, step.value))

    def posmod(self, mod: Real) -> Self:
        return Self(positive_mod(self.x, mod.value), positive_mod(self.y, mod.value), positive_mod(self.z, mod.value), positive_mod(self.w, mod.value))

    def posmodv(self, modv: Self) -> Self:
        return Self(positive_mod(self.x, modv.x), positive_mod(self.y, modv.y), positive_mod(self.z, modv.z), positive_mod(self.w, modv.w))

    @staticmethod
    def _godot_type() -> Int32:
        return 12


struct Vector4i(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    comptime ZERO = Self(0, 0, 0, 0)
    comptime ONE = Self(1, 1, 1, 1)
    comptime MIN = Self(-2147483648, -2147483648, -2147483648, -2147483648)
    comptime MAX = Self(2147483647, 2147483647, 2147483647, 2147483647)

    var x: Int32
    var y: Int32
    var z: Int32
    var w: Int32

    def __init__(out self):
        self.x = 0
        self.y = 0
        self.z = 0
        self.w = 0

    def __init__(out self, x: Int, y: Int, z: Int, w: Int):
        self.x = Int32(x)
        self.y = Int32(y)
        self.z = Int32(z)
        self.w = Int32(w)

    def __init__(out self, point: Vector4):
        """Cuts off what is after the point, as Godot does."""
        self.x = Int32(point.x)
        self.y = Int32(point.y)
        self.z = Int32(point.z)
        self.w = Int32(point.w)

    def __add__(self, other: Self) -> Self:
        return Self(Int(self.x) + Int(other.x), Int(self.y) + Int(other.y), Int(self.z) + Int(other.z), Int(self.w) + Int(other.w))

    def __iadd__(mut self, other: Self):
        self = self + other

    def __sub__(self, other: Self) -> Self:
        return Self(Int(self.x) - Int(other.x), Int(self.y) - Int(other.y), Int(self.z) - Int(other.z), Int(self.w) - Int(other.w))

    def __isub__(mut self, other: Self):
        self = self - other

    def __mul__(self, other: Self) -> Self:
        return Self(Int(self.x) * Int(other.x), Int(self.y) * Int(other.y), Int(self.z) * Int(other.z), Int(self.w) * Int(other.w))

    def __imul__(mut self, other: Self):
        self = self * other

    def __mul__(self, scale: Int) -> Self:
        return Self(Int(self.x) * scale, Int(self.y) * scale, Int(self.z) * scale, Int(self.w) * scale)

    def __imul__(mut self, scale: Int):
        self = self * scale

    def __rmul__(self, scale: Int) -> Self:
        return self * scale

    def __mul__(self, scale: Float64) -> Vector4:
        return Vector4(self) * scale

    def __truediv__(self, other: Self) -> Self:
        """Towards zero, unlike Mojo's `//`."""
        return Self(divided(Int(self.x), Int(other.x)), divided(Int(self.y), Int(other.y)), divided(Int(self.z), Int(other.z)), divided(Int(self.w), Int(other.w)))

    def __truediv__(self, by: Int) -> Self:
        return self / Self(by, by, by, by)

    def __truediv__(self, by: Float64) -> Vector4:
        return Vector4(self) / by

    def __itruediv__(mut self, other: Self):
        self = self / other

    def __itruediv__(mut self, by: Int):
        self = self / by

    def __mod__(self, other: Self) -> Self:
        """With the sign of this vector, unlike Mojo's `%` for numbers."""
        return self - self / other * other

    def __mod__(self, by: Int) -> Self:
        return self % Self(by, by, by, by)

    def __neg__(self) -> Self:
        return Self(-Int(self.x), -Int(self.y), -Int(self.z), -Int(self.w))

    def __eq__(self, other: Self) -> Bool:
        return self.x == other.x and self.y == other.y and self.z == other.z and self.w == other.w

    def __ne__(self, other: Self) -> Bool:
        return not self == other

    def __lt__(self, other: Self) -> Bool:
        """By x, then y and so on, as Godot sorts them."""
        if self.x != other.x:
            return self.x < other.x
        if self.y != other.y:
            return self.y < other.y
        if self.z != other.z:
            return self.z < other.z
        return self.w < other.w

    def __le__(self, other: Self) -> Bool:
        return self < other or self == other

    def __gt__(self, other: Self) -> Bool:
        return other < self

    def __ge__(self, other: Self) -> Bool:
        return other <= self

    def length_squared(self) -> Int:
        return Int(self.x) * Int(self.x) + Int(self.y) * Int(self.y) + Int(self.z) * Int(self.z) + Int(self.w) * Int(self.w)

    def length(self) -> Float64:
        return sqrt(Float64(self.length_squared()))

    def distance_squared_to(self, to: Self) -> Int:
        return (to - self).length_squared()

    def distance_to(self, to: Self) -> Float64:
        return (to - self).length()

    def max_axis_index(self) -> Int:
        var best = self.x
        var index = 0
        if self.y > best:
            best = self.y
            index = 1
        if self.z > best:
            best = self.z
            index = 2
        if self.w > best:
            best = self.w
            index = 3
        return index

    def min_axis_index(self) -> Int:
        var best = self.x
        var index = 0
        if self.y <= best:
            best = self.y
            index = 1
        if self.z <= best:
            best = self.z
            index = 2
        if self.w <= best:
            best = self.w
            index = 3
        return index

    def abs(self) -> Self:
        return Self(abs(Int(self.x)), abs(Int(self.y)), abs(Int(self.z)), abs(Int(self.w)))

    def sign(self) -> Self:
        return Self((1 if self.x > 0 else -1 if self.x < 0 else 0), (1 if self.y > 0 else -1 if self.y < 0 else 0), (1 if self.z > 0 else -1 if self.z < 0 else 0), (1 if self.w > 0 else -1 if self.w < 0 else 0))

    def min(self, with_: Self) -> Self:
        return Self(min(Int(self.x), Int(with_.x)), min(Int(self.y), Int(with_.y)), min(Int(self.z), Int(with_.z)), min(Int(self.w), Int(with_.w)))

    def mini(self, with_: Int) -> Self:
        return Self(min(Int(self.x), with_), min(Int(self.y), with_), min(Int(self.z), with_), min(Int(self.w), with_))

    def max(self, with_: Self) -> Self:
        return Self(max(Int(self.x), Int(with_.x)), max(Int(self.y), Int(with_.y)), max(Int(self.z), Int(with_.z)), max(Int(self.w), Int(with_.w)))

    def maxi(self, with_: Int) -> Self:
        return Self(max(Int(self.x), with_), max(Int(self.y), with_), max(Int(self.z), with_), max(Int(self.w), with_))

    def clamp(self, min_: Self, max_: Self) -> Self:
        return self.max(min_).min(max_)

    def clampi(self, min_: Int, max_: Int) -> Self:
        return self.maxi(min_).mini(max_)

    def snapped(self, step: Self) -> Self:
        return Self(snapped_int(Int(self.x), Int(step.x)), snapped_int(Int(self.y), Int(step.y)), snapped_int(Int(self.z), Int(step.z)), snapped_int(Int(self.w), Int(step.w)))

    def snappedi(self, step: Int) -> Self:
        return Self(snapped_int(Int(self.x), step), snapped_int(Int(self.y), step), snapped_int(Int(self.z), step), snapped_int(Int(self.w), step))

    @staticmethod
    def _godot_type() -> Int32:
        return 13


# Godot's names for colors, without spaces, and what they are in HTML.
comptime COLOR_NAMES = String(
    " "
    "ALICEBLUE=F0F8FFFF ANTIQUEWHITE=FAEBD7FF AQUA=00FFFFFF AQUAMARINE=7FFFD4FF AZURE=F0FFFFFF BEIGE=F5F5DCFF "
    "BISQUE=FFE4C4FF BLACK=000000FF BLANCHEDALMOND=FFEBCDFF BLUE=0000FFFF BLUEVIOLET=8A2BE2FF BROWN=A52A2AFF "
    "BURLYWOOD=DEB887FF CADETBLUE=5F9EA0FF CHARTREUSE=7FFF00FF CHOCOLATE=D2691EFF CORAL=FF7F50FF "
    "CORNFLOWERBLUE=6495EDFF CORNSILK=FFF8DCFF CRIMSON=DC143CFF CYAN=00FFFFFF DARKBLUE=00008BFF DARKCYAN=008B8BFF "
    "DARKGOLDENROD=B8860BFF DARKGRAY=A9A9A9FF DARKGREEN=006400FF DARKKHAKI=BDB76BFF DARKMAGENTA=8B008BFF "
    "DARKOLIVEGREEN=556B2FFF DARKORANGE=FF8C00FF DARKORCHID=9932CCFF DARKRED=8B0000FF DARKSALMON=E9967AFF "
    "DARKSEAGREEN=8FBC8FFF DARKSLATEBLUE=483D8BFF DARKSLATEGRAY=2F4F4FFF DARKTURQUOISE=00CED1FF "
    "DARKVIOLET=9400D3FF DEEPPINK=FF1493FF DEEPSKYBLUE=00BFFFFF DIMGRAY=696969FF DODGERBLUE=1E90FFFF "
    "FIREBRICK=B22222FF FLORALWHITE=FFFAF0FF FORESTGREEN=228B22FF FUCHSIA=FF00FFFF GAINSBORO=DCDCDCFF "
    "GHOSTWHITE=F8F8FFFF GOLD=FFD700FF GOLDENROD=DAA520FF GRAY=BEBEBEFF GREEN=00FF00FF GREENYELLOW=ADFF2FFF "
    "HONEYDEW=F0FFF0FF HOTPINK=FF69B4FF INDIANRED=CD5C5CFF INDIGO=4B0082FF IVORY=FFFFF0FF KHAKI=F0E68CFF "
    "LAVENDER=E6E6FAFF LAVENDERBLUSH=FFF0F5FF LAWNGREEN=7CFC00FF LEMONCHIFFON=FFFACDFF LIGHTBLUE=ADD8E6FF "
    "LIGHTCORAL=F08080FF LIGHTCYAN=E0FFFFFF LIGHTGOLDENROD=FAFAD2FF LIGHTGRAY=D3D3D3FF LIGHTGREEN=90EE90FF "
    "LIGHTPINK=FFB6C1FF LIGHTSALMON=FFA07AFF LIGHTSEAGREEN=20B2AAFF LIGHTSKYBLUE=87CEFAFF LIGHTSLATEGRAY=778899FF "
    "LIGHTSTEELBLUE=B0C4DEFF LIGHTYELLOW=FFFFE0FF LIME=00FF00FF LIMEGREEN=32CD32FF LINEN=FAF0E6FF MAGENTA=FF00FFFF "
    "MAROON=B03060FF MEDIUMAQUAMARINE=66CDAAFF MEDIUMBLUE=0000CDFF MEDIUMORCHID=BA55D3FF MEDIUMPURPLE=9370DBFF "
    "MEDIUMSEAGREEN=3CB371FF MEDIUMSLATEBLUE=7B68EEFF MEDIUMSPRINGGREEN=00FA9AFF MEDIUMTURQUOISE=48D1CCFF "
    "MEDIUMVIOLETRED=C71585FF MIDNIGHTBLUE=191970FF MINTCREAM=F5FFFAFF MISTYROSE=FFE4E1FF MOCCASIN=FFE4B5FF "
    "NAVAJOWHITE=FFDEADFF NAVYBLUE=000080FF OLDLACE=FDF5E6FF OLIVE=808000FF OLIVEDRAB=6B8E23FF ORANGE=FFA500FF "
    "ORANGERED=FF4500FF ORCHID=DA70D6FF PALEGOLDENROD=EEE8AAFF PALEGREEN=98FB98FF PALETURQUOISE=AFEEEEFF "
    "PALEVIOLETRED=DB7093FF PAPAYAWHIP=FFEFD5FF PEACHPUFF=FFDAB9FF PERU=CD853FFF PINK=FFC0CBFF PLUM=DDA0DDFF "
    "POWDERBLUE=B0E0E6FF PURPLE=A020F0FF REBECCAPURPLE=663399FF RED=FF0000FF ROSYBROWN=BC8F8FFF ROYALBLUE=4169E1FF "
    "SADDLEBROWN=8B4513FF SALMON=FA8072FF SANDYBROWN=F4A460FF SEAGREEN=2E8B57FF SEASHELL=FFF5EEFF SIENNA=A0522DFF "
    "SILVER=C0C0C0FF SKYBLUE=87CEEBFF SLATEBLUE=6A5ACDFF SLATEGRAY=708090FF SNOW=FFFAFAFF SPRINGGREEN=00FF7FFF "
    "STEELBLUE=4682B4FF TAN=D2B48CFF TEAL=008080FF THISTLE=D8BFD8FF TOMATO=FF6347FF TRANSPARENT=FFFFFF00 "
    "TURQUOISE=40E0D0FF VIOLET=EE82EEFF WEBGRAY=808080FF WEBGREEN=008000FF WEBMAROON=800000FF WEBPURPLE=800080FF "
    "WHEAT=F5DEB3FF WHITE=FFFFFFFF WHITESMOKE=F5F5F5FF YELLOW=FFFF00FF YELLOWGREEN=9ACD32FF "
)


struct Color(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    comptime ALICE_BLUE = Self(0.9411765, 0.972549, 1, 1)
    comptime ANTIQUE_WHITE = Self(0.98039216, 0.92156863, 0.84313726, 1)
    comptime AQUA = Self(0, 1, 1, 1)
    comptime AQUAMARINE = Self(0.49803922, 1, 0.83137256, 1)
    comptime AZURE = Self(0.9411765, 1, 1, 1)
    comptime BEIGE = Self(0.9607843, 0.9607843, 0.8627451, 1)
    comptime BISQUE = Self(1, 0.89411765, 0.76862746, 1)
    comptime BLACK = Self(0, 0, 0, 1)
    comptime BLANCHED_ALMOND = Self(1, 0.92156863, 0.8039216, 1)
    comptime BLUE = Self(0, 0, 1, 1)
    comptime BLUE_VIOLET = Self(0.5411765, 0.16862746, 0.8862745, 1)
    comptime BROWN = Self(0.64705884, 0.16470589, 0.16470589, 1)
    comptime BURLYWOOD = Self(0.87058824, 0.72156864, 0.5294118, 1)
    comptime CADET_BLUE = Self(0.37254903, 0.61960787, 0.627451, 1)
    comptime CHARTREUSE = Self(0.49803922, 1, 0, 1)
    comptime CHOCOLATE = Self(0.8235294, 0.4117647, 0.11764706, 1)
    comptime CORAL = Self(1, 0.49803922, 0.3137255, 1)
    comptime CORNFLOWER_BLUE = Self(0.39215687, 0.58431375, 0.92941177, 1)
    comptime CORNSILK = Self(1, 0.972549, 0.8627451, 1)
    comptime CRIMSON = Self(0.8627451, 0.078431375, 0.23529412, 1)
    comptime CYAN = Self(0, 1, 1, 1)
    comptime DARK_BLUE = Self(0, 0, 0.54509807, 1)
    comptime DARK_CYAN = Self(0, 0.54509807, 0.54509807, 1)
    comptime DARK_GOLDENROD = Self(0.72156864, 0.5254902, 0.043137256, 1)
    comptime DARK_GRAY = Self(0.6627451, 0.6627451, 0.6627451, 1)
    comptime DARK_GREEN = Self(0, 0.39215687, 0, 1)
    comptime DARK_KHAKI = Self(0.7411765, 0.7176471, 0.41960785, 1)
    comptime DARK_MAGENTA = Self(0.54509807, 0, 0.54509807, 1)
    comptime DARK_OLIVE_GREEN = Self(0.33333334, 0.41960785, 0.18431373, 1)
    comptime DARK_ORANGE = Self(1, 0.54901963, 0, 1)
    comptime DARK_ORCHID = Self(0.6, 0.19607843, 0.8, 1)
    comptime DARK_RED = Self(0.54509807, 0, 0, 1)
    comptime DARK_SALMON = Self(0.9137255, 0.5882353, 0.47843137, 1)
    comptime DARK_SEA_GREEN = Self(0.56078434, 0.7372549, 0.56078434, 1)
    comptime DARK_SLATE_BLUE = Self(0.28235295, 0.23921569, 0.54509807, 1)
    comptime DARK_SLATE_GRAY = Self(0.18431373, 0.30980393, 0.30980393, 1)
    comptime DARK_TURQUOISE = Self(0, 0.80784315, 0.81960785, 1)
    comptime DARK_VIOLET = Self(0.5803922, 0, 0.827451, 1)
    comptime DEEP_PINK = Self(1, 0.078431375, 0.5764706, 1)
    comptime DEEP_SKY_BLUE = Self(0, 0.7490196, 1, 1)
    comptime DIM_GRAY = Self(0.4117647, 0.4117647, 0.4117647, 1)
    comptime DODGER_BLUE = Self(0.11764706, 0.5647059, 1, 1)
    comptime FIREBRICK = Self(0.69803923, 0.13333334, 0.13333334, 1)
    comptime FLORAL_WHITE = Self(1, 0.98039216, 0.9411765, 1)
    comptime FOREST_GREEN = Self(0.13333334, 0.54509807, 0.13333334, 1)
    comptime FUCHSIA = Self(1, 0, 1, 1)
    comptime GAINSBORO = Self(0.8627451, 0.8627451, 0.8627451, 1)
    comptime GHOST_WHITE = Self(0.972549, 0.972549, 1, 1)
    comptime GOLD = Self(1, 0.84313726, 0, 1)
    comptime GOLDENROD = Self(0.85490197, 0.64705884, 0.1254902, 1)
    comptime GRAY = Self(0.74509805, 0.74509805, 0.74509805, 1)
    comptime GREEN = Self(0, 1, 0, 1)
    comptime GREEN_YELLOW = Self(0.6784314, 1, 0.18431373, 1)
    comptime HONEYDEW = Self(0.9411765, 1, 0.9411765, 1)
    comptime HOT_PINK = Self(1, 0.4117647, 0.7058824, 1)
    comptime INDIAN_RED = Self(0.8039216, 0.36078432, 0.36078432, 1)
    comptime INDIGO = Self(0.29411766, 0, 0.50980395, 1)
    comptime IVORY = Self(1, 1, 0.9411765, 1)
    comptime KHAKI = Self(0.9411765, 0.9019608, 0.54901963, 1)
    comptime LAVENDER = Self(0.9019608, 0.9019608, 0.98039216, 1)
    comptime LAVENDER_BLUSH = Self(1, 0.9411765, 0.9607843, 1)
    comptime LAWN_GREEN = Self(0.4862745, 0.9882353, 0, 1)
    comptime LEMON_CHIFFON = Self(1, 0.98039216, 0.8039216, 1)
    comptime LIGHT_BLUE = Self(0.6784314, 0.84705883, 0.9019608, 1)
    comptime LIGHT_CORAL = Self(0.9411765, 0.5019608, 0.5019608, 1)
    comptime LIGHT_CYAN = Self(0.8784314, 1, 1, 1)
    comptime LIGHT_GOLDENROD = Self(0.98039216, 0.98039216, 0.8235294, 1)
    comptime LIGHT_GRAY = Self(0.827451, 0.827451, 0.827451, 1)
    comptime LIGHT_GREEN = Self(0.5647059, 0.93333334, 0.5647059, 1)
    comptime LIGHT_PINK = Self(1, 0.7137255, 0.75686276, 1)
    comptime LIGHT_SALMON = Self(1, 0.627451, 0.47843137, 1)
    comptime LIGHT_SEA_GREEN = Self(0.1254902, 0.69803923, 0.6666667, 1)
    comptime LIGHT_SKY_BLUE = Self(0.5294118, 0.80784315, 0.98039216, 1)
    comptime LIGHT_SLATE_GRAY = Self(0.46666667, 0.53333336, 0.6, 1)
    comptime LIGHT_STEEL_BLUE = Self(0.6901961, 0.76862746, 0.87058824, 1)
    comptime LIGHT_YELLOW = Self(1, 1, 0.8784314, 1)
    comptime LIME = Self(0, 1, 0, 1)
    comptime LIME_GREEN = Self(0.19607843, 0.8039216, 0.19607843, 1)
    comptime LINEN = Self(0.98039216, 0.9411765, 0.9019608, 1)
    comptime MAGENTA = Self(1, 0, 1, 1)
    comptime MAROON = Self(0.6901961, 0.1882353, 0.3764706, 1)
    comptime MEDIUM_AQUAMARINE = Self(0.4, 0.8039216, 0.6666667, 1)
    comptime MEDIUM_BLUE = Self(0, 0, 0.8039216, 1)
    comptime MEDIUM_ORCHID = Self(0.7294118, 0.33333334, 0.827451, 1)
    comptime MEDIUM_PURPLE = Self(0.5764706, 0.4392157, 0.85882354, 1)
    comptime MEDIUM_SEA_GREEN = Self(0.23529412, 0.7019608, 0.44313726, 1)
    comptime MEDIUM_SLATE_BLUE = Self(0.48235294, 0.40784314, 0.93333334, 1)
    comptime MEDIUM_SPRING_GREEN = Self(0, 0.98039216, 0.6039216, 1)
    comptime MEDIUM_TURQUOISE = Self(0.28235295, 0.81960785, 0.8, 1)
    comptime MEDIUM_VIOLET_RED = Self(0.78039217, 0.08235294, 0.52156866, 1)
    comptime MIDNIGHT_BLUE = Self(0.09803922, 0.09803922, 0.4392157, 1)
    comptime MINT_CREAM = Self(0.9607843, 1, 0.98039216, 1)
    comptime MISTY_ROSE = Self(1, 0.89411765, 0.88235295, 1)
    comptime MOCCASIN = Self(1, 0.89411765, 0.70980394, 1)
    comptime NAVAJO_WHITE = Self(1, 0.87058824, 0.6784314, 1)
    comptime NAVY_BLUE = Self(0, 0, 0.5019608, 1)
    comptime OLD_LACE = Self(0.99215686, 0.9607843, 0.9019608, 1)
    comptime OLIVE = Self(0.5019608, 0.5019608, 0, 1)
    comptime OLIVE_DRAB = Self(0.41960785, 0.5568628, 0.13725491, 1)
    comptime ORANGE = Self(1, 0.64705884, 0, 1)
    comptime ORANGE_RED = Self(1, 0.27058825, 0, 1)
    comptime ORCHID = Self(0.85490197, 0.4392157, 0.8392157, 1)
    comptime PALE_GOLDENROD = Self(0.93333334, 0.9098039, 0.6666667, 1)
    comptime PALE_GREEN = Self(0.59607846, 0.9843137, 0.59607846, 1)
    comptime PALE_TURQUOISE = Self(0.6862745, 0.93333334, 0.93333334, 1)
    comptime PALE_VIOLET_RED = Self(0.85882354, 0.4392157, 0.5764706, 1)
    comptime PAPAYA_WHIP = Self(1, 0.9372549, 0.8352941, 1)
    comptime PEACH_PUFF = Self(1, 0.85490197, 0.7254902, 1)
    comptime PERU = Self(0.8039216, 0.52156866, 0.24705882, 1)
    comptime PINK = Self(1, 0.7529412, 0.79607844, 1)
    comptime PLUM = Self(0.8666667, 0.627451, 0.8666667, 1)
    comptime POWDER_BLUE = Self(0.6901961, 0.8784314, 0.9019608, 1)
    comptime PURPLE = Self(0.627451, 0.1254902, 0.9411765, 1)
    comptime REBECCA_PURPLE = Self(0.4, 0.2, 0.6, 1)
    comptime RED = Self(1, 0, 0, 1)
    comptime ROSY_BROWN = Self(0.7372549, 0.56078434, 0.56078434, 1)
    comptime ROYAL_BLUE = Self(0.25490198, 0.4117647, 0.88235295, 1)
    comptime SADDLE_BROWN = Self(0.54509807, 0.27058825, 0.07450981, 1)
    comptime SALMON = Self(0.98039216, 0.5019608, 0.44705883, 1)
    comptime SANDY_BROWN = Self(0.95686275, 0.6431373, 0.3764706, 1)
    comptime SEA_GREEN = Self(0.18039216, 0.54509807, 0.34117648, 1)
    comptime SEASHELL = Self(1, 0.9607843, 0.93333334, 1)
    comptime SIENNA = Self(0.627451, 0.32156864, 0.1764706, 1)
    comptime SILVER = Self(0.7529412, 0.7529412, 0.7529412, 1)
    comptime SKY_BLUE = Self(0.5294118, 0.80784315, 0.92156863, 1)
    comptime SLATE_BLUE = Self(0.41568628, 0.3529412, 0.8039216, 1)
    comptime SLATE_GRAY = Self(0.4392157, 0.5019608, 0.5647059, 1)
    comptime SNOW = Self(1, 0.98039216, 0.98039216, 1)
    comptime SPRING_GREEN = Self(0, 1, 0.49803922, 1)
    comptime STEEL_BLUE = Self(0.27450982, 0.50980395, 0.7058824, 1)
    comptime TAN = Self(0.8235294, 0.7058824, 0.54901963, 1)
    comptime TEAL = Self(0, 0.5019608, 0.5019608, 1)
    comptime THISTLE = Self(0.84705883, 0.7490196, 0.84705883, 1)
    comptime TOMATO = Self(1, 0.3882353, 0.2784314, 1)
    comptime TRANSPARENT = Self(1, 1, 1, 0)
    comptime TURQUOISE = Self(0.2509804, 0.8784314, 0.8156863, 1)
    comptime VIOLET = Self(0.93333334, 0.50980395, 0.93333334, 1)
    comptime WEB_GRAY = Self(0.5019608, 0.5019608, 0.5019608, 1)
    comptime WEB_GREEN = Self(0, 0.5019608, 0, 1)
    comptime WEB_MAROON = Self(0.5019608, 0, 0, 1)
    comptime WEB_PURPLE = Self(0.5019608, 0, 0.5019608, 1)
    comptime WHEAT = Self(0.9607843, 0.87058824, 0.7019608, 1)
    comptime WHITE = Self(1, 1, 1, 1)
    comptime WHITE_SMOKE = Self(0.9607843, 0.9607843, 0.9607843, 1)
    comptime YELLOW = Self(1, 1, 0, 1)
    comptime YELLOW_GREEN = Self(0.6039216, 0.8039216, 0.19607843, 1)

    var r: Float32
    var g: Float32
    var b: Float32
    var a: Float32

    def __init__(out self):
        self.r = 0
        self.g = 0
        self.b = 0
        self.a = 1

    def __init__(out self, r: Real, g: Real, b: Real, a: Real = 1):
        self.r = r.value
        self.g = g.value
        self.b = b.value
        self.a = a.value

    def __init__(out self, other: Self, alpha: Real):
        """Another color, but this see-through."""
        self = Self(other.r, other.g, other.b, alpha)

    def __init__(out self, code: String):
        """From a name, such as "sky blue", or HTML's numbers, such as "#ff8040"."""
        var found = Self._read(code)
        if not found:
            report("Invalid color: " + code)
        self = found.or_else(Self())

    def __init__(out self, code: String, alpha: Real):
        self = Self(Self(code), alpha)

    @staticmethod
    def _read(code: String) -> Optional[Self]:
        var numbers = Self._read_html(code)
        if numbers:
            return numbers
        var name = String(" ")
        for c in code.upper().codepoint_slices():
            if c not in " -_'.":
                name += c
        var start = COLOR_NAMES.find(name + "=")
        if not start or name == " ":
            return None
        var at = start.value() + name.byte_length() + 1
        return Self._read_html(String(COLOR_NAMES[byte=at : at + 8]))

    @staticmethod
    def _read_html(code: String) -> Optional[Self]:
        var digits = List[Int]()
        for c in code.as_bytes():
            var digit = Int(c)
            if ord("0") <= digit <= ord("9"):
                digits.append(digit - ord("0"))
            elif ord("a") <= (digit | 32) <= ord("f"):
                digits.append((digit | 32) - ord("a") + 10)
            elif digit != ord("#") or digits or code.count("#") > 1:
                return None
        var count = len(digits)
        if count == 3 or count == 4:
            return Self(
                Float32(digits[0]) / 15, Float32(digits[1]) / 15, Float32(digits[2]) / 15, Float32(digits[3]) / 15 if count == 4 else 1
            )
        if count != 6 and count != 8:
            return None
        if count == 6:
            digits.append(15)
            digits.append(15)
        return Self.from_rgba8(
            digits[0] * 16 + digits[1], digits[2] * 16 + digits[3], digits[4] * 16 + digits[5], digits[6] * 16 + digits[7]
        )

    @staticmethod
    def html(rgba: String) -> Self:
        var found = Self._read_html(rgba)
        if not found and rgba:
            report("Invalid color code: " + rgba)
        return found.or_else(Self())

    @staticmethod
    def html_is_valid(color: String) -> Bool:
        return Bool(Self._read_html(color))

    @staticmethod
    def from_string(str: String, default: Self) -> Self:
        """As `Color(str)`, but gives the other color if that isn't one."""
        return Self._read(str).or_else(default)

    @staticmethod
    def hex(hex: Int) -> Self:
        """From a number such as `0xff8040ff`: red, green, blue and alpha."""
        return Self.from_rgba8((hex >> 24) & 255, (hex >> 16) & 255, (hex >> 8) & 255, hex & 255)

    @staticmethod
    def hex64(hex: Int) -> Self:
        return Self(
            Float32((hex >> 48) & 65535) / 65535, Float32((hex >> 32) & 65535) / 65535, Float32((hex >> 16) & 65535) / 65535, Float32(hex & 65535) / 65535
        )

    @staticmethod
    def from_rgba8(r8: Int, g8: Int, b8: Int, a8: Int = 255) -> Self:
        return Self(Float32(r8) / 255, Float32(g8) / 255, Float32(b8) / 255, Float32(a8) / 255)

    @staticmethod
    def from_rgbe9995(rgbe: Int) -> Self:
        var step = Float32(2) ** Float32(((rgbe >> 27) & 31) - 24)
        return Self(Float32(rgbe & 511) * step, Float32((rgbe >> 9) & 511) * step, Float32((rgbe >> 18) & 511) * step, 1)

    @staticmethod
    def from_hsv(h: Real, s: Real, v: Real, alpha: Real = 1.0) -> Self:
        """From hue, saturation and value, each from 0 to 1."""
        var high = v.value
        if s.value == 0:
            return Self(high, high, high, alpha)
        var turn = h.value * 6
        turn -= Float32(6) * (floor(turn / 6) if turn >= 0 else ceil(turn / 6))
        var part = turn - floor(turn)
        var low = high * (1 - s.value)
        var falling = high * (1 - s.value * part)
        var rising = high * (1 - s.value * (1 - part))
        var sixth = Int(floor(turn))
        if sixth == 0:
            return Self(high, rising, low, alpha)
        if sixth == 1:
            return Self(falling, high, low, alpha)
        if sixth == 2:
            return Self(low, high, rising, alpha)
        if sixth == 3:
            return Self(low, falling, high, alpha)
        if sixth == 4:
            return Self(rising, low, high, alpha)
        return Self(high, low, falling, alpha)

    def h(self) -> Float64:
        """The hue, from 0 to 1."""
        var high = self.v()
        var span = high - Float64(min(self.r, min(self.g, self.b)))
        if span == 0:
            return 0
        var r = Float64(self.r)
        var g = Float64(self.g)
        var b = Float64(self.b)
        var turn = (g - b) / span if r == high else 2 + (b - r) / span if g == high else 4 + (r - g) / span
        return turn / 6 + 1 if turn < 0 else turn / 6

    def s(self) -> Float64:
        """The saturation."""
        var high = self.v()
        return 0 if high == 0 else (high - Float64(min(self.r, min(self.g, self.b)))) / high

    def v(self) -> Float64:
        """The value: how bright it is."""
        return Float64(max(self.r, max(self.g, self.b)))

    def set_h(mut self, value: Real):
        self = Self.from_hsv(value, self.s(), self.v(), self.a)

    def set_s(mut self, value: Real):
        self = Self.from_hsv(self.h(), value, self.v(), self.a)

    def set_v(mut self, value: Real):
        self = Self.from_hsv(self.h(), self.s(), value, self.a)

    @staticmethod
    def from_ok_hsl(h: Real, s: Real, l: Real, alpha: Real = 1.0) -> Self:
        """From hue, saturation and lightness that are even to the eye."""
        var out = Self(h, s, l, alpha)
        external_call["gojo_host_ok_hsl", NoneType](ptr(out), UInt8(0))
        return out.clamp()

    def _ok_hsl(self) -> Self:
        var out = self
        external_call["gojo_host_ok_hsl", NoneType](ptr(out), UInt8(1))
        return Self(out.r if out.r == out.r else 0, out.g if out.g == out.g else 0, out.b if out.b == out.b else 0, self.a)._limited()

    def _limited(self) -> Self:
        return Self(clamped(self.r, 0, 1), clamped(self.g, 0, 1), clamped(self.b, 0, 1), self.a)

    def ok_hsl_h(self) -> Float64:
        return Float64(self._ok_hsl().r)

    def ok_hsl_s(self) -> Float64:
        return Float64(self._ok_hsl().g)

    def ok_hsl_l(self) -> Float64:
        return Float64(self._ok_hsl().b)

    def set_ok_hsl_h(mut self, value: Real):
        var now = self._ok_hsl()
        self = Self.from_ok_hsl(value, now.g, now.b, self.a)

    def set_ok_hsl_s(mut self, value: Real):
        var now = self._ok_hsl()
        self = Self.from_ok_hsl(now.r, value, now.b, self.a)

    def set_ok_hsl_l(mut self, value: Real):
        var now = self._ok_hsl()
        self = Self.from_ok_hsl(now.r, now.g, value, self.a)

    def r8(self) -> Int:
        """From 0 to 255."""
        return Int(clamped(rounded(self.r * 255), 0, 255))

    def set_r8(mut self, value: Int):
        self.r = Float32(max(0, min(value, 255))) / 255

    def g8(self) -> Int:
        """From 0 to 255."""
        return Int(clamped(rounded(self.g * 255), 0, 255))

    def set_g8(mut self, value: Int):
        self.g = Float32(max(0, min(value, 255))) / 255

    def b8(self) -> Int:
        """From 0 to 255."""
        return Int(clamped(rounded(self.b * 255), 0, 255))

    def set_b8(mut self, value: Int):
        self.b = Float32(max(0, min(value, 255))) / 255

    def a8(self) -> Int:
        """From 0 to 255."""
        return Int(clamped(rounded(self.a * 255), 0, 255))

    def set_a8(mut self, value: Int):
        self.a = Float32(max(0, min(value, 255))) / 255

    @staticmethod
    def _pack(a: Float32, b: Float32, c: Float32, d: Float32, bits: Int) -> Int:
        var most = (1 << bits) - 1
        var out = 0
        for part in [a, b, c, d]:
            out = (out << bits) | (Int(rounded(part * Float32(most))) & most)
        return out

    def to_argb32(self) -> Int:
        return Self._pack(self.a, self.r, self.g, self.b, 8)

    def to_argb64(self) -> Int:
        return Self._pack(self.a, self.r, self.g, self.b, 16)

    def to_abgr32(self) -> Int:
        return Self._pack(self.a, self.b, self.g, self.r, 8)

    def to_abgr64(self) -> Int:
        return Self._pack(self.a, self.b, self.g, self.r, 16)

    def to_rgba32(self) -> Int:
        return Self._pack(self.r, self.g, self.b, self.a, 8)

    def to_rgba64(self) -> Int:
        return Self._pack(self.r, self.g, self.b, self.a, 16)

    def to_html(self, with_alpha: Bool = True) -> String:
        var out = String()
        var digits = "0123456789abcdef"
        for part in [self.r8(), self.g8(), self.b8(), self.a8()]:
            out += String(digits[byte=part >> 4]) + String(digits[byte=part & 15])
        return out if with_alpha else String(out[byte=0:6])

    def __add__(self, other: Self) -> Self:
        return Self(self.r + other.r, self.g + other.g, self.b + other.b, self.a + other.a)

    def __iadd__(mut self, other: Self):
        self = self + other

    def __sub__(self, other: Self) -> Self:
        return Self(self.r - other.r, self.g - other.g, self.b - other.b, self.a - other.a)

    def __isub__(mut self, other: Self):
        self = self - other

    def __mul__(self, other: Self) -> Self:
        return Self(self.r * other.r, self.g * other.g, self.b * other.b, self.a * other.a)

    def __imul__(mut self, other: Self):
        self = self * other

    def __truediv__(self, other: Self) -> Self:
        return Self(self.r / other.r, self.g / other.g, self.b / other.b, self.a / other.a)

    def __itruediv__(mut self, other: Self):
        self = self / other

    def __mul__(self, by: Real) -> Self:
        return Self(self.r * by.value, self.g * by.value, self.b * by.value, self.a * by.value)

    def __imul__(mut self, by: Real):
        self = self * by

    def __truediv__(self, by: Real) -> Self:
        return Self(self.r / by.value, self.g / by.value, self.b / by.value, self.a / by.value)

    def __itruediv__(mut self, by: Real):
        self = self / by

    def __rmul__(self, by: Real) -> Self:
        return self * by

    def __neg__(self) -> Self:
        """The opposite color, as in Godot, also of how see-through it is."""
        return Self(1 - self.r, 1 - self.g, 1 - self.b, 1 - self.a)

    def __pos__(self) -> Self:
        return self

    def __eq__(self, other: Self) -> Bool:
        return self.r == other.r and self.g == other.g and self.b == other.b and self.a == other.a

    def __ne__(self, other: Self) -> Bool:
        return not self == other

    def inverted(self) -> Self:
        return Self(1 - self.r, 1 - self.g, 1 - self.b, self.a)

    def clamp(self, min: Self = Self(0, 0, 0, 0), max: Self = Self(1, 1, 1, 1)) -> Self:
        return Self(
            clamped(self.r, min.r, max.r), clamped(self.g, min.g, max.g), clamped(self.b, min.b, max.b), clamped(self.a, min.a, max.a)
        )

    def lerp(self, to: Self, weight: Real) -> Self:
        return self + (to - self) * weight

    def lightened(self, amount: Real) -> Self:
        return Self(self.lerp(Self(1, 1, 1), amount), self.a)

    def darkened(self, amount: Real) -> Self:
        return Self(self * (1 - amount.value), self.a)

    def blend(self, over: Self) -> Self:
        """With another, maybe see-through, color painted over it."""
        var under = self.a * (1 - over.a)
        var alpha = under + over.a
        if alpha == 0:
            return Self(0, 0, 0, 0)
        return Self((self * under + over * over.a) / alpha, alpha)

    def get_luminance(self) -> Float64:
        return Float64(0.2126 * self.r + 0.7152 * self.g + 0.0722 * self.b)

    def srgb_to_linear(self) -> Self:
        def one(c: Float32) -> Float32:
            return c / 12.92 if c < 0.04045 else ((c + 0.055) / 1.055) ** Float32(2.4)

        return Self(one(self.r), one(self.g), one(self.b), self.a)

    def linear_to_srgb(self) -> Self:
        def one(c: Float32) -> Float32:
            return c * 12.92 if c < 0.0031308 else 1.055 * c ** Float32(1 / 2.4) - 0.055

        return Self(one(self.r), one(self.g), one(self.b), self.a)

    def is_equal_approx(self, to: Self) -> Bool:
        return near(self.r, to.r) and near(self.g, to.g) and near(self.b, to.b) and near(self.a, to.a)

    @staticmethod
    def _godot_type() -> Int32:
        return 20


struct Quaternion(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    """A turn in 3D. Most of its methods need its length to be 1, as in Godot."""

    comptime IDENTITY = Self(0, 0, 0, 1)

    var x: Float32
    var y: Float32
    var z: Float32
    var w: Float32

    def __init__(out self):
        self.x = 0
        self.y = 0
        self.z = 0
        self.w = 1

    def __init__(out self, x: Real, y: Real, z: Real, w: Real):
        self.x = x.value
        self.y = y.value
        self.z = z.value
        self.w = w.value

    def __init__(out self, axis: Vector3, angle: Real):
        """Around an axis, which has to have length 1."""
        var v = axis * sin(angle.value * 0.5)
        self = Self(v.x, v.y, v.z, cos(angle.value * 0.5))

    def __init__(out self, arc_from: Vector3, arc_to: Vector3):
        """The shortest turn from one direction to the other."""
        var a = arc_from.normalized()
        var b = arc_to.normalized()
        var d = Float32(a.dot(b))
        if d > 0.99999975:
            self = Self()
        elif d < -0.99999975:
            var v = any_perpendicular(a)
            self = Self(v.x, v.y, v.z, 0)
        else:
            var s = sqrt((1 + d) * 2)
            var v = a.cross(b) / s
            self = Self(v.x, v.y, v.z, s * 0.5).normalized()

    def __init__(out self, basis: Basis):
        """From a basis that is only a turn. `get_rotation_quaternion` takes any."""
        var x = basis.row0
        var y = basis.row1
        var z = basis.row2
        if x.x + y.y + z.z > 0:
            var s = sqrt(x.x + y.y + z.z + 1)
            var r = 0.5 / s
            self = Self((z.y - y.z) * r, (x.z - z.x) * r, (y.x - x.y) * r, s * 0.5)
        elif x.x >= y.y and x.x >= z.z:
            var s = sqrt(x.x - y.y - z.z + 1)
            var r = 0.5 / s
            self = Self(s * 0.5, (y.x + x.y) * r, (z.x + x.z) * r, (z.y - y.z) * r)
        elif y.y >= z.z:
            var s = sqrt(y.y - z.z - x.x + 1)
            var r = 0.5 / s
            self = Self((x.y + y.x) * r, s * 0.5, (z.y + y.z) * r, (x.z - z.x) * r)
        else:
            var s = sqrt(z.z - x.x - y.y + 1)
            var r = 0.5 / s
            self = Self((x.z + z.x) * r, (y.z + z.y) * r, s * 0.5, (y.x - x.y) * r)

    def __add__(self, other: Self) -> Self:
        return Self(self.x + other.x, self.y + other.y, self.z + other.z, self.w + other.w)

    def __iadd__(mut self, other: Self):
        self = self + other

    def __sub__(self, other: Self) -> Self:
        return Self(self.x - other.x, self.y - other.y, self.z - other.z, self.w - other.w)

    def __isub__(mut self, other: Self):
        self = self - other

    def __mul__(self, other: Self) -> Self:
        """First the other turn, then this one."""
        return Self(
            self.w * other.x + self.x * other.w + self.y * other.z - self.z * other.y,
            self.w * other.y + self.y * other.w + self.z * other.x - self.x * other.z,
            self.w * other.z + self.z * other.w + self.x * other.y - self.y * other.x,
            self.w * other.w - self.x * other.x - self.y * other.y - self.z * other.z,
        )

    def __imul__(mut self, other: Self):
        self = self * other

    def __mul__(self, v: Vector3) -> Vector3:
        """The vector, turned."""
        var u = Vector3(self.x, self.y, self.z)
        var uv = u.cross(v)
        return v + (uv * self.w + u.cross(uv)) * 2

    def __rmul__(self, v: Vector3) -> Vector3:
        """The vector, turned the other way."""
        return self.inverse() * v

    def __mul__(self, scale: Real) -> Self:
        return Self(self.x * scale.value, self.y * scale.value, self.z * scale.value, self.w * scale.value)

    def __imul__(mut self, scale: Real):
        self = self * scale

    def __rmul__(self, scale: Real) -> Self:
        return self * scale

    def __truediv__(self, by: Real) -> Self:
        return self * (1 / by.value)

    def __itruediv__(mut self, by: Real):
        self = self / by

    def __neg__(self) -> Self:
        return Self(-self.x, -self.y, -self.z, -self.w)

    def __eq__(self, other: Self) -> Bool:
        return self.x == other.x and self.y == other.y and self.z == other.z and self.w == other.w

    def __ne__(self, other: Self) -> Bool:
        return not self == other

    def length_squared(self) -> Float64:
        return self.dot(self)

    def length(self) -> Float64:
        return sqrt(self.length_squared())

    def dot(self, with_: Self) -> Float64:
        return Float64(self.x * with_.x + self.y * with_.y + self.z * with_.z + self.w * with_.w)

    def normalized(self) -> Self:
        return self / self.length()

    def is_normalized(self) -> Bool:
        return abs(self.length_squared() - 1) < 0.001

    def is_equal_approx(self, to: Self) -> Bool:
        return near(self.x, to.x) and near(self.y, to.y) and near(self.z, to.z) and near(self.w, to.w)

    def is_finite(self) -> Bool:
        return isfinite(self.x) and isfinite(self.y) and isfinite(self.z) and isfinite(self.w)

    def inverse(self) -> Self:
        return Self(-self.x, -self.y, -self.z, self.w)

    def get_axis(self) -> Vector3:
        var v = Vector3(self.x, self.y, self.z)
        return v if abs(self.w) > 1 - CLOSE else v / sqrt(1 - self.w * self.w)

    def get_angle(self) -> Float64:
        return 2 * arc_cos(Float64(self.w))

    def angle_to(self, to: Self) -> Float64:
        var d = self.dot(to)
        return arc_cos(d * d * 2 - 1)

    def get_euler(self, order: Int = 2) -> Vector3:
        """Angles around x, y and z. The order is one of Godot's `EULER_ORDER_` numbers; 2 is YXZ."""
        return Basis(self).get_euler(order)

    @staticmethod
    def from_euler(euler: Vector3) -> Self:
        return Self(Vector3.UP, euler.y) * Self(Vector3.RIGHT, euler.x) * Self(Vector3.BACK, euler.z)

    def log(self) -> Self:
        var v = self.get_axis() * self.get_angle()
        return Self(v.x, v.y, v.z, 0)

    def exp(self) -> Self:
        var v = Vector3(self.x, self.y, self.z)
        var angle = v.length()
        return Self() if angle < CLOSE else Self(v / angle, angle)

    def slerp(self, to: Self, weight: Real) -> Self:
        """Part of the way to another turn, by the shortest way."""
        var d = self.dot(to)
        var end = -to if d < 0 else to
        d = abs(d)
        var t = Float64(weight.value)
        if 1 - d <= CLOSE:
            return self * (1 - t) + end * t
        var angle = arc_cos(d)
        return self * (sin((1 - t) * angle) / sin(angle)) + end * (sin(t * angle) / sin(angle))

    def slerpni(self, to: Self, weight: Real) -> Self:
        """As `slerp`, but not always by the shortest way."""
        var d = self.dot(to)
        if abs(d) > 0.9999:
            return self
        var angle = arc_cos(d)
        var t = Float64(weight.value)
        return self * (sin((1 - t) * angle) / sin(angle)) + to * (sin(t * angle) / sin(angle))

    def spherical_cubic_interpolate(self, b: Self, pre_a: Self, post_b: Self, weight: Real) -> Self:
        var turns = self._same_way(b, pre_a, post_b)
        var end = turns[0]
        var v1 = Vector3().cubic_interpolate(self._way_to(end), self._way_to(turns[1]), self._way_to(turns[2]), weight)
        var v2 = end._way_to(self).cubic_interpolate(Vector3(), end._way_to(turns[1]), end._way_to(turns[2]), weight)
        return self._blended(end, v1, v2, weight)

    def spherical_cubic_interpolate_in_time(self, b: Self, pre_a: Self, post_b: Self, weight: Real, b_t: Real, pre_a_t: Real, post_b_t: Real) -> Self:
        var turns = self._same_way(b, pre_a, post_b)
        var end = turns[0]
        var v1 = Vector3().cubic_interpolate_in_time(self._way_to(end), self._way_to(turns[1]), self._way_to(turns[2]), weight, b_t, pre_a_t, post_b_t)
        var v2 = end._way_to(self).cubic_interpolate_in_time(Vector3(), end._way_to(turns[1]), end._way_to(turns[2]), weight, b_t, pre_a_t, post_b_t)
        return self._blended(end, v1, v2, weight)

    def _same_way(self, b: Self, pre_a: Self, post_b: Self) -> Tuple[Self, Self, Self]:
        """`b`, `pre_a` and `post_b`, each with the sign that is the shortest way from the one before."""
        var end = -b if self.dot(b) < 0 else b
        return (end, -pre_a if self.dot(pre_a) < 0 else pre_a, -post_b if end.dot(post_b) < 0 else post_b)

    def _way_to(self, to: Self) -> Vector3:
        var way = (self.inverse() * to).log()
        return Vector3(way.x, way.y, way.z)

    def _blended(self, end: Self, v1: Vector3, v2: Vector3, weight: Real) -> Self:
        return (self * Self(v1.x, v1.y, v1.z, 0).exp()).slerp(end * Self(v2.x, v2.y, v2.z, 0).exp(), weight)

    @staticmethod
    def _godot_type() -> Int32:
        return 15


struct Rect2(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    var position: Vector2
    var size: Vector2

    def __init__(out self):
        self.position = Vector2()
        self.size = Vector2()

    def __init__(out self, position: Vector2, size: Vector2):
        self.position = position
        self.size = size

    def __init__(out self, x: Real, y: Real, width: Real, height: Real):
        self.position = Vector2(x, y)
        self.size = Vector2(width, height)

    def __init__(out self, other: Rect2i):
        self.position = Vector2(other.position)
        self.size = Vector2(other.size)

    def __eq__(self, other: Self) -> Bool:
        return self.position == other.position and self.size == other.size

    def __ne__(self, other: Self) -> Bool:
        return not self == other

    def end(self) -> Vector2:
        """The corner opposite `position`."""
        return self.position + self.size

    def set_end(mut self, end: Vector2):
        self.size = end - self.position

    def get_center(self) -> Vector2:
        return self.position + self.size / 2

    def get_area(self) -> Float64:
        return Float64(self.size.x * self.size.y)

    def has_area(self) -> Bool:
        return self.size.x > 0 and self.size.y > 0

    def has_point(self, point: Vector2) -> Bool:
        """Points on the right and bottom edges don't count."""
        var end = self.end()
        return self.position.x <= point.x < end.x and self.position.y <= point.y < end.y

    def intersects(self, b: Self, include_borders: Bool = False) -> Bool:
        var end = self.end()
        var other = b.end()
        if include_borders:
            return self.position.x <= other.x and b.position.x <= end.x and self.position.y <= other.y and b.position.y <= end.y
        return self.position.x < other.x and b.position.x < end.x and self.position.y < other.y and b.position.y < end.y

    def encloses(self, b: Self) -> Bool:
        var end = self.end()
        var other = b.end()
        return b.position.x >= self.position.x and b.position.y >= self.position.y and other.x <= end.x and other.y <= end.y

    def intersection(self, b: Self) -> Self:
        """What both cover, or an empty one."""
        if not self.intersects(b):
            return Self()
        var start = self.position.max(b.position)
        return Self(start, self.end().min(b.end()) - start)

    def merge(self, b: Self) -> Self:
        """The smallest one around both."""
        var start = self.position.min(b.position)
        return Self(start, self.end().max(b.end()) - start)

    def expand(self, to: Vector2) -> Self:
        var start = self.position.min(to)
        return Self(start, self.end().max(to) - start)

    def grow(self, amount: Real) -> Self:
        return self.grow_individual(amount, amount, amount, amount)

    def grow_side(self, side: Int, amount: Real) -> Self:
        """The side is one of `Side`, such as `Side.SIDE_LEFT`."""
        var none = Real(0)
        return self.grow_individual(
            amount if side == 0 else none, amount if side == 1 else none, amount if side == 2 else none, amount if side == 3 else none
        )

    def grow_individual(self, left: Real, top: Real, right: Real, bottom: Real) -> Self:
        var start = Vector2(left, top)
        return Self(self.position - start, self.size + start + Vector2(right, bottom))

    def abs(self) -> Self:
        """The same one with a size that isn't negative."""
        return Self(self.position.min(self.end()), self.size.abs())

    def get_support(self, direction: Vector2) -> Vector2:
        """The corner that is farthest that way."""
        return self.position + Vector2(self.size.x if direction.x > 0 else 0, self.size.y if direction.y > 0 else 0)

    def is_equal_approx(self, rect: Self) -> Bool:
        return self.position.is_equal_approx(rect.position) and self.size.is_equal_approx(rect.size)

    def is_finite(self) -> Bool:
        return self.position.is_finite() and self.size.is_finite()

    @staticmethod
    def _godot_type() -> Int32:
        return 7


struct Rect2i(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    var position: Vector2i
    var size: Vector2i

    def __init__(out self):
        self.position = Vector2i()
        self.size = Vector2i()

    def __init__(out self, position: Vector2i, size: Vector2i):
        self.position = position
        self.size = size

    def __init__(out self, x: Int, y: Int, width: Int, height: Int):
        self.position = Vector2i(x, y)
        self.size = Vector2i(width, height)

    def __init__(out self, other: Rect2):
        self.position = Vector2i(other.position)
        self.size = Vector2i(other.size)

    def __eq__(self, other: Self) -> Bool:
        return self.position == other.position and self.size == other.size

    def __ne__(self, other: Self) -> Bool:
        return not self == other

    def end(self) -> Vector2i:
        """The corner opposite `position`."""
        return self.position + self.size

    def set_end(mut self, end: Vector2i):
        self.size = end - self.position

    def get_center(self) -> Vector2i:
        return self.position + self.size / 2

    def get_area(self) -> Int:
        return Int(self.size.x) * Int(self.size.y)

    def has_area(self) -> Bool:
        return self.size.x > 0 and self.size.y > 0

    def has_point(self, point: Vector2i) -> Bool:
        """Points on the right and bottom edges don't count."""
        var end = self.end()
        return self.position.x <= point.x < end.x and self.position.y <= point.y < end.y

    def intersects(self, b: Self) -> Bool:
        var end = self.end()
        var other = b.end()
        return self.position.x < other.x and b.position.x < end.x and self.position.y < other.y and b.position.y < end.y

    def encloses(self, b: Self) -> Bool:
        var end = self.end()
        var other = b.end()
        return b.position.x >= self.position.x and b.position.y >= self.position.y and other.x <= end.x and other.y <= end.y

    def intersection(self, b: Self) -> Self:
        """What both cover, or an empty one."""
        if not self.intersects(b):
            return Self()
        var start = self.position.max(b.position)
        return Self(start, self.end().min(b.end()) - start)

    def merge(self, b: Self) -> Self:
        """The smallest one around both."""
        var start = self.position.min(b.position)
        return Self(start, self.end().max(b.end()) - start)

    def expand(self, to: Vector2i) -> Self:
        var start = self.position.min(to)
        return Self(start, self.end().max(to) - start)

    def grow(self, amount: Int) -> Self:
        return self.grow_individual(amount, amount, amount, amount)

    def grow_side(self, side: Int, amount: Int) -> Self:
        """The side is one of `Side`, such as `Side.SIDE_LEFT`."""
        var none = Int(0)
        return self.grow_individual(
            amount if side == 0 else none, amount if side == 1 else none, amount if side == 2 else none, amount if side == 3 else none
        )

    def grow_individual(self, left: Int, top: Int, right: Int, bottom: Int) -> Self:
        var start = Vector2i(left, top)
        return Self(self.position - start, self.size + start + Vector2i(right, bottom))

    def abs(self) -> Self:
        """The same one with a size that isn't negative."""
        return Self(self.position.min(self.end()), self.size.abs())

    @staticmethod
    def _godot_type() -> Int32:
        return 8


struct Transform2D(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    comptime IDENTITY = Self()
    comptime FLIP_X = Self(Vector2(-1, 0), Vector2(0, 1), Vector2())
    comptime FLIP_Y = Self(Vector2(1, 0), Vector2(0, -1), Vector2())

    var x: Vector2
    var y: Vector2
    var origin: Vector2

    def __init__(out self):
        self.x = Vector2(1, 0)
        self.y = Vector2(0, 1)
        self.origin = Vector2()

    def __init__(out self, x: Vector2, y: Vector2, origin: Vector2):
        self.x = x
        self.y = y
        self.origin = origin

    def __init__(out self, rotation: Real, position: Vector2):
        self = Self(rotation, Vector2(1, 1), 0, position)

    def __init__(out self, rotation: Real, scale: Vector2, skew: Real, position: Vector2):
        var leaning = rotation.value + skew.value
        self.x = Vector2(cos(rotation.value), sin(rotation.value)) * scale.x
        self.y = Vector2(-sin(leaning), cos(leaning)) * scale.y
        self.origin = position

    def __mul__(self, other: Self) -> Self:
        """First the other transform, then this one."""
        return Self(self.basis_xform(other.x), self.basis_xform(other.y), self * other.origin)

    def __imul__(mut self, other: Self):
        self = self * other

    def __mul__(self, v: Vector2) -> Vector2:
        return self.basis_xform(v) + self.origin

    def __rmul__(self, v: Vector2) -> Vector2:
        """The way back, for a transform without scale or skew."""
        return self.basis_xform_inv(v - self.origin)

    def __mul__(self, rect: Rect2) -> Rect2:
        """The smallest upright rectangle around the transformed one."""
        var a = self * rect.position
        var x = self.x * rect.size.x
        var y = self.y * rect.size.y
        return self._around(a, a + x, a + y, a + x + y)

    def __rmul__(self, rect: Rect2) -> Rect2:
        var end = rect.position + rect.size
        return self._around(rect.position * self, Vector2(rect.position.x, end.y) * self, Vector2(end.x, rect.position.y) * self, end * self)

    @staticmethod
    def _around(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> Rect2:
        var low = a.min(b).min(c.min(d))
        return Rect2(low, a.max(b).max(c.max(d)) - low)

    def __mul__(self, points: List[Vector2]) -> List[Vector2]:
        return [self * point for point in points]

    def __rmul__(self, points: List[Vector2]) -> List[Vector2]:
        return [point * self for point in points]

    def __mul__(self, scale: Real) -> Self:
        return Self(self.x * scale, self.y * scale, self.origin * scale)

    def __imul__(mut self, scale: Real):
        self = self * scale

    def __truediv__(self, by: Real) -> Self:
        return Self(self.x / by, self.y / by, self.origin / by)

    def __itruediv__(mut self, by: Real):
        self = self / by

    def __eq__(self, other: Self) -> Bool:
        return self.x == other.x and self.y == other.y and self.origin == other.origin

    def __ne__(self, other: Self) -> Bool:
        return not self == other

    def basis_xform(self, v: Vector2) -> Vector2:
        """Turns and scales, but doesn't move."""
        return Vector2(self.x.x * v.x + self.y.x * v.y, self.x.y * v.x + self.y.y * v.y)

    def basis_xform_inv(self, v: Vector2) -> Vector2:
        return Vector2(self.x.dot(v), self.y.dot(v))

    def determinant(self) -> Float64:
        return Float64(self.x.x * self.y.y - self.x.y * self.y.x)

    def get_origin(self) -> Vector2:
        return self.origin

    def get_rotation(self) -> Float64:
        return atan2(Float64(self.x.y), Float64(self.x.x))

    def get_scale(self) -> Vector2:
        return Vector2(self.x.length(), self.y.length() * Float64(sign_of(Float32(self.determinant()))))

    def get_skew(self) -> Float64:
        return arc_cos(self.x.normalized().dot(self.y.normalized()) * Float64(sign_of(Float32(self.determinant())))) - pi / 2

    def inverse(self) -> Self:
        """For a transform without scale or skew. `affine_inverse` takes any."""
        var back = Self(Vector2(self.x.x, self.y.x), Vector2(self.x.y, self.y.y), Vector2())
        back.origin = back.basis_xform(-self.origin)
        return back

    def affine_inverse(self) -> Self:
        var d = self.determinant()
        var back = Self(Vector2(self.y.y, -self.x.y) / d, Vector2(-self.y.x, self.x.x) / d, Vector2())
        back.origin = back.basis_xform(-self.origin)
        return back

    def orthonormalized(self) -> Self:
        """Without scale and skew."""
        var x = self.x.normalized()
        return Self(x, (self.y - x * x.dot(self.y)).normalized(), self.origin)

    def rotated(self, angle: Real) -> Self:
        return Self(angle, Vector2()) * self

    def rotated_local(self, angle: Real) -> Self:
        return self * Self(angle, Vector2())

    def scaled(self, scale: Vector2) -> Self:
        return Self(self.x * scale, self.y * scale, self.origin * scale)

    def scaled_local(self, scale: Vector2) -> Self:
        return Self(self.x * scale.x, self.y * scale.y, self.origin)

    def translated(self, offset: Vector2) -> Self:
        return Self(self.x, self.y, self.origin + offset)

    def translated_local(self, offset: Vector2) -> Self:
        return Self(self.x, self.y, self * offset)

    def looking_at(self, target: Vector2 = Vector2()) -> Self:
        var way = self.affine_inverse() * target * self.get_scale()
        return Self(self.get_rotation() + way.angle(), self.origin)

    def interpolate_with(self, xform: Self, weight: Real) -> Self:
        return Self(
            angle_between(self.get_rotation(), xform.get_rotation(), weight),
            self.get_scale().lerp(xform.get_scale(), weight),
            angle_between(self.get_skew(), xform.get_skew(), weight),
            self.origin.lerp(xform.origin, weight),
        )

    def is_conformal(self) -> Bool:
        """Whether it keeps angles: the same scale both ways, and no skew."""
        return (near(self.x.x, self.y.y) and near(self.x.y, -self.y.x)) or (near(self.x.x, -self.y.y) and near(self.x.y, self.y.x))

    def is_equal_approx(self, xform: Self) -> Bool:
        return self.x.is_equal_approx(xform.x) and self.y.is_equal_approx(xform.y) and self.origin.is_equal_approx(xform.origin)

    def is_finite(self) -> Bool:
        return self.x.is_finite() and self.y.is_finite() and self.origin.is_finite()

    @staticmethod
    def _godot_type() -> Int32:
        return 11


struct Plane(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    comptime PLANE_YZ = Self(1, 0, 0, 0)
    comptime PLANE_XZ = Self(0, 1, 0, 0)
    comptime PLANE_XY = Self(0, 0, 1, 0)

    var normal: Vector3
    var d: Float32

    def __init__(out self):
        self.normal = Vector3()
        self.d = 0

    def __init__(out self, normal: Vector3, d: Real = 0):
        self.normal = normal
        self.d = d.value

    def __init__(out self, normal: Vector3, point: Vector3):
        """Through a point."""
        self = Self(normal, normal.dot(point))

    def __init__(out self, point1: Vector3, point2: Vector3, point3: Vector3):
        """Through three points, which are clockwise when seen from the side that the plane faces."""
        self = Self((point1 - point3).cross(point1 - point2).normalized(), point1)

    def __init__(out self, a: Real, b: Real, c: Real, d: Real):
        self.normal = Vector3(a, b, c)
        self.d = d.value

    def __eq__(self, other: Self) -> Bool:
        return self.normal == other.normal and self.d == other.d

    def __ne__(self, other: Self) -> Bool:
        return not self == other

    def __neg__(self) -> Self:
        """The same plane facing the other way."""
        return Self(-self.normal, -self.d)

    def __pos__(self) -> Self:
        return self

    def normalized(self) -> Self:
        var length = self.normal.length()
        return Self() if length == 0 else Self(self.normal / length, Float64(self.d) / length)

    def get_center(self) -> Vector3:
        return self.normal * self.d

    def distance_to(self, point: Vector3) -> Float64:
        """Negative behind the plane."""
        return Float64(self.normal.dot(point)) - Float64(self.d)

    def is_point_over(self, point: Vector3) -> Bool:
        return self.distance_to(point) > 0

    def has_point(self, point: Vector3, tolerance: Real = CLOSE) -> Bool:
        return abs(self.distance_to(point)) <= Float64(tolerance.value)

    def project(self, point: Vector3) -> Vector3:
        """The nearest point on the plane."""
        return point - self.normal * self.distance_to(point)

    def intersect_3(self, b: Self, c: Self) -> Optional[Vector3]:
        """Where three planes meet, or None if there isn't one such point."""
        var size = self.normal.cross(b.normal).dot(c.normal)
        if abs(size) < CLOSE:
            return None
        return (b.normal.cross(c.normal) * self.d + c.normal.cross(self.normal) * b.d + self.normal.cross(b.normal) * c.d) / size

    def intersects_ray(self, start: Vector3, dir: Vector3) -> Optional[Vector3]:
        """Where a line that goes on forever in one direction goes through the plane, or None."""
        var slope = self.normal.dot(dir)
        if abs(slope) < CLOSE:
            return None
        var way = -self.distance_to(start) / slope
        if way < -CLOSE:
            return None
        return start + dir * way

    def intersects_segment(self, start: Vector3, to: Vector3) -> Optional[Vector3]:
        """Where the line between two points goes through the plane, or None."""
        var slope = self.normal.dot(to - start)
        if abs(slope) < CLOSE:
            return None
        var way = -self.distance_to(start) / slope
        if way < -CLOSE or way > 1 + CLOSE:
            return None
        return start + (to - start) * way

    def is_equal_approx(self, to_plane: Self) -> Bool:
        return self.normal.is_equal_approx(to_plane.normal) and near(self.d, to_plane.d)

    def is_finite(self) -> Bool:
        return self.normal.is_finite() and isfinite(self.d)

    @staticmethod
    def _godot_type() -> Int32:
        return 14


struct AABB(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    var position: Vector3
    var size: Vector3

    def __init__(out self):
        self.position = Vector3()
        self.size = Vector3()

    def __init__(out self, position: Vector3, size: Vector3):
        self.position = position
        self.size = size

    def __eq__(self, other: Self) -> Bool:
        return self.position == other.position and self.size == other.size

    def __ne__(self, other: Self) -> Bool:
        return not self == other

    def end(self) -> Vector3:
        """The corner opposite `position`."""
        return self.position + self.size

    def set_end(mut self, end: Vector3):
        self.size = end - self.position

    def get_center(self) -> Vector3:
        return self.position + self.size / 2

    def get_volume(self) -> Float64:
        return Float64(self.size.x * self.size.y * self.size.z)

    def has_volume(self) -> Bool:
        return self.size.x > 0 and self.size.y > 0 and self.size.z > 0

    def has_surface(self) -> Bool:
        """Whether any side is longer than nothing."""
        return self.size.x > 0 or self.size.y > 0 or self.size.z > 0

    def has_point(self, point: Vector3) -> Bool:
        """Points on the sides count."""
        var end = self.end()
        return self.position.x <= point.x <= end.x and self.position.y <= point.y <= end.y and self.position.z <= point.z <= end.z

    def intersects(self, other: Self) -> Bool:
        var a = self.end()
        var b = other.end()
        return (
            self.position.x < b.x and other.position.x < a.x
            and self.position.y < b.y and other.position.y < a.y
            and self.position.z < b.z and other.position.z < a.z
        )

    def encloses(self, other: Self) -> Bool:
        return self.has_point(other.position) and self.has_point(other.end())

    def intersects_plane(self, plane: Plane) -> Bool:
        var over = False
        var under = False
        for i in range(8):
            if plane.is_point_over(self.get_endpoint(i)):
                over = True
            else:
                under = True
        return over and under

    def intersection(self, other: Self) -> Self:
        """What both cover, or an empty one."""
        var start = self.position.max(other.position)
        var size = self.end().min(other.end()) - start
        return Self() if size.x < 0 or size.y < 0 or size.z < 0 else Self(start, size)

    def merge(self, other: Self) -> Self:
        """The smallest one around both."""
        var start = self.position.min(other.position)
        return Self(start, self.end().max(other.end()) - start)

    def expand(self, to_point: Vector3) -> Self:
        var start = self.position.min(to_point)
        return Self(start, self.end().max(to_point) - start)

    def grow(self, by: Real) -> Self:
        var all = Vector3(by, by, by)
        return Self(self.position - all, self.size + all * 2)

    def abs(self) -> Self:
        """The same one with a size that isn't negative."""
        return Self(self.position.min(self.end()), self.size.abs())

    def get_support(self, direction: Vector3) -> Vector3:
        """The corner that is farthest that way."""
        return self.position + Vector3(
            self.size.x if direction.x > 0 else 0, self.size.y if direction.y > 0 else 0, self.size.z if direction.z > 0 else 0
        )

    def get_endpoint(self, idx: Int) -> Vector3:
        """One of the eight corners."""
        if idx < 0 or idx > 7:
            return Vector3()
        return self.position + Vector3(self.size.x if idx & 4 else 0, self.size.y if idx & 2 else 0, self.size.z if idx & 1 else 0)

    def get_longest_axis_index(self) -> Int:
        var axis = 1 if self.size.y > self.size.x else 0
        return 2 if self.size.z > max(self.size.x, self.size.y) else axis

    def get_longest_axis_size(self) -> Float64:
        return Float64(max(self.size.x, max(self.size.y, self.size.z)))

    def get_longest_axis(self) -> Vector3:
        return Self._along(self.get_longest_axis_index())

    def get_shortest_axis_index(self) -> Int:
        var axis = 1 if self.size.y < self.size.x else 0
        return 2 if self.size.z < min(self.size.x, self.size.y) else axis

    def get_shortest_axis_size(self) -> Float64:
        return Float64(min(self.size.x, min(self.size.y, self.size.z)))

    def get_shortest_axis(self) -> Vector3:
        return Self._along(self.get_shortest_axis_index())

    @staticmethod
    def _along(axis: Int) -> Vector3:
        return Vector3(1 if axis == 0 else 0, 1 if axis == 1 else 0, 1 if axis == 2 else 0)

    def intersects_segment(self, start: Vector3, to: Vector3) -> Optional[Vector3]:
        """Where the line between two points first touches the box, or None. From inside, that is where it starts."""
        var way = self._reach(start, to - start)
        if not way or way.value()[1] < 0 or way.value()[0] > 1:
            return None
        return start + (to - start) * max(way.value()[0], 0)

    def intersects_ray(self, start: Vector3, dir: Vector3) -> Optional[Vector3]:
        """Where a line that goes on forever in one direction enters the box, or None. From inside, that is where it starts."""
        var way = self._reach(start, dir)
        if not way or way.value()[1] < 0:
            return None
        return start + dir * max(way.value()[0], 0)

    def _reach(self, start: Vector3, dir: Vector3) -> Optional[Tuple[Float32, Float32]]:
        """Where a line enters and leaves the box, counted in `dir`s."""
        var low = self.position - start
        var high = self.end() - start
        var enters = -INFINITY
        var leaves = INFINITY
        for axis in range(3):
            var a = low.x if axis == 0 else low.y if axis == 1 else low.z
            var b = high.x if axis == 0 else high.y if axis == 1 else high.z
            var step = dir.x if axis == 0 else dir.y if axis == 1 else dir.z
            if step == 0:
                if a > 0 or b < 0:
                    return None
            else:
                enters = max(enters, min(a / step, b / step))
                leaves = min(leaves, max(a / step, b / step))
        if enters > leaves:
            return None
        return (enters, leaves)

    def is_equal_approx(self, aabb: Self) -> Bool:
        return self.position.is_equal_approx(aabb.position) and self.size.is_equal_approx(aabb.size)

    def is_finite(self) -> Bool:
        return self.position.is_finite() and self.size.is_finite()

    @staticmethod
    def _godot_type() -> Int32:
        return 16


struct Basis(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    """A 3D rotation and scale. Godot keeps it as rows; x(), y() and z() are the axes,
    which are its columns, as in Godot's documentation."""

    comptime IDENTITY = Self()
    comptime FLIP_X = Self.from_scale(Vector3(-1, 1, 1))
    comptime FLIP_Y = Self.from_scale(Vector3(1, -1, 1))
    comptime FLIP_Z = Self.from_scale(Vector3(1, 1, -1))

    var row0: Vector3
    var row1: Vector3
    var row2: Vector3

    def __init__(out self):
        self = Self(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))

    def __init__(out self, x: Vector3, y: Vector3, z: Vector3):
        """From its three axes."""
        self.row0 = Vector3(x.x, y.x, z.x)
        self.row1 = Vector3(x.y, y.y, z.y)
        self.row2 = Vector3(x.z, y.z, z.z)

    def __init__(out self, axis: Vector3, angle: Real):
        """A turn around an axis, which has to have length 1."""
        var c = cos(angle.value)
        var s = axis * sin(angle.value)
        var t = axis * (1 - c)
        self.row0 = Vector3(axis.x * t.x + c, axis.x * t.y - s.z, axis.x * t.z + s.y)
        self.row1 = Vector3(axis.x * t.y + s.z, axis.y * t.y + c, axis.y * t.z - s.x)
        self.row2 = Vector3(axis.x * t.z - s.y, axis.y * t.z + s.x, axis.z * t.z + c)

    def __init__(out self, turn: Quaternion):
        var q = turn * (2 / turn.length_squared())
        self.row0 = Vector3(1 - (turn.y * q.y + turn.z * q.z), turn.x * q.y - turn.w * q.z, turn.x * q.z + turn.w * q.y)
        self.row1 = Vector3(turn.x * q.y + turn.w * q.z, 1 - (turn.x * q.x + turn.z * q.z), turn.y * q.z - turn.w * q.x)
        self.row2 = Vector3(turn.x * q.z - turn.w * q.y, turn.y * q.z + turn.w * q.x, 1 - (turn.x * q.x + turn.y * q.y))

    @staticmethod
    def _rows(row0: Vector3, row1: Vector3, row2: Vector3) -> Self:
        return Self(row0, row1, row2).transposed()

    def x(self) -> Vector3:
        return Vector3(self.row0.x, self.row1.x, self.row2.x)

    def y(self) -> Vector3:
        return Vector3(self.row0.y, self.row1.y, self.row2.y)

    def z(self) -> Vector3:
        return Vector3(self.row0.z, self.row1.z, self.row2.z)

    def __mul__(self, other: Self) -> Self:
        """First the other basis, then this one."""
        return Self(self * other.x(), self * other.y(), self * other.z())

    def __imul__(mut self, other: Self):
        self = self * other

    def __mul__(self, v: Vector3) -> Vector3:
        return Vector3(self.row0.dot(v), self.row1.dot(v), self.row2.dot(v))

    def __rmul__(self, v: Vector3) -> Vector3:
        """The way back, for a basis that is only a turn."""
        return Vector3(self.tdotx(v), self.tdoty(v), self.tdotz(v))

    def __mul__(self, scale: Real) -> Self:
        return Self._rows(self.row0 * scale, self.row1 * scale, self.row2 * scale)

    def __imul__(mut self, scale: Real):
        self = self * scale

    def __truediv__(self, by: Real) -> Self:
        return Self._rows(self.row0 / by, self.row1 / by, self.row2 / by)

    def __itruediv__(mut self, by: Real):
        self = self / by

    def __eq__(self, other: Self) -> Bool:
        return self.row0 == other.row0 and self.row1 == other.row1 and self.row2 == other.row2

    def __ne__(self, other: Self) -> Bool:
        return not self == other

    def tdotx(self, with_: Vector3) -> Float64:
        return self.x().dot(with_)

    def tdoty(self, with_: Vector3) -> Float64:
        return self.y().dot(with_)

    def tdotz(self, with_: Vector3) -> Float64:
        return self.z().dot(with_)

    def determinant(self) -> Float64:
        return self.row0.dot(self.row1.cross(self.row2))

    def transposed(self) -> Self:
        return Self(self.row0, self.row1, self.row2)

    def inverse(self) -> Self:
        var d = self.determinant()
        return Self(self.row1.cross(self.row2) / d, self.row2.cross(self.row0) / d, self.row0.cross(self.row1) / d)

    def orthonormalized(self) -> Self:
        """Without scale and skew."""
        var x = self.x().normalized()
        var y = (self.y() - x * x.dot(self.y())).normalized()
        return Self(x, y, (self.z() - x * x.dot(self.z()) - y * y.dot(self.z())).normalized())

    def rotated(self, axis: Vector3, angle: Real) -> Self:
        return Self(axis, angle) * self

    def scaled(self, scale: Vector3) -> Self:
        return Self._rows(self.row0 * scale.x, self.row1 * scale.y, self.row2 * scale.z)

    def scaled_local(self, scale: Vector3) -> Self:
        return Self._rows(self.row0 * scale, self.row1 * scale, self.row2 * scale)

    @staticmethod
    def from_scale(scale: Vector3) -> Self:
        return Self(Vector3(scale.x, 0, 0), Vector3(0, scale.y, 0), Vector3(0, 0, scale.z))

    def get_scale(self) -> Vector3:
        """Negative for a mirrored basis."""
        return Vector3(self.x().length(), self.y().length(), self.z().length()) * sign_of(Float32(self.determinant()))

    def get_rotation_quaternion(self) -> Quaternion:
        """Its turn, whatever its scale is."""
        var turn = self.orthonormalized()
        return Quaternion(turn * -1 if turn.determinant() < 0 else turn)

    def slerp(self, to: Self, weight: Real) -> Self:
        var turn = Self(Quaternion(self).slerp(Quaternion(to), weight))
        var a = Vector3(self.row0.length(), self.row1.length(), self.row2.length())
        var b = Vector3(to.row0.length(), to.row1.length(), to.row2.length())
        return turn.scaled(a.lerp(b, weight))

    @staticmethod
    def looking_at(target: Vector3, up: Vector3 = Vector3(0, 1, 0), use_model_front: Bool = False) -> Self:
        var z = target.normalized() * (1 if use_model_front else -1)
        var x = up.cross(z)
        x = any_perpendicular(up) if x.is_zero_approx() else x.normalized()
        return Self(x, z.cross(x), z)

    @staticmethod
    def from_euler(euler: Vector3, order: Int = 2) -> Self:
        """From angles around x, y and z. The order is one of Godot's `EULER_ORDER_` numbers; 2 is YXZ."""
        var x = Self(Vector3(1, 0, 0), euler.x)
        var y = Self(Vector3(0, 1, 0), euler.y)
        var z = Self(Vector3(0, 0, 1), euler.z)
        if order == 0:
            return x * y * z
        if order == 1:
            return x * z * y
        if order == 3:
            return y * z * x
        if order == 4:
            return z * x * y
        if order == 5:
            return z * y * x
        return y * x * z

    def get_euler(self, order: Int = 2) -> Vector3:
        """The angles around x, y and z that `from_euler` takes, for a basis that is only a turn."""
        var a = self.row0
        var b = self.row1
        var c = self.row2
        # Straight up or down, two of the angles turn around the same axis: one of them is then 0.
        comptime EDGE = Float32(1 - 0.00000025)
        var quarter = Float32(pi / 2)
        if order == 0:
            if abs(a.z) >= EDGE:
                return Vector3(atan2(c.y, b.y), quarter * sign_of(a.z), 0)
            if b.x == 0 and a.y == 0 and b.z == 0 and c.y == 0 and b.y == 1:
                return Vector3(0, atan2(a.z, a.x), 0)
            return Vector3(atan2(-b.z, c.z), arc_sin(a.z), atan2(-a.y, a.x))
        if order == 1:
            if abs(a.y) >= EDGE:
                return Vector3(-atan2(b.z, c.z), 0, -quarter * sign_of(a.y))
            return Vector3(atan2(c.y, b.y), atan2(a.z, a.x), arc_sin(-a.y))
        if order == 3:
            if abs(b.x) >= EDGE:
                return Vector3(atan2(c.y, c.z), 0, quarter * sign_of(b.x))
            return Vector3(atan2(-b.z, b.y), atan2(-c.x, a.x), arc_sin(b.x))
        if order == 4:
            if abs(c.y) >= EDGE:
                return Vector3(quarter * sign_of(c.y), atan2(a.z, a.x), 0)
            return Vector3(arc_sin(c.y), atan2(-c.x, c.z), atan2(-a.y, b.y))
        if order == 5:
            if abs(c.x) >= EDGE:
                return Vector3(0, -quarter * sign_of(c.x), -atan2(a.y, b.y))
            return Vector3(atan2(c.y, c.z), arc_sin(-c.x), atan2(b.x, a.x))
        if abs(b.z) >= EDGE:
            return Vector3(-quarter * sign_of(b.z), -sign_of(b.z) * atan2(a.y, a.x), 0)
        if b.x == 0 and a.y == 0 and a.z == 0 and c.x == 0 and a.x == 1:
            return Vector3(atan2(-b.z, b.y), 0, 0)
        return Vector3(arc_sin(-b.z), atan2(a.z, c.z), atan2(b.x, b.y))

    def is_conformal(self) -> Bool:
        """Whether it keeps angles: the same scale every way, and no skew."""
        var x = Float32(self.x().length_squared())
        return near(x, Float32(self.y().length_squared())) and near(x, Float32(self.z().length_squared())) and self._is_square()

    def is_orthonormal(self) -> Bool:
        """Whether it is only a turn, maybe mirrored."""
        return near(1, Float32(self.x().length_squared())) and near(1, Float32(self.y().length_squared())) and near(1, Float32(self.z().length_squared())) and self._is_square()

    def _is_square(self) -> Bool:
        return abs(self.x().dot(self.y())) < CLOSE and abs(self.x().dot(self.z())) < CLOSE and abs(self.y().dot(self.z())) < CLOSE

    def is_equal_approx(self, b: Self) -> Bool:
        return self.row0.is_equal_approx(b.row0) and self.row1.is_equal_approx(b.row1) and self.row2.is_equal_approx(b.row2)

    def is_finite(self) -> Bool:
        return self.row0.is_finite() and self.row1.is_finite() and self.row2.is_finite()

    @staticmethod
    def _godot_type() -> Int32:
        return 17


struct Transform3D(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    comptime IDENTITY = Self()
    comptime FLIP_X = Self(Basis.FLIP_X, Vector3())
    comptime FLIP_Y = Self(Basis.FLIP_Y, Vector3())
    comptime FLIP_Z = Self(Basis.FLIP_Z, Vector3())

    var basis: Basis
    var origin: Vector3

    def __init__(out self):
        self.basis = Basis()
        self.origin = Vector3()

    def __init__(out self, basis: Basis, origin: Vector3):
        self.basis = basis
        self.origin = origin

    def __init__(out self, x: Vector3, y: Vector3, z: Vector3, origin: Vector3):
        self.basis = Basis(x, y, z)
        self.origin = origin

    def __init__(out self, other: Projection):
        """Without what a transform can't do, such as making things smaller farther away."""
        def part(v: Vector4) -> Vector3:
            return Vector3(v.x, v.y, v.z)

        self = Self(part(other.x), part(other.y), part(other.z), part(other.w))

    def __mul__(self, other: Self) -> Self:
        """First the other transform, then this one."""
        return Self(self.basis * other.basis, self * other.origin)

    def __imul__(mut self, other: Self):
        self = self * other

    def __mul__(self, v: Vector3) -> Vector3:
        return self.basis * v + self.origin

    def __rmul__(self, v: Vector3) -> Vector3:
        """The way back, for a transform without scale or skew."""
        return (v - self.origin) * self.basis

    def __mul__(self, box: AABB) -> AABB:
        """The smallest upright box around the transformed one."""
        return Self._around(self.basis, self * box.position, box.size)

    def __rmul__(self, box: AABB) -> AABB:
        return Self._around(self.basis.transposed(), box.position * self, box.size)

    @staticmethod
    def _around(basis: Basis, corner: Vector3, size: Vector3) -> AABB:
        var x = basis.x() * size.x
        var y = basis.y() * size.y
        var z = basis.z() * size.z
        var none = Vector3()
        var low = corner + x.min(none) + y.min(none) + z.min(none)
        return AABB(low, corner + x.max(none) + y.max(none) + z.max(none) - low)

    def __mul__(self, plane: Plane) -> Plane:
        var normal = (self.basis.inverse().transposed() * plane.normal).normalized()
        return Plane(normal, normal.dot(self * (plane.normal * plane.d)))

    def __rmul__(self, plane: Plane) -> Plane:
        var normal = (self.basis.transposed() * plane.normal).normalized()
        return Plane(normal, normal.dot(self.affine_inverse() * (plane.normal * plane.d)))

    def __mul__(self, points: List[Vector3]) -> List[Vector3]:
        return [self * point for point in points]

    def __rmul__(self, points: List[Vector3]) -> List[Vector3]:
        return [point * self for point in points]

    def __mul__(self, scale: Real) -> Self:
        return Self(self.basis * scale, self.origin * scale)

    def __imul__(mut self, scale: Real):
        self = self * scale

    def __truediv__(self, by: Real) -> Self:
        return Self(self.basis / by, self.origin / by)

    def __itruediv__(mut self, by: Real):
        self = self / by

    def __eq__(self, other: Self) -> Bool:
        return self.basis == other.basis and self.origin == other.origin

    def __ne__(self, other: Self) -> Bool:
        return not self == other

    def inverse(self) -> Self:
        """For a transform without scale or skew. `affine_inverse` takes any."""
        var back = self.basis.transposed()
        return Self(back, back * -self.origin)

    def affine_inverse(self) -> Self:
        var back = self.basis.inverse()
        return Self(back, back * -self.origin)

    def orthonormalized(self) -> Self:
        """Without scale and skew."""
        return Self(self.basis.orthonormalized(), self.origin)

    def rotated(self, axis: Vector3, angle: Real) -> Self:
        return Self(Basis(axis, angle), Vector3()) * self

    def rotated_local(self, axis: Vector3, angle: Real) -> Self:
        return Self(self.basis * Basis(axis, angle), self.origin)

    def scaled(self, scale: Vector3) -> Self:
        return Self(self.basis.scaled(scale), self.origin * scale)

    def scaled_local(self, scale: Vector3) -> Self:
        return Self(self.basis.scaled_local(scale), self.origin)

    def translated(self, offset: Vector3) -> Self:
        return Self(self.basis, self.origin + offset)

    def translated_local(self, offset: Vector3) -> Self:
        return Self(self.basis, self * offset)

    def looking_at(self, target: Vector3, up: Vector3 = Vector3(0, 1, 0), use_model_front: Bool = False) -> Self:
        return Self(Basis.looking_at(target - self.origin, up, use_model_front), self.origin)

    def interpolate_with(self, xform: Self, weight: Real) -> Self:
        var turn = self.basis.get_rotation_quaternion().slerp(xform.basis.get_rotation_quaternion(), weight).normalized()
        var scale = self.basis.get_scale().lerp(xform.basis.get_scale(), weight)
        return Self(Basis(turn).scaled_local(scale), self.origin.lerp(xform.origin, weight))

    def is_equal_approx(self, xform: Self) -> Bool:
        return self.basis.is_equal_approx(xform.basis) and self.origin.is_equal_approx(xform.origin)

    def is_finite(self) -> Bool:
        return self.basis.is_finite() and self.origin.is_finite()

    @staticmethod
    def _godot_type() -> Int32:
        return 18


struct Projection(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    comptime IDENTITY = Self()
    comptime ZERO = Self(Vector4(), Vector4(), Vector4(), Vector4())
    comptime PLANE_NEAR: Int = 0
    comptime PLANE_FAR: Int = 1
    comptime PLANE_LEFT: Int = 2
    comptime PLANE_TOP: Int = 3
    comptime PLANE_RIGHT: Int = 4
    comptime PLANE_BOTTOM: Int = 5

    var x: Vector4
    var y: Vector4
    var z: Vector4
    var w: Vector4

    def __init__(out self):
        self.x = Vector4(1, 0, 0, 0)
        self.y = Vector4(0, 1, 0, 0)
        self.z = Vector4(0, 0, 1, 0)
        self.w = Vector4(0, 0, 0, 1)

    def __init__(out self, x: Vector4, y: Vector4, z: Vector4, w: Vector4):
        self.x = x
        self.y = y
        self.z = z
        self.w = w

    def __init__(out self, other: Transform3D):
        def column(v: Vector3, w: Int) -> Vector4:
            return Vector4(v.x, v.y, v.z, w)

        self = Self(column(other.basis.x(), 0), column(other.basis.y(), 0), column(other.basis.z(), 0), column(other.origin, 1))

    def __mul__(self, v: Vector4) -> Vector4:
        return self.x * v.x + self.y * v.y + self.z * v.z + self.w * v.w

    def __rmul__(self, v: Vector4) -> Vector4:
        return Vector4(self.x.dot(v), self.y.dot(v), self.z.dot(v), self.w.dot(v))

    def __mul__(self, other: Self) -> Self:
        """First the other one, then this one."""
        return Self(self * other.x, self * other.y, self * other.z, self * other.w)

    def __imul__(mut self, other: Self):
        self = self * other

    def __eq__(self, other: Self) -> Bool:
        return self.x == other.x and self.y == other.y and self.z == other.z and self.w == other.w

    def __ne__(self, other: Self) -> Bool:
        return not self == other

    @staticmethod
    def create_perspective(fovy: Real, aspect: Real, z_near: Real, z_far: Real, flip_fov: Bool = False) -> Self:
        """Things look smaller farther away. The angle is in degrees."""
        var half = Self.get_fovy(fovy, 1 / aspect.value) * pi / 360 if flip_fov else Float64(fovy.value) * pi / 360
        var depth = z_far.value - z_near.value
        if depth == 0 or sin(half) == 0 or aspect.value == 0:
            return Self()
        var scale = Float32(cos(half) / sin(half))
        return Self(
            Vector4(scale / aspect.value, 0, 0, 0),
            Vector4(0, scale, 0, 0),
            Vector4(0, 0, -(z_far.value + z_near.value) / depth, -1),
            Vector4(0, 0, -2 * z_near.value * z_far.value / depth, 0),
        )

    @staticmethod
    def create_perspective_hmd(
        fovy: Real, aspect: Real, z_near: Real, z_far: Real, flip_fov: Bool, eye: Int, intraocular_dist: Real, convergence_dist: Real
    ) -> Self:
        """For one eye of a headset: 1 is the left one, 2 the right one."""
        var half = Self.get_fovy(fovy, 1 / aspect.value) * pi / 360 if flip_fov else Float64(fovy.value) * pi / 360
        var top = z_near.value * Float32(tan(half))
        var side = top * aspect.value
        var way = Float32(1) if eye == 1 else Float32(-1) if eye == 2 else Float32(0)
        var apart = intraocular_dist.value / 2 * way
        var shift = apart * z_near.value / convergence_dist.value
        var move = Self()
        move.w.x = apart
        return Self.create_frustum(shift - side, shift + side, -top, top, z_near, z_far) * move

    @staticmethod
    def create_for_hmd(
        eye: Int, aspect: Real, intraocular_dist: Real, display_width: Real, display_to_lens: Real, oversample: Real, z_near: Real, z_far: Real
    ) -> Self:
        """For one eye of a headset, from its measures: 1 is the left one, 2 the right one."""
        var inner = intraocular_dist.value / 2 / display_to_lens.value
        var outer = (display_width.value - intraocular_dist.value) / 2 / display_to_lens.value
        var more = (inner + outer) * (oversample.value - 1) / 2
        inner = (inner + more) * z_near.value
        outer = (outer + more) * z_near.value
        var top = display_width.value / 4 / display_to_lens.value * oversample.value / aspect.value * z_near.value
        if eye == 1:
            return Self.create_frustum(-outer, inner, -top, top, z_near, z_far)
        if eye == 2:
            return Self.create_frustum(-inner, outer, -top, top, z_near, z_far)
        return Self()

    @staticmethod
    def create_orthogonal(left: Real, right: Real, bottom: Real, top: Real, z_near: Real, z_far: Real) -> Self:
        """Everything keeps its size, however far away it is."""
        return Self.create_fit_aabb(
            AABB(Vector3(left, bottom, -z_near.value), Vector3(right.value - left.value, top.value - bottom.value, z_near.value - z_far.value))
        )

    @staticmethod
    def create_orthogonal_aspect(size: Real, aspect: Real, z_near: Real, z_far: Real, flip_fov: Bool = False) -> Self:
        var side = size.value / 2 if flip_fov else size.value * aspect.value / 2
        return Self.create_orthogonal(-side, side, -side / aspect.value, side / aspect.value, z_near, z_far)

    @staticmethod
    def create_frustum(left: Real, right: Real, bottom: Real, top: Real, z_near: Real, z_far: Real) -> Self:
        """As `create_perspective`, from where the sides are at the near end."""
        var width = right.value - left.value
        var height = top.value - bottom.value
        var depth = z_far.value - z_near.value
        if width <= 0 or height <= 0 or depth <= 0:
            return Self()
        return Self(
            Vector4(2 * z_near.value / width, 0, 0, 0),
            Vector4(0, 2 * z_near.value / height, 0, 0),
            Vector4((right.value + left.value) / width, (top.value + bottom.value) / height, -(z_far.value + z_near.value) / depth, -1),
            Vector4(0, 0, -2 * z_far.value * z_near.value / depth, 0),
        )

    @staticmethod
    def create_frustum_aspect(size: Real, aspect: Real, offset: Vector2, z_near: Real, z_far: Real, flip_fov: Bool = False) -> Self:
        var side = size.value / 2 if flip_fov else size.value * aspect.value / 2
        var top = side / aspect.value
        return Self.create_frustum(offset.x - side, offset.x + side, offset.y - top, offset.y + top, z_near, z_far)

    @staticmethod
    def create_fit_aabb(aabb: AABB) -> Self:
        """Makes the box go from -1 to 1 every way."""
        var size = aabb.size
        var middle = aabb.position * 2 + size
        return Self(
            Vector4(2 / size.x, 0, 0, 0),
            Vector4(0, 2 / size.y, 0, 0),
            Vector4(0, 0, 2 / size.z, 0),
            Vector4(-middle.x / size.x, -middle.y / size.y, -middle.z / size.z, 1),
        )

    @staticmethod
    def create_depth_correction(flip_y: Bool) -> Self:
        return Self(Vector4(1, 0, 0, 0), Vector4(0, -1 if flip_y else 1, 0, 0), Vector4(0, 0, -0.5, 0), Vector4(0, 0, 0.5, 1))

    @staticmethod
    def create_light_atlas_rect(rect: Rect2) -> Self:
        return Self(
            Vector4(rect.size.x, 0, 0, 0), Vector4(0, rect.size.y, 0, 0), Vector4(0, 0, 1, 0), Vector4(rect.position.x, rect.position.y, 0, 1)
        )

    @staticmethod
    def get_fovy(fovx: Real, aspect: Real) -> Float64:
        """The angle up and down that goes with one from side to side, in degrees."""
        return atan(Float64(aspect.value) * tan(Float64(fovx.value) * pi / 360)) * 360 / pi

    def determinant(self) -> Float64:
        def pair(a: Vector4, b: Vector4) -> Tuple[Float64, Float64, Float64, Float64, Float64, Float64]:
            var p = SIMD[DType.float64, 4](Float64(a.x), Float64(a.y), Float64(a.z), Float64(a.w))
            var q = SIMD[DType.float64, 4](Float64(b.x), Float64(b.y), Float64(b.z), Float64(b.w))
            return (
                p[0] * q[1] - p[1] * q[0], p[0] * q[2] - p[2] * q[0], p[0] * q[3] - p[3] * q[0],
                p[1] * q[2] - p[2] * q[1], p[1] * q[3] - p[3] * q[1], p[2] * q[3] - p[3] * q[2],
            )

        var s = pair(self.x, self.y)
        var c = pair(self.z, self.w)
        return s[0] * c[5] - s[1] * c[4] + s[2] * c[3] + s[3] * c[2] - s[4] * c[1] + s[5] * c[0]

    def inverse(self) -> Self:
        """The way back. One that has none stays as it is."""
        # Each column with one of the identity's behind it. Turning the first half into the identity turns the second into the inverse.
        var rows = List[SIMD[DType.float64, 8]]()
        var columns = [self.x, self.y, self.z, self.w]
        for i in range(4):
            var v = columns[i]
            var row = SIMD[DType.float64, 8](Float64(v.x), Float64(v.y), Float64(v.z), Float64(v.w), 0, 0, 0, 0)
            row[4 + i] = 1
            rows.append(row)
        for i in range(4):
            var best = i
            for j in range(i + 1, 4):
                if abs(rows[j][i]) > abs(rows[best][i]):
                    best = j
            var row = rows[best]
            if row[i] == 0:
                return self
            rows[best] = rows[i]
            row /= row[i]
            rows[i] = row
            for j in range(4):
                if j != i:
                    rows[j] -= row * rows[j][i]
        for i in range(4):
            columns[i] = Vector4(rows[i][4], rows[i][5], rows[i][6], rows[i][7])
        return Self(columns[0], columns[1], columns[2], columns[3])

    def perspective_znear_adjusted(self, new_znear: Real) -> Self:
        var far = Float32(self.get_z_far())
        var out = self
        out.z.z = -(far + new_znear.value) / (far - new_znear.value)
        out.w.z = -2 * new_znear.value * far / (far - new_znear.value)
        return out

    def flipped_y(self) -> Self:
        return Self(self.x, -self.y, self.z, self.w)

    def jitter_offseted(self, offset: Vector2) -> Self:
        return Self(self.x, self.y, self.z, self.w + Vector4(offset.x, offset.y, 0, 0))

    def get_projection_plane(self, plane: Int) -> Plane:
        """One side of what the camera sees, facing out: `Projection.PLANE_NEAR` and so on."""
        if plane < 0 or plane > 5:
            return Plane()
        var axis = Self.IDENTITY.x if plane == 2 or plane == 4 else Self.IDENTITY.y if plane == 3 or plane == 5 else Self.IDENTITY.z
        var side = Vector4(0, 0, 0, 1) + (axis if plane == 0 or plane == 2 or plane == 5 else -axis)
        var v = side * self
        return Plane(-v.x, -v.y, -v.z, v.w).normalized()

    def get_z_far(self) -> Float64:
        return Float64((self.w.w - self.w.z) / (self.z.w - self.z.z))

    def get_z_near(self) -> Float64:
        return Float64((self.w.w + self.w.z) / (self.z.w + self.z.z))

    def get_aspect(self) -> Float64:
        return Float64(self.y.y / self.x.x)

    def get_fov(self) -> Float64:
        """From side to side, in degrees."""
        var scale = Float64(self.x.x)
        return (atan2(Float64(self.z.x) + 1, scale) - atan2(Float64(self.z.x) - 1, scale)) * 180 / pi

    def is_orthogonal(self) -> Bool:
        return self.z.w == 0

    def _half_extents(self, distance: Float64) -> Vector2:
        var size = self.w.w - Float32(distance) * self.z.w
        return Vector2(size / self.x.x, size / self.y.y)

    def get_viewport_half_extents(self) -> Vector2:
        return self._half_extents(self.get_z_near())

    def get_far_plane_half_extents(self) -> Vector2:
        return self._half_extents(self.get_z_far())

    def get_pixels_per_meter(self, for_pixel_width: Int) -> Int:
        return Int(Float64(for_pixel_width) / (2 * Float64(self.get_viewport_half_extents().x)))

    def get_lod_multiplier(self) -> Float64:
        return Float64(2 / self.x.x)

    @staticmethod
    def _godot_type() -> Int32:
        return 19


struct RID(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    var id: UInt64

    def __init__(out self):
        self.id = 0

    def is_valid(self) -> Bool:
        """Whether it has an ID. What that belonged to may be gone."""
        return self.id != 0

    def get_id(self) -> Int:
        return Int(self.id)

    def __eq__(self, other: Self) -> Bool:
        return self.id == other.id

    def __ne__(self, other: Self) -> Bool:
        return self.id != other.id

    def __lt__(self, other: Self) -> Bool:
        return self.id < other.id

    def __le__(self, other: Self) -> Bool:
        return self.id <= other.id

    def __gt__(self, other: Self) -> Bool:
        return self.id > other.id

    def __ge__(self, other: Self) -> Bool:
        return self.id >= other.id

    @staticmethod
    def _godot_type() -> Int32:
        return 23
