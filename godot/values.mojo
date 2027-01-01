# Godot's plain values. Each has the same layout in memory as in Godot.
from std.ffi import external_call
from std.math import acos, asin, atan2, ceil, cos, floor, isfinite, pi, sin, sqrt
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


struct Color(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    var r: Float32
    var g: Float32
    var b: Float32
    var a: Float32

    def __init__(out self):
        self.r = 0
        self.g = 0
        self.b = 0
        self.a = 1

    def __init__(out self, r: Real, g: Real, b: Real, a: Real):
        self.r = r.value
        self.g = g.value
        self.b = b.value
        self.a = a.value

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
    var normal: Vector3
    var d: Float32

    def __init__(out self):
        self.normal = Vector3()
        self.d = 0

    def __init__(out self, normal: Vector3, d: Real):
        self.normal = normal
        self.d = d.value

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

    @staticmethod
    def _godot_type() -> Int32:
        return 19


struct RID(Defaultable, ImplicitlyCopyable, Movable, PlainValue):
    var id: UInt64

    def __init__(out self):
        self.id = 0

    @staticmethod
    def _godot_type() -> Int32:
        return 23
